import '../../../core/config/app_config.dart';
import 'location_permission_state.dart';
import 'location_reading.dart';

abstract interface class LocationRepository {
  Future<LocationServiceState> checkLocationServiceStatus();

  Stream<LocationServiceState> watchLocationServiceStatus();

  Future<LocationPermissionLevel> checkPermissionLevel();

  Future<LocationPermissionLevel> requestForegroundPermission();

  Future<LocationPermissionLevel> requestBackgroundPermission();

  Future<LocationReading> fetchCurrentLocation({
    Duration timeout = AppConfig.locationFetchTimeout,
    double accuracyThresholdMeters =
        AppConfig.defaultGpsAccuracyThresholdMeters,
  });

  Stream<LocationReading> watchForegroundLocationUpdates({
    required Duration interval,
    required double accuracyThresholdMeters,
  });

  Future<bool> openLocationSettings();

  Future<bool> openAppSettings();

  Future<int> getSavedIntervalSeconds();

  Future<void> saveIntervalSeconds(int seconds);

  Future<double> getSavedAccuracyThresholdMeters();

  Future<void> saveAccuracyThresholdMeters(double meters);
}
