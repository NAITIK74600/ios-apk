import '../../../core/config/app_config.dart';

class TrackingAuthorizationResult {
  const TrackingAuthorizationResult({
    required this.authorized,
    required this.reasonCode,
    required this.message,
    required this.shouldStopTracking,
    this.employeeId = '',
    this.recommendedIntervalSeconds =
        AppConfig.defaultLocationUpdateIntervalSeconds,
    this.geofenceGpsAccuracyThresholdMeters =
        AppConfig.defaultGpsAccuracyThresholdMeters,
    this.stopOnExplicitLogout = true,
    this.allowRebootAutoRestart = false,
    this.attendanceDate,
    this.attendanceCheckIn,
    this.attendanceCheckOut,
    this.attendanceStatus,
    this.attendanceGeofenceStatus,
    this.attendanceLocationName,
    required this.verifiedAt,
  });

  final bool authorized;
  final String reasonCode;
  final String message;
  final bool shouldStopTracking;
  final String employeeId;
  final int recommendedIntervalSeconds;
  final double geofenceGpsAccuracyThresholdMeters;
  final bool stopOnExplicitLogout;
  final bool allowRebootAutoRestart;
  final String? attendanceDate;
  final String? attendanceCheckIn;
  final String? attendanceCheckOut;
  final String? attendanceStatus;
  final String? attendanceGeofenceStatus;
  final String? attendanceLocationName;
  final DateTime verifiedAt;

  bool get isPunchedOut => reasonCode == 'PUNCHED_OUT';

  bool get isSessionRevoked =>
      reasonCode == 'DEVICE_SESSION_REVOKED' ||
      reasonCode == 'DEVICE_SESSION_MISMATCH' ||
      reasonCode == 'DEVICE_NOT_REGISTERED' ||
      reasonCode == 'AUTH_REQUIRED' ||
      reasonCode == 'TOKEN_EXPIRED';

  factory TrackingAuthorizationResult.fromJson(Map<String, dynamic> json) {
    final policy = json['policy'] is Map<String, dynamic>
        ? json['policy'] as Map<String, dynamic>
        : const <String, dynamic>{};
    final attendance = json['attendance'] is Map<String, dynamic>
        ? json['attendance'] as Map<String, dynamic>
        : null;

    final rawInterval = policy['recommendedIntervalSeconds'];
    final rawThreshold = policy['geofenceGpsAccuracyThresholdMeters'];
    final serverTimeRaw = json['serverTime']?.toString();
    final parsedServerTime =
        serverTimeRaw != null ? DateTime.tryParse(serverTimeRaw) : null;

    return TrackingAuthorizationResult(
      authorized: json['authorized'] == true,
      reasonCode: (json['reasonCode'] ?? 'UNKNOWN').toString().trim(),
      message: (json['message'] ?? '').toString().trim(),
      shouldStopTracking: json['shouldStopTracking'] != false,
      employeeId: (json['employeeId'] ?? '').toString().trim().toUpperCase(),
      recommendedIntervalSeconds:
          rawInterval is num && rawInterval.toInt() >= 5
              ? rawInterval.toInt()
              : AppConfig.defaultLocationUpdateIntervalSeconds,
      geofenceGpsAccuracyThresholdMeters:
          rawThreshold is num && rawThreshold.toDouble() >= 10
              ? rawThreshold.toDouble()
              : AppConfig.defaultGpsAccuracyThresholdMeters,
      stopOnExplicitLogout: policy['stopOnExplicitLogout'] != false,
      allowRebootAutoRestart: policy['allowRebootAutoRestart'] == true,
      attendanceDate: attendance?['date'] as String?,
      attendanceCheckIn: attendance?['checkIn'] as String?,
      attendanceCheckOut: attendance?['checkOut'] as String?,
      attendanceStatus: attendance?['status'] as String?,
      attendanceGeofenceStatus: attendance?['geofenceStatus'] as String?,
      attendanceLocationName: attendance?['locationName'] as String?,
      verifiedAt: parsedServerTime ?? DateTime.now(),
    );
  }
}
