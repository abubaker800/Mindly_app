import '../../models/activity_log.dart';
import '../../models/custom_task.dart';

/// Mindly's database: custom tasks and the activity history.
///
/// The app uses `SqfliteStore`; widget tests use an in-memory version.
/// Settings stay in SharedPreferences.
abstract class MindlyStore {
  // Read once at startup, so the first screen already has its data.
  List<CustomTask> get initialTasks;
  ActivityLog get initialLog;

  /// Creates the task, or updates the one with the same id.
  Future<void> saveTask(CustomTask task);
  Future<void> deleteTask(String id);
  Future<void> clearTasks();

  /// Adds a finished task to [day] and returns its history id. [goalBonus] is
  /// saved with it when above 0.
  Future<int> addRecord(String day, TaskRecord record, {int goalBonus = 0});

  /// Saves the note (null removes it).
  Future<void> setNote(int recordId, String? note);

  /// Removes an entry from the visible history and erases its details. Its
  /// coins and date stay, so totals and streaks don't change.
  Future<void> hideRecord(int recordId);

  Future<void> setManualReels(String day, int count);
  Future<void> clearHistory();
}
