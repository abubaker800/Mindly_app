import 'dart:typed_data';

import '../../models/monitored_app.dart';

/// Thrown when a native call fails for a reason other than permission.
class UsageServiceException implements Exception {
  const UsageServiceException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Thrown when Usage Access has not been granted.
class UsagePermissionException extends UsageServiceException {
  const UsagePermissionException() : super('Usage access is not granted.');
}

/// Everything Mindly needs from the device for app monitoring.
///
/// The real implementation talks to Kotlin ([AndroidUsageService]). Tests
/// provide their own implementation.
abstract class UsageService {
  Future<UsageAccessStatus> checkAccess();

  /// Opens Android's Usage Access settings. Returns false if it could not.
  Future<bool> openAccessSettings();

  Future<List<InstalledApp>> getInstalledApps();

  Future<Map<String, Uint8List>> getIcons(List<String> packages);

  /// Foreground milliseconds today (since local midnight) per package.
  Future<Map<String, int>> getUsageTodayMs(List<String> packages);

  /// Foreground milliseconds per package for each of the last [days] local
  /// days, today first (Phase 6). Android keeps a limited history, so older
  /// days can be empty.
  Future<List<DayUsage>> getUsageHistoryMs(List<String> packages, int days);
}

/// App usage for one local day.
class DayUsage {
  const DayUsage({required this.day, required this.usageMs});

  /// Local midnight that starts the day.
  final DateTime day;
  final Map<String, int> usageMs;

  int get totalMs => usageMs.values.fold(0, (a, b) => a + b);
}
