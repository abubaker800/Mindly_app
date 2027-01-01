import 'dart:async';

import 'package:mindly/services/tasks/step_service.dart';

/// Test double for [StepService]. Only used in tests, never in the app.
class FakeStepService implements StepService {
  FakeStepService({this.sensor = true, this.permission = true, this.grant = true});

  bool sensor;
  bool permission;

  /// What the permission prompt answers.
  bool grant;

  final StreamController<int> _steps = StreamController<int>.broadcast();

  /// Simulates Android reporting a total step count.
  void emit(int total) => _steps.add(total);

  @override
  Future<StepAvailability> availability() async =>
      StepAvailability(sensor: sensor, permission: permission);

  @override
  Future<bool> requestPermission() async {
    permission = grant;
    return grant;
  }

  @override
  Stream<int> get totalSteps => _steps.stream;
}
