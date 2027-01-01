import 'dart:async';

import 'package:flutter/services.dart';

/// Whether this phone can count steps for unlock tasks.
class StepAvailability {
  const StepAvailability({required this.sensor, required this.permission});

  static const StepAvailability unsupported = StepAvailability(
    sensor: false,
    permission: false,
  );

  /// The phone has a hardware step counter.
  final bool sensor;

  /// "Physical activity" permission is granted (Android 10+).
  final bool permission;
}

/// Step counting for "Walk 500 steps" tasks (Phase 4).
abstract class StepService {
  Future<StepAvailability> availability();

  /// Shows Android's "Physical activity" prompt. Returns true if allowed.
  Future<bool> requestPermission();

  /// Total steps since the phone was last restarted, as Android reports them.
  Stream<int> get totalSteps;
}

/// Talks to `StepCounter.kt`.
class AndroidStepService implements StepService {
  static const MethodChannel _methods = MethodChannel('com.mindly/steps');
  static const EventChannel _events = EventChannel('com.mindly/steps/events');

  @override
  Future<StepAvailability> availability() async {
    try {
      final Map<Object?, Object?>? raw =
          await _methods.invokeMethod<Map<Object?, Object?>>('status');
      if (raw == null) return StepAvailability.unsupported;
      return StepAvailability(
        sensor: raw['sensor'] == true,
        permission: raw['permission'] == true,
      );
    } on MissingPluginException {
      return StepAvailability.unsupported;
    } on PlatformException {
      return StepAvailability.unsupported;
    }
  }

  @override
  Future<bool> requestPermission() async {
    try {
      return await _methods.invokeMethod<bool>('requestPermission') ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  @override
  Stream<int> get totalSteps => _events
      .receiveBroadcastStream()
      .where((Object? v) => v is num)
      .map((Object? v) => (v! as num).toInt());
}
