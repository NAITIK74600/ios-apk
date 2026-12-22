enum LocationAccuracyQuality {
  excellent,
  good,
  acceptable,
  poor,
  unusable,
}

enum GeofenceVerificationEligibility {
  verifiedFix,
  inaccurateFix,
  rejectedFix,
}

class LocationReading {
  const LocationReading({
    required this.latitude,
    required this.longitude,
    required this.accuracyMeters,
    required this.timestamp,
    required this.receivedAt,
    this.altitudeMeters,
    this.speedMetersPerSecond,
    this.isMocked = false,
    required this.accuracyThresholdMeters,
    required this.accuracyQuality,
    required this.verificationEligibility,
  });

  final double latitude;
  final double longitude;
  final double accuracyMeters;

  /// Original fix timestamp emitted by the platform location provider.
  final DateTime timestamp;
  final DateTime receivedAt;

  /// Populated only when reported as valid and supported by hardware.
  final double? altitudeMeters;

  /// Populated only when valid, non-negative, and supported by hardware.
  final double? speedMetersPerSecond;

  final bool isMocked;
  final double accuracyThresholdMeters;
  final LocationAccuracyQuality accuracyQuality;
  final GeofenceVerificationEligibility verificationEligibility;

  bool get canVerifyOfficeEntryOrExit =>
      !isMocked &&
      verificationEligibility == GeofenceVerificationEligibility.verifiedFix &&
      accuracyMeters <= accuracyThresholdMeters;

  String get formattedLatitude => latitude.toStringAsFixed(6);

  String get formattedLongitude => longitude.toStringAsFixed(6);

  String get formattedAccuracy => '±${accuracyMeters.toStringAsFixed(1)} m';

  String get qualityLabel {
    return switch (accuracyQuality) {
      LocationAccuracyQuality.excellent => 'Excellent',
      LocationAccuracyQuality.good => 'Good',
      LocationAccuracyQuality.acceptable => 'Acceptable',
      LocationAccuracyQuality.poor => 'Poor Accuracy',
      LocationAccuracyQuality.unusable => 'Unusable',
    };
  }
}
