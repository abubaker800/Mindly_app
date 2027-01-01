import 'dart:async';

import 'package:flutter/services.dart';

import '../../models/guard_status.dart';
import 'guard_service.dart';

/// Talks to `GuardChannel.kt` over the `com.mindly/guard` platform channel.
class AndroidGuardService implements GuardService {
  AndroidGuardService() {
    _channel.setMethodCallHandler(_onNativeCall);
  }

  static const MethodChannel _channel = MethodChannel('com.mindly/guard');

  final StreamController<RestrictionRequest> _requests =
      StreamController<RestrictionRequest>.broadcast();

  Future<dynamic> _onNativeCall(MethodCall call) async {
    if (call.method == 'onRestriction') {
      final RestrictionRequest? request = RestrictionRequest.fromMap(
        call.arguments,
      );
      if (request != null) _requests.add(request);
    }
    return null;
  }

  @override
  Stream<RestrictionRequest> get restrictionRequests => _requests.stream;

  Future<GuardStatus> _statusCall(
    String method, [
    Map<String, Object?>? args,
  ]) async {
    try {
      final Map<Object?, Object?>? raw =
          await _channel.invokeMethod<Map<Object?, Object?>>(method, args);
      return raw == null ? GuardStatus.unsupported : GuardStatus.fromMap(raw);
    } on MissingPluginException {
      return GuardStatus.unsupported;
    }
  }

  Future<bool> _boolCall(String method, [Map<String, Object?>? args]) async {
    try {
      return await _channel.invokeMethod<bool>(method, args) ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  @override
  Future<GuardStatus> getStatus() async {
    try {
      return await _statusCall('getStatus');
    } on PlatformException {
      return GuardStatus.unsupported;
    }
  }

  @override
  Future<bool> requestNotificationPermission() =>
      _boolCall('requestNotificationPermission');

  @override
  Future<bool> openNotificationSettings() =>
      _boolCall('openNotificationSettings');

  @override
  Future<bool> openOverlaySettings() => _boolCall('openOverlaySettings');

  @override
  Future<bool> openBatterySettings() => _boolCall('openBatterySettings');

  @override
  Future<GuardStatus> syncConfig(GuardConfig config) async {
    try {
      return await _statusCall('syncConfig', <String, Object?>{
        'config': config.encode(),
      });
    } on PlatformException {
      return GuardStatus.unsupported;
    }
  }

  @override
  Future<GuardStatus> grantEmergencyAccess(String packageName) async {
    try {
      return await _statusCall('grantAccess', <String, Object?>{
        'packageName': packageName,
        'kind': 'emergency',
      });
    } on PlatformException catch (e) {
      throw GuardException(
        e.code,
        e.message ?? 'Could not grant access right now.',
      );
    }
  }

  @override
  Future<GuardStatus> grantTaskAccess(String packageName, int minutes) async {
    try {
      return await _statusCall('grantAccess', <String, Object?>{
        'packageName': packageName,
        'kind': 'task',
        'minutes': minutes,
      });
    } on PlatformException catch (e) {
      throw GuardException(
        e.code,
        e.message ?? 'Could not grant access right now.',
      );
    }
  }

  @override
  Future<bool> goHome() => _boolCall('goHome');

  @override
  Future<bool> openApp(String packageName) =>
      _boolCall('openApp', <String, Object?>{'packageName': packageName});

  @override
  Future<RestrictionRequest?> consumePendingRestriction() async {
    try {
      final Object? raw = await _channel.invokeMethod<Object?>(
        'consumePendingRestriction',
      );
      return RestrictionRequest.fromMap(raw);
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }
}
