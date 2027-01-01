import '../core/constants/app_constants.dart';
import 'reel_schedule.dart';
import 'reels.dart';

/// All user-configurable settings that are persisted locally.
class AppSettings {
  const AppSettings({
    this.onboardingComplete = false,
    this.userName = '',
    this.selectedCategoryIds = const <String>[],
    this.dailyLimitMinutes = AppConstants.defaultDailyLimitMinutes,
    this.unlockDurationMinutes = AppConstants.defaultUnlockDurationMinutes,
    this.reelsDailyGoal = AppConstants.defaultReelsDailyGoal,
    this.limitGuardEnabled = false,
    this.firstWarningMinutes = AppConstants.defaultFirstWarningMinutes,
    this.secondWarningMinutes = AppConstants.defaultSecondWarningMinutes,
    this.reelsMode = ReelsMode.estimated,
    this.secondsPerReel = AppConstants.defaultSecondsPerReel,
    this.reelsApps,
    this.brainBubble = true,
    this.reelLimit = 0,
    this.nudgeEvery = 0,
    this.schedules = const <ReelSchedule>[],
  });

  final bool onboardingComplete;
  final String userName;
  final List<String> selectedCategoryIds;
  final int dailyLimitMinutes;
  final int unlockDurationMinutes;
  final int reelsDailyGoal;

  /// Phase 3: warnings, limit-reached notice and the "time is over" screen.
  /// Off until the user turns it on (and grants what it needs).
  final bool limitGuardEnabled;

  /// Minutes before an app's limit for the first warning.
  final int firstWarningMinutes;

  /// Minutes before an app's limit for the second warning (0 = off).
  final int secondWarningMinutes;

  /// Phase 5: how reels are counted.
  final ReelsMode reelsMode;

  /// Average seconds per reel, for the estimate.
  final int secondsPerReel;

  /// Packages counted as short-video apps. Null means "monitored apps that
  /// are known short-video apps".
  final List<String>? reelsApps;

  /// Show the floating brain over the chosen apps (scroll counter mode).
  final bool brainBubble;

  /// Full-screen message after this many scrolls a day (0 = off).
  final int reelLimit;

  /// The brain shows a short message every this many scrolls (0 = off).
  final int nudgeEvery;

  /// Time windows with their own (stricter) reel limit.
  final List<ReelSchedule> schedules;

  /// Short-video packages actually used for the estimate.
  Set<String> reelsPackages(Iterable<String> monitored) {
    final List<String>? chosen = reelsApps;
    if (chosen != null) return chosen.toSet();
    return monitored.where(ShortVideoApps.known.contains).toSet();
  }

  /// Warning thresholds, largest first, without "off" entries.
  List<int> get warningMinutes {
    final List<int> list = <int>[
      if (firstWarningMinutes > 0) firstWarningMinutes,
      if (secondWarningMinutes > 0 &&
          secondWarningMinutes != firstWarningMinutes)
        secondWarningMinutes,
    ]..sort((a, b) => b.compareTo(a));
    return list;
  }

  AppSettings copyWith({
    bool? onboardingComplete,
    String? userName,
    List<String>? selectedCategoryIds,
    int? dailyLimitMinutes,
    int? unlockDurationMinutes,
    int? reelsDailyGoal,
    bool? limitGuardEnabled,
    int? firstWarningMinutes,
    int? secondWarningMinutes,
    ReelsMode? reelsMode,
    int? secondsPerReel,
    List<String>? reelsApps,
    bool? brainBubble,
    int? reelLimit,
    int? nudgeEvery,
    List<ReelSchedule>? schedules,
  }) {
    return AppSettings(
      onboardingComplete: onboardingComplete ?? this.onboardingComplete,
      userName: userName ?? this.userName,
      selectedCategoryIds: selectedCategoryIds ?? this.selectedCategoryIds,
      dailyLimitMinutes: dailyLimitMinutes ?? this.dailyLimitMinutes,
      unlockDurationMinutes:
          unlockDurationMinutes ?? this.unlockDurationMinutes,
      reelsDailyGoal: reelsDailyGoal ?? this.reelsDailyGoal,
      limitGuardEnabled: limitGuardEnabled ?? this.limitGuardEnabled,
      firstWarningMinutes: firstWarningMinutes ?? this.firstWarningMinutes,
      secondWarningMinutes: secondWarningMinutes ?? this.secondWarningMinutes,
      reelsMode: reelsMode ?? this.reelsMode,
      secondsPerReel: secondsPerReel ?? this.secondsPerReel,
      reelsApps: reelsApps ?? this.reelsApps,
      brainBubble: brainBubble ?? this.brainBubble,
      reelLimit: reelLimit ?? this.reelLimit,
      nudgeEvery: nudgeEvery ?? this.nudgeEvery,
      schedules: schedules ?? this.schedules,
    );
  }
}
