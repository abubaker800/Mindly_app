import 'task_category.dart';

/// A task the user made. Stored in the `custom_tasks` table.
class CustomTask {
  const CustomTask({
    required this.id,
    required this.title,
    required this.categoryId,
    required this.createdAt,
    this.minutes,
  });

  /// Every id starts with this, so it can never clash with a built-in task.
  static const String idPrefix = 'custom_';
  static const int maxTitleLength = 40;
  static const int minMinutes = 5;
  static const int maxMinutes = 180;

  final String id;
  final String title;
  final String categoryId;
  final DateTime createdAt;

  /// Length of the timer, or null for a task the user confirms themselves.
  final int? minutes;

  TaskCategory get category =>
      TaskCatalog.byId(categoryId) ?? TaskCatalog.categories.first;

  /// The same task in the form the rest of the app runs.
  TaskItem toItem() => minutes == null
      ? TaskItem(id, title, TaskVerification.selfReported)
      : TaskItem(id, title, TaskVerification.timer, minutes!);

  Map<String, Object?> toRow() => <String, Object?>{
        'id': id,
        'title': title,
        'category_id': categoryId,
        'minutes': minutes,
        'created_at': createdAt.millisecondsSinceEpoch,
      };

  static CustomTask fromRow(Map<String, Object?> row) => CustomTask(
        id: row['id']! as String,
        title: row['title']! as String,
        categoryId: row['category_id']! as String,
        minutes: row['minutes'] as int?,
        createdAt:
            DateTime.fromMillisecondsSinceEpoch(row['created_at']! as int),
      );
}
