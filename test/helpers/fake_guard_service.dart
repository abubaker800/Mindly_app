import 'dart:async';

import 'package:mindly/core/constants/app_constants.dart';
import 'package:mindly/models/guard_status.dart';
import 'package:mindly/services/restriction/guard_service.dart';

/// Test double for [GuardService]. Only used in tests, never in the app.
class FakeGuardService implements GuardService {
  FakeGuardService({
    this.notificationsAllowed = true,
    this.overlayAllowed = true,
    this.grantNotifications = true,
    this.emergencyUsed = 0,
  });

  bool notificationsAllowed;
  bool overlayAllowed;

  /// What the notification prompt answers.
  bool grantNotifications;
  int emergencyUsed;

  GuardConfig? lastConfig;
  int syncCount = 0;
  int homeCount = 0;
  int notificationPrompts = 0;
  final List<String> openedApps = <String>[];
  final Map<String, DateTime> grants = <String, DateTime>{};
  RestrictionRequest? pending;

  final StreamController<RestrictionRequest> _requests =
      StreamController<RestrictionRequest>.broadcast();

  /// Simulates Android asking Mindly to show the "time is over" screen.
  void emit(RestrictionRequest request) => _requests.add(request);

  GuardStatus _status() {
    final GuardConfig? c = lastConfig;
    return GuardStatus(
      notificationsAllowed: notificationsAllowed,
      overlayAllowed: overlayAllowed,
      batteryUnrestricted: true,
      running: c != null && c.enabled && c.apps.isNotEmpty,
      grants: Map<String, DateTime>.of(grants),
      emergencyUsedToday: emergencyUsed,
    );
  }

  @override
  Stream<RestrictionRequest> get restrictionRequests => _requests.stream;

  @override
  Future<GuardStatus> getStatus() async => _status();

  @override
  Future<GuardStatus> syncConfig(GuardConfig config) async {
    lastConfig = config;
    syncCount++;
    return _status();
  }

  @override
  Future<bool> requestNotificationPermission() async {
    notificationPrompts++;
    notificationsAllowed = grantNotifications;
    return grantNotifications;
  }

  @override
  Future<bool> openNotificationSettings() async => true;

  @override
  Future<bool> openOverlaySettings() async => true;

  @override
  Future<bool> openBatterySettings() async => true;

  @override
  Future<GuardStatus> grantEmergencyAccess(String packageName) async {
    if (emergencyUsed >= AppConstants.emergencyAccessPerDay) {
      throw const GuardException(
        'NO_EMERGENCY_LEFT',
        'No emergency access left today.',
      );
    }
    emergencyUsed++;
    grants[packageName] = DateTime.now().add(
      const Duration(minutes: AppConstants.emergencyAccessMinutes),
    );
    return _status();
  }

  @override
  Future<GuardStatus> grantTaskAccess(String packageName, int minutes) async {
    grants[packageName] = DateTime.now().add(Duration(minutes: minutes));
    return _status();
  }

  @override
  Future<bool> goHome() async {
    homeCount++;
    return true;
  }

  @override
  Future<bool> openApp(String packageName) async {
    openedApps.add(packageName);
    return true;
  }

  @override
  Future<RestrictionRequest?> consumePendingRestriction() async {
    final RestrictionRequest? p = pending;
    pending = null;
    return p;
  }
}
