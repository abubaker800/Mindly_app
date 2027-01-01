import 'package:flutter/foundation.dart';

import '../core/constants/app_constants.dart';
import '../core/constants/features.dart';
import '../models/app_settings.dart';
import '../models/reel_schedule.dart';
import '../models/reels.dart';
import '../services/storage/settings_storage.dart';

/// Holds the current [AppSettings] and persists every change.
class SettingsProvider extends ChangeNotifier {
  SettingsProvider(this._storage) : _settings = _withAvailableMode(_storage.load());

  /// Falls back to the estimate if scroll counting was chosen in a build
  /// where the scroll counter is switched off.
  static AppSettings _withAvailableMode(AppSettings s) =>
      !Features.scrollCounter && s.reelsMode == ReelsMode.scrolls
          ? s.copyWith(reelsMode: ReelsMode.estimated)
          : s;

  final SettingsStorage _storage;
  AppSettings _settings;

  AppSettings get settings => _settings;

  Future<void> _update(AppSettings next) async {
    _settings = next;
    notifyListeners();
    await _storage.save(next);
  }

  Future<void> setUserName(String name) =>
      _update(_settings.copyWith(userName: name));

  /// Toggles a task category. Returns `false` (and changes nothing) if the
  /// change would leave no category selected.
  bool toggleCategory(String id) {
    final List<String> next = List<String>.of(_settings.selectedCategoryIds);
    if (next.contains(id)) {
      if (next.length == 1) return false;
      next.remove(id);
    } else {
      next.add(id);
    }
    _update(_settings.copyWith(selectedCategoryIds: next));
    return true;
  }

  Future<void> setDailyLimit(int minutes) =>
      _update(_settings.copyWith(dailyLimitMinutes: minutes));

  Future<void> setUnlockDuration(int minutes) =>
      _update(_settings.copyWith(unlockDurationMinutes: minutes));

  Future<void> setReelsGoal(int reels) =>
      _update(_settings.copyWith(reelsDailyGoal: reels));

  /// Phase 5: reels counter settings.
  Future<void> setReelsMode(ReelsMode mode) =>
      _update(_settings.copyWith(reelsMode: mode));

  Future<void> setSecondsPerReel(int seconds) =>
      _update(_settings.copyWith(secondsPerReel: seconds));

  Future<void> setBrainBubble(bool on) =>
      _update(_settings.copyWith(brainBubble: on));

  Future<void> setReelLimit(int reels) =>
      _update(_settings.copyWith(reelLimit: reels));

  Future<void> setNudgeEvery(int reels) =>
      _update(_settings.copyWith(nudgeEvery: reels));

  /// Adds a schedule, or replaces the one with the same id. Returns `false`
  /// if the maximum number of schedules is already used.
  bool saveSchedule(ReelSchedule schedule) {
    final List<ReelSchedule> next = List<ReelSchedule>.of(_settings.schedules);
    final int i = next.indexWhere((s) => s.id == schedule.id);
    if (i >= 0) {
      next[i] = schedule;
    } else {
      if (next.length >= AppConstants.maxSchedules) return false;
      next.add(schedule);
    }
    _update(_settings.copyWith(schedules: next));
    return true;
  }

  Future<void> removeSchedule(String id) => _update(
        _settings.copyWith(
          schedules: _settings.schedules.where((s) => s.id != id).toList(),
        ),
      );

  Future<void> setReelsApps(List<String> packages) =>
      _update(_settings.copyWith(reelsApps: packages));

  /// Phase 3: turns limit warnings and reminders on or off.
  Future<void> setLimitGuardEnabled(bool enabled) =>
      _update(_settings.copyWith(limitGuardEnabled: enabled));

  Future<void> setFirstWarning(int minutes) =>
      _update(_settings.copyWith(firstWarningMinutes: minutes));

  Future<void> setSecondWarning(int minutes) =>
      _update(_settings.copyWith(secondWarningMinutes: minutes));

  Future<void> completeOnboarding() =>
      _update(_settings.copyWith(onboardingComplete: true));

  /// Shows onboarding again while keeping the saved settings.
  Future<void> replayOnboarding() =>
      _update(_settings.copyWith(onboardingComplete: false));

  /// Wipes everything and returns to a first-launch state.
  Future<void> resetAll() async {
    _settings = const AppSettings();
    notifyListeners();
    await _storage.clear();
  }
}
