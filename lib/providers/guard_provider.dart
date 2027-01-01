import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/app_settings.dart';
import '../models/guard_status.dart';
import '../models/monitored_app.dart';
import '../services/restriction/guard_service.dart';
import 'monitoring_provider.dart';
import 'settings_provider.dart';

/// Phase 3 state: limit warnings, the limit-reached reminder screen and
/// temporary access.
///
/// The actual checking runs natively (so it works while you are in other
/// apps). This provider keeps the native config in sync with the user's
/// settings and monitored apps, and exposes permission status to the UI.
class GuardProvider extends ChangeNotifier {
  GuardProvider({
    required GuardService service,
    required SettingsProvider settings,
    required MonitoringProvider monitoring,
  })  : _service = service,
        _settings = settings,
        _monitoring = monitoring {
    _settings.addListener(_onInputsChanged);
    _monitoring.addListener(_onInputsChanged);
    _subscription = _service.restrictionRequests.listen(_onRequest);
    _onInputsChanged();
    refreshStatus();
    _consumePending();
  }

  final GuardService _service;
  final SettingsProvider _settings;
  final MonitoringProvider _monitoring;
  StreamSubscription<RestrictionRequest>? _subscription;

  GuardStatus _status = const GuardStatus();
  bool _loaded = false;
  String? _lastConfig;
  bool _disposed = false;

  /// The "time is over" request waiting to be shown, if any.
  final ValueNotifier<RestrictionRequest?> restriction =
      ValueNotifier<RestrictionRequest?>(null);

  GuardStatus get status => _status;

  /// False until the first status has arrived from Android.
  bool get loaded => _loaded;

  bool get enabled => _settings.settings.limitGuardEnabled;

  /// The config that should currently be active natively.
  GuardConfig buildConfig() {
    final AppSettings s = _settings.settings;
    return GuardConfig(
      enabled: s.limitGuardEnabled && s.onboardingComplete,
      warningMinutes: s.warningMinutes,
      apps: _monitoring.apps,
    );
  }

  /// Whether [app] is over its limit right now without temporary access.
  /// [usedMinutes] is null when usage can't be read; then we trust Android's
  /// own check, which already decided the app is over its limit.
  bool isRestricted(MonitoredApp app, int? usedMinutes, {DateTime? now}) {
    final DateTime time = now ?? DateTime.now();
    if (_status.grantUntil(app.packageName, time) != null) return false;
    if (usedMinutes == null) return true;
    return usedMinutes >= app.dailyLimitMinutes;
  }

  // ---- syncing ------------------------------------------------------------

  void _onInputsChanged() {
    final String encoded = buildConfig().encode();
    if (encoded == _lastConfig) return;
    _lastConfig = encoded;
    _sync();
  }

  /// Pushes the config again, e.g. after returning from Android Settings
  /// (Usage Access may have been granted, so the check can start now).
  Future<void> resync() async {
    _lastConfig = buildConfig().encode();
    await _sync();
  }

  Future<void> _sync() async {
    final GuardConfig config = buildConfig();
    final GuardStatus next = await _service.syncConfig(config);
    _setStatus(next);
    // The Android service starts or stops asynchronously. If it isn't in the
    // expected state yet, read the status again shortly.
    final bool shouldRun = config.enabled && config.apps.isNotEmpty;
    if (next.supported && next.running != shouldRun && !_disposed) {
      await Future<void>.delayed(const Duration(milliseconds: 800));
      if (!_disposed) await refreshStatus();
    }
  }

  Future<void> refreshStatus() async {
    _setStatus(await _service.getStatus());
  }

  void _setStatus(GuardStatus next) {
    _status = next;
    _loaded = true;
    _notify();
  }

  // ---- user actions ---------------------------------------------------------

  Future<void> setEnabled(bool value) => _settings.setLimitGuardEnabled(value);

  Future<void> setFirstWarning(int minutes) =>
      _settings.setFirstWarning(minutes);

  Future<void> setSecondWarning(int minutes) =>
      _settings.setSecondWarning(minutes);

  Future<bool> requestNotifications() async {
    final bool granted = await _service.requestNotificationPermission();
    await refreshStatus();
    return granted;
  }

  Future<bool> openNotificationSettings() =>
      _service.openNotificationSettings();

  Future<bool> openOverlaySettings() => _service.openOverlaySettings();

  Future<bool> openBatterySettings() => _service.openBatterySettings();

  /// Returns null on success, or a message explaining why it failed.
  Future<String?> grantEmergencyAccess(String packageName) async {
    if (_status.emergencyLeft <= 0) {
      return 'No emergency access left today.';
    }
    try {
      _setStatus(await _service.grantEmergencyAccess(packageName));
      return null;
    } on GuardException catch (e) {
      await refreshStatus();
      return e.message;
    }
  }

  /// Grants access after a completed unlock task. Returns null on success,
  /// or a message explaining why it failed.
  Future<String?> grantTaskAccess(String packageName, int minutes) async {
    try {
      _setStatus(await _service.grantTaskAccess(packageName, minutes));
      return null;
    } on GuardException catch (e) {
      await refreshStatus();
      return e.message;
    }
  }

  Future<bool> goHome() => _service.goHome();

  Future<bool> openApp(String packageName) => _service.openApp(packageName);

  // ---- restriction requests -----------------------------------------------

  Future<void> _consumePending() async {
    final RestrictionRequest? pending =
        await _service.consumePendingRestriction();
    if (pending != null) _onRequest(pending);
  }

  void _onRequest(RestrictionRequest request) {
    if (_disposed) return;
    if (restriction.value?.packageName == request.packageName) return;
    restriction.value = request;
  }

  void clearRestriction() {
    if (!_disposed) restriction.value = null;
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _settings.removeListener(_onInputsChanged);
    _monitoring.removeListener(_onInputsChanged);
    _subscription?.cancel();
    restriction.dispose();
    super.dispose();
  }
}

/// Small helper so UI code can show "until 14:35" style labels.
String formatClock(DateTime time) {
  final String h = time.hour.toString().padLeft(2, '0');
  final String m = time.minute.toString().padLeft(2, '0');
  return '$h:$m';
}

/// Exposed for the settings screen's example sentence.
String warningExample(List<int> warnings, int limitMinutes) {
  final List<int> at = <int>[
    for (final int w in warnings)
      if (limitMinutes - w > 0) limitMinutes - w,
  ];
  if (at.isEmpty) return 'No warnings for very short limits.';
  final String list = at.map((m) => '${m}m').join(' and ');
  return 'With a ${limitMinutes}m limit you are warned at $list, '
      'and reminded at ${limitMinutes}m.';
}
