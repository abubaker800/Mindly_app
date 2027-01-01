import 'dart:typed_data';

import '../core/constants/app_constants.dart';

/// Whether Mindly may read app usage on this device.
enum UsageAccessStatus {
  /// Not checked yet.
  unknown,
  granted,
  denied,

  /// Not running on Android (or native code unavailable).
  unsupported,
}

/// An app found on the device (name and icon come from Android).
class InstalledApp {
  const InstalledApp({
    required this.packageName,
    required this.name,
    this.icon,
  });

  final String packageName;
  final String name;

  /// PNG bytes of the launcher icon, if available.
  final Uint8List? icon;
}

/// An app the user chose to monitor, with its own daily limit.
class MonitoredApp {
  const MonitoredApp({
    required this.packageName,
    required this.name,
    this.dailyLimitMinutes = AppConstants.defaultAppLimitMinutes,
  });

  final String packageName;
  final String name;
  final int dailyLimitMinutes;

  MonitoredApp copyWith({int? dailyLimitMinutes}) => MonitoredApp(
        packageName: packageName,
        name: name,
        dailyLimitMinutes: dailyLimitMinutes ?? this.dailyLimitMinutes,
      );

  Map<String, Object> toJson() => {
        'p': packageName,
        'n': name,
        'l': dailyLimitMinutes,
      };

  static MonitoredApp? fromJson(Object? json) {
    if (json is! Map) return null;
    final Object? p = json['p'];
    final Object? n = json['n'];
    final Object? l = json['l'];
    if (p is! String || n is! String) return null;
    return MonitoredApp(
      packageName: p,
      name: n,
      dailyLimitMinutes: l is int ? l : AppConstants.defaultAppLimitMinutes,
    );
  }
}
