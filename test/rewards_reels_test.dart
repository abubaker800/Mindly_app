import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mindly/models/activity_log.dart';
import 'package:mindly/models/brain_mood.dart';
import 'package:mindly/models/reels.dart';
import 'package:mindly/models/rewards.dart';
import 'package:mindly/models/task_category.dart';
import 'package:mindly/services/usage_tracking/usage_service.dart';

import 'helpers/fake_step_service.dart';
import 'helpers/fake_usage_service.dart';
import 'helpers/pump_app.dart';

TaskRecord _rec(String id, DateTime at, {int coins = 5}) =>
    TaskRecord(taskId: id, at: at, coins: coins);

TaskItem _task(String id) => TaskCatalog.taskById(id)!.$2;

/// One frame to start animations, then let them run.
Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 700));
}

/// Scrolls the visible list until [finder] is built and on screen.
Future<void> _scrollTo(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(
    finder,
    200,
    scrollable: find.byType(Scrollable).hitTestable().first,
  );
  await tester.pump();
}

void main() {
  group('Rewards', () {
    final DateTime now = DateTime(2026, 11, 16, 12);

    test('streak counts consecutive days and survives an empty today', () {
      final ActivityLog log = ActivityLog.empty
          .withDay(DateTime(2026, 11, 13), DayRecord(tasks: [_rec('breathing', now)]))
          .withDay(DateTime(2026, 11, 14), DayRecord(tasks: [_rec('breathing', now)]))
          .withDay(DateTime(2026, 11, 15), DayRecord(tasks: [_rec('breathing', now)]));
      expect(Rewards.currentStreak(log, now), 3);
      final ActivityLog withToday = log.withDay(
        now,
        DayRecord(tasks: [_rec('breathing', now)]),
      );
      expect(Rewards.currentStreak(withToday, now), 4);
      // A gap breaks it.
      expect(Rewards.currentStreak(log, DateTime(2026, 11, 18)), 0);
      expect(Rewards.bestStreak(withToday), 4);
    });

    test('verified tasks always earn; self-reported ones are capped', () {
      DayRecord day = const DayRecord();
      for (int i = 0; i < Rewards.selfReportedCoinCap; i++) {
        final int c = Rewards.coinsNow(_task('drink_water'), day);
        expect(c, Rewards.coinsFor(_task('drink_water')));
        day = day.copyWith(tasks: [...day.tasks, _rec('drink_water', now, coins: c)]);
      }
      expect(Rewards.coinsNow(_task('drink_water'), day), 0);
      expect(Rewards.coinsNow(_task('walk_500'), day), 10);
      expect(Rewards.coinsFor(_task('study_20')), 15);
    });

    test('badges come from the log', () {
      final ActivityLog log = ActivityLog.empty.withDay(
        now,
        DayRecord(tasks: [
          TaskRecord(taskId: 'walk_1000', at: now, coins: 20, steps: 1000),
        ]),
      );
      final List<Achievement> all = Achievement.all(log);
      expect(all.firstWhere((b) => b.id == 'first_task').earned, isTrue);
      expect(all.firstWhere((b) => b.id == 'tasks_10').earned, isFalse);
      expect(all.firstWhere((b) => b.id == 'steps_5000').progress, closeTo(0.2, 0.001));
    });

    test('activity log survives encoding', () {
      final ActivityLog log = ActivityLog.empty.withDay(
        now,
        DayRecord(tasks: [_rec('study_15', now, coins: 10)], manualReels: 7, goalBonus: 15),
      );
      final DayRecord back = ActivityLog.decode(log.encode()).dayOf(now);
      expect(back.tasks.single.taskId, 'study_15');
      expect(back.manualReels, 7);
      expect(back.coins, 25);
    });
  });

  group('Reels and brain', () {
    test('estimate divides short-video time by seconds per reel', () {
      const EstimatedReelsSource src = EstimatedReelsSource(
        packages: {'com.instagram.android'},
        secondsPerReel: 20,
      );
      expect(
        src.countFor(
          usageMs: {'com.instagram.android': 10 * 60000, 'com.other': 999999},
          manualCount: 3,
        ),
        30,
      );
      expect(src.isEstimate, isTrue);
      expect(const ManualReelsSource().countFor(usageMs: {}, manualCount: 3), 3);
    });

    test('mood thresholds and recovery from tasks', () {
      expect(BrainMoodLogic.fromReels(10), BrainMood.fresh);
      expect(BrainMoodLogic.fromReels(11), BrainMood.normal);
      expect(BrainMoodLogic.fromReels(31), BrainMood.tired);
      expect(BrainMoodLogic.fromReels(51), BrainMood.exhausted);
      // 45 reels, 2 tasks done -> 25 effective -> normal.
      final int eff = BrainMoodLogic.effectiveReels(45, 2);
      expect(eff, 25);
      expect(BrainMoodLogic.fromReels(eff), BrainMood.normal);
      expect(BrainMoodLogic.energy(0), 100);
      expect(BrainMoodLogic.energy(60), 0);
    });
  });

  group('Screens', () {
    const String insta = 'com.instagram.android';
    Map<String, Object> prefs([Map<String, Object> extra = const {}]) => {
      'onboarding_complete': true,
      'selected_categories': <String>['mindfulness', 'healthy_habits'],
      'monitored_apps': jsonEncode(<Object>[
        <String, Object>{'p': insta, 'n': 'Instagram', 'l': 30},
      ]),
      ...extra,
    };

    testWidgets('dashboard shows an estimated reel count, labelled', (tester) async {
      await pumpApp(
        tester,
        prefs(),
        usage: FakeUsageService(usageMs: {insta: 10 * 60000}),
      );
      await _settle(tester);
      await _scrollTo(tester, find.text('Estimated'));
      expect(find.text('Estimated'), findsOneWidget);
      expect(find.text('≈30'), findsOneWidget);
    });

    testWidgets('manual mode counts with the + button', (tester) async {
      await pumpApp(tester, prefs({'reels_mode': 'manual'}));
      final Finder add = find.byKey(const ValueKey<String>('reels-add'));
      await _scrollTo(tester, add);
      await tester.tap(add);
      await tester.pump();
      await tester.tap(add);
      await _settle(tester);
      expect(find.text('Counted by you'), findsOneWidget);
      expect(find.text('2'), findsWidgets);
    });

    testWidgets('a practice task earns coins and counts toward the goal', (
      tester,
    ) async {
      DateTime now = DateTime.now();
      await pumpApp(
        tester,
        prefs(),
        steps: FakeStepService(),
        clock: () => now,
      );
      await tester.tap(find.text('Tasks'));
      await _settle(tester);
      await tester.tap(find.text('Do a task now'));
      await _settle(tester);
      final Finder water = find.byKey(const ValueKey<String>('practice-drink_water'));
      await _scrollTo(tester, water);
      await tester.tap(water);
      await _settle(tester);

      expect(find.text('Do the task first…'), findsOneWidget);
      // Self-reported tasks can be confirmed after a short wait.
      now = now.add(const Duration(seconds: 61));
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(find.text('I did it'));
      await _settle(tester);
      await tester.tap(find.text('Yes, I did it'));
      await _settle(tester);

      expect(find.textContaining('+2 coins'), findsOneWidget);
      await tester.tap(find.text('Home'));
      await _settle(tester);
      final Finder goal = find.text('Daily goal: 1 of 2 tasks');
      await _scrollTo(tester, goal);
      expect(goal, findsOneWidget);
    });

    testWidgets('statistics show real history with a day to compare', (
      tester,
    ) async {
      final DateTime now = DateTime.now();
      final DateTime yesterday = DateTime(now.year, now.month, now.day - 1);
      await pumpApp(
        tester,
        prefs(),
        usage: FakeUsageService(
          usageMs: {insta: 20 * 60000},
          history: [
            DayUsage(day: yesterday, usageMs: {insta: 90 * 60000}),
          ],
        ),
      );
      await tester.tap(find.text('Stats'));
      await _settle(tester);
      expect(find.text('Screen time'), findsOneWidget);
      expect(find.text('20m'), findsWidgets);
      expect(find.text('1h 50m'), findsWidgets); // week total and Instagram
      await _scrollTo(tester, find.text('Reels (estimated)'));
      expect(find.text('Reels (estimated)'), findsOneWidget);
    });

    testWidgets('weekly report opens from Statistics', (tester) async {
      await pumpApp(tester, prefs());
      await tester.tap(find.text('Stats'));
      await _settle(tester);
      await tester.tap(find.byKey(const ValueKey<String>('weekly-report-entry')));
      await _settle(tester);
      expect(find.text('Weekly report'), findsWidgets);
      expect(find.byKey(const ValueKey<String>('weekly-card')), findsOneWidget);
      expect(find.text('Copy my week'), findsOneWidget);
    });

    testWidgets('rewards screen lists badges', (tester) async {
      await pumpApp(tester, prefs());
      await tester.tap(find.text('Settings'));
      await _settle(tester);
      final Finder tile = find.text('Rewards and badges');
      await _scrollTo(tester, tile);
      await tester.tap(tile);
      await _settle(tester);
      expect(find.text('0 coins'), findsOneWidget);
      expect(find.textContaining('Badges · 0 of'), findsOneWidget);
    });
  });
}
