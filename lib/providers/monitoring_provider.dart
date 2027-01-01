import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/monitored_app.dart';
import '../services/storage/monitored_apps_storage.dart';
import '../services/usage_tracking/usage_service.dart';

/// Monitored apps, usage-access status and today's real usage.
///
/// All usage numbers come from Android through [UsageService]. When access is
/// not granted the getters return `null` instead of a made-up value.
class MonitoringProvider extends ChangeNotifier {
  MonitoringProvider({
    required UsageService service,
    required MonitoredAppsStorage storage,
  })  : _service = service,
        _storage = storage,
        _apps = storage.load();

  final UsageService _service;
  final MonitoredAppsStorage _storage;

  List<MonitoredApp> _apps;
  UsageAccessStatus _status = UsageAccessStatus.unknown;
  Map<String, int> _usageMs = <String, int>{};
  Map<String, Uint8List> _icons = <String, Uint8List>{};
  String? _error;
  DateTime? _lastUpdated;
  Future<void>? _inflight;
  Timer? _timer;
  bool _disposed = false;

  List<MonitoredApp> get apps => List<MonitoredApp>.unmodifiable(_apps);
  UsageAccessStatus get status => _status;
  String? get error => _error;
  DateTime? get lastUpdated => _lastUpdated;
  bool get hasApps => _apps.isNotEmpty;

  bool isMonitored(String packageName) =>
      _apps.any((a) => a.packageName == packageName);

  MonitoredApp? appFor(String packageName) {
    for (final MonitoredApp a in _apps) {
      if (a.packageName == packageName) return a;
    }
    return null;
  }

  Uint8List? iconFor(String packageName) => _icons[packageName];

  /// Whole minutes used today by one app, or `null` if usage is unavailable.
  int? usedMinutesFor(String packageName) {
    if (_status != UsageAccessStatus.granted) return null;
    return (_usageMs[packageName] ?? 0) ~/ 60000;
  }

  /// Milliseconds used today by one app (0 if unknown).
  int usageMsFor(String packageName) => _usageMs[packageName] ?? 0;

  /// Whole minutes used today across all monitored apps, or `null`.
  int? get totalUsedMinutes {
    if (_status != UsageAccessStatus.granted) return null;
    int totalMs = 0;
    for (final MonitoredApp a in _apps) {
      totalMs += _usageMs[a.packageName] ?? 0;
    }
    return totalMs ~/ 60000;
  }

  // ---- refreshing -------------------------------------------------------

  /// Re-reads permission status and today's usage. Calls run one after
  /// another, so awaiting this always returns fresh data.
  Future<void> refresh() async {
    while (_inflight != null) {
      await _inflight;
    }
    final Future<void> run = _doRefresh();
    _inflight = run;
    try {
      await run;
    } finally {
      _inflight = null;
    }
  }

  Future<void> _doRefresh() async {
    try {
      _status = await _service.checkAccess();

      if (_apps.isNotEmpty) {
        final List<String> packages = [for (final a in _apps) a.packageName];

        if (_status == UsageAccessStatus.granted) {
          _usageMs = await _service.getUsageTodayMs(packages);
        } else {
          _usageMs = <String, int>{};
        }

        final List<String> missing =
            packages.where((p) => !_icons.containsKey(p)).toList();
        if (missing.isNotEmpty) {
          final Map<String, Uint8List> fetched = await _service.getIcons(
            missing,
          );
          _icons = <String, Uint8List>{..._icons, ...fetched};
        }
      } else {
        _usageMs = <String, int>{};
      }
      _error = null;
      _lastUpdated = DateTime.now();
    } on UsagePermissionException {
      _status = UsageAccessStatus.denied;
      _usageMs = <String, int>{};
    } on UsageServiceException catch (e) {
      _error = e.message;
    } catch (_) {
      _error = 'Could not read usage right now.';
    }
    _notify();
  }

  void startAutoRefresh() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 30), (_) => refresh());
    refresh();
  }

  void stopAutoRefresh() {
    _timer?.cancel();
    _timer = null;
  }

  // ---- permission -------------------------------------------------------

  Future<bool> openAccessSettings() => _service.openAccessSettings();

  // ---- monitored apps ---------------------------------------------------

  /// Sum of every monitored app's own daily limit. There is no separate
  /// "total" setting: each app has its own limit.
  int get totalLimitMinutes =>
      _apps.fold<int>(0, (sum, a) => sum + a.dailyLimitMinutes);

  Future<List<InstalledApp>> loadInstalledApps() => _service.getInstalledApps();

  /// Adds the app if it is not monitored, removes it otherwise.
  Future<void> toggleApp(InstalledApp app) async {
    if (isMonitored(app.packageName)) {
      await removeApp(app.packageName);
      return;
    }
    _apps = <MonitoredApp>[
      ..._apps,
      MonitoredApp(packageName: app.packageName, name: app.name),
    ];
    if (app.icon != null) {
      _icons = <String, Uint8List>{..._icons, app.packageName: app.icon!};
    }
    _notify();
    await _storage.save(_apps);
    await refresh();
  }

  Future<void> removeApp(String packageName) async {
    _apps = _apps.where((a) => a.packageName != packageName).toList();
    _usageMs = <String, int>{
      for (final e in _usageMs.entries)
        if (e.key != packageName) e.key: e.value,
    };
    _notify();
    await _storage.save(_apps);
  }

  Future<void> setAppLimit(String packageName, int minutes) async {
    _apps = [
      for (final MonitoredApp a in _apps)
        if (a.packageName == packageName)
          a.copyWith(dailyLimitMinutes: minutes)
        else
          a,
    ];
    _notify();
    await _storage.save(_apps);
  }

  Future<void> clearAll() async {
    _apps = <MonitoredApp>[];
    _usageMs = <String, int>{};
    _icons = <String, Uint8List>{};
    _notify();
    await _storage.clear();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    super.dispose();
  }
}
