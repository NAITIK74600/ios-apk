import 'dart:async';

import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform;
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart' as ph;

import '../../../core/services/platform_bridge_service.dart';

abstract interface class NativeTrackingGateway {
  Future<Map<String, dynamic>> startService({
    required String employeeId,
    required int intervalSeconds,
    required double accuracyThresholdMeters,
  });

  Future<Map<String, dynamic>> stopService({
    required String reason,
    required String message,
  });

  Future<void> updateInterval(int intervalSeconds);

  Future<Map<String, dynamic>> getTelemetrySnapshot();

  Future<void> clearInterruptionFlag();

  Stream<Map<String, dynamic>> watchEvents();

  Future<bool> requestNotificationPermission();

  Future<bool> openBatteryOptimizationSettings();
}

class MethodChannelNativeTrackingGateway implements NativeTrackingGateway {
  const MethodChannelNativeTrackingGateway({
    MethodChannel? methodChannel,
    EventChannel? eventChannel,
  })  : _methodChannel = methodChannel ??
            const MethodChannel('com.edufyi.hr_gps_companion/background_tracking'),
        _eventChannel = eventChannel ??
            const EventChannel(
              'com.edufyi.hr_gps_companion/background_tracking_events',
            );

  final MethodChannel _methodChannel;
  final EventChannel _eventChannel;

  @override
  Future<Map<String, dynamic>> startService({
    required String employeeId,
    required int intervalSeconds,
    required double accuracyThresholdMeters,
  }) async {
    try {
      final result = await _methodChannel.invokeMapMethod<String, dynamic>(
        'startTrackingService',
        <String, dynamic>{
          'employeeId': employeeId,
          'intervalSeconds': intervalSeconds,
          'accuracyThresholdMeters': accuracyThresholdMeters,
        },
      );
      return result ?? const <String, dynamic>{};
    } on MissingPluginException {
      return const <String, dynamic>{};
    }
  }

  @override
  Future<Map<String, dynamic>> stopService({
    required String reason,
    required String message,
  }) async {
    try {
      final result = await _methodChannel.invokeMapMethod<String, dynamic>(
        'stopTrackingService',
        <String, dynamic>{
          'reason': reason,
          'message': message,
        },
      );
      return result ?? const <String, dynamic>{};
    } on MissingPluginException {
      return const <String, dynamic>{};
    }
  }

  @override
  Future<void> updateInterval(int intervalSeconds) async {
    try {
      await _methodChannel.invokeMethod<void>(
        'updateTrackingInterval',
        <String, dynamic>{'intervalSeconds': intervalSeconds},
      );
    } on MissingPluginException {
      // No-op in non-Android test hosts.
    }
  }

  @override
  Future<Map<String, dynamic>> getTelemetrySnapshot() async {
    try {
      final result = await _methodChannel.invokeMapMethod<String, dynamic>(
        'getTrackingSnapshot',
      );
      return result ?? const <String, dynamic>{};
    } on MissingPluginException {
      return const <String, dynamic>{};
    }
  }

  @override
  Future<void> clearInterruptionFlag() async {
    try {
      await _methodChannel.invokeMethod<void>('clearInterruptionFlag');
    } on MissingPluginException {
      // No-op in non-Android test hosts.
    }
  }

  @override
  Stream<Map<String, dynamic>> watchEvents() {
    return _eventChannel.receiveBroadcastStream().map((dynamic event) {
      if (event is Map) {
        return event.map(
          (dynamic k, dynamic v) => MapEntry<String, dynamic>(k.toString(), v),
        );
      }
      return const <String, dynamic>{};
    });
  }

  @override
  Future<bool> requestNotificationPermission() async {
    try {
      if (defaultTargetPlatform == TargetPlatform.iOS) {
        return await const PlatformBridgeService()
            .requestNotificationPermission();
      }
      final status = await ph.Permission.notification.status;
      if (status.isGranted) {
        return true;
      }
      final updated = await ph.Permission.notification.request();
      return updated.isGranted;
    } on MissingPluginException {
      return true;
    }
  }

  @override
  Future<bool> openBatteryOptimizationSettings() async {
    try {
      final result = await _methodChannel.invokeMethod<bool>(
        'openBatteryOptimizationSettings',
      );
      return result == true;
    } on MissingPluginException {
      return false;
    }
  }
}
