import '../../../core/config/app_config.dart';
import '../../location/domain/location_reading.dart';
import 'tracking_authorization.dart';

enum BackgroundTrackingLifecycle {
  idle,
  authorizing,
  active,
  pausedGpsDisabled,
  pausedNetworkOffline,
  stoppedByPolicy,
  error,
}

enum TrackingStopReason {
  none,
  manualStop,
  punchedOut,
  sessionRevoked,
  explicitLogout,
  permissionRevoked,
  notAuthorized,
  osProcessInterrupted,
}

class TrackingHealthMetrics {
  const TrackingHealthMetrics({
    this.isServiceRunning = false,
    this.startedAt,
    this.lastHeartbeatAt,
    this.lastSuccessfulLocationAt,
    this.lastAuthorizationCheckAt,
    this.lastFixReading,
    this.lastVerifiedFixReading,
    this.totalFixesReceived = 0,
    this.rejectedFixesCount = 0,
    this.hasForegroundPermission = false,
    this.hasBackgroundPermission = false,
    this.hasNotificationPermission = true,
    this.isGpsEnabled = false,
    this.isIgnoringBatteryOptimizations = true,
    this.isBatterySaverEnabled = false,
    this.isNetworkConnected = true,
    this.wasInterruptedUnexpectedly = false,
    this.interruptionReason = '',
  });

  final bool isServiceRunning;
  final DateTime? startedAt;
  final DateTime? lastHeartbeatAt;
  final DateTime? lastSuccessfulLocationAt;
  final DateTime? lastAuthorizationCheckAt;
  final LocationReading? lastFixReading;
  final LocationReading? lastVerifiedFixReading;
  final int totalFixesReceived;
  final int rejectedFixesCount;
  final bool hasForegroundPermission;
  final bool hasBackgroundPermission;
  final bool hasNotificationPermission;
  final bool isGpsEnabled;
  final bool isIgnoringBatteryOptimizations;
  final bool isBatterySaverEnabled;
  final bool isNetworkConnected;
  final bool wasInterruptedUnexpectedly;
  final String interruptionReason;

  bool get needsBatteryOptimizationAttention =>
      !isIgnoringBatteryOptimizations || isBatterySaverEnabled;

  double? get lastAccuracyMeters =>
      (lastFixReading ?? lastVerifiedFixReading)?.accuracyMeters;

  TrackingHealthMetrics copyWith({
    bool? isServiceRunning,
    DateTime? startedAt,
    DateTime? lastHeartbeatAt,
    DateTime? lastSuccessfulLocationAt,
    DateTime? lastAuthorizationCheckAt,
    LocationReading? lastFixReading,
    LocationReading? lastVerifiedFixReading,
    int? totalFixesReceived,
    int? rejectedFixesCount,
    bool? hasForegroundPermission,
    bool? hasBackgroundPermission,
    bool? hasNotificationPermission,
    bool? isGpsEnabled,
    bool? isIgnoringBatteryOptimizations,
    bool? isBatterySaverEnabled,
    bool? isNetworkConnected,
    bool? wasInterruptedUnexpectedly,
    String? interruptionReason,
  }) {
    return TrackingHealthMetrics(
      isServiceRunning: isServiceRunning ?? this.isServiceRunning,
      startedAt: startedAt ?? this.startedAt,
      lastHeartbeatAt: lastHeartbeatAt ?? this.lastHeartbeatAt,
      lastSuccessfulLocationAt:
          lastSuccessfulLocationAt ?? this.lastSuccessfulLocationAt,
      lastAuthorizationCheckAt:
          lastAuthorizationCheckAt ?? this.lastAuthorizationCheckAt,
      lastFixReading: lastFixReading ?? this.lastFixReading,
      lastVerifiedFixReading:
          lastVerifiedFixReading ?? this.lastVerifiedFixReading,
      totalFixesReceived: totalFixesReceived ?? this.totalFixesReceived,
      rejectedFixesCount: rejectedFixesCount ?? this.rejectedFixesCount,
      hasForegroundPermission:
          hasForegroundPermission ?? this.hasForegroundPermission,
      hasBackgroundPermission:
          hasBackgroundPermission ?? this.hasBackgroundPermission,
      hasNotificationPermission:
          hasNotificationPermission ?? this.hasNotificationPermission,
      isGpsEnabled: isGpsEnabled ?? this.isGpsEnabled,
      isIgnoringBatteryOptimizations:
          isIgnoringBatteryOptimizations ?? this.isIgnoringBatteryOptimizations,
      isBatterySaverEnabled:
          isBatterySaverEnabled ?? this.isBatterySaverEnabled,
      isNetworkConnected: isNetworkConnected ?? this.isNetworkConnected,
      wasInterruptedUnexpectedly:
          wasInterruptedUnexpectedly ?? this.wasInterruptedUnexpectedly,
      interruptionReason: interruptionReason ?? this.interruptionReason,
    );
  }
}

class BackgroundTrackingSnapshot {
  const BackgroundTrackingSnapshot({
    this.lifecycle = BackgroundTrackingLifecycle.idle,
    this.stopReason = TrackingStopReason.none,
    this.statusMessage =
        'Background GPS service is idle. Tracking activates only with an authorized active attendance shift.',
    this.trackingSessionId,
    this.intervalSeconds = AppConfig.defaultLocationUpdateIntervalSeconds,
    this.accuracyThresholdMeters = AppConfig.defaultGpsAccuracyThresholdMeters,
    this.authorization,
    this.health = const TrackingHealthMetrics(),
    this.isBusy = false,
  });

  final BackgroundTrackingLifecycle lifecycle;
  final TrackingStopReason stopReason;
  final String statusMessage;
  final String? trackingSessionId;
  final int intervalSeconds;
  final double accuracyThresholdMeters;
  final TrackingAuthorizationResult? authorization;
  final TrackingHealthMetrics health;
  final bool isBusy;

  bool get isTrackingSessionOpen =>
      lifecycle == BackgroundTrackingLifecycle.active ||
      lifecycle == BackgroundTrackingLifecycle.pausedGpsDisabled ||
      lifecycle == BackgroundTrackingLifecycle.pausedNetworkOffline;

  bool get isActive => isTrackingSessionOpen || health.isServiceRunning;

  BackgroundTrackingSnapshot copyWith({
    BackgroundTrackingLifecycle? lifecycle,
    TrackingStopReason? stopReason,
    String? statusMessage,
    String? trackingSessionId,
    bool clearTrackingSessionId = false,
    int? intervalSeconds,
    double? accuracyThresholdMeters,
    TrackingAuthorizationResult? authorization,
    bool clearAuthorization = false,
    TrackingHealthMetrics? health,
    bool? isBusy,
  }) {
    return BackgroundTrackingSnapshot(
      lifecycle: lifecycle ?? this.lifecycle,
      stopReason: stopReason ?? this.stopReason,
      statusMessage: statusMessage ?? this.statusMessage,
      trackingSessionId: clearTrackingSessionId
          ? null
          : (trackingSessionId ?? this.trackingSessionId),
      intervalSeconds: intervalSeconds ?? this.intervalSeconds,
      accuracyThresholdMeters:
          accuracyThresholdMeters ?? this.accuracyThresholdMeters,
      authorization: clearAuthorization
          ? null
          : (authorization ?? this.authorization),
      health: health ?? this.health,
      isBusy: isBusy ?? this.isBusy,
    );
  }
}
