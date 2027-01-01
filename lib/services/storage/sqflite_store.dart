import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';

import '../../models/activity_log.dart';
import '../../models/custom_task.dart';
import 'mindly_store.dart';

/// [MindlyStore] on SQLite.
class SqfliteStore implements MindlyStore {
  SqfliteStore._(this._db, this.initialTasks, this.initialLog);

  static const String fileName = 'mindly.db';

  /// Where versions before the database kept the history (as JSON).
  static const String legacyLogKey = 'activity_log';

  /// History older than this is removed at startup.
  static const int keepDays = 400;

  final Database _db;

  @override
  final List<CustomTask> initialTasks;

  @override
  final ActivityLog initialLog;

  /// Opens the database, importing history saved by older versions.
  /// [factory] and [path] are for tests.
  static Future<SqfliteStore> open(
    SharedPreferences prefs, {
    DatabaseFactory? factory,
    String? path,
    DateTime Function() clock = DateTime.now,
  }) async {
    final DatabaseFactory f = factory ?? databaseFactory;
    final Database db = await f.openDatabase(
      path ?? '${await f.getDatabasesPath()}/$fileName',
      options: OpenDatabaseOptions(version: 1, onCreate: _create),
    );
    await _importLegacy(db, prefs);

    final DateTime now = clock();
    final String oldest =
        dayKey(DateTime(now.year, now.month, now.day - keepDays));
    await db.delete('task_history', where: 'day < ?', whereArgs: [oldest]);
    await db.delete('days', where: 'day < ?', whereArgs: [oldest]);

    return SqfliteStore._(db, await _readTasks(db), await _readLog(db));
  }

  static Future<void> _create(Database db, int version) async {
    await db.execute('''
      CREATE TABLE custom_tasks (
        id TEXT PRIMARY KEY,
        title TEXT NOT NULL,
        category_id TEXT NOT NULL,
        minutes INTEGER,
        created_at INTEGER NOT NULL
      )''');
    await db.execute('''
      CREATE TABLE task_history (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        day TEXT NOT NULL,
        task_id TEXT NOT NULL,
        title TEXT,
        category_id TEXT,
        verification TEXT,
        completed_at INTEGER NOT NULL,
        coins INTEGER NOT NULL DEFAULT 0,
        steps INTEGER NOT NULL DEFAULT 0,
        unlocked_app TEXT,
        note TEXT,
        hidden INTEGER NOT NULL DEFAULT 0
      )''');
    await db.execute('CREATE INDEX task_history_day ON task_history (day)');
    await db.execute('''
      CREATE TABLE days (
        day TEXT PRIMARY KEY,
        manual_reels INTEGER NOT NULL DEFAULT 0,
        goal_bonus INTEGER NOT NULL DEFAULT 0
      )''');
  }

  /// Copies the old JSON history in one transaction, then removes it. If the
  /// app stops in between, the rows are already there and aren't added twice.
  static Future<void> _importLegacy(
    Database db,
    SharedPreferences prefs,
  ) async {
    final String? raw = prefs.getString(legacyLogKey);
    if (raw == null) return;
    final ActivityLog old = ActivityLog.decode(raw);
    await db.transaction((txn) async {
      final bool empty = (await txn.query('task_history', limit: 1)).isEmpty &&
          (await txn.query('days', limit: 1)).isEmpty;
      if (!empty) return;
      final Batch batch = txn.batch();
      for (final MapEntry<String, DayRecord> e in old.days.entries) {
        batch.insert('days', <String, Object?>{
          'day': e.key,
          'manual_reels': e.value.manualReels,
          'goal_bonus': e.value.goalBonus,
        });
        for (final TaskRecord t in e.value.tasks) {
          batch.insert('task_history', t.toRow(e.key));
        }
      }
      await batch.commit(noResult: true);
    });
    await prefs.remove(legacyLogKey);
  }

  static Future<List<CustomTask>> _readTasks(Database db) async =>
      <CustomTask>[
        for (final Map<String, Object?> row
            in await db.query('custom_tasks', orderBy: 'created_at, id'))
          CustomTask.fromRow(row),
      ];

  static Future<ActivityLog> _readLog(Database db) async {
    final Map<String, List<TaskRecord>> tasks = <String, List<TaskRecord>>{};
    for (final Map<String, Object?> row
        in await db.query('task_history', orderBy: 'completed_at, id')) {
      (tasks[row['day']! as String] ??= <TaskRecord>[])
          .add(TaskRecord.fromRow(row));
    }
    final Map<String, DayRecord> days = <String, DayRecord>{
      for (final MapEntry<String, List<TaskRecord>> e in tasks.entries)
        e.key: DayRecord(tasks: e.value),
    };
    for (final Map<String, Object?> row in await db.query('days')) {
      final String day = row['day']! as String;
      days[day] = (days[day] ?? const DayRecord()).copyWith(
        manualReels: row['manual_reels']! as int,
        goalBonus: row['goal_bonus']! as int,
      );
    }
    return ActivityLog(days);
  }

  Future<void> close() => _db.close();

  // ---- custom tasks -------------------------------------------------------

  @override
  Future<void> saveTask(CustomTask task) => _db.insert(
        'custom_tasks',
        task.toRow(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );

  @override
  Future<void> deleteTask(String id) =>
      _db.delete('custom_tasks', where: 'id = ?', whereArgs: [id]);

  @override
  Future<void> clearTasks() => _db.delete('custom_tasks');

  // ---- history ------------------------------------------------------------

  @override
  Future<int> addRecord(String day, TaskRecord record, {int goalBonus = 0}) =>
      _db.transaction((txn) async {
        if (goalBonus > 0) {
          await _setDay(txn, day, 'goal_bonus', goalBonus);
        }
        return txn.insert('task_history', record.toRow(day));
      });

  @override
  Future<void> setNote(int recordId, String? note) => _db.update(
        'task_history',
        <String, Object?>{'note': note},
        where: 'id = ?',
        whereArgs: [recordId],
      );

  @override
  Future<void> hideRecord(int recordId) => _db.update(
        'task_history',
        <String, Object?>{
          'hidden': 1,
          'title': null,
          'note': null,
          'unlocked_app': null,
        },
        where: 'id = ?',
        whereArgs: [recordId],
      );

  @override
  Future<void> setManualReels(String day, int count) =>
      _db.transaction((txn) => _setDay(txn, day, 'manual_reels', count));

  @override
  Future<void> clearHistory() => _db.transaction((txn) async {
        await txn.delete('task_history');
        await txn.delete('days');
      });

  /// Insert-then-update, because `ON CONFLICT DO UPDATE` needs a newer SQLite
  /// than older Android versions have.
  static Future<void> _setDay(
    Transaction txn,
    String day,
    String column,
    int value,
  ) async {
    await txn.insert(
      'days',
      <String, Object?>{'day': day},
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
    await txn.update(
      'days',
      <String, Object?>{column: value},
      where: 'day = ?',
      whereArgs: [day],
    );
  }
}
