import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mindly/models/activity_log.dart';
import 'package:mindly/models/custom_task.dart';
import 'package:mindly/models/rewards.dart';
import 'package:mindly/models/task_category.dart';
import 'package:mindly/services/storage/sqflite_store.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  final DateTime now = DateTime(2026, 12, 17, 10);
  late Directory dir;
  late SharedPreferences prefs;

  Future<SqfliteStore> open() => SqfliteStore.open(
        prefs,
        factory: databaseFactoryFfi,
        path: '${dir.path}/test.db',
        clock: () => now,
      );

  /// Closes [store] and opens the file again, like restarting the app.
  Future<SqfliteStore> reopen(SqfliteStore store) async {
    await store.close();
    return open();
  }

  setUpAll(sqfliteFfiInit);
  setUp(() async {
    dir = await Directory.systemTemp.createTemp('mindly_db');
    SharedPreferences.setMockInitialValues(<String, Object>{});
    prefs = await SharedPreferences.getInstance();
  });
  tearDown(() => dir.delete(recursive: true));

  CustomTask task({String title = 'Guitar', int? minutes = 20}) => CustomTask(
        id: 'custom_1',
        title: title,
        categoryId: 'study',
        minutes: minutes,
        createdAt: now,
      );

  TaskRecord record({DateTime? at}) => TaskRecord(
        taskId: 'custom_1',
        at: at ?? now,
        coins: 15,
        title: 'Guitar',
        categoryId: 'study',
        verification: TaskVerification.timer,
        unlockedApp: 'com.example',
      );

  test('custom tasks: create, read, update, delete', () async {
    SqfliteStore s = await open();
    expect(s.initialTasks, isEmpty);

    await s.saveTask(task());
    s = await reopen(s);
    expect(s.initialTasks.single.title, 'Guitar');
    expect(s.initialTasks.single.minutes, 20);

    await s.saveTask(task(title: 'Piano', minutes: null));
    s = await reopen(s);
    expect(s.initialTasks.single.title, 'Piano');
    expect(s.initialTasks.single.minutes, isNull);

    await s.deleteTask('custom_1');
    s = await reopen(s);
    expect(s.initialTasks, isEmpty);
    await s.close();
  });

  test('history: notes are saved, deleting keeps coins and streak', () async {
    SqfliteStore s = await open();
    final int id = await s.addRecord(dayKey(now), record(), goalBonus: 15);
    await s.setManualReels(dayKey(now), 7);
    await s.setNote(id, 'Went well');
    s = await reopen(s);

    DayRecord day = s.initialLog.dayOf(now);
    expect(day.tasks.single.note, 'Went well');
    expect(day.tasks.single.verification, TaskVerification.timer);
    expect(day.manualReels, 7);
    expect(day.coins, 30);

    await s.hideRecord(id);
    s = await reopen(s);
    day = s.initialLog.dayOf(now);
    expect(day.tasks.single.hidden, isTrue);
    expect(day.tasks.single.note, isNull);
    expect(day.tasks.single.title, isNull);
    expect(day.tasks.single.unlockedApp, isNull);
    expect(Rewards.totalCoins(s.initialLog), 30);
    expect(Rewards.currentStreak(s.initialLog, now), 1);

    await s.clearHistory();
    s = await reopen(s);
    expect(s.initialLog.days, isEmpty);
    await s.close();
  });

  test('history from older versions is imported once', () async {
    final ActivityLog old = ActivityLog.empty.withDay(
      now,
      DayRecord(
        tasks: <TaskRecord>[
          TaskRecord(taskId: 'walk_500', at: now, coins: 10, steps: 500),
          TaskRecord(taskId: 'drink_water', at: now, coins: 2),
        ],
        manualReels: 4,
        goalBonus: 15,
      ),
    );
    await prefs.setString(SqfliteStore.legacyLogKey, old.encode());

    SqfliteStore s = await open();
    expect(Rewards.totalCoins(s.initialLog), 27);
    expect(s.initialLog.dayOf(now).manualReels, 4);
    expect(s.initialLog.dayOf(now).tasks.first.steps, 500);
    expect(s.initialLog.dayOf(now).tasks.first.displayTitle, 'Walk 500 steps');
    expect(prefs.containsKey(SqfliteStore.legacyLogKey), isFalse);

    // Stopped after importing but before the old copy was removed.
    await prefs.setString(SqfliteStore.legacyLogKey, old.encode());
    s = await reopen(s);
    expect(s.initialLog.dayOf(now).tasks, hasLength(2));
    await s.close();
  });

  test('entries older than the keep limit are removed', () async {
    SqfliteStore s = await open();
    final DateTime old = DateTime(now.year, now.month, now.day - 401);
    await s.addRecord(dayKey(old), record(at: old), goalBonus: 15);
    await s.addRecord(dayKey(now), record());
    s = await reopen(s);
    expect(s.initialLog.days.keys, <String>[dayKey(now)]);
    await s.close();
  });
}
