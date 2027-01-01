import 'package:shared_preferences/shared_preferences.dart';

import '../../core/constants/app_constants.dart';
import '../../models/app_settings.dart';
import '../../models/reel_schedule.dart';
import '../../models/reels.dart';
import '../../models/task_category.dart';

/// Reads and writes [AppSettings] using SharedPreferences.
class SettingsStorage {
  SettingsStorage(this._prefs);

  final SharedPreferences _prefs;

  /// Shared with other storage classes (e.g. monitored apps).
  SharedPreferences get prefs => _prefs;

  static const String _kOnboarding = 'onboarding_complete';
  static const String _kName = 'user_name';
  static const String _kCategories = 'selected_categories';
  static const String _kDailyLimit = 'daily_limit_minutes';
  static const String _kUnlock = 'unlock_duration_minutes';
  static const String _kReelsGoal = 'reels_daily_goal';
  static const String _kGuard = 'limit_guard_enabled';
  static const String _kWarn1 = 'first_warning_minutes';
  static const String _kWarn2 = 'second_warning_minutes';
  static const String _kReelsMode = 'reels_mode';
  static const String _kSecPerReel = 'seconds_per_reel';
  static const String _kReelsApps = 'reels_apps';
  static const String _kBubble = 'brain_bubble';
  static const String _kReelLimit = 'reel_limit';
  static const String _kNudge = 'nudge_every';
  static const String _kSchedules = 'reel_schedules';

  static Future<SettingsStorage> create() async {
    return SettingsStorage(await SharedPreferences.getInstance());
  }

  AppSettings load() {
    final List<String> categories =
        (_prefs.getStringList(_kCategories) ?? const <String>[])
            .where(TaskCatalog.isKnown)
            .toList();

    return AppSettings(
      onboardingComplete: _prefs.getBool(_kOnboarding) ?? false,
      userName: _prefs.getString(_kName) ?? '',
      selectedCategoryIds: categories,
      dailyLimitMinutes:
          _prefs.getInt(_kDailyLimit) ?? AppConstants.defaultDailyLimitMinutes,
      unlockDurationMinutes:
          _prefs.getInt(_kUnlock) ?? AppConstants.defaultUnlockDurationMinutes,
      reelsDailyGoal:
          _prefs.getInt(_kReelsGoal) ?? AppConstants.defaultReelsDailyGoal,
      limitGuardEnabled: _prefs.getBool(_kGuard) ?? false,
      firstWarningMinutes: _oneOf(
        _prefs.getInt(_kWarn1),
        AppConstants.firstWarningOptions,
        AppConstants.defaultFirstWarningMinutes,
      ),
      secondWarningMinutes: _oneOf(
        _prefs.getInt(_kWarn2),
        AppConstants.secondWarningOptions,
        AppConstants.defaultSecondWarningMinutes,
      ),
      reelsMode: ReelsMode.values.firstWhere(
        (m) => m.name == _prefs.getString(_kReelsMode),
        orElse: () => ReelsMode.estimated,
      ),
      brainBubble: _prefs.getBool(_kBubble) ?? true,
      secondsPerReel: _oneOf(
        _prefs.getInt(_kSecPerReel),
        AppConstants.secondsPerReelOptions,
        AppConstants.defaultSecondsPerReel,
      ),
      reelsApps: _prefs.getStringList(_kReelsApps),
      reelLimit: _oneOf(
        _prefs.getInt(_kReelLimit),
        AppConstants.reelLimitOptions,
        0,
      ),
      nudgeEvery: _oneOf(
        _prefs.getInt(_kNudge),
        AppConstants.nudgeEveryOptions,
        0,
      ),
      schedules: <ReelSchedule>[
        for (final String raw
            in _prefs.getStringList(_kSchedules) ?? const <String>[])
          if (ReelSchedule.decode(raw) case final ReelSchedule schedule)
            schedule,
      ],
    );
  }

  static int _oneOf(int? value, List<int> allowed, int fallback) {
    return value != null && allowed.contains(value) ? value : fallback;
  }

  Future<void> save(AppSettings s) async {
    await Future.wait<bool>([
      _prefs.setBool(_kOnboarding, s.onboardingComplete),
      _prefs.setString(_kName, s.userName),
      _prefs.setStringList(_kCategories, s.selectedCategoryIds),
      _prefs.setInt(_kDailyLimit, s.dailyLimitMinutes),
      _prefs.setInt(_kUnlock, s.unlockDurationMinutes),
      _prefs.setInt(_kReelsGoal, s.reelsDailyGoal),
      _prefs.setBool(_kGuard, s.limitGuardEnabled),
      _prefs.setInt(_kWarn1, s.firstWarningMinutes),
      _prefs.setInt(_kWarn2, s.secondWarningMinutes),
      _prefs.setString(_kReelsMode, s.reelsMode.name),
      _prefs.setInt(_kSecPerReel, s.secondsPerReel),
      _prefs.setBool(_kBubble, s.brainBubble),
      _prefs.setInt(_kReelLimit, s.reelLimit),
      _prefs.setInt(_kNudge, s.nudgeEvery),
      _prefs.setStringList(
          _kSchedules, [for (final x in s.schedules) x.encode()]),
      if (s.reelsApps != null)
        _prefs.setStringList(_kReelsApps, s.reelsApps!)
      else
        _prefs.remove(_kReelsApps),
    ]);
  }

  Future<void> clear() async {
    await Future.wait<bool>([
      _prefs.remove(_kOnboarding),
      _prefs.remove(_kName),
      _prefs.remove(_kCategories),
      _prefs.remove(_kDailyLimit),
      _prefs.remove(_kUnlock),
      _prefs.remove(_kReelsGoal),
      _prefs.remove(_kGuard),
      _prefs.remove(_kWarn1),
      _prefs.remove(_kWarn2),
      _prefs.remove(_kReelsMode),
      _prefs.remove(_kSecPerReel),
      _prefs.remove(_kReelsApps),
      _prefs.remove(_kBubble),
      _prefs.remove(_kReelLimit),
      _prefs.remove(_kNudge),
      _prefs.remove(_kSchedules),
    ]);
  }
}
