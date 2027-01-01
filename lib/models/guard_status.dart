import 'dart:convert';

import '../core/constants/app_constants.dart';
import 'monitored_app.dart';

/// What the limit guard needs from Android, plus its current state.
class GuardStatus {
  const GuardStatus({
    this.supported = true,
    this.notificationsAllowed = false,
    this.overlayAllowed = false,
    this.batteryUnrestricted = false,
    this.running = false,
    this.grants = const <String, DateTime>{},
    this.emergencyUsedToday = 0,
    this.emergencyPerDay = AppConstants.emergencyAccessPerDay,
    this.emergencyMinutes = AppConstants.emergencyAccessMinutes,
  });

  /// Used when not running on Android (e.g. tests, desktop).
  static const GuardStatus unsupported = GuardStatus(supported: false);

  final bool supported;

  /// Android 13+ notification permission (and notifications not blocked).
  final bool notificationsAllowed;

  /// "Display over other apps", needed to show the time-is-over screen.
  final bool overlayAllowed;

  /// Mindly is excluded from battery optimization.
  final bool batteryUnrestricted;

  /// The background limit check is currently running.
  final bool running;

  /// Temporary access per package, until the given time.
  final Map<String, DateTime> grants;

  final int emergencyUsedToday;
  final int emergencyPerDay;
  final int emergencyMinutes;

  int get emergencyLeft {
    final int left = emergencyPerDay - emergencyUsedToday;
    return left < 0 ? 0 : left;
  }

  /// When temporary access for [packageName] ends, or null if there is none.
  DateTime? grantUntil(String packageName, DateTime now) {
    final DateTime? until = grants[packageName];
    return until != null && until.isAfter(now) ? until : null;
  }

  factory GuardStatus.fromMap(Map<Object?, Object?> map) {
    bool flag(String key) => map[key] == true;
    int number(String key, int fallback) {
      final Object? v = map[key];
      return v is num ? v.toInt() : fallback;
    }

    final Map<String, DateTime> grants = <String, DateTime>{};
    final Object? rawGrants = map['grants'];
    if (rawGrants is Map) {
      rawGrants.forEach((Object? key, Object? value) {
        if (key is String && value is num) {
          grants[key] = DateTime.fromMillisecondsSinceEpoch(value.toInt());
        }
      });
    }

    return GuardStatus(
      notificationsAllowed: flag('notificationsAllowed'),
      overlayAllowed: flag('overlayAllowed'),
      batteryUnrestricted: flag('batteryUnrestricted'),
      running: flag('running'),
      grants: grants,
      emergencyUsedToday: number('emergencyUsedToday', 0),
      emergencyPerDay: number(
        'emergencyPerDay',
        AppConstants.emergencyAccessPerDay,
      ),
      emergencyMinutes: number(
        'emergencyMinutes',
        AppConstants.emergencyAccessMinutes,
      ),
    );
  }
}

/// Configuration sent to the native limit guard. The JSON format matches
/// `GuardConfig.fromJson` in `GuardStore.kt`.
class GuardConfig {
  const GuardConfig({
    required this.enabled,
    required this.warningMinutes,
    required this.apps,
    this.emergencyMinutes = AppConstants.emergencyAccessMinutes,
    this.emergencyPerDay = AppConstants.emergencyAccessPerDay,
  });

  final bool enabled;
  final List<int> warningMinutes;
  final List<MonitoredApp> apps;
  final int emergencyMinutes;
  final int emergencyPerDay;

  String encode() => jsonEncode(<String, Object>{
        'enabled': enabled,
        'warnings': warningMinutes,
        'apps': <Object>[for (final MonitoredApp a in apps) a.toJson()],
        'emergencyMinutes': emergencyMinutes,
        'emergencyPerDay': emergencyPerDay,
      });
}

/// Android asked Mindly to show the "time is over" screen for an app.
class RestrictionRequest {
  const RestrictionRequest({
    required this.packageName,
    required this.name,
    required this.usedMinutes,
    required this.limitMinutes,
  });

  final String packageName;
  final String name;
  final int usedMinutes;
  final int limitMinutes;

  static RestrictionRequest? fromMap(Object? raw) {
    if (raw is! Map) return null;
    final Object? pkg = raw['packageName'];
    if (pkg is! String || pkg.isEmpty) return null;
    final Object? name = raw['name'];
    final Object? used = raw['usedMinutes'];
    final Object? limit = raw['limitMinutes'];
    return RestrictionRequest(
      packageName: pkg,
      name: name is String ? name : pkg,
      usedMinutes: used is num ? used.toInt() : 0,
      limitMinutes: limit is num ? limit.toInt() : 0,
    );
  }
}
