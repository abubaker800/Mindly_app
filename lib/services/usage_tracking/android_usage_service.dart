import 'package:flutter/services.dart';

import '../../models/monitored_app.dart';
import 'usage_service.dart';

/// Talks to the Kotlin code in `MindlyNative.kt` over a platform channel.
class AndroidUsageService implements UsageService {
  static const MethodChannel _channel = MethodChannel('com.mindly/native');

  @override
  Future<UsageAccessStatus> checkAccess() async {
    try {
      final bool? ok = await _channel.invokeMethod<bool>('hasUsageAccess');
      return ok == true ? UsageAccessStatus.granted : UsageAccessStatus.denied;
    } on MissingPluginException {
      return UsageAccessStatus.unsupported;
    } on PlatformException {
      return UsageAccessStatus.unknown;
    }
  }

  @override
  Future<bool> openAccessSettings() async {
    try {
      return await _channel.invokeMethod<bool>('openUsageAccessSettings') ??
          false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  @override
  Future<List<InstalledApp>> getInstalledApps() async {
    try {
      final List<Object?> raw =
          await _channel.invokeMethod<List<Object?>>('getInstalledApps') ??
              const <Object?>[];
      final List<InstalledApp> apps = <InstalledApp>[];
      for (final Object? item in raw) {
        if (item is! Map) continue;
        final Object? pkg = item['packageName'];
        final Object? name = item['name'];
        final Object? icon = item['icon'];
        if (pkg is! String || name is! String) continue;
        apps.add(
          InstalledApp(
            packageName: pkg,
            name: name,
            icon: icon is Uint8List ? icon : null,
          ),
        );
      }
      return apps;
    } on MissingPluginException {
      throw const UsageServiceException(
        'Listing apps is only available on Android.',
      );
    } on PlatformException catch (e) {
      throw UsageServiceException(e.message ?? 'Could not load apps.');
    }
  }

  @override
  Future<Map<String, Uint8List>> getIcons(List<String> packages) async {
    try {
      final Map<Object?, Object?> raw =
          await _channel.invokeMethod<Map<Object?, Object?>>('getAppIcons', {
                'packages': packages,
              }) ??
              const <Object?, Object?>{};
      final Map<String, Uint8List> icons = <String, Uint8List>{};
      raw.forEach((key, value) {
        if (key is String && value is Uint8List) icons[key] = value;
      });
      return icons;
    } on MissingPluginException {
      return const <String, Uint8List>{};
    } on PlatformException {
      return const <String, Uint8List>{};
    }
  }

  @override
  Future<Map<String, int>> getUsageTodayMs(List<String> packages) async {
    try {
      final Map<Object?, Object?> raw =
          await _channel.invokeMethod<Map<Object?, Object?>>('getUsageToday', {
                'packages': packages,
              }) ??
              const <Object?, Object?>{};
      final Map<String, int> usage = <String, int>{};
      raw.forEach((key, value) {
        if (key is String && value is num) usage[key] = value.toInt();
      });
      return usage;
    } on MissingPluginException {
      throw const UsageServiceException(
        'Usage tracking is only available on Android.',
      );
    } on PlatformException catch (e) {
      if (e.code == 'NO_PERMISSION') throw const UsagePermissionException();
      throw UsageServiceException(e.message ?? 'Could not read usage.');
    }
  }

  @override
  Future<List<DayUsage>> getUsageHistoryMs(
    List<String> packages,
    int days,
  ) async {
    try {
      final List<Object?> raw =
          await _channel.invokeMethod<List<Object?>>('getUsageHistory', {
                'packages': packages,
                'days': days,
              }) ??
              const <Object?>[];
      final List<DayUsage> out = <DayUsage>[];
      for (final Object? item in raw) {
        if (item is! Map) continue;
        final Object? day = item['day'];
        final Object? usage = item['usage'];
        if (day is! num) continue;
        final Map<String, int> ms = <String, int>{};
        if (usage is Map) {
          usage.forEach((key, value) {
            if (key is String && value is num) ms[key] = value.toInt();
          });
        }
        out.add(
          DayUsage(
            day: DateTime.fromMillisecondsSinceEpoch(day.toInt()),
            usageMs: ms,
          ),
        );
      }
      return out;
    } on MissingPluginException {
      throw const UsageServiceException(
        'Usage history is only available on Android.',
      );
    } on PlatformException catch (e) {
      if (e.code == 'NO_PERMISSION') throw const UsagePermissionException();
      throw UsageServiceException(e.message ?? 'Could not read usage history.');
    }
  }
}
