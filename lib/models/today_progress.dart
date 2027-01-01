import 'brain_mood.dart';

/// Today's numbers for the dashboard. Every value comes from real state:
/// the activity log (tasks, coins), Android usage (reel estimate) or the
/// user's own count (manual reels).
class TodayProgress {
  const TodayProgress({
    this.reelsCount = 0,
    this.reelsIsEstimate = true,
    this.reelsAvailable = true,
    this.tasksCompleted = 0,
    this.streakDays = 0,
    this.coins = 0,
    this.coinsToday = 0,
    this.goalReached = false,
    this.energy = 100,
    this.mood = BrainMood.fresh,
  });

  final int reelsCount;

  /// True when [reelsCount] is an estimate from app time.
  final bool reelsIsEstimate;

  /// False when the estimate can't be made (e.g. no usage access).
  final bool reelsAvailable;

  final int tasksCompleted;
  final int streakDays;

  /// All coins earned so far.
  final int coins;
  final int coinsToday;
  final bool goalReached;

  /// Brain energy, 0-100, after recovery from completed tasks.
  final int energy;
  final BrainMood mood;
}
