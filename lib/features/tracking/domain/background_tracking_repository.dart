import 'tracking_authorization.dart';

abstract interface class BackgroundTrackingRepository {
  Future<TrackingAuthorizationResult> checkBackendAuthorization();

  Future<TrackingAuthorizationResult> startBackendTrackingSession({
    required String trackingSessionId,
    required int intervalSeconds,
    required double accuracyThresholdMeters,
  });

  Future<void> stopBackendTrackingSession({
    required String trackingSessionId,
    required String reason,
  });

  Future<Map<String, dynamic>> startNativeForegroundService({
    required String employeeId,
    required int intervalSeconds,
    required double accuracyThresholdMeters,
  });

  Future<Map<String, dynamic>> stopNativeForegroundService({
    required String reason,
    required String message,
  });

  Future<void> updateNativeServiceInterval(int intervalSeconds);

  Future<Map<String, dynamic>> readNativeTelemetrySnapshot();

  Future<void> clearNativeInterruptionFlag();

  Stream<Map<String, dynamic>> watchNativeTrackingEvents();

  Future<bool> requestNotificationPermission();

  Future<bool> openBatteryOptimizationSettings();
}
