import 'package:mindly/models/activity_log.dart';
import 'package:mindly/models/custom_task.dart';
import 'package:mindly/services/storage/mindly_store.dart';

/// [MindlyStore] for widget tests, where real SQLite can't run (fake time).
/// The real one is covered by sqflite_store_test.dart.
class MemoryStore implements MindlyStore {
  MemoryStore({
    this.initialTasks = const <CustomTask>[],
    this.initialLog = ActivityLog.empty,
  });

  @override
  final List<CustomTask> initialTasks;
  @override
  final ActivityLog initialLog;

  late final Map<String, CustomTask> tasks = <String, CustomTask>{
    for (final CustomTask t in initialTasks) t.id: t,
  };
  final Map<int, TaskRecord> records = <int, TaskRecord>{};
  int _nextId = 1;

  @override
  Future<void> saveTask(CustomTask task) async => tasks[task.id] = task;

  @override
  Future<void> deleteTask(String id) async => tasks.remove(id);

  @override
  Future<void> clearTasks() async => tasks.clear();

  @override
  Future<int> addRecord(
    String day,
    TaskRecord record, {
    int goalBonus = 0,
  }) async {
    final int id = _nextId++;
    records[id] = record.withId(id);
    return id;
  }

  @override
  Future<void> setNote(int recordId, String? note) async =>
      records[recordId] = records[recordId]!.withNote(note);

  @override
  Future<void> hideRecord(int recordId) async =>
      records[recordId] = records[recordId]!.asHidden();

  @override
  Future<void> setManualReels(String day, int count) async {}

  @override
  Future<void> clearHistory() async => records.clear();
}
