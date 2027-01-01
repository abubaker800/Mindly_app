import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mindly/app.dart';
import 'package:mindly/services/storage/settings_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_guard_service.dart';
import 'fake_scroll_service.dart';
import 'fake_step_service.dart';
import 'fake_usage_service.dart';
import 'memory_store.dart';

/// Starts the full app on a phone-sized screen with fake Android services.
Future<void> pumpApp(
  WidgetTester tester,
  Map<String, Object> prefs, {
  FakeUsageService? usage,
  FakeGuardService? guard,
  FakeStepService? steps,
  FakeScrollService? scrolls,
  MemoryStore? store,
  DateTime Function()? clock,
}) async {
  tester.view.physicalSize = const Size(1080, 2340);
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  SharedPreferences.setMockInitialValues(prefs);
  final SettingsStorage storage = await SettingsStorage.create();
  await tester.pumpWidget(
    MindlyApp(
      storage: storage,
      store: store ?? MemoryStore(),
      usageService: usage ?? FakeUsageService(),
      guardService: guard ?? FakeGuardService(),
      stepService: steps ?? FakeStepService(),
      scrollService: scrolls ?? FakeScrollService(),
      clock: clock,
      useGoogleFonts: false,
    ),
  );
  // The mascot animates forever, so pumpAndSettle would never finish.
  await tester.pump(const Duration(milliseconds: 600));
}
