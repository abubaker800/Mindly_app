import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/fake_scroll_service.dart';
import 'helpers/pump_app.dart';

const String _insta = 'com.instagram.android';

Map<String, Object> _prefs() => <String, Object>{
  'onboarding_complete': true,
  'selected_categories': <String>['fitness'],
  'reels_mode': 'scrolls',
  'monitored_apps': jsonEncode(<Object>[
    <String, Object>{'p': _insta, 'n': 'Instagram', 'l': 30},
    <String, Object>{'p': 'com.whatsapp', 'n': 'WhatsApp', 'l': 30},
  ]),
};

Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 700));
}

Future<void> _scrollTo(WidgetTester tester, Finder f) async {
  await tester.scrollUntilVisible(
    f,
    200,
    scrollable: find.byType(Scrollable).hitTestable().first,
  );
  await tester.pump();
}

void main() {
  testWidgets('counted scrolls drive the dashboard and the brain mood', (
    tester,
  ) async {
    final FakeScrollService scrolls = FakeScrollService(enabled: true, today: 42);
    await pumpApp(tester, _prefs(), scrolls: scrolls);
    await _settle(tester);

    expect(find.text('Tired brain'), findsOneWidget); // 42 scrolls: 31-50
    final Finder title = find.text('Scrolls today');
    await _scrollTo(tester, title);
    expect(title, findsOneWidget);
    expect(find.text('42'), findsOneWidget);

    // The native counter only counts the short-video app, and knows the
    // bubble should show.
    expect(scrolls.lastConfig!.packages, <String>[_insta]);
    expect(scrolls.lastConfig!.bubble, isTrue);
  });

  testWidgets('counter off: explains, asks consent, then opens settings', (
    tester,
  ) async {
    final FakeScrollService scrolls = FakeScrollService();
    await pumpApp(tester, _prefs(), scrolls: scrolls);
    await _settle(tester);

    final Finder button = find.text('Turn on scroll counter');
    await _scrollTo(tester, button);
    await tester.tap(button);
    await _settle(tester);

    expect(find.text('Count your scrolls'), findsOneWidget);
    expect(find.textContaining('cannot read what is on your screen'), findsOneWidget);
    expect(scrolls.settingsOpened, 0); // nothing before agreeing

    final Finder agree = find.byKey(const ValueKey<String>('scroll-consent-agree'));
    await tester.ensureVisible(agree);
    await tester.tap(agree);
    await _settle(tester);
    expect(scrolls.settingsOpened, 1);
  });

  testWidgets('other modes send no apps to the scroll counter', (tester) async {
    final FakeScrollService scrolls = FakeScrollService(enabled: true, today: 5);
    await pumpApp(
      tester,
      <String, Object>{..._prefs(), 'reels_mode': 'estimated'},
      scrolls: scrolls,
    );
    await _settle(tester);
    expect(scrolls.lastConfig!.packages, isEmpty);
  });

  testWidgets('dashboard card turns the counter on and switches to scrolls', (
    tester,
  ) async {
    final FakeScrollService scrolls = FakeScrollService();
    await pumpApp(
      tester,
      <String, Object>{..._prefs(), 'reels_mode': 'estimated'},
      scrolls: scrolls,
    );
    await _settle(tester);

    final Finder card = find.text('Show the brain on your apps');
    await _scrollTo(tester, card);
    await tester.tap(card);
    await _settle(tester);
    final Finder agree = find.byKey(const ValueKey<String>('scroll-consent-agree'));
    await tester.ensureVisible(agree);
    await tester.tap(agree);
    await _settle(tester);
    expect(scrolls.settingsOpened, 1);

    // The user switches it on in Android settings and comes back.
    scrolls.enabled = true;
    scrolls.today = 3;
    for (final AppLifecycleState st in <AppLifecycleState>[
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(st);
    }
    await _settle(tester);
    await _settle(tester);

    expect(scrolls.lastConfig!.packages, <String>[_insta]);
    expect(find.text('Show the brain on your apps'), findsNothing);
  });

  testWidgets('reel limit, nudges and a schedule reach the native counter', (
    tester,
  ) async {
    final FakeScrollService scrolls = FakeScrollService(enabled: true, today: 5);
    await pumpApp(tester, _prefs(), scrolls: scrolls);
    await _settle(tester);
    expect(scrolls.lastConfig!.reelLimit, 0);

    await tester.tap(find.text('Settings'));
    await _settle(tester);
    final Finder entry = find.text('Reels counter');
    await _scrollTo(tester, entry);
    await tester.tap(entry);
    await _settle(tester);

    await _scrollTo(tester, find.byKey(const ValueKey<String>('reel-limit-card')));
    await tester.tap(find.text('100'));
    await _settle(tester);
    await tester.tap(find.text('Every 50'));
    await _settle(tester);
    expect(scrolls.lastConfig!.reelLimit, 100);
    expect(scrolls.lastConfig!.nudgeEvery, 50);

    final Finder schedules = find.byKey(const ValueKey<String>('schedules-entry'));
    await _scrollTo(tester, schedules);
    await tester.tap(schedules);
    await _settle(tester);
    await tester.tap(find.text('Bedtime'));
    await _settle(tester);
    await tester.enterText(
      find.byKey(const ValueKey<String>('schedule-name')),
      'Night',
    );
    await tester.pump();
    final Finder save = find.byKey(const ValueKey<String>('save-schedule'));
    await tester.ensureVisible(save);
    await tester.tap(save);
    await _settle(tester);

    expect(find.text('Night'), findsOneWidget);
    final List<Object?> sent =
        (jsonDecode(scrolls.lastConfig!.encode()) as Map)['schedules'] as List<Object?>;
    expect((sent.single! as Map)['name'], 'Night');
    expect((sent.single! as Map)['limit'], 0);
  });
}
