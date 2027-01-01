import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:mindly/models/monitored_app.dart';

import 'helpers/fake_usage_service.dart';
import 'helpers/pump_app.dart';

void main() {
  testWidgets('first launch shows the welcome screen', (tester) async {
    await pumpApp(tester, {});
    expect(find.text('Welcome to Mindly'), findsOneWidget);
    expect(find.text('Get started'), findsOneWidget);
  });

  testWidgets('Get started moves to the next onboarding page', (tester) async {
    await pumpApp(tester, {});
    await tester.tap(find.text('Get started'));
    await tester.pump(); // starts the page animation
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('Less scrolling, more living'), findsOneWidget);
  });

  testWidgets('returning user lands on the dashboard and can switch tabs', (
    tester,
  ) async {
    await pumpApp(tester, {
      'onboarding_complete': true,
      'selected_categories': ['fitness'],
      'user_name': 'Ali',
    });

    expect(find.text('Entertainment time today'), findsOneWidget);
    expect(find.textContaining('Ali'), findsOneWidget);

    await tester.tap(find.text('Tasks'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Unlock tasks'), findsOneWidget);
  });

  testWidgets('dashboard lists monitored apps with real usage', (tester) async {
    await pumpApp(tester, {
      'onboarding_complete': true,
      'selected_categories': ['fitness'],
      'monitored_apps': jsonEncode([
        {'p': 'com.instagram.android', 'n': 'Instagram', 'l': 30},
      ]),
    }, usage: FakeUsageService(usageMs: {'com.instagram.android': 12 * 60000}));
    await tester.pump(const Duration(milliseconds: 300));

    await tester.scrollUntilVisible(find.text('Instagram'), 300);
    expect(find.text('Instagram'), findsOneWidget);
    expect(find.text('12m of 30m'), findsOneWidget);
    expect(find.text('18m left'), findsOneWidget);
  });

  testWidgets('denied usage access shows the grant button, no fake numbers', (
    tester,
  ) async {
    await pumpApp(tester, {
      'onboarding_complete': true,
      'selected_categories': ['fitness'],
    }, usage: FakeUsageService(status: UsageAccessStatus.denied));
    await tester.pump(const Duration(milliseconds: 300));

    await tester.scrollUntilVisible(find.text('Grant usage access'), 300);
    expect(find.text('Grant usage access'), findsOneWidget);
    expect(find.text('--'), findsWidgets);
  });
}
