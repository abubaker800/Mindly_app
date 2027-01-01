import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/constants/app_constants.dart';
import '../models/task_category.dart';
import '../models/task_session.dart';
import '../services/tasks/step_service.dart';
import 'custom_tasks_provider.dart';
import 'guard_provider.dart';
import 'monitoring_provider.dart';
import 'progress_provider.dart';
import 'settings_provider.dart';

/// Phase 4: completing a task to get temporary access to an app that is
/// past its daily limit.
///
/// How each kind of task is checked:
/// - **Sensor** (steps): the phone's step counter, counting only steps
///   taken after the task started.
/// - **Timer**: real time since the start. If monitored apps were used
///   during the timer, the task does not count.
/// - **Self-reported**: honor system, confirmable after a short wait.
///
/// When done, access is granted through the same mechanism as emergency
/// access, for the user's chosen unlock duration, and coins are awarded.
/// A task started from the Tasks tab (no app to unlock) is a "practice"
/// task: it only earns coins and helps the brain recover.
class UnlockTaskProvider extends ChangeNotifier {
  UnlockTaskProvider({
    required StepService steps,
    required SharedPreferences prefs,
    required GuardProvider guard,
    required MonitoringProvider monitoring,
    required SettingsProvider settings,
    required ProgressProvider progress,
    required CustomTasksProvider customTasks,
    DateTime Function()? clock,
  })  : _steps = steps,
        _progress = progress,
        _customTasks = customTasks,
        _prefs = prefs,
        _guard = guard,
        _monitoring = monitoring,
        _settings = settings,
        _clock = clock ?? DateTime.now {
    _session = TaskSession.decode(_prefs.getString(_key));
    if (_session != null && task == null) {
      // The task no longer exists in the catalogue.
      _session = null;
      _prefs.remove(_key);
    }
    _onSessionChanged();
  }

  static const String _key = 'unlock_task_session';

  final StepService _steps;
  final SharedPreferences _prefs;
  final GuardProvider _guard;
  final MonitoringProvider _monitoring;
  final SettingsProvider _settings;
  final ProgressProvider _progress;
  final CustomTasksProvider _customTasks;
  final DateTime Function() _clock;

  /// What the last completed task earned.
  TaskReward? lastReward;

  TaskSession? _session;
  StreamSubscription<int>? _stepSub;
  Timer? _ticker;
  bool _disposed = false;

  TaskSession? get session => _session;

  TaskItem? get task {
    final TaskSession? s = _session;
    return s == null ? null : _customTasks.taskById(s.taskId)?.$2;
  }

  TaskCategory? get category {
    final TaskSession? s = _session;
    return s == null ? null : _customTasks.taskById(s.taskId)?.$1;
  }

  int get unlockMinutes => _settings.settings.unlockDurationMinutes;

  Duration get elapsed {
    final TaskSession? s = _session;
    if (s == null) return Duration.zero;
    final Duration d = _clock().difference(s.startedAt);
    return d.isNegative ? Duration.zero : d;
  }

  /// What still has to happen before the task is done.
  Duration get timeLeft {
    final TaskItem? t = task;
    if (t == null) return Duration.zero;
    final Duration total = switch (t.verification) {
      TaskVerification.timer => Duration(minutes: t.target),
      TaskVerification.selfReported => const Duration(
          seconds: AppConstants.selfReportedWaitSeconds,
        ),
      TaskVerification.sensor => Duration.zero,
    };
    final Duration left = total - elapsed;
    return left.isNegative ? Duration.zero : left;
  }

  int get stepsDone => _session?.stepsDone ?? 0;

  /// 0.0 to 1.0.
  double get progress {
    final TaskItem? t = task;
    if (t == null) return 0;
    switch (t.verification) {
      case TaskVerification.sensor:
        return t.target <= 0 ? 1 : (stepsDone / t.target).clamp(0.0, 1.0);
      case TaskVerification.timer:
      case TaskVerification.selfReported:
        final int total = t.verification == TaskVerification.timer
            ? t.target * 60
            : AppConstants.selfReportedWaitSeconds;
        return total <= 0 ? 1 : (elapsed.inSeconds / total).clamp(0.0, 1.0);
    }
  }

  /// The requirement is met (self-reported tasks still need the user's "I did it").
  bool get isReady => task != null && progress >= 1.0;

  // ---- starting and stopping --------------------------------------------

  /// Whether the running task unlocks an app (false for practice tasks).
  bool get unlocksApp => _session?.packageName.isNotEmpty ?? false;

  /// Starts [task]. With an empty [packageName] it is a practice task that
  /// only earns coins. Returns null on success or a message.
  Future<String?> start(
    TaskItem task, {
    String packageName = '',
    String appName = '',
  }) async {
    if (task.verification == TaskVerification.sensor) {
      final StepAvailability a = await _steps.availability();
      if (!a.sensor) {
        return 'This phone has no step counter, so step tasks can\'t be '
            'checked. Please choose another task.';
      }
      if (!a.permission && !await _steps.requestPermission()) {
        return 'Mindly needs the "Physical activity" permission to count '
            'your steps. You can allow it in Android Settings, or choose '
            'another task.';
      }
    }

    int? usageBaseline;
    if (task.verification == TaskVerification.timer) {
      await _monitoring.refresh();
      usageBaseline = _monitoring.totalUsedMinutes;
    }

    await _save(
      TaskSession(
        taskId: task.id,
        packageName: packageName,
        appName: appName,
        startedAt: _clock(),
        usageBaseline: usageBaseline,
      ),
    );
    return null;
  }

  Future<void> cancel() => _save(null);

  /// Finishes the task and unlocks the app. Returns null on success, or a
  /// message explaining why the app was not unlocked.
  Future<String?> complete() async {
    final TaskSession? s = _session;
    final TaskItem? t = task;
    if (s == null || t == null) return 'No task is running.';
    if (!isReady) return 'The task isn\'t finished yet.';

    if (t.verification == TaskVerification.timer && s.usageBaseline != null) {
      await _monitoring.refresh();
      final int? now = _monitoring.totalUsedMinutes;
      // A drop means usage reset at midnight; that is not a failure.
      if (now != null &&
          now - s.usageBaseline! > AppConstants.timerUsageToleranceMinutes) {
        await _save(null);
        return 'Your monitored apps were used during the timer, so this '
            'task doesn\'t count. Start it again and stay away from them '
            'until it ends.';
      }
    }

    if (s.packageName.isNotEmpty) {
      final String? error = await _guard.grantTaskAccess(
        s.packageName,
        unlockMinutes,
      );
      if (error != null) return error;
    }
    lastReward = await _progress.recordTask(
      t,
      categoryId: category?.id,
      steps: t.verification == TaskVerification.sensor ? s.stepsDone : 0,
      unlockedApp: s.packageName.isEmpty ? null : s.packageName,
    );
    await _save(null);
    return null;
  }

  // ---- internals ----------------------------------------------------------

  Future<void> _save(TaskSession? next) async {
    _session = next;
    if (next == null) {
      await _prefs.remove(_key);
    } else {
      await _prefs.setString(_key, next.encode());
    }
    _onSessionChanged();
  }

  /// Listens to steps or ticks the clock only while a task is running.
  void _onSessionChanged() {
    final TaskVerification? kind = task?.verification;

    if (kind == TaskVerification.sensor) {
      _stepSub ??= _steps.totalSteps.listen(_onSteps, onError: (_) {});
    } else {
      _stepSub?.cancel();
      _stepSub = null;
    }

    if (kind == TaskVerification.timer ||
        kind == TaskVerification.selfReported) {
      _ticker ??= Timer.periodic(const Duration(seconds: 1), (_) => _notify());
    } else {
      _ticker?.cancel();
      _ticker = null;
    }
    _notify();
  }

  void _onSteps(int total) {
    final TaskSession? s = _session;
    if (s == null || _disposed) return;
    _session = s.withStepReading(total);
    _prefs.setString(_key, _session!.encode());
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _stepSub?.cancel();
    _ticker?.cancel();
    super.dispose();
  }
}
