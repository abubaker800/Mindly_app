import '../../models/guard_status.dart';

/// Thrown when Android refuses a guard action, e.g. no emergency access left.
class GuardException implements Exception {
  const GuardException(this.code, this.message);

  final String code;
  final String message;

  @override
  String toString() => message;
}

/// Everything Phase 3 needs from Android: permissions, the background limit
/// check, temporary access and "time is over" screen requests.
///
/// The real implementation talks to Kotlin ([AndroidGuardService]); tests
/// provide their own.
abstract class GuardService {
  Future<GuardStatus> getStatus();

  /// Shows the Android 13+ notification prompt. Returns true if allowed.
  Future<bool> requestNotificationPermission();

  Future<bool> openNotificationSettings();

  /// Opens "Display over other apps" for Mindly.
  Future<bool> openOverlaySettings();

  /// Opens Android's battery-optimization list.
  Future<bool> openBatterySettings();

  /// Stores the config natively and starts or stops the background check.
  Future<GuardStatus> syncConfig(GuardConfig config);

  /// Grants a few minutes of emergency access. Throws [GuardException] if
  /// none is left today.
  Future<GuardStatus> grantEmergencyAccess(String packageName);

  /// Grants [minutes] of access after an unlock task was completed (Phase 4).
  Future<GuardStatus> grantTaskAccess(String packageName, int minutes);

  /// Goes to the Android home screen.
  Future<bool> goHome();

  /// Opens another app by package name.
  Future<bool> openApp(String packageName);

  /// A request that arrived before Flutter was listening (cold start).
  Future<RestrictionRequest?> consumePendingRestriction();

  /// Requests that arrive while Mindly is running.
  Stream<RestrictionRequest> get restrictionRequests;
}
