/// App-wide constants and defaults.
class AppConstants {
  const AppConstants._();

  static const String appName = 'Mindly';
  static const String tagline = 'Take Control. Feel Alive.';
  static const String versionLabel = 'Version 1.0.0';

  // Defaults used on first launch.
  static const int defaultDailyLimitMinutes = 60;
  static const int defaultUnlockDurationMinutes = 15;
  static const int defaultReelsDailyGoal = 30;

  // Quick-pick presets shown in the limit pickers.
  static const List<int> dailyLimitPresets = [30, 60, 90, 120];
  static const List<int> unlockDurationPresets = [5, 10, 15, 20];
  static const List<int> reelsGoalPresets = [20, 30, 50];

  // Per-app limits (Phase 2).
  static const int defaultAppLimitMinutes = 30;
  static const List<int> appLimitPresets = [15, 30, 45, 60];
  static const int minAppLimitMinutes = 1;
  static const int maxAppLimitMinutes = 720;

  // Limit warnings and reminders (Phase 3).
  /// Minutes before the limit for the first warning (30m limit + 5 = at 25m).
  static const int defaultFirstWarningMinutes = 5;

  /// Minutes before the limit for the second warning; 0 means off.
  static const int defaultSecondWarningMinutes = 2;
  static const List<int> firstWarningOptions = [10, 5, 3];
  static const List<int> secondWarningOptions = [0, 2, 1];

  /// Emergency access: always available so the user keeps control.
  static const int emergencyAccessMinutes = 5;
  static const int emergencyAccessPerDay = 3;

  // Reels counter (Phase 5).
  /// Average seconds spent per reel, used for the estimate.
  static const int defaultSecondsPerReel = 20;
  static const List<int> secondsPerReelOptions = [10, 15, 20, 30, 45];

  // Reel limit and nudges. 0 = off.
  static const List<int> reelLimitOptions = [0, 30, 50, 100, 150, 200, 300];
  static const List<int> nudgeEveryOptions = [0, 20, 50, 100];
  static const int maxSchedules = 6;

  // Unlock tasks (Phase 4).
  /// Self-reported tasks can be confirmed only after this many seconds.
  static const int selfReportedWaitSeconds = 60;

  /// Monitored-app minutes allowed during a timer task (usage is counted in
  /// whole minutes, so 1 absorbs rounding). More than this fails the task.
  static const int timerUsageToleranceMinutes = 1;

  // Allowed ranges for custom values.
  static const int minDailyLimitMinutes = 5;
  static const int maxDailyLimitMinutes = 720;
  static const int minUnlockMinutes = 1;
  static const int maxUnlockMinutes = 120;
  static const int minReelsGoal = 5;
  static const int maxReelsGoal = 500;
}
