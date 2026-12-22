import '../../../core/config/app_config.dart';
import 'location_reading.dart';

enum LocationPermissionLevel {
  unknown,
  denied,
  permanentlyDenied,
  foregroundOnly,
  alwaysGranted,
}

enum LocationServiceState {
  unknown,
  enabled,
  disabled,
}

enum LocationFetchStatus {
  idle,
  fetching,
  monitoring,
  permissionRequired,
  serviceDisabled,
  timeout,
  error,
}

enum LocationIssueKind {
  permissionDenied,
  permissionPermanentlyDenied,
  backgroundPermissionMissing,
  gpsServiceDisabled,
  timeout,
  invalidCoordinates,
  mockLocationDetected,
  inaccurateLocation,
  hardwareError,
}

class LocationIssue {
  const LocationIssue({
    required this.kind,
    required this.title,
    required this.message,
    required this.occurredAt,
  });

  final LocationIssueKind kind;
  final String title;
  final String message;
  final DateTime occurredAt;

  bool get blocksGeofenceVerification => true;
}

class LocationException implements Exception {
  const LocationException({
    required this.kind,
    required this.title,
    required this.message,
  });

  final LocationIssueKind kind;
  final String title;
  final String message;

  LocationIssue toIssue({DateTime? at}) {
    return LocationIssue(
      kind: kind,
      title: title,
      message: message,
      occurredAt: at ?? DateTime.now(),
    );
  }

  @override
  String toString() => 'LocationException($kind): $message';
}

class LocationEngineSnapshot {
  const LocationEngineSnapshot({
    this.permissionLevel = LocationPermissionLevel.unknown,
    this.serviceState = LocationServiceState.unknown,
    this.fetchStatus = LocationFetchStatus.idle,
    this.isMonitoring = false,
    this.updateIntervalSeconds =
        AppConfig.defaultLocationUpdateIntervalSeconds,
    this.accuracyThresholdMeters =
        AppConfig.defaultGpsAccuracyThresholdMeters,
    this.currentReading,
    this.lastVerifiedReading,
    this.activeIssue,
    this.lastUpdateAttemptAt,
  });

  final LocationPermissionLevel permissionLevel;
  final LocationServiceState serviceState;
  final LocationFetchStatus fetchStatus;
  final bool isMonitoring;
  final int updateIntervalSeconds;
  final double accuracyThresholdMeters;
  final LocationReading? currentReading;
  final LocationReading? lastVerifiedReading;
  final LocationIssue? activeIssue;
  final DateTime? lastUpdateAttemptAt;

  bool get isForegroundPermissionGranted =>
      permissionLevel == LocationPermissionLevel.foregroundOnly ||
      permissionLevel == LocationPermissionLevel.alwaysGranted;

  bool get isBackgroundPermissionGranted =>
      permissionLevel == LocationPermissionLevel.alwaysGranted;

  bool get isServiceEnabled => serviceState == LocationServiceState.enabled;

  bool get canAcquireForegroundLocation =>
      isForegroundPermissionGranted && isServiceEnabled;

  LocationEngineSnapshot copyWith({
    LocationPermissionLevel? permissionLevel,
    LocationServiceState? serviceState,
    LocationFetchStatus? fetchStatus,
    bool? isMonitoring,
    int? updateIntervalSeconds,
    double? accuracyThresholdMeters,
    LocationReading? currentReading,
    bool clearCurrentReading = false,
    LocationReading? lastVerifiedReading,
    bool clearLastVerifiedReading = false,
    LocationIssue? activeIssue,
    bool clearIssue = false,
    DateTime? lastUpdateAttemptAt,
  }) {
    return LocationEngineSnapshot(
      permissionLevel: permissionLevel ?? this.permissionLevel,
      serviceState: serviceState ?? this.serviceState,
      fetchStatus: fetchStatus ?? this.fetchStatus,
      isMonitoring: isMonitoring ?? this.isMonitoring,
      updateIntervalSeconds:
          updateIntervalSeconds ?? this.updateIntervalSeconds,
      accuracyThresholdMeters:
          accuracyThresholdMeters ?? this.accuracyThresholdMeters,
      currentReading: clearCurrentReading
          ? null
          : (currentReading ?? this.currentReading),
      lastVerifiedReading: clearLastVerifiedReading
          ? null
          : (lastVerifiedReading ?? this.lastVerifiedReading),
      activeIssue: clearIssue ? null : (activeIssue ?? this.activeIssue),
      lastUpdateAttemptAt: lastUpdateAttemptAt ?? this.lastUpdateAttemptAt,
    );
  }
}
