import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:mindly/models/guard_status.dart';

import 'helpers/fake_guard_service.dart';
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
  'selected_categories': <String>['fitness', 'study'],
  'limit_guard_enabled': true,
  'monitored_apps': jsonEncode(<Object>[
    <String, Object>{'p': _pkg, 'n': 'Instagram', 'l': 30},
  ]),
};

Future<void> _showRestriction(
  WidgetTester tester,
  FakeGuardService guard,
) async {
  guard.emit(_request);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
  await tester.pump(const Duration(milliseconds: 600));
}

void main() {
  testWidgets('over-limit app shows the "time is over" screen', (
    tester,
  ) async {
    final FakeGuardService guard = FakeGuardService();
    await pumpApp(
      tester,
      _prefs(),
      usage: FakeUsageService(usageMs: <String, int>{_pkg: 35 * 60000}),
      guard: guard,
    );
    await _showRestriction(tester, guard);

    expect(find.text('Your scrolling time is over!'), findsOneWidget);
    expect(find.text('35m used of your 30m daily limit'), findsOneWidget);
    expect(find.text('Walk 500 steps'), findsOneWidget);

    await tester.ensureVisible(find.text('Leave Instagram'));
    await tester.tap(find.text('Leave Instagram'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));

    expect(guard.homeCount, 1);
    expect(find.text('Your scrolling time is over!'), findsNothing);
  });

  testWidgets('no screen if the app is not actually over its limit', (
    tester,
  ) async {
    final FakeGuardService guard = FakeGuardService();
    await pumpApp(
      tester,
      _prefs(),
      usage: FakeUsageService(usageMs: <String, int>{_pkg: 10 * 60000}),
      guard: guard,
    );
    await _showRestriction(tester, guard);
    expect(find.text('Your scrolling time is over!'), findsNothing);
  });

  testWidgets('emergency access grants time and reopens the app', (
    tester,
  ) async {
    final FakeGuardService guard = FakeGuardService();
    await pumpApp(
      tester,
      _prefs(),
      usage: FakeUsageService(usageMs: <String, int>{_pkg: 35 * 60000}),
      guard: guard,
    );
    await _showRestriction(tester, guard);

    final Finder emergency = find.textContaining('Emergency access');
    await tester.ensureVisible(emergency);
    await tester.tap(emergency);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('Open for now'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));

    expect(guard.emergencyUsed, 1);
    expect(guard.openedApps, <String>[_pkg]);
    expect(find.text('Your scrolling time is over!'), findsNothing);
  });
}
