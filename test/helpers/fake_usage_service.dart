import 'dart:typed_data';

import 'package:mindly/models/monitored_app.dart';
import 'package:mindly/services/usage_tracking/usage_service.dart';

/// Test double for [UsageService]. Only used in tests, never in the app.
class FakeUsageService implements UsageService {
  FakeUsageService({
    this.status = UsageAccessStatus.granted,
    this.installed = const <InstalledApp>[],
    this.usageMs = const <String, int>{},
    this.history = const <DayUsage>[],
  });

  UsageAccessStatus status;
  List<InstalledApp> installed;
  Map<String, int> usageMs;

  /// Past days for statistics (today is built from [usageMs]).
  List<DayUsage> history;
  int settingsOpened = 0;

  @override
  Future<UsageAccessStatus> checkAccess() async => status;

  @override
  Future<bool> openAccessSettings() async {
    settingsOpened++;
    return true;
  }

  @override
  Future<List<InstalledApp>> getInstalledApps() async => installed;

  @override
  Future<Map<String, Uint8List>> getIcons(List<String> packages) async =>
      <String, Uint8List>{};

  @override
  Future<Map<String, int>> getUsageTodayMs(List<String> packages) async {
    if (status != UsageAccessStatus.granted) {
      throw const UsagePermissionException();
    }
    return <String, int>{for (final p in packages) p: usageMs[p] ?? 0};
  }

  @override
  Future<List<DayUsage>> getUsageHistoryMs(
    List<String> packages,
    int days,
  ) async {
    if (status != UsageAccessStatus.granted) {
      throw const UsagePermissionException();
    }
    final DateTime now = DateTime.now();
    final DateTime today = DateTime(now.year, now.month, now.day);
    return <DayUsage>[
      DayUsage(
        day: today,
        usageMs: <String, int>{for (final p in packages) p: usageMs[p] ?? 0},
      ),
      ...history,
    ].take(days).toList();
  }
}
