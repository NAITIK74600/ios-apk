import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';

import '../../../core/config/app_config.dart';
import '../../../core/storage/secure_storage_service.dart';
import '../domain/location_permission_state.dart';
import '../domain/location_reading.dart';
import '../domain/location_repository.dart';
import '../domain/location_validator.dart';
import 'location_platform_data_source.dart';

class LocationRepositoryImpl implements LocationRepository {
  const LocationRepositoryImpl({
    required LocationPlatformGateway gateway,
    required SecureStorageService storageService,
  })  : _gateway = gateway,
        _storageService = storageService;

  final LocationPlatformGateway _gateway;
  final SecureStorageService _storageService;

  @override
  Future<LocationServiceState> checkLocationServiceStatus() {
    return _gateway.checkServiceStatus();
  }

  @override
  Stream<LocationServiceState> watchLocationServiceStatus() {
    return _gateway.watchServiceStatus();
  }

  @override
  Future<LocationPermissionLevel> checkPermissionLevel() async {
    final snapshot = await _gateway.checkPermissions();
    return snapshot.level;
  }

  @override
  Future<LocationPermissionLevel> requestForegroundPermission() async {
    final snapshot = await _gateway.requestForegroundPermission();
    return snapshot.level;
  }

  @override
  Future<LocationPermissionLevel> requestBackgroundPermission() async {
    final snapshot = await _gateway.requestBackgroundPermission();
    return snapshot.level;
  }

  @override
  Future<LocationReading> fetchCurrentLocation({
    Duration timeout = AppConfig.locationFetchTimeout,
    double accuracyThresholdMeters =
        AppConfig.defaultGpsAccuracyThresholdMeters,
  }) async {
    await _assertCanFetchLocation();

    try {
      final rawSample = await _gateway.getCurrentPosition(timeout: timeout);
      return _validateOrThrow(
        rawSample,
        accuracyThresholdMeters: accuracyThresholdMeters,
      );
    } on LocationException {
      rethrow;
    } on TimeoutException {
      throw LocationException(
        kind: LocationIssueKind.timeout,
        title: 'Location Timeout',
        message:
            'Timed out after ${timeout.inSeconds}s waiting for a GPS fix. Try moving near a window or outdoors.',
      );
    } on LocationServiceDisabledException {
      throw const LocationException(
        kind: LocationIssueKind.gpsServiceDisabled,
        title: 'Location Services Disabled',
        message:
            'Device GPS / Location services are turned off. Enable Location Services to fetch coordinates.',
      );
    } on PermissionDeniedException {
      throw const LocationException(
        kind: LocationIssueKind.permissionDenied,
        title: 'Location Permission Required',
        message:
            'Location permission was denied. Grant foreground location access to continue.',
      );
    } catch (_) {
      throw const LocationException(
        kind: LocationIssueKind.hardwareError,
        title: 'Unable to Acquire GPS Fix',
        message:
            'The device location provider could not return a valid fix right now.',
      );
    }
  }

  @override
  Stream<LocationReading> watchForegroundLocationUpdates({
    required Duration interval,
    required double accuracyThresholdMeters,
  }) {
    final controller = StreamController<LocationReading>();
    StreamSubscription<RawLocationSample>? subscription;

    controller.onListen = () {
      subscription = _gateway.getPositionStream(interval: interval).listen(
        (RawLocationSample sample) {
          try {
            final reading = _validateOrThrow(
              sample,
              accuracyThresholdMeters: accuracyThresholdMeters,
            );
            if (!controller.isClosed) {
              controller.add(reading);
            }
          } on LocationException catch (e) {
            if (!controller.isClosed) {
              controller.addError(e);
            }
          }
        },
        onError: (Object error) {
          if (controller.isClosed) {
            return;
          }
          if (error is LocationException) {
            controller.addError(error);
          } else if (error is TimeoutException) {
            controller.addError(
              LocationException(
                kind: LocationIssueKind.timeout,
                title: 'Location Stream Timeout',
                message:
                    'No GPS update arrived within the expected window (${interval.inSeconds}s interval).',
              ),
            );
          } else if (error is LocationServiceDisabledException) {
            controller.addError(
              const LocationException(
                kind: LocationIssueKind.gpsServiceDisabled,
                title: 'Location Services Disabled',
                message: 'Device GPS was disabled while monitoring updates.',
              ),
            );
          } else if (error is PermissionDeniedException) {
            controller.addError(
              const LocationException(
                kind: LocationIssueKind.permissionDenied,
                title: 'Location Permission Revoked',
                message:
                    'Location permission is no longer granted. Grant permission to resume.',
              ),
            );
          } else {
            controller.addError(
              const LocationException(
                kind: LocationIssueKind.hardwareError,
                title: 'Location Provider Error',
                message: 'Location stream interrupted by device provider.',
              ),
            );
          }
        },
      );
    };

    controller.onCancel = () async {
      await subscription?.cancel();
      subscription = null;
    };

    return controller.stream;
  }

  @override
  Future<bool> openLocationSettings() => _gateway.openLocationSettings();

  @override
  Future<bool> openAppSettings() => _gateway.openAppSettings();

  @override
  Future<int> getSavedIntervalSeconds() async {
    final saved = await _storageService.readLocationIntervalSeconds();
    if (saved == null || saved < 5 || saved > 300) {
      return AppConfig.defaultLocationUpdateIntervalSeconds;
    }
    return saved;
  }

  @override
  Future<void> saveIntervalSeconds(int seconds) async {
    final clamped = seconds.clamp(5, 300);
    await _storageService.saveLocationIntervalSeconds(clamped);
  }

  @override
  Future<double> getSavedAccuracyThresholdMeters() async {
    final saved = await _storageService.readLocationAccuracyThresholdMeters();
    if (saved == null || saved < 10.0 || saved > 250.0) {
      return AppConfig.defaultGpsAccuracyThresholdMeters;
    }
    return saved;
  }

  @override
  Future<void> saveAccuracyThresholdMeters(double meters) async {
    final clamped = meters.clamp(10.0, 250.0).toDouble();
    await _storageService.saveLocationAccuracyThresholdMeters(clamped);
  }

  Future<void> _assertCanFetchLocation() async {
    final serviceState = await _gateway.checkServiceStatus();
    if (serviceState == LocationServiceState.disabled) {
      throw const LocationException(
        kind: LocationIssueKind.gpsServiceDisabled,
        title: 'Location Services Disabled',
        message:
            'Turn on device Location / GPS before fetching coordinates.',
      );
    }

    final perm = await _gateway.checkPermissions();
    if (perm.level == LocationPermissionLevel.permanentlyDenied) {
      throw const LocationException(
        kind: LocationIssueKind.permissionPermanentlyDenied,
        title: 'Permission Permanently Denied',
        message:
            'Location permission is permanently denied. Open App Settings to allow location access.',
      );
    }
    if (perm.level == LocationPermissionLevel.denied ||
        perm.level == LocationPermissionLevel.unknown) {
      throw const LocationException(
        kind: LocationIssueKind.permissionDenied,
        title: 'Location Permission Required',
        message:
            'Grant foreground location permission before reading GPS coordinates.',
      );
    }
  }

  LocationReading _validateOrThrow(
    RawLocationSample sample, {
    required double accuracyThresholdMeters,
  }) {
    final validation = LocationValidator.validateSample(
      sample,
      accuracyThresholdMeters: accuracyThresholdMeters,
    );
    if (!validation.isValid || validation.reading == null) {
      final issue = validation.issue;
      throw LocationException(
        kind: issue?.kind ?? LocationIssueKind.invalidCoordinates,
        title: issue?.title ?? 'Invalid GPS Coordinates',
        message: issue?.message ??
            'Device returned invalid coordinates that were rejected.',
      );
    }
    return validation.reading!;
  }
}

final locationPlatformGatewayProvider = Provider<LocationPlatformGateway>(
  (Ref ref) => const GeolocatorPlatformDataSource(),
);

final locationRepositoryProvider = Provider<LocationRepository>((Ref ref) {
  return LocationRepositoryImpl(
    gateway: ref.watch(locationPlatformGatewayProvider),
    storageService: ref.watch(secureStorageProvider),
  );
});
