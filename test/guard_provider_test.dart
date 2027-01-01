import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:mindly/models/app_settings.dart';
import 'package:mindly/models/guard_status.dart';
import 'package:mindly/models/monitored_app.dart';
import 'package:mindly/providers/guard_provider.dart';
import 'package:mindly/providers/monitoring_provider.dart';
import 'package:mindly/providers/settings_provider.dart';
import 'package:mindly/services/storage/monitored_apps_storage.dart';
import 'package:mindly/services/storage/settings_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/fake_guard_service.dart';
import 'helpers/fake_usage_service.dart';

const InstalledApp _insta = InstalledApp(
  packageName: 'com.instagram.android',
  name: 'Instagram',
);

class _Setup {
  _Setup(this.settings, this.monitoring, this.guard, this.service, this.storage);

  final SettingsProvider settings;
  final MonitoringProvider monitoring;
  final GuardProvider guard;
  final FakeGuardService service;
  final SettingsStorage storage;
}

/// Lets queued async work (provider syncs) finish.
Future<void> _settle() async {
  for (int i = 0; i < 10; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

Future<_Setup> _make({
  bool onboarded = true,
  Map<String, Object> extraPrefs = const <String, Object>{},
  FakeGuardService? service,
}) async {
  SharedPreferences.setMockInitialValues(<String, Object>{
    'onboarding_complete': onboarded,
    'selected_categories': <String>['fitness'],
    ...extraPrefs,
  });
  final SettingsStorage storage = await SettingsStorage.create();
  final SettingsProvider settings = SettingsProvider(storage);
  final MonitoringProvider monitoring = MonitoringProvider(
    service: FakeUsageService(),
    storage: MonitoredAppsStorage(storage.prefs),
  );
  final FakeGuardService fake = service ?? FakeGuardService();
  final GuardProvider guard = GuardProvider(
    service: fake,
    settings: settings,
    monitoring: monitoring,
  );
  addTearDown(guard.dispose);
  await _settle();
  return _Setup(settings, monitoring, guard, fake, storage);
}

void main() {
  test('starts disabled and syncs that to Android', () async {
    final _Setup s = await _make();
    expect(s.service.lastConfig, isNotNull);
    expect(s.service.lastConfig!.enabled, isFalse);
    expect(s.guard.status.running, isFalse);
  });

  test('enabling sends apps, limits and warnings to Android', () async {
    final _Setup s = await _make();
    await s.monitoring.toggleApp(_insta);
    await s.monitoring.setAppLimit(_insta.packageName, 30);
    await s.guard.setEnabled(true);
    await _settle();

    final GuardConfig config = s.service.lastConfig!;
    expect(config.enabled, isTrue);
    expect(config.warningMinutes, <int>[5, 2]);
    expect(config.apps.single.packageName, _insta.packageName);
    expect(config.apps.single.dailyLimitMinutes, 30);
    expect(s.guard.status.running, isTrue);

    final Map<String, Object?> json =
        jsonDecode(config.encode()) as Map<String, Object?>;
    expect(json['enabled'], true);
    expect(json['warnings'], <int>[5, 2]);
    expect((json['apps'] as List<Object?>).single, <String, Object>{
      'p': 'com.instagram.android',
      'n': 'Instagram',
      'l': 30,
    });
  });

  test('never enabled before onboarding is complete', () async {
    final _Setup s = await _make(onboarded: false);
    await s.guard.setEnabled(true);
    await _settle();
    expect(s.service.lastConfig!.enabled, isFalse);
  });

  test('second warning can be switched off', () async {
    final _Setup s = await _make();
    await s.guard.setSecondWarning(0);
    await s.guard.setFirstWarning(10);
    await _settle();
    expect(s.service.lastConfig!.warningMinutes, <int>[10]);
  });

  test('unchanged settings do not resync', () async {
    final _Setup s = await _make();
    final int before = s.service.syncCount;
    await s.monitoring.refresh();
    await _settle();
    expect(s.service.syncCount, before);
  });

  test('isRestricted respects limits and temporary access', () async {
    final _Setup s = await _make();
    const MonitoredApp app = MonitoredApp(
      packageName: 'com.instagram.android',
      name: 'Instagram',
      dailyLimitMinutes: 30,
    );
    expect(s.guard.isRestricted(app, 29), isFalse);
    expect(s.guard.isRestricted(app, 30), isTrue);
    expect(s.guard.isRestricted(app, null), isTrue);

    expect(await s.guard.grantEmergencyAccess(app.packageName), isNull);
    expect(s.guard.isRestricted(app, 45), isFalse);
  });

  test('emergency access is limited per day', () async {
    final _Setup s = await _make(service: FakeGuardService(emergencyUsed: 2));
    expect(s.guard.status.emergencyLeft, 1);
    expect(await s.guard.grantEmergencyAccess('a.b'), isNull);
    expect(s.guard.status.emergencyLeft, 0);
    expect(await s.guard.grantEmergencyAccess('a.b'), isNotNull);
  });

  test('restriction requests are exposed once per app', () async {
    final _Setup s = await _make();
    const RestrictionRequest request = RestrictionRequest(
      packageName: 'com.instagram.android',
      name: 'Instagram',
      usedMinutes: 31,
      limitMinutes: 30,
    );
    int changes = 0;
    s.guard.restriction.addListener(() => changes++);
    s.service.emit(request);
    s.service.emit(request);
    await _settle();
    expect(s.guard.restriction.value?.packageName, request.packageName);
    expect(changes, 1);
    s.guard.clearRestriction();
    expect(s.guard.restriction.value, isNull);
  });

  test('a request waiting from a cold start is picked up', () async {
    final FakeGuardService service = FakeGuardService()
      ..pending = const RestrictionRequest(
        packageName: 'com.zhiliaoapp.musically',
        name: 'TikTok',
        usedMinutes: 20,
        limitMinutes: 15,
      );
    final _Setup s = await _make(service: service);
    expect(s.guard.restriction.value?.name, 'TikTok');
  });

  test('Phase 3 settings are saved and restored', () async {
    final _Setup s = await _make();
    await s.guard.setEnabled(true);
    await s.guard.setFirstWarning(3);
    await s.guard.setSecondWarning(1);
    final AppSettings restored = s.storage.load();
    expect(restored.limitGuardEnabled, isTrue);
    expect(restored.firstWarningMinutes, 3);
    expect(restored.secondWarningMinutes, 1);
    expect(restored.warningMinutes, <int>[3, 1]);
  });

  test('warning example sentence matches the spec example', () {
    expect(
      warningExample(<int>[5, 2], 30),
      'With a 30m limit you are warned at 25m and 28m, and reminded at 30m.',
    );
  });

  test('GuardStatus parses what Android sends', () {
    final GuardStatus status = GuardStatus.fromMap(<Object?, Object?>{
      'notificationsAllowed': true,
      'overlayAllowed': false,
      'batteryUnrestricted': true,
      'running': true,
      'grants': <Object?, Object?>{
        'com.instagram.android': DateTime(2030).millisecondsSinceEpoch,
      },
      'emergencyUsedToday': 1,
      'emergencyPerDay': 3,
      'emergencyMinutes': 5,
    });
    expect(status.notificationsAllowed, isTrue);
    expect(status.overlayAllowed, isFalse);
    expect(status.emergencyLeft, 2);
    expect(
      status.grantUntil('com.instagram.android', DateTime(2029)),
      isNotNull,
    );
    expect(status.grantUntil('com.instagram.android', DateTime(2031)), isNull);
  });
}
