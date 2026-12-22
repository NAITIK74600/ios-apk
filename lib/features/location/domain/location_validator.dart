import '../../../core/config/app_config.dart';
import 'location_permission_state.dart';
import 'location_reading.dart';

class RawLocationSample {
  const RawLocationSample({
    required this.latitude,
    required this.longitude,
    required this.accuracy,
    required this.timestamp,
    this.altitude,
    this.altitudeAccuracy,
    this.speed,
    this.speedAccuracy,
    this.isMocked = false,
  });

  final double latitude;
  final double longitude;
  final double accuracy;
  final DateTime timestamp;
  final double? altitude;
  final double? altitudeAccuracy;
  final double? speed;
  final double? speedAccuracy;
  final bool isMocked;
}

class LocationValidationResult {
  const LocationValidationResult({
    required this.isValid,
    this.reading,
    this.issue,
  });

  final bool isValid;
  final LocationReading? reading;
  final LocationIssue? issue;
}

class LocationValidator {
  const LocationValidator._();

  static LocationValidationResult validateSample(
    RawLocationSample sample, {
    double accuracyThresholdMeters =
        AppConfig.defaultGpsAccuracyThresholdMeters,
    DateTime? now,
  }) {
    final currentClock = now ?? DateTime.now();

    if (sample.isMocked) {
      return LocationValidationResult(
        isValid: false,
        issue: LocationIssue(
          kind: LocationIssueKind.mockLocationDetected,
          title: 'Mock Location Rejected',
          message:
              'Simulated GPS coordinates were detected and rejected. Disable mock location apps to record genuine coordinates.',
          occurredAt: currentClock,
        ),
      );
    }

    if (!sample.latitude.isFinite ||
        sample.latitude.isNaN ||
        sample.latitude < -90.0 ||
        sample.latitude > 90.0) {
      return LocationValidationResult(
        isValid: false,
        issue: LocationIssue(
          kind: LocationIssueKind.invalidCoordinates,
          title: 'Invalid Latitude',
          message: 'Received an out-of-range latitude reading.',
          occurredAt: currentClock,
        ),
      );
    }

    if (!sample.longitude.isFinite ||
        sample.longitude.isNaN ||
        sample.longitude < -180.0 ||
        sample.longitude > 180.0) {
      return LocationValidationResult(
        isValid: false,
        issue: LocationIssue(
          kind: LocationIssueKind.invalidCoordinates,
          title: 'Invalid Longitude',
          message: 'Received an out-of-range longitude reading.',
          occurredAt: currentClock,
        ),
      );
    }

    if (sample.latitude == 0.0 && sample.longitude == 0.0) {
      return LocationValidationResult(
        isValid: false,
        issue: LocationIssue(
          kind: LocationIssueKind.invalidCoordinates,
          title: 'Uninitialized Coordinates',
          message:
              'Device returned (0.0, 0.0) uninitialized coordinates instead of a genuine GPS fix.',
          occurredAt: currentClock,
        ),
      );
    }

    if (!sample.accuracy.isFinite ||
        sample.accuracy.isNaN ||
        sample.accuracy < 0.0) {
      return LocationValidationResult(
        isValid: false,
        issue: LocationIssue(
          kind: LocationIssueKind.invalidCoordinates,
          title: 'Invalid Accuracy Reading',
          message:
              'Horizontal GPS accuracy could not be determined cleanly for this fix.',
          occurredAt: currentClock,
        ),
      );
    }

    // Reject corrupted timestamps unreasonably far in the future (> 5 minutes).
    if (sample.timestamp.isAfter(currentClock.add(const Duration(minutes: 5)))) {
      return LocationValidationResult(
        isValid: false,
        issue: LocationIssue(
          kind: LocationIssueKind.invalidCoordinates,
          title: 'Invalid Fix Timestamp',
          message:
              'Location fix timestamp exceeds acceptable device clock skew.',
          occurredAt: currentClock,
        ),
      );
    }

    final double? usefulAltitude = _extractUsefulAltitude(
      sample.altitude,
      sample.altitudeAccuracy,
    );
    final double? usefulSpeed = _extractUsefulSpeed(
      sample.speed,
      sample.speedAccuracy,
    );

    final quality = classifyAccuracy(
      sample.accuracy,
      thresholdMeters: accuracyThresholdMeters,
    );
    final isAccurateEnough = sample.accuracy <= accuracyThresholdMeters;

    final reading = LocationReading(
      latitude: sample.latitude,
      longitude: sample.longitude,
      accuracyMeters: sample.accuracy,
      timestamp: sample.timestamp,
      receivedAt: currentClock,
      altitudeMeters: usefulAltitude,
      speedMetersPerSecond: usefulSpeed,
      isMocked: sample.isMocked,
      accuracyThresholdMeters: accuracyThresholdMeters,
      accuracyQuality: quality,
      verificationEligibility: isAccurateEnough
          ? GeofenceVerificationEligibility.verifiedFix
          : GeofenceVerificationEligibility.inaccurateFix,
    );

    if (!isAccurateEnough) {
      return LocationValidationResult(
        isValid: true,
        reading: reading,
        issue: LocationIssue(
          kind: LocationIssueKind.inaccurateLocation,
          title: 'Poor GPS Accuracy (±${sample.accuracy.toStringAsFixed(0)} m)',
          message:
              'Horizontal accuracy exceeds the ${accuracyThresholdMeters.toStringAsFixed(0)} m verification threshold. This fix will NOT be reported as a verified office entry or exit.',
          occurredAt: currentClock,
        ),
      );
    }

    return LocationValidationResult(
      isValid: true,
      reading: reading,
    );
  }

  static LocationAccuracyQuality classifyAccuracy(
    double accuracyMeters, {
    double thresholdMeters = AppConfig.defaultGpsAccuracyThresholdMeters,
  }) {
    if (accuracyMeters <= 15.0) {
      return LocationAccuracyQuality.excellent;
    }
    if (accuracyMeters <= 30.0) {
      return LocationAccuracyQuality.good;
    }
    if (accuracyMeters <= thresholdMeters) {
      return LocationAccuracyQuality.acceptable;
    }
    if (accuracyMeters <= 100.0) {
      return LocationAccuracyQuality.poor;
    }
    return LocationAccuracyQuality.unusable;
  }

  static double? _extractUsefulAltitude(
    double? altitude,
    double? altitudeAccuracy,
  ) {
    if (altitude == null || !altitude.isFinite || altitude.isNaN) {
      return null;
    }
    if (altitude < -500.0 || altitude > 12000.0) {
      return null;
    }
    final hasAccuracy = altitudeAccuracy != null &&
        altitudeAccuracy.isFinite &&
        altitudeAccuracy > 0.0;
    if (!hasAccuracy && altitude.abs() <= 0.01) {
      return null;
    }
    return altitude;
  }

  static double? _extractUsefulSpeed(
    double? speed,
    double? speedAccuracy,
  ) {
    if (speed == null || !speed.isFinite || speed.isNaN) {
      return null;
    }
    if (speed < 0.0 || speed > 150.0) {
      return null;
    }
    final hasAccuracy =
        speedAccuracy != null && speedAccuracy.isFinite && speedAccuracy > 0.0;
    if (!hasAccuracy && speed <= 0.25) {
      return null;
    }
    return speed;
  }
}
