import 'package:flutter/material.dart';

import 'activity_log.dart';
import 'task_category.dart';

/// Phase 6: coins, daily goal, streaks and badges. Kept simple on purpose:
/// it rewards you for your own progress, with no leaderboards.
class Rewards {
  const Rewards._();

  /// Coins per task. Verified tasks earn more than self-reported ones.
  static const Map<String, int> taskCoins = <String, int>{
    'walk_500': 10,
    'walk_1000': 20,
    'run_10': 15,
    'workout': 5,
    'study_15': 10,
    'study_20': 15,
    'study_30': 20,
    'read_10min': 10,
    'read_5pages': 5,
    'read_10pages': 5,
    'meditate_5': 10,
    'breathing': 5,
    'mindful_break': 5,
    'drink_water': 2,
    'stretch_5': 3,
    'screen_break': 3,
  };

  /// Custom tasks aren't in [taskCoins]: they earn by type and timer length, in
  /// line with the built-in ones.
  static int coinsFor(TaskItem task) =>
      taskCoins[task.id] ??
      (task.verification == TaskVerification.selfReported
          ? 3
          : switch (task.target) { < 10 => 5, < 20 => 10, < 30 => 15, _ => 20 });

  /// Self-reported tasks earn coins only this many times a day.
  static const int selfReportedCoinCap = 3;

  /// Daily goal: complete this many tasks in a day.
  static const int dailyGoalTasks = 2;
  static const int dailyGoalBonus = 15;

  /// Coins [task] earns now, given what was already done [today].
  static int coinsNow(TaskItem task, DayRecord today) {
    if (task.verification != TaskVerification.selfReported) {
      return coinsFor(task);
    }
    final int selfDone = today.tasks
        .where(
          (t) => t.isSelfReported && t.coins > 0,
        )
        .length;
    return selfDone < selfReportedCoinCap ? coinsFor(task) : 0;
  }

  /// Days in a row with at least one completed task, ending today (or
  /// yesterday, if nothing is done yet today — the streak is still alive).
  static int currentStreak(ActivityLog log, DateTime now) {
    DateTime day = startOfDay(now);
    if (log.dayOf(day).tasks.isEmpty) {
      day = day.subtract(const Duration(days: 1));
    }
    int streak = 0;
    while (log.dayOf(day).tasks.isNotEmpty) {
      streak++;
      day = DateTime(day.year, day.month, day.day - 1);
    }
    return streak;
  }

  /// Longest run of active days in the log.
  static int bestStreak(ActivityLog log) {
    final List<DateTime> active = <DateTime>[
      for (final MapEntry<String, DayRecord> e in log.days.entries)
        if (e.value.tasks.isNotEmpty) DateTime.parse(e.key),
    ]..sort();
    int best = 0;
    int run = 0;
    DateTime? prev;
    for (final DateTime d in active) {
      final bool next =
          prev != null && DateTime(prev.year, prev.month, prev.day + 1) == d;
      run = next ? run + 1 : 1;
      if (run > best) best = run;
      prev = d;
    }
    return best;
  }

  static int totalCoins(ActivityLog log) =>
      log.days.values.fold(0, (sum, d) => sum + d.coins);
}

/// An achievement badge.
class Achievement {
  const Achievement({
    required this.id,
    required this.title,
    required this.description,
    required this.icon,
    required this.earned,
    required this.progress,
  });

  final String id;
  final String title;
  final String description;
  final IconData icon;
  final bool earned;

  /// 0.0 to 1.0, for a progress ring on badges not yet earned.
  final double progress;

  /// Every badge, computed from the activity log.
  static List<Achievement> all(ActivityLog log) {
    final List<TaskRecord> tasks = log.allTasks.toList();
    final int steps = tasks.fold(0, (s, t) => s + t.steps);
    final int mindful = tasks
        .where((t) => t.category?.id == 'mindfulness')
        .length;
    final int study = tasks
        .where((t) => t.category?.id == 'study')
        .length;
    final int goals = log.days.values.where((d) => d.goalReached).length;
    final int best = Rewards.bestStreak(log);
    final int coins = Rewards.totalCoins(log);

    Achievement b(String id, String title, String desc, IconData icon, int have,
            int need) =>
        Achievement(
          id: id,
          title: title,
          description: desc,
          icon: icon,
          earned: have >= need,
          progress: (have / need).clamp(0.0, 1.0),
        );

    return <Achievement>[
      b('first_task', 'First step', 'Complete your first task',
          Icons.flag_rounded, tasks.length, 1),
      b('tasks_10', 'Getting going', 'Complete 10 tasks', Icons.bolt_rounded,
          tasks.length, 10),
      b('tasks_50', 'Habit builder', 'Complete 50 tasks',
          Icons.workspace_premium_rounded, tasks.length, 50),
      b('streak_3', 'On a roll', 'Reach a 3-day streak',
          Icons.local_fire_department_rounded, best, 3),
      b('streak_7', 'Week strong', 'Reach a 7-day streak',
          Icons.whatshot_rounded, best, 7),
      b('steps_5000', 'Walker', 'Walk 5,000 steps in tasks',
          Icons.directions_walk_rounded, steps, 5000),
      b('study_5', 'Focused', 'Finish 5 study sessions',
          Icons.menu_book_rounded, study, 5),
      b('mindful_5', 'Calm mind', 'Finish 5 mindfulness tasks',
          Icons.self_improvement_rounded, mindful, 5),
      b('goal_5', 'Goal getter', 'Reach the daily goal on 5 days',
          Icons.emoji_events_rounded, goals, 5),
      b('coins_200', 'Treasure', 'Earn 200 coins', Icons.savings_rounded, coins,
          200),
    ];
  }
}
