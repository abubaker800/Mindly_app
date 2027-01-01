import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mindly/models/guard_status.dart';
import 'package:mindly/models/task_session.dart';

import 'helpers/fake_guard_service.dart';
import 'helpers/fake_step_service.dart';
import 'helpers/fake_usage_service.dart';
import 'helpers/pump_app.dart';

const String _pkg = 'com.instagram.android';

const RestrictionRequest _request = RestrictionRequest(
  packageName: _pkg,
  name: 'Instagram',
  usedMinutes: 35,
  limitMinutes: 30,
);

Map<String, Object> _prefs() => <String, Object>{
  'onboarding_complete': true,
  'selected_categories': <String>['fitness', 'mindfulness'],
  'limit_guard_enabled': true,
  'unlock_duration_minutes': 15,
  'monitored_apps': jsonEncode(<Object>[
    <String, Object>{'p': _pkg, 'n': 'Instagram', 'l': 30},
  ]),
};

Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
  await tester.pump(const Duration(milliseconds: 600));
}

Future<void> _tapTask(WidgetTester tester, String id) async {
  final Finder tile = find.byKey(ValueKey<String>('task-$id'));
  await tester.ensureVisible(tile);
  await tester.tap(tile);
  await _settle(tester);
}

void main() {
  group('TaskSession steps', () {
    final TaskSession start = TaskSession(
      taskId: 'walk_500',
      packageName: _pkg,
      appName: 'Instagram',
      startedAt: DateTime(2026),
    );

    test('only counts steps after the first reading', () {
      final TaskSession s = start
          .withStepReading(10000)
          .withStepReading(10120)
          .withStepReading(10300);
      expect(s.stepsDone, 300);
    });

    test('keeps progress across a phone restart', () {
      final TaskSession s = start
          .withStepReading(10000)
          .withStepReading(10200) // 200 steps
          .withStepReading(0) // restarted
          .withStepReading(150); // 150 more
      expect(s.stepsDone, 350);
    });

    test('survives being saved and loaded', () {
      final TaskSession s = start.withStepReading(50).withStepReading(90);
      final TaskSession back = TaskSession.decode(s.encode())!;
      expect(back.stepsDone, 40);
      expect(back.packageName, _pkg);
    });
  });

  testWidgets('walking 500 steps unlocks the app for the unlock duration', (
    tester,
  ) async {
    final FakeGuardService guard = FakeGuardService();
    final FakeStepService steps = FakeStepService();
    await pumpApp(
      tester,
      _prefs(),
      usage: FakeUsageService(usageMs: <String, int>{_pkg: 35 * 60000}),
      guard: guard,
      steps: steps,
    );
    guard.emit(_request);
    await _settle(tester);

    expect(find.text('Complete a task to unlock'), findsOneWidget);
    await _tapTask(tester, 'walk_500');
    expect(find.text('Unlock Instagram'), findsOneWidget);

    steps.emit(5000);
    await _settle(tester);
    expect(find.text('0 / 500'), findsOneWidget);
    expect(find.text('Keep going…'), findsOneWidget);

    steps.emit(5250);
    await _settle(tester);
    expect(find.text('250 / 500'), findsOneWidget);

    steps.emit(5510);
    await _settle(tester);
    expect(find.text('500 / 500'), findsOneWidget);

    await tester.tap(find.text('Unlock Instagram for 15 min'));
    await _settle(tester);

    expect(guard.openedApps, <String>[_pkg]);
    final DateTime until = guard.grants[_pkg]!;
    expect(until.difference(DateTime.now()).inMinutes, inInclusiveRange(14, 15));
    expect(find.text('Your scrolling time is over!'), findsNothing);
  });

  testWidgets('step task explains when activity permission is refused', (
    tester,
  ) async {
    final FakeGuardService guard = FakeGuardService();
    await pumpApp(
      tester,
      _prefs(),
      usage: FakeUsageService(usageMs: <String, int>{_pkg: 35 * 60000}),
      guard: guard,
      steps: FakeStepService(permission: false, grant: false),
    );
    guard.emit(_request);
    await _settle(tester);
    await _tapTask(tester, 'walk_500');

    expect(find.textContaining('Physical activity'), findsOneWidget);
    expect(find.text('Unlock Instagram'), findsNothing);
    expect(guard.grants, isEmpty);
  });

  testWidgets('timer task does not unlock before the time is up', (
    tester,
  ) async {
    final FakeGuardService guard = FakeGuardService();
    await pumpApp(
      tester,
      _prefs(),
      usage: FakeUsageService(usageMs: <String, int>{_pkg: 35 * 60000}),
      guard: guard,
    );
    guard.emit(_request);
    await _settle(tester);
    await _tapTask(tester, 'breathing');

    expect(find.text('Unlock Instagram'), findsOneWidget);
    expect(find.text('Keep going…'), findsOneWidget);
    expect(guard.grants, isEmpty);

    // Leave the task running in the background for the dashboard banner.
    await tester.pageBack();
    await _settle(tester);
    expect(find.text('Continue: Complete a breathing exercise'), findsOneWidget);
  });
}
