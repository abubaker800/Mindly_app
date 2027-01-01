import 'dart:convert';

/// An unlock task the user has started for one app (Phase 4).
///
/// Saved locally, so a walk or a timer survives leaving Mindly or Android
/// closing it in the background.
class TaskSession {
  const TaskSession({
    required this.taskId,
    required this.packageName,
    required this.appName,
    required this.startedAt,
    this.stepBaseline,
    this.lastStepTotal,
    this.stepsCarried = 0,
    this.usageBaseline,
  });

  final String taskId;
  final String packageName;
  final String appName;
  final DateTime startedAt;

  /// Android's total step count when counting started (null until the first
  /// reading arrives). Only steps after this count.
  final int? stepBaseline;
  final int? lastStepTotal;

  /// Steps kept from before a phone restart (the counter restarts at 0).
  final int stepsCarried;

  /// Minutes used in monitored apps when a timer task started. If it grows
  /// during the timer, the task doesn't count.
  final int? usageBaseline;

  int get stepsDone {
    final int? base = stepBaseline;
    final int? last = lastStepTotal;
    if (base == null || last == null) return stepsCarried;
    return stepsCarried + (last - base).clamp(0, 1 << 30);
  }

  /// Applies a new total-steps reading from Android.
  TaskSession withStepReading(int total) {
    final int? base = stepBaseline;
    final int? last = lastStepTotal;
    if (base == null || last == null) {
      return _copy(stepBaseline: total, lastStepTotal: total);
    }
    if (total < last) {
      // The phone restarted and its counter began again from 0.
      return _copy(
        stepsCarried: stepsDone,
        stepBaseline: total,
        lastStepTotal: total,
      );
    }
    return _copy(lastStepTotal: total);
  }

  TaskSession _copy(
      {int? stepBaseline, int? lastStepTotal, int? stepsCarried}) {
    return TaskSession(
      taskId: taskId,
      packageName: packageName,
      appName: appName,
      startedAt: startedAt,
      stepBaseline: stepBaseline ?? this.stepBaseline,
      lastStepTotal: lastStepTotal ?? this.lastStepTotal,
      stepsCarried: stepsCarried ?? this.stepsCarried,
      usageBaseline: usageBaseline,
    );
  }

  String encode() => jsonEncode(<String, Object?>{
        'task': taskId,
        'pkg': packageName,
        'name': appName,
        'start': startedAt.millisecondsSinceEpoch,
        'base': stepBaseline,
        'last': lastStepTotal,
        'carried': stepsCarried,
        'usage': usageBaseline,
      });

  static TaskSession? decode(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      final Object? o = jsonDecode(raw);
      if (o is! Map) return null;
      final Object? task = o['task'];
      final Object? pkg = o['pkg'];
      final Object? start = o['start'];
      if (task is! String || pkg is! String || start is! num) return null;
      int? opt(String key) {
        final Object? v = o[key];
        return v is num ? v.toInt() : null;
      }

      final Object? name = o['name'];
      return TaskSession(
        taskId: task,
        packageName: pkg,
        appName: name is String ? name : pkg,
        startedAt: DateTime.fromMillisecondsSinceEpoch(start.toInt()),
        stepBaseline: opt('base'),
        lastStepTotal: opt('last'),
        stepsCarried: opt('carried') ?? 0,
        usageBaseline: opt('usage'),
      );
    } catch (_) {
      return null;
    }
  }
}
