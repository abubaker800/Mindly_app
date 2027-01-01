import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../models/monitored_app.dart';

/// Persists the list of monitored apps (with their limits) as JSON.
class MonitoredAppsStorage {
  MonitoredAppsStorage(this._prefs);

  final SharedPreferences _prefs;

  static const String _key = 'monitored_apps';

  List<MonitoredApp> load() {
    final String? raw = _prefs.getString(_key);
    if (raw == null) return <MonitoredApp>[];
    try {
      final Object? decoded = jsonDecode(raw);
      if (decoded is! List) return <MonitoredApp>[];
      return <MonitoredApp>[
        for (final Object? item in decoded)
          if (MonitoredApp.fromJson(item) != null) MonitoredApp.fromJson(item)!,
      ];
    } catch (_) {
      return <MonitoredApp>[];
    }
  }

  Future<void> save(List<MonitoredApp> apps) async {
    await _prefs.setString(
      _key,
      jsonEncode(<Object>[for (final MonitoredApp a in apps) a.toJson()]),
    );
  }

  Future<void> clear() async {
    await _prefs.remove(_key);
  }
}
