import 'package:flutter/foundation.dart';

import '../models/custom_task.dart';
import '../models/task_category.dart';
import '../services/storage/mindly_store.dart';

/// The user's own tasks: create, read, update and delete.
class CustomTasksProvider extends ChangeNotifier {
  CustomTasksProvider(this._store)
      : _tasks = List<CustomTask>.of(_store.initialTasks);

  /// Keeps the task pickers a sensible length.
  static const int maxTasks = 20;

  final MindlyStore _store;
  List<CustomTask> _tasks;

  List<CustomTask> get tasks => List<CustomTask>.unmodifiable(_tasks);

  bool get isFull => _tasks.length >= maxTasks;

  /// Finds a task by id among the user's own and the built-in ones.
  (TaskCategory, TaskItem)? taskById(String id) {
    for (final CustomTask t in _tasks) {
      if (t.id == id) return (t.category, t.toItem());
    }
    return TaskCatalog.taskById(id);
  }

  /// Every task the user can pick: their own first, then the built-in ones in
  /// [categoryIds] (at most [perCategory] each).
  List<(TaskCategory, TaskItem)> options(
    List<String> categoryIds, {
    int? perCategory,
  }) =>
      <(TaskCategory, TaskItem)>[
        for (final CustomTask t in _tasks) (t.category, t.toItem()),
        for (final String id in categoryIds)
          if (TaskCatalog.byId(id) case final TaskCategory c)
            for (final TaskItem t in c.tasks.take(perCategory ?? c.tasks.length))
              (c, t),
      ];

  /// Creates [task], or updates the one with the same id.
  Future<void> save(CustomTask task) async {
    await _store.saveTask(task);
    final int i = _tasks.indexWhere((t) => t.id == task.id);
    _tasks = <CustomTask>[..._tasks];
    i >= 0 ? _tasks[i] = task : _tasks.add(task);
    notifyListeners();
  }

  Future<void> delete(String id) async {
    await _store.deleteTask(id);
    _tasks = _tasks.where((t) => t.id != id).toList();
    notifyListeners();
  }

  Future<void> reset() async {
    await _store.clearTasks();
    _tasks = <CustomTask>[];
    notifyListeners();
  }
}
