import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_config.dart';
import '../data/location_repository_impl.dart';
import '../domain/location_permission_state.dart';
import '../domain/location_reading.dart';
import '../domain/location_repository.dart';

class LocationController extends Notifier<LocationEngineSnapshot> {
  bool _initScheduled = false;
  StreamSubscription<LocationServiceState>? _serviceSub;
  StreamSubscription<LocationReading>? _positionSub;

  LocationRepository get _repository => ref.read(locationRepositoryProvider);

  @override
  LocationEngineSnapshot build() {
    ref.onDispose(() {
      _serviceSub?.cancel();
      _positionSub?.cancel();
    });

    if (!_initScheduled) {
      _initScheduled = true;
      Future<void>.microtask(_initialize);
    }

    return const LocationEngineSnapshot();
  }

  Future<void> _initialize() async {
    final interval = await _repository.getSavedIntervalSeconds();
    final threshold = await _repository.getSavedAccuracyThresholdMeters();
    state = state.copyWith(
      updateIntervalSeconds: interval,
      accuracyThresholdMeters: threshold,
    );

    await refreshEnvironmentStatus();

    try {
      await _serviceSub?.cancel();
      _serviceSub = _repository.watchLocationServiceStatus().listen(
        (LocationServiceState serviceState) {
          _handleServiceStatusChange(serviceState);
        },
        onError: (_) {},
      );
    } catch (_) {
      // Some platforms/tests do not emit service status stream events.
    }
  }

  void _handleServiceStatusChange(LocationServiceState serviceState) {
    if (serviceState == LocationServiceState.disabled) {
      _positionSub?.cancel();
      _positionSub = null;
      state = state.copyWith(
        serviceState: LocationServiceState.disabled,
        isMonitoring: false,
        fetchStatus: LocationFetchStatus.serviceDisabled,
        activeIssue: LocationIssue(
          kind: LocationIssueKind.gpsServiceDisabled,
          title: 'GPS / Location Services Disabled',
          message:
              'Turn on Location Services on your Android device to fetch GPS coordinates.',
          occurredAt: DateTime.now(),
        ),
      );
      return;
    }

    final shouldClearServiceIssue =
        state.activeIssue?.kind == LocationIssueKind.gpsServiceDisabled;
    state = state.copyWith(
      serviceState: LocationServiceState.enabled,
      fetchStatus: state.isMonitoring
          ? LocationFetchStatus.monitoring
          : (state.fetchStatus == LocationFetchStatus.serviceDisabled
              ? LocationFetchStatus.idle
              : state.fetchStatus),
      clearIssue: shouldClearServiceIssue,
    );
  }

  Future<void> refreshEnvironmentStatus() async {
    try {
      final serviceState = await _repository.checkLocationServiceStatus();
      final permissionLevel = await _repository.checkPermissionLevel();

      LocationIssue? updatedIssue = state.activeIssue;
      bool clearIssue = false;

      if (serviceState == LocationServiceState.disabled) {
        if (state.isMonitoring) {
          await _positionSub?.cancel();
          _positionSub = null;
        }
        updatedIssue = LocationIssue(
          kind: LocationIssueKind.gpsServiceDisabled,
          title: 'Location Services Disabled',
          message:
              'Turn on Location / GPS in device settings before acquiring fixes.',
          occurredAt: DateTime.now(),
        );
      } else if (permissionLevel == LocationPermissionLevel.permanentlyDenied) {
        if (state.isMonitoring) {
          await _positionSub?.cancel();
          _positionSub = null;
        }
        updatedIssue = LocationIssue(
          kind: LocationIssueKind.permissionPermanentlyDenied,
          title: 'Permission Permanently Denied',
          message:
              'Location access is blocked. Open App Settings -> Permissions -> Location to enable access.',
          occurredAt: DateTime.now(),
        );
      } else if (permissionLevel == LocationPermissionLevel.denied) {
        if (state.isMonitoring) {
          await _positionSub?.cancel();
          _positionSub = null;
        }
        updatedIssue = LocationIssue(
          kind: LocationIssueKind.permissionDenied,
          title: 'Location Permission Needed',
          message:
              'Allow foreground location permission ("While using the app") to read GPS coordinates.',
          occurredAt: DateTime.now(),
        );
      } else {
        if (updatedIssue != null &&
            (updatedIssue.kind == LocationIssueKind.gpsServiceDisabled ||
                updatedIssue.kind == LocationIssueKind.permissionDenied ||
                updatedIssue.kind ==
                    LocationIssueKind.permissionPermanentlyDenied ||
                (updatedIssue.kind ==
                        LocationIssueKind.backgroundPermissionMissing &&
                    permissionLevel ==
                        LocationPermissionLevel.alwaysGranted))) {
          clearIssue = true;
        }
      }

      final nextStatus = serviceState == LocationServiceState.disabled
          ? LocationFetchStatus.serviceDisabled
          : ((permissionLevel == LocationPermissionLevel.denied ||
                  permissionLevel == LocationPermissionLevel.permanentlyDenied)
              ? LocationFetchStatus.permissionRequired
              : (state.isMonitoring
                  ? LocationFetchStatus.monitoring
                  : (state.fetchStatus == LocationFetchStatus.serviceDisabled ||
                          state.fetchStatus ==
                              LocationFetchStatus.permissionRequired
                      ? LocationFetchStatus.idle
                      : state.fetchStatus)));

      state = state.copyWith(
        serviceState: serviceState,
        permissionLevel: permissionLevel,
        isMonitoring: nextStatus == LocationFetchStatus.monitoring,
        fetchStatus: nextStatus,
        activeIssue: clearIssue ? null : updatedIssue,
        clearIssue: clearIssue,
      );
    } catch (_) {
      // Ignore transient platform probe issues on lifecycle resume.
    }
  }

  Future<LocationPermissionLevel> requestForegroundPermission() async {
    final result = await _repository.requestForegroundPermission();
    await refreshEnvironmentStatus();

    if (result == LocationPermissionLevel.denied) {
      state = state.copyWith(
        permissionLevel: result,
        fetchStatus: LocationFetchStatus.permissionRequired,
        activeIssue: LocationIssue(
          kind: LocationIssueKind.permissionDenied,
          title: 'Foreground Location Denied',
          message:
              'Foreground permission is required to obtain your device GPS coordinates.',
          occurredAt: DateTime.now(),
        ),
      );
    } else if (result == LocationPermissionLevel.permanentlyDenied) {
      state = state.copyWith(
        permissionLevel: result,
        fetchStatus: LocationFetchStatus.permissionRequired,
        activeIssue: LocationIssue(
          kind: LocationIssueKind.permissionPermanentlyDenied,
          title: 'Location Permission Permanently Denied',
          message:
              'Open Android App Settings and set Location permission to "While using the app" or "Allow all the time".',
          occurredAt: DateTime.now(),
        ),
      );
    }

    return result;
  }

  Future<LocationPermissionLevel> requestBackgroundPermission() async {
    final result = await _repository.requestBackgroundPermission();
    await refreshEnvironmentStatus();

    if (result == LocationPermissionLevel.foregroundOnly) {
      state = state.copyWith(
        permissionLevel: result,
        activeIssue: LocationIssue(
          kind: LocationIssueKind.backgroundPermissionMissing,
          title: 'Background Location Not Granted Yet',
          message:
              'Foreground GPS works now. To prepare for background shift monitoring, select "Allow all the time" in App Settings.',
          occurredAt: DateTime.now(),
        ),
      );
    }

    return result;
  }

  Future<void> fetchCurrentLocation() async {
    state = state.copyWith(
      fetchStatus: LocationFetchStatus.fetching,
      lastUpdateAttemptAt: DateTime.now(),
      clearIssue: true,
    );

    try {
      final reading = await _repository.fetchCurrentLocation(
        timeout: AppConfig.locationFetchTimeout,
        accuracyThresholdMeters: state.accuracyThresholdMeters,
      );
      _applyReading(reading);
    } on LocationException catch (e) {
      _applyException(e);
    }
  }

  Future<void> startMonitoring() async {
    await refreshEnvironmentStatus();
    if (!state.canAcquireForegroundLocation) {
      if (!state.isServiceEnabled) {
        _applyException(
          const LocationException(
            kind: LocationIssueKind.gpsServiceDisabled,
            title: 'Location Services Disabled',
            message: 'Enable Location Services on your device to start updates.',
          ),
        );
      } else {
        _applyException(
          LocationException(
            kind: state.permissionLevel ==
                    LocationPermissionLevel.permanentlyDenied
                ? LocationIssueKind.permissionPermanentlyDenied
                : LocationIssueKind.permissionDenied,
            title: 'Location Permission Required',
            message: state.permissionLevel ==
                    LocationPermissionLevel.permanentlyDenied
                ? 'Enable Location access from App Settings before starting updates.'
                : 'Grant location permission before starting updates.',
          ),
        );
      }
      return;
    }

    await _positionSub?.cancel();
    _positionSub = null;

    state = state.copyWith(
      isMonitoring: true,
      fetchStatus: LocationFetchStatus.monitoring,
      clearIssue: true,
    );

    // Trigger an immediate initial fix so indoor/outdoor testing shows telemetry
    // immediately instead of waiting for the first interval tick.
    await fetchCurrentLocation();
    if (!state.isMonitoring) {
      return;
    }

    _positionSub = _repository
        .watchForegroundLocationUpdates(
          interval: Duration(seconds: state.updateIntervalSeconds),
          accuracyThresholdMeters: state.accuracyThresholdMeters,
        )
        .listen(
          _applyReading,
          onError: (Object err) {
            if (err is LocationException) {
              _applyException(err);
            }
          },
        );
  }

  Future<void> stopMonitoring() async {
    await _positionSub?.cancel();
    _positionSub = null;
    state = state.copyWith(
      isMonitoring: false,
      fetchStatus: state.fetchStatus == LocationFetchStatus.monitoring ||
              state.fetchStatus == LocationFetchStatus.fetching
          ? LocationFetchStatus.idle
          : state.fetchStatus,
    );
  }

  Future<void> setUpdateIntervalSeconds(int seconds) async {
    await _repository.saveIntervalSeconds(seconds);
    final saved = await _repository.getSavedIntervalSeconds();
    final wasMonitoring = state.isMonitoring;
    state = state.copyWith(updateIntervalSeconds: saved);
    if (wasMonitoring) {
      await startMonitoring();
    }
  }

  Future<void> setAccuracyThresholdMeters(double meters) async {
    await _repository.saveAccuracyThresholdMeters(meters);
    final saved = await _repository.getSavedAccuracyThresholdMeters();
    state = state.copyWith(accuracyThresholdMeters: saved);
    if (state.isMonitoring) {
      await startMonitoring();
    }
  }

  Future<void> openLocationSettings() async {
    await _repository.openLocationSettings();
  }

  Future<void> openAppSettings() async {
    await _repository.openAppSettings();
  }

  void _applyReading(LocationReading reading) {
    final bool accurate = reading.canVerifyOfficeEntryOrExit;
    final LocationIssue? accuracyWarning = accurate
        ? null
        : LocationIssue(
            kind: LocationIssueKind.inaccurateLocation,
            title:
                'Poor GPS Accuracy (${reading.formattedAccuracy})',
            message:
                'Horizontal accuracy exceeds the ${reading.accuracyThresholdMeters.toStringAsFixed(0)} m limit. This fix is shown for diagnostics only and is NOT eligible for verified office entry or exit.',
            occurredAt: reading.receivedAt,
          );

    state = state.copyWith(
      serviceState: LocationServiceState.enabled,
      fetchStatus: state.isMonitoring
          ? LocationFetchStatus.monitoring
          : LocationFetchStatus.idle,
      currentReading: reading,
      // Only promote genuinely accurate fixes into lastVerifiedReading.
      lastVerifiedReading: accurate ? reading : null,
      lastUpdateAttemptAt: DateTime.now(),
      activeIssue: accuracyWarning,
      clearIssue: accurate,
    );
  }

  void _applyException(LocationException error) {
    final bool shouldStopStream =
        error.kind == LocationIssueKind.permissionDenied ||
            error.kind == LocationIssueKind.permissionPermanentlyDenied ||
            error.kind == LocationIssueKind.gpsServiceDisabled;

    if (shouldStopStream) {
      _positionSub?.cancel();
      _positionSub = null;
    }

    final LocationFetchStatus status = switch (error.kind) {
      LocationIssueKind.permissionDenied ||
      LocationIssueKind.permissionPermanentlyDenied =>
        LocationFetchStatus.permissionRequired,
      LocationIssueKind.gpsServiceDisabled =>
        LocationFetchStatus.serviceDisabled,
      LocationIssueKind.timeout => LocationFetchStatus.timeout,
      _ => LocationFetchStatus.error,
    };

    final bool rejectCurrent =
        error.kind == LocationIssueKind.invalidCoordinates ||
            error.kind == LocationIssueKind.mockLocationDetected;

    state = state.copyWith(
      isMonitoring: shouldStopStream ? false : state.isMonitoring,
      fetchStatus: state.isMonitoring && !shouldStopStream &&
              error.kind != LocationIssueKind.timeout
          ? LocationFetchStatus.monitoring
          : status,
      serviceState: error.kind == LocationIssueKind.gpsServiceDisabled
          ? LocationServiceState.disabled
          : state.serviceState,
      clearCurrentReading: rejectCurrent,
      activeIssue: error.toIssue(),
      lastUpdateAttemptAt: DateTime.now(),
    );
  }
}

final locationControllerProvider =
    NotifierProvider<LocationController, LocationEngineSnapshot>(
  LocationController.new,
);
