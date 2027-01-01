/// The four moods of the Mindly brain mascot.
enum BrainMood { fresh, normal, tired, exhausted }

extension BrainMoodInfo on BrainMood {
  String get label => switch (this) {
        BrainMood.fresh => 'Fresh',
        BrainMood.normal => 'Normal',
        BrainMood.tired => 'Tired',
        BrainMood.exhausted => 'Exhausted',
      };

  String get message => switch (this) {
        BrainMood.fresh => 'Feeling fresh and focused. Keep it up!',
        BrainMood.normal => 'Doing fine. A short break would help.',
        BrainMood.tired => 'Getting tired. Time for something different?',
        BrainMood.exhausted => 'Worn out. Put the phone down and recharge.',
      };
}

/// Reel thresholds for each mood. Starting values from the brief; kept in
/// one object so they can become user settings later.
class BrainThresholds {
  const BrainThresholds({
    this.freshMax = 10,
    this.normalMax = 30,
    this.tiredMax = 50,
  });

  final int freshMax;
  final int normalMax;
  final int tiredMax;
}

/// Maps today's reel count to a mood, with recovery from completed tasks.
///
/// 0-10 fresh, 11-30 normal, 31-50 tired, 51+ exhausted. Each completed task
/// gives back [recoveryPerTask] reels' worth of energy, so the brain
/// recovers when you do something productive.
class BrainMoodLogic {
  const BrainMoodLogic._();

  static const int freshMax = 10;
  static const int normalMax = 30;
  static const int tiredMax = 50;

  /// Reels' worth of energy one completed task restores.
  static const int recoveryPerTask = 10;

  static BrainMood fromReels(
    int reels, {
    BrainThresholds thresholds = const BrainThresholds(),
  }) {
    if (reels <= thresholds.freshMax) return BrainMood.fresh;
    if (reels <= thresholds.normalMax) return BrainMood.normal;
    if (reels <= thresholds.tiredMax) return BrainMood.tired;
    return BrainMood.exhausted;
  }

  /// Reels after recovery from today's completed tasks.
  static int effectiveReels(int reels, int tasksDone) {
    final int v = reels - tasksDone * recoveryPerTask;
    return v < 0 ? 0 : v;
  }

  /// Brain energy, 0-100. Full at 0 effective reels, empty past exhausted.
  static int energy(
    int effectiveReels, {
    BrainThresholds thresholds = const BrainThresholds(),
  }) {
    final int empty = thresholds.tiredMax + 10;
    final double e = 1 - effectiveReels / empty;
    return (e.clamp(0.0, 1.0) * 100).round();
  }
}
