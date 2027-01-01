import 'dart:convert';

import 'task_category.dart';

/// Local date key, e.g. `2026-11-16`. Days start at local midnight.
String dayKey(DateTime t) => '${t.year.toString().padLeft(4, '0')}-'
    '${t.month.toString().padLeft(2, '0')}-'
    '${t.day.toString().padLeft(2, '0')}';

DateTime startOfDay(DateTime t) => DateTime(t.year, t.month, t.day);

/// One completed task (Phase 6).
class TaskRecord {
  const TaskRecord({
    required this.taskId,
    required this.at,
    required this.coins,
    this.steps = 0,
    this.unlockedApp,
    this.id,
    this.title,
    this.categoryId,
    this.verification,
    this.note,
    this.hidden = false,
  });

  /// Row id in the database (null until it is saved).
  final int? id;

  final String taskId;
  final DateTime at;

  /// Coins actually awarded (0 when a daily cap applied).
  final int coins;

  /// Steps walked, for step tasks.
  final int steps;

  /// Package that was unlocked, or null for a practice task.
  final String? unlockedApp;

  // What the task was when it was done, so history stays right after a custom
  // task is edited or deleted. Null in entries from before the database.
  final String? title;
  final String? categoryId;
  final TaskVerification? verification;

  /// The user's own note.
  final String? note;

  /// Deleted from the history by the user. Still counts for coins and streaks.
  final bool hidden;

  String get displayTitle =>
      title ?? TaskCatalog.taskById(taskId)?.$2.title ?? 'Task';

  TaskCategory? get category => categoryId == null
      ? TaskCatalog.taskById(taskId)?.$1
      : TaskCatalog.byId(categoryId!);

  bool get isSelfReported =>
      (verification ?? TaskCatalog.taskById(taskId)?.$2.verification) ==
      TaskVerification.selfReported;

  TaskRecord withId(int id) => _copy(id: id);

  TaskRecord withNote(String? note) => _copy(note: note, keepNote: false);

  /// The entry after the user deleted it: only what the totals need.
  TaskRecord asHidden() => TaskRecord(
        id: id,
        taskId: taskId,
        at: at,
        coins: coins,
        steps: steps,
        categoryId: categoryId,
        verification: verification,
        hidden: true,
      );

  TaskRecord _copy({int? id, String? note, bool keepNote = true}) => TaskRecord(
        id: id ?? this.id,
        taskId: taskId,
        at: at,
        coins: coins,
        steps: steps,
        unlockedApp: unlockedApp,
        title: title,
        categoryId: categoryId,
        verification: verification,
        note: keepNote ? this.note : note,
        hidden: hidden,
      );

  /// A row for the `task_history` table.
  Map<String, Object?> toRow(String day) => <String, Object?>{
        'day': day,
        'task_id': taskId,
        'title': title,
        'category_id': categoryId,
        'verification': verification?.name,
        'completed_at': at.millisecondsSinceEpoch,
        'coins': coins,
        'steps': steps,
        'unlocked_app': unlockedApp,
        'note': note,
        'hidden': hidden ? 1 : 0,
      };

  static TaskRecord fromRow(Map<String, Object?> row) => TaskRecord(
        id: row['id']! as int,
        taskId: row['task_id']! as String,
        at: DateTime.fromMillisecondsSinceEpoch(row['completed_at']! as int),
        coins: row['coins']! as int,
        steps: row['steps']! as int,
        unlockedApp: row['unlocked_app'] as String?,
        title: row['title'] as String?,
        categoryId: row['category_id'] as String?,
        verification:
            TaskVerification.values.asNameMap()[row['verification'] as String?],
        note: row['note'] as String?,
        hidden: row['hidden'] == 1,
      );

  Map<String, Object?> toJson() => <String, Object?>{
        'id': taskId,
        'at': at.millisecondsSinceEpoch,
        'c': coins,
        if (steps > 0) 's': steps,
        if (unlockedApp != null) 'app': unlockedApp,
      };

  static TaskRecord? fromJson(Object? o) {
    if (o is! Map) return null;
    final Object? id = o['id'];
    final Object? at = o['at'];
    if (id is! String || at is! num) return null;
    final Object? c = o['c'];
    final Object? s = o['s'];
    final Object? app = o['app'];
    return TaskRecord(
      taskId: id,
      at: DateTime.fromMillisecondsSinceEpoch(at.toInt()),
      coins: c is num ? c.toInt() : 0,
      steps: s is num ? s.toInt() : 0,
      unlockedApp: app is String ? app : null,
    );
  }
}

/// Everything Mindly records itself for one day. App usage is not stored
/// here; it is read from Android when needed.
class DayRecord {
  const DayRecord({
    this.tasks = const <TaskRecord>[],
    this.manualReels = 0,
    this.goalBonus = 0,
  });

  final List<TaskRecord> tasks;

  /// Reels counted by hand (manual reels mode).
  final int manualReels;

  /// Bonus coins awarded for reaching the daily goal (0 = not reached).
  final int goalBonus;

  bool get goalReached => goalBonus > 0;

  int get coins => tasks.fold(goalBonus, (sum, t) => sum + t.coins);

  DayRecord copyWith({
    List<TaskRecord>? tasks,
    int? manualReels,
    int? goalBonus,
  }) =>
      DayRecord(
        tasks: tasks ?? this.tasks,
        manualReels: manualReels ?? this.manualReels,
        goalBonus: goalBonus ?? this.goalBonus,
      );

  Map<String, Object?> toJson() => <String, Object?>{
        't': <Object?>[for (final TaskRecord t in tasks) t.toJson()],
        if (manualReels > 0) 'r': manualReels,
        if (goalBonus > 0) 'g': goalBonus,
      };

  static DayRecord fromJson(Object? o) {
    if (o is! Map) return const DayRecord();
    final Object? t = o['t'];
    final Object? r = o['r'];
    final Object? g = o['g'];
    return DayRecord(
      tasks: <TaskRecord>[
        if (t is List)
          for (final Object? item in t)
            if (TaskRecord.fromJson(item) case final TaskRecord rec) rec,
      ],
      manualReels: r is num ? r.toInt() : 0,
      goalBonus: g is num ? g.toInt() : 0,
    );
  }
}

/// All day records, keyed by [dayKey].
class ActivityLog {
  const ActivityLog(this.days);

  static const ActivityLog empty = ActivityLog(<String, DayRecord>{});

  final Map<String, DayRecord> days;

  DayRecord dayOf(DateTime t) => days[dayKey(t)] ?? const DayRecord();

  ActivityLog withDay(DateTime t, DayRecord record) =>
      ActivityLog(<String, DayRecord>{...days, dayKey(t): record});

  Iterable<TaskRecord> get allTasks => days.values.expand((d) => d.tasks);

  String encode() => jsonEncode(<String, Object?>{
        for (final MapEntry<String, DayRecord> e in days.entries)
          e.key: e.value.toJson(),
      });

  static ActivityLog decode(String? raw) {
    if (raw == null || raw.isEmpty) return empty;
    try {
      final Object? o = jsonDecode(raw);
      if (o is! Map) return empty;
      return ActivityLog(<String, DayRecord>{
        for (final MapEntry<Object?, Object?> e in o.entries)
          if (e.key is String) e.key! as String: DayRecord.fromJson(e.value),
      });
    } catch (_) {
      return empty;
    }
  }
}
