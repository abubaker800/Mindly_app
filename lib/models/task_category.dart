import 'package:flutter/material.dart';

/// How a task is checked before it unlocks an app (Phase 4).
enum TaskVerification { sensor, timer, selfReported }

extension TaskVerificationInfo on TaskVerification {
  String get label => switch (this) {
        TaskVerification.sensor => 'Sensor-verified',
        TaskVerification.timer => 'Timer-verified',
        TaskVerification.selfReported => 'Self-reported',
      };

  bool get isVerified => this != TaskVerification.selfReported;
}

class TaskItem {
  const TaskItem(this.id, this.title, this.verification, [this.target = 0]);

  final String id;
  final String title;
  final TaskVerification verification;

  /// Steps for sensor tasks, minutes for timer tasks, unused otherwise.
  final int target;

  /// Short description of what counts as done.
  String get goalLabel => switch (verification) {
        TaskVerification.sensor => '$target steps, counted by your phone',
        TaskVerification.timer => '$target min timer',
        TaskVerification.selfReported => 'You confirm when done',
      };
}

class TaskCategory {
  const TaskCategory({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.tasks,
  });

  final String id;
  final String title;
  final String subtitle;
  final IconData icon;
  final List<TaskItem> tasks;
}

/// The built-in catalogue of unlock tasks.
class TaskCatalog {
  const TaskCatalog._();

  static const List<TaskCategory> categories = [
    TaskCategory(
      id: 'fitness',
      title: 'Fitness',
      subtitle: 'Get moving before you scroll',
      icon: Icons.directions_walk_rounded,
      tasks: [
        TaskItem('walk_500', 'Walk 500 steps', TaskVerification.sensor, 500),
        TaskItem(
            'walk_1000', 'Walk 1,000 steps', TaskVerification.sensor, 1000),
        TaskItem('run_10', 'Run for 10 minutes', TaskVerification.timer, 10),
        TaskItem(
          'workout',
          'Complete a short workout',
          TaskVerification.selfReported,
        ),
      ],
    ),
    TaskCategory(
      id: 'study',
      title: 'Study',
      subtitle: 'Focus first, scroll later',
      icon: Icons.menu_book_rounded,
      tasks: [
        TaskItem(
            'study_15', 'Study for 15 minutes', TaskVerification.timer, 15),
        TaskItem(
            'study_20', 'Study for 20 minutes', TaskVerification.timer, 20),
        TaskItem(
            'study_30', 'Study for 30 minutes', TaskVerification.timer, 30),
      ],
    ),
    TaskCategory(
      id: 'reading',
      title: 'Reading',
      subtitle: 'A few pages before the feed',
      icon: Icons.auto_stories_rounded,
      tasks: [
        TaskItem(
            'read_10min', 'Read for 10 minutes', TaskVerification.timer, 10),
        TaskItem('read_5pages', 'Read 5 pages', TaskVerification.selfReported),
        TaskItem(
          'read_10pages',
          'Read 10 pages',
          TaskVerification.selfReported,
        ),
      ],
    ),
    TaskCategory(
      id: 'mindfulness',
      title: 'Mindfulness',
      subtitle: 'Calm your mind',
      icon: Icons.self_improvement_rounded,
      tasks: [
        TaskItem(
          'meditate_5',
          'Meditate for 5 minutes',
          TaskVerification.timer,
          5,
        ),
        TaskItem(
          'breathing',
          'Complete a breathing exercise',
          TaskVerification.timer,
          2,
        ),
        TaskItem(
          'mindful_break',
          'Take a short mindful break',
          TaskVerification.timer,
          3,
        ),
      ],
    ),
    TaskCategory(
      id: 'healthy_habits',
      title: 'Healthy habits',
      subtitle: 'Small things that add up',
      icon: Icons.water_drop_rounded,
      tasks: [
        TaskItem('drink_water', 'Drink water', TaskVerification.selfReported),
        TaskItem(
          'stretch_5',
          'Stretch for 5 minutes',
          TaskVerification.selfReported,
        ),
        TaskItem(
          'screen_break',
          'Take a break from the screen',
          TaskVerification.selfReported,
        ),
      ],
    ),
  ];

  static bool isKnown(String id) => categories.any((c) => c.id == id);

  /// Finds a task by id in any category.
  static (TaskCategory, TaskItem)? taskById(String id) {
    for (final c in categories) {
      for (final t in c.tasks) {
        if (t.id == id) return (c, t);
      }
    }
    return null;
  }

  static TaskCategory? byId(String id) {
    for (final c in categories) {
      if (c.id == id) return c;
    }
    return null;
  }
}
