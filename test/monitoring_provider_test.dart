import 'package:flutter_test/flutter_test.dart';
import 'package:mindly/models/monitored_app.dart';
import 'package:mindly/providers/monitoring_provider.dart';
import 'package:mindly/services/storage/monitored_apps_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/fake_usage_service.dart';

const _insta = InstalledApp(
  packageName: 'com.instagram.android',
  name: 'Instagram',
);
const _yt = InstalledApp(
  packageName: 'com.google.android.youtube',
  name: 'YouTube',
);

Future<(MonitoringProvider, MonitoredAppsStorage, FakeUsageService)> _make({
  UsageAccessStatus status = UsageAccessStatus.granted,
  Map<String, int> usageMs = const {},
}) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final storage = MonitoredAppsStorage(prefs);
  final service = FakeUsageService(status: status, usageMs: usageMs);
  return (
    MonitoringProvider(service: service, storage: storage),
    storage,
    service,
  );
}

void main() {
  test('selecting apps persists them with a default limit', () async {
    final (provider, storage, _) = await _make();
    await provider.toggleApp(_insta);
    await provider.toggleApp(_yt);

    expect(provider.apps.map((a) => a.name), ['Instagram', 'YouTube']);
    expect(provider.apps.first.dailyLimitMinutes, 30);

    final reloaded = storage.load();
    expect(reloaded.map((a) => a.packageName), [
      'com.instagram.android',
      'com.google.android.youtube',
    ]);
  });

  test('toggling a monitored app removes it', () async {
    final (provider, storage, _) = await _make();
    await provider.toggleApp(_insta);
    await provider.toggleApp(_insta);
    expect(provider.apps, isEmpty);
    expect(storage.load(), isEmpty);
  });

  test('per-app limit changes are saved', () async {
    final (provider, storage, _) = await _make();
    await provider.toggleApp(_insta);
    await provider.setAppLimit(_insta.packageName, 45);
    expect(provider.appFor(_insta.packageName)!.dailyLimitMinutes, 45);
    expect(storage.load().single.dailyLimitMinutes, 45);
  });

  test(
    'usage and totals come from the service when access is granted',
    () async {
      final (provider, _, _) = await _make(
        usageMs: {
          'com.instagram.android': 12 * 60000 + 30000,
          'com.google.android.youtube': 5 * 60000,
        },
      );
      await provider.toggleApp(_insta);
      await provider.toggleApp(_yt);
      await provider.refresh();

      expect(provider.status, UsageAccessStatus.granted);
      expect(provider.usedMinutesFor('com.instagram.android'), 12);
      expect(provider.usedMinutesFor('com.google.android.youtube'), 5);
      expect(provider.totalUsedMinutes, 17);
    },
  );

  test('without usage access no numbers are reported', () async {
    final (provider, _, _) = await _make(status: UsageAccessStatus.denied);
    await provider.toggleApp(_insta);
    await provider.refresh();

    expect(provider.status, UsageAccessStatus.denied);
    expect(provider.usedMinutesFor('com.instagram.android'), isNull);
    expect(provider.totalUsedMinutes, isNull);
  });

  test('granting access later makes usage appear after a refresh', () async {
    final (provider, _, service) = await _make(
      status: UsageAccessStatus.denied,
      usageMs: {'com.instagram.android': 3 * 60000},
    );
    await provider.toggleApp(_insta);
    expect(provider.totalUsedMinutes, isNull);

    service.status = UsageAccessStatus.granted;
    await provider.refresh();
    expect(provider.totalUsedMinutes, 3);
  });

  test('clearAll removes apps and stored data', () async {
    final (provider, storage, _) = await _make();
    await provider.toggleApp(_insta);
    await provider.clearAll();
    expect(provider.apps, isEmpty);
    expect(storage.load(), isEmpty);
  });
}
