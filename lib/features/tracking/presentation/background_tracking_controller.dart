import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/services/platform_bridge_service.dart';
import '../../../core/storage/secure_storage_service.dart';
import '../../authentication/presentation/auth_controller.dart';
import '../../location/data/location_repository_impl.dart';
import '../../location/domain/location_permission_state.dart';
import '../../location/domain/location_reading.dart';
import '../../location/domain/location_repository.dart';
import '../../location/domain/location_validator.dart';
import '../../sync/presentation/sync_controller.dart';
import '../data/background_tracking_repository_impl.dart';
import '../domain/background_tracking_repository.dart';
import '../domain/background_tracking_state.dart';

class BackgroundTrackingController extends Notifier<BackgroundTrackingSnapshot> {
  static const Duration _authWatchdogPeriod = Duration(seconds: 60);

  bool _initScheduled = false;
  StreamSubscription<Map<String, dynamic>>? _nativeEventSub;
  Timer? _authWatchdogTimer;

  BackgroundTrackingRepository get _repository =>
      ref.read(backgroundTrackingRepositoryProvider);
  LocationRepository get _locationRepository =>
      ref.read(locationRepositoryProvider);

  @override
  BackgroundTrackingSnapshot build() {
    ref.onDispose(() {
      _nativeEventSub?.cancel();
      _authWatchdogTimer?.cancel();
    });

    if (!_initScheduled) {
      _initScheduled = true;
      Future<void>.microtask(_initialize);
    }

    return const BackgroundTrackingSnapshot();
  }

  Future<void> _initialize() async {
    try {
      final savedInterval = await _locationRepository.getSavedIntervalSeconds();
      final savedThreshold =
          await _locationRepository.getSavedAccuracyThresholdMeters();
      final savedSessionId = await ref
          .read(secureStorageProvider)
          .readActiveTrackingSessionId();
      state = state.copyWith(
        trackingSessionId: savedSessionId,
        intervalSeconds: savedInterval,
        accuracyThresholdMeters: savedThreshold,
      );
    } catch (_) {}

    try {
      await _nativeEventSub?.cancel();
      _nativeEventSub = _repository.watchNativeTrackingEvents().listen(
        _handleNativeEvent,
        onError: (_) {},
      );
    } catch (_) {}

    await reconcileWithBackendAndDevice();
  }

  Future<void> reconcileWithBackendAndDevice() async {
    try {
      final rawSnapshot = await _repository.readNativeTelemetrySnapshot();
      var health = _mergeHealthFromNativeMap(state.health, rawSnapshot);

      if (health.wasInterruptedUnexpectedly && !health.isServiceRunning) {
        _authWatchdogTimer?.cancel();
        final isReboot = health.interruptionReason == 'device_rebooted';
        state = state.copyWith(
          lifecycle: BackgroundTrackingLifecycle.error,
          stopReason: TrackingStopReason.osProcessInterrupted,
          statusMessage: isReboot
              ? 'Phone restarted while shift tracking was active. Verifying shift authorization to resume.'
              : 'Previous tracking service session was interrupted by Android OS. Verify your active shift to resume.',
          health: health,
        );
      } else {
        state = state.copyWith(health: health);
      }

      if (health.isServiceRunning && !health.hasForegroundPermission) {
        await stopTracking(
          reason: TrackingStopReason.permissionRevoked,
          message: 'Tracking stopped: location permission was revoked.',
        );
        return;
      }

      final authState = ref.read(authControllerProvider);
      if (!authState.isAuthenticated) {
        if (health.isServiceRunning) {
          await stopTracking(
            reason: TrackingStopReason.explicitLogout,
            message: 'Tracking stopped because no authenticated session is active.',
          );
        }
        return;
      }

      if (health.isServiceRunning || authState.isDeviceBound) {
        await _verifyAuthorizationState(onlyStopIfActive: !health.isServiceRunning);
      }
    } catch (_) {}
  }

  Future<void> startAuthorizedTracking() async {
    if (state.isBusy) {
      return;
    }

    final authState = ref.read(authControllerProvider);
    if (!authState.isAuthenticated || authState.session == null) {
      state = state.copyWith(
        lifecycle: BackgroundTrackingLifecycle.stoppedByPolicy,
        stopReason: TrackingStopReason.notAuthorized,
        statusMessage: 'Sign in with your employee account first.',
      );
      return;
    }

    if (!authState.isDeviceBound) {
      state = state.copyWith(
        lifecycle: BackgroundTrackingLifecycle.stoppedByPolicy,
        stopReason: TrackingStopReason.notAuthorized,
        statusMessage:
            'This Android device must be actively registered and bound before starting tracking.',
      );
      return;
    }

    state = state.copyWith(
      isBusy: true,
      lifecycle: BackgroundTrackingLifecycle.authorizing,
      statusMessage: 'Checking permissions and backend shift authorization...',
    );

    try {
      var permLevel = await _locationRepository.checkPermissionLevel();
      if (permLevel == LocationPermissionLevel.denied ||
          permLevel == LocationPermissionLevel.unknown) {
        permLevel = await _locationRepository.requestForegroundPermission();
      }
      if (permLevel == LocationPermissionLevel.denied ||
          permLevel == LocationPermissionLevel.permanentlyDenied) {
        state = state.copyWith(
          isBusy: false,
          lifecycle: BackgroundTrackingLifecycle.stoppedByPolicy,
          stopReason: TrackingStopReason.permissionRevoked,
          statusMessage: permLevel == LocationPermissionLevel.permanentlyDenied
              ? 'Location permission is permanently denied. Enable access in App Settings.'
              : 'Foreground location permission is required to start tracking.',
          health: state.health.copyWith(
            hasForegroundPermission: false,
            hasBackgroundPermission: false,
          ),
        );
        return;
      }

      if (permLevel == LocationPermissionLevel.foregroundOnly) {
        permLevel = await _locationRepository.requestBackgroundPermission();
      }

      final notificationGranted =
          await _repository.requestNotificationPermission();

      final serviceStatus =
          await _locationRepository.checkLocationServiceStatus();
      if (serviceStatus != LocationServiceState.enabled) {
        state = state.copyWith(
          isBusy: false,
          lifecycle: BackgroundTrackingLifecycle.pausedGpsDisabled,
          stopReason: TrackingStopReason.none,
          statusMessage:
              'Device Location / GPS is disabled. Turn on GPS before starting background service.',
          health: state.health.copyWith(
            isGpsEnabled: false,
            hasForegroundPermission: true,
            hasBackgroundPermission:
                permLevel == LocationPermissionLevel.alwaysGranted,
            hasNotificationPermission: notificationGranted,
          ),
        );
        return;
      }

      final authorization = await _repository.checkBackendAuthorization();
      if (!authorization.authorized || authorization.shouldStopTracking) {
        final stopReason = authorization.isPunchedOut
            ? TrackingStopReason.punchedOut
            : (authorization.isSessionRevoked
                ? TrackingStopReason.sessionRevoked
                : TrackingStopReason.notAuthorized);

        state = state.copyWith(
          isBusy: false,
          lifecycle: BackgroundTrackingLifecycle.stoppedByPolicy,
          stopReason: stopReason,
          authorization: authorization,
          statusMessage: authorization.message,
          health: state.health.copyWith(
            lastAuthorizationCheckAt: authorization.verifiedAt,
          ),
        );
        return;
      }

      final effectiveThreshold = authorization.geofenceGpsAccuracyThresholdMeters;
      final effectiveInterval = state.intervalSeconds;
      final trackingSessionId = await ref
          .read(secureStorageProvider)
          .getOrCreateTrackingSessionId();
      await _repository.startBackendTrackingSession(
        trackingSessionId: trackingSessionId,
        intervalSeconds: effectiveInterval,
        accuracyThresholdMeters: effectiveThreshold,
      );
      await _repository.clearNativeInterruptionFlag();

      final deviceRegId =
          authState.session?.deviceSession?.registrationId ?? '';
      unawaited(
        ref.read(platformBridgeProvider).setTrackingContext(
              deviceRegistrationId: deviceRegId,
              trackingSessionId: trackingSessionId,
            ),
      );

      final nativeSnap = await _repository.startNativeForegroundService(
        employeeId: authorization.employeeId.isNotEmpty
            ? authorization.employeeId
            : authState.session!.user.employeeId,
        intervalSeconds: effectiveInterval,
        accuracyThresholdMeters: effectiveThreshold,
      );

      final updatedHealth = _mergeHealthFromNativeMap(
        state.health.copyWith(
          lastAuthorizationCheckAt: authorization.verifiedAt,
          hasForegroundPermission: true,
          hasBackgroundPermission:
              permLevel == LocationPermissionLevel.alwaysGranted,
          hasNotificationPermission: notificationGranted,
          isGpsEnabled: true,
          wasInterruptedUnexpectedly: false,
          interruptionReason: '',
        ),
        nativeSnap,
      );

      _startAuthorizationWatchdog();

      final bgNotice = permLevel == LocationPermissionLevel.alwaysGranted
          ? 'Background foreground-service tracking active (${effectiveInterval}s interval).'
          : 'Foreground-service started, but Android background permission ("Allow all the time") is not granted yet.';

      state = state.copyWith(
        isBusy: false,
        lifecycle: BackgroundTrackingLifecycle.active,
        stopReason: TrackingStopReason.none,
        trackingSessionId: trackingSessionId,
        authorization: authorization,
        accuracyThresholdMeters: effectiveThreshold,
        statusMessage: bgNotice,
        health: updatedHealth,
      );
    } on AppException catch (e) {
      state = state.copyWith(
        isBusy: false,
        lifecycle: BackgroundTrackingLifecycle.error,
        statusMessage: e.isNetworkError
            ? 'Cannot verify backend attendance authorization while offline.'
            : e.message,
      );
    } catch (_) {
      state = state.copyWith(
        isBusy: false,
        lifecycle: BackgroundTrackingLifecycle.error,
        statusMessage: 'Unable to start background location service.',
      );
    }
  }

  Future<void> stopTracking({
    TrackingStopReason reason = TrackingStopReason.manualStop,
    String? message,
  }) async {
    _authWatchdogTimer?.cancel();
    _authWatchdogTimer = null;

    final String resolvedMessage = message ??
        switch (reason) {
          TrackingStopReason.punchedOut =>
            'Employee punched out. Background tracking stopped automatically.',
          TrackingStopReason.sessionRevoked =>
            'Session was revoked. Background tracking stopped.',
          TrackingStopReason.explicitLogout =>
            'Signed out cleanly. Background tracking stopped.',
          TrackingStopReason.permissionRevoked =>
            'Location permission revoked. Background tracking stopped.',
          TrackingStopReason.notAuthorized =>
            'Shift authorization ended. Background tracking stopped.',
          TrackingStopReason.osProcessInterrupted =>
            'Tracking process interrupted by OS.',
          TrackingStopReason.manualStop || TrackingStopReason.none =>
            'Background tracking stopped.',
        };

    final String wireReason = switch (reason) {
      TrackingStopReason.punchedOut => 'punched_out',
      TrackingStopReason.sessionRevoked => 'session_revoked',
      TrackingStopReason.explicitLogout => 'explicit_logout',
      TrackingStopReason.permissionRevoked => 'permission_revoked',
      TrackingStopReason.notAuthorized => 'not_authorized',
      TrackingStopReason.osProcessInterrupted => 'os_process_interrupted',
      TrackingStopReason.manualStop || TrackingStopReason.none => 'manual_stop',
    };

    final String activeSessionId = state.trackingSessionId ?? '';
    Map<String, dynamic> snap = const <String, dynamic>{};
    try {
      snap = await _repository.stopNativeForegroundService(
        reason: wireReason,
        message: resolvedMessage,
      );
    } catch (_) {}

    if (activeSessionId.isNotEmpty) {
      await _repository.stopBackendTrackingSession(
        trackingSessionId: activeSessionId,
        reason: wireReason,
      );
    }

    try {
      await ref
          .read(secureStorageProvider)
          .saveActiveTrackingSessionId(null);
    } catch (_) {}

    final updatedHealth = _mergeHealthFromNativeMap(
      state.health.copyWith(isServiceRunning: false),
      snap,
    ).copyWith(isServiceRunning: false);

    state = state.copyWith(
      isBusy: false,
      lifecycle: reason == TrackingStopReason.manualStop
          ? BackgroundTrackingLifecycle.idle
          : BackgroundTrackingLifecycle.stoppedByPolicy,
      stopReason: reason,
      clearTrackingSessionId: true,
      statusMessage: resolvedMessage,
      health: updatedHealth,
    );
  }

  Future<void> handlePunchOutStop([String? reason]) async {
    if (state.isTrackingSessionOpen || state.health.isServiceRunning) {
      await stopTracking(
        reason: TrackingStopReason.punchedOut,
        message: reason ??
            'Attendance punched out. Background tracking stopped cleanly.',
      );
    }
  }

  Future<void> handleLogoutPolicyStop() async {
    final bool shouldStop =
        state.authorization?.stopOnExplicitLogout ?? true;
    if (!shouldStop) {
      return;
    }
    if (state.isTrackingSessionOpen || state.health.isServiceRunning) {
      await stopTracking(
        reason: TrackingStopReason.explicitLogout,
        message: 'Stopped background tracking upon explicit logout.',
      );
    }
  }

  Future<void> handleSessionRevokedStop([String? reason]) async {
    if (state.isTrackingSessionOpen || state.health.isServiceRunning) {
      await stopTracking(
        reason: TrackingStopReason.sessionRevoked,
        message: reason ??
            'Your session was revoked. Background tracking stopped automatically.',
      );
    }
  }

  Future<void> updateTrackingInterval(int seconds) async {
    await _locationRepository.saveIntervalSeconds(seconds);
    final saved = await _locationRepository.getSavedIntervalSeconds();
    state = state.copyWith(intervalSeconds: saved);
    if (state.health.isServiceRunning || state.isTrackingSessionOpen) {
      await _repository.updateNativeServiceInterval(saved);
    }
  }

  Future<void> openBatteryOptimizationSettings() async {
    await _repository.openBatteryOptimizationSettings();
  }

  Future<void> acknowledgeInterruption() async {
    await _repository.clearNativeInterruptionFlag();
    state = state.copyWith(
      lifecycle: state.health.isServiceRunning
          ? BackgroundTrackingLifecycle.active
          : BackgroundTrackingLifecycle.idle,
      stopReason: TrackingStopReason.none,
      health: state.health.copyWith(
        wasInterruptedUnexpectedly: false,
        interruptionReason: '',
      ),
    );
  }

  Future<void> checkAuthorizationNow() async {
    await _verifyAuthorizationState(onlyStopIfActive: false);
  }

  void _startAuthorizationWatchdog() {
    _authWatchdogTimer?.cancel();
    _authWatchdogTimer = Timer.periodic(_authWatchdogPeriod, (_) {
      unawaited(_verifyAuthorizationState(onlyStopIfActive: true));
    });
  }

  Future<void> _verifyAuthorizationState({required bool onlyStopIfActive}) async {
    final authState = ref.read(authControllerProvider);
    if (!authState.isAuthenticated) {
      if (state.isTrackingSessionOpen || state.health.isServiceRunning) {
        await stopTracking(reason: TrackingStopReason.explicitLogout);
      }
      return;
    }

    try {
      final result = await _repository.checkBackendAuthorization();
      if (!result.authorized || result.shouldStopTracking) {
        final stopReason = result.isPunchedOut
            ? TrackingStopReason.punchedOut
            : (result.isSessionRevoked
                ? TrackingStopReason.sessionRevoked
                : TrackingStopReason.notAuthorized);

        if (state.isTrackingSessionOpen || state.health.isServiceRunning) {
          await stopTracking(reason: stopReason, message: result.message);
        } else if (!onlyStopIfActive) {
          state = state.copyWith(
            authorization: result,
            lifecycle: BackgroundTrackingLifecycle.stoppedByPolicy,
            stopReason: stopReason,
            statusMessage: result.message,
            health: state.health.copyWith(
              lastAuthorizationCheckAt: result.verifiedAt,
            ),
          );
        }
        return;
      }

      if (onlyStopIfActive || !state.isTrackingSessionOpen) {
        state = state.copyWith(
          authorization: result,
          lifecycle: state.health.isServiceRunning
              ? (state.health.isGpsEnabled
                  ? BackgroundTrackingLifecycle.active
                  : BackgroundTrackingLifecycle.pausedGpsDisabled)
              : state.lifecycle,
          health: state.health.copyWith(
            lastAuthorizationCheckAt: result.verifiedAt,
            isNetworkConnected: true,
          ),
        );
      }
    } on AppException catch (e) {
      if (e.isNetworkError &&
          (state.isTrackingSessionOpen || state.health.isServiceRunning)) {
        state = state.copyWith(
          lifecycle: BackgroundTrackingLifecycle.pausedNetworkOffline,
          statusMessage:
              'Network disconnected. Local GPS service continues until shift status can be re-verified.',
          health: state.health.copyWith(isNetworkConnected: false),
        );
      }
    }
  }

  void _handleNativeEvent(Map<String, dynamic> event) {
    final type = event['type']?.toString() ?? '';
    final snapMap = event['snapshot'] is Map
        ? Map<String, dynamic>.from(event['snapshot'] as Map)
        : const <String, dynamic>{};

    final previousConnected = state.health.isNetworkConnected;
    var updatedHealth = _mergeHealthFromNativeMap(state.health, snapMap);

    if (type == 'stopped') {
      final rawReason = event['reason']?.toString() ?? '';
      final msg = event['message']?.toString() ?? 'Background tracking stopped.';
      final reason = switch (rawReason) {
        'permission_revoked' => TrackingStopReason.permissionRevoked,
        'punched_out' => TrackingStopReason.punchedOut,
        'session_revoked' => TrackingStopReason.sessionRevoked,
        'explicit_logout' => TrackingStopReason.explicitLogout,
        _ => TrackingStopReason.manualStop,
      };
      _authWatchdogTimer?.cancel();
      _authWatchdogTimer = null;
      state = state.copyWith(
        lifecycle: reason == TrackingStopReason.manualStop
            ? BackgroundTrackingLifecycle.idle
            : BackgroundTrackingLifecycle.stoppedByPolicy,
        stopReason: reason,
        statusMessage: msg,
        health: updatedHealth.copyWith(isServiceRunning: false),
      );
      return;
    }

    if (type == 'location' && event['location'] is Map) {
      final locMap = Map<String, dynamic>.from(event['location'] as Map);
      final lat = (locMap['latitude'] as num?)?.toDouble() ?? double.nan;
      final lng = (locMap['longitude'] as num?)?.toDouble() ?? double.nan;
      final acc = (locMap['accuracy'] as num?)?.toDouble() ?? -1.0;
      final tsMs = (locMap['timestampMs'] as num?)?.toInt() ?? 0;

      final sample = RawLocationSample(
        latitude: lat,
        longitude: lng,
        accuracy: acc,
        timestamp: tsMs > 0
            ? DateTime.fromMillisecondsSinceEpoch(tsMs, isUtc: true).toLocal()
            : DateTime.now(),
        altitude: (locMap['altitude'] as num?)?.toDouble(),
        altitudeAccuracy: (locMap['altitudeAccuracy'] as num?)?.toDouble(),
        speed: (locMap['speed'] as num?)?.toDouble(),
        speedAccuracy: (locMap['speedAccuracy'] as num?)?.toDouble(),
        isMocked: locMap['isMocked'] == true,
      );

      final validation = LocationValidator.validateSample(
        sample,
        accuracyThresholdMeters: state.accuracyThresholdMeters,
      );

      if (!validation.isValid || validation.reading == null) {
        updatedHealth = updatedHealth.copyWith(
          rejectedFixesCount: updatedHealth.rejectedFixesCount + 1,
        );
        state = state.copyWith(
          statusMessage:
              validation.issue?.message ?? 'Rejected invalid GPS coordinate.',
          health: updatedHealth,
        );
        return;
      }

      final reading = validation.reading!;
      updatedHealth = updatedHealth.copyWith(
        lastSuccessfulLocationAt: reading.timestamp,
        lastFixReading: reading,
        lastVerifiedFixReading:
            reading.canVerifyOfficeEntryOrExit ? reading : null,
      );

      final authSession = ref.read(authControllerProvider).session;
      final empId = state.authorization?.employeeId.isNotEmpty == true
          ? state.authorization!.employeeId
          : (authSession?.user.employeeId ?? '');
      final devRegId = authSession?.deviceSession?.registrationId ?? '';
      final trkSessionId = state.trackingSessionId ?? '';

      if (empId.isNotEmpty &&
          devRegId.isNotEmpty &&
          trkSessionId.isNotEmpty) {
        unawaited(
          ref
              .read(syncControllerProvider.notifier)
              .recordCapturedReading(
                reading: reading,
                employeeId: empId,
                deviceRegistrationId: devRegId,
                trackingSessionId: trkSessionId,
                isOnline: updatedHealth.isNetworkConnected,
              )
              .catchError((_) {}),
        );
      }
    }

    if (previousConnected != updatedHealth.isNetworkConnected) {
      unawaited(
        ref
            .read(syncControllerProvider.notifier)
            .onConnectivityChanged(updatedHealth.isNetworkConnected)
            .catchError((_) {}),
      );
    }

    BackgroundTrackingLifecycle nextLifecycle = state.lifecycle;
    String nextMessage = state.statusMessage;

    if (updatedHealth.isServiceRunning) {
      if (!updatedHealth.hasForegroundPermission) {
        unawaited(
          stopTracking(
            reason: TrackingStopReason.permissionRevoked,
            message: 'Location permission was revoked.',
          ),
        );
        return;
      } else if (!updatedHealth.isGpsEnabled) {
        nextLifecycle = BackgroundTrackingLifecycle.pausedGpsDisabled;
        nextMessage =
            'Device GPS is disabled. Foreground service is waiting for Location Services.';
      } else if (!updatedHealth.isNetworkConnected) {
        nextLifecycle = BackgroundTrackingLifecycle.pausedNetworkOffline;
        nextMessage =
            'Network offline. Monitoring local GPS coordinates until connection returns.';
      } else {
        nextLifecycle = BackgroundTrackingLifecycle.active;
        if (updatedHealth.lastVerifiedFixReading != null) {
          nextMessage =
              'Active tracking (${state.intervalSeconds}s) · Verified fix (${updatedHealth.lastVerifiedFixReading!.formattedAccuracy})';
        } else if (updatedHealth.lastFixReading != null) {
          nextMessage =
              'Active tracking (${state.intervalSeconds}s) · Waiting for <=${state.accuracyThresholdMeters.toStringAsFixed(0)}m fix (current ${updatedHealth.lastFixReading!.formattedAccuracy})';
        } else {
          nextMessage =
              'Active tracking (${state.intervalSeconds}s) · Acquiring GPS fix...';
        }
      }
    }

    state = state.copyWith(
      lifecycle: nextLifecycle,
      statusMessage: nextMessage,
      health: updatedHealth,
    );

    // Automatically re-verify backend authorization when connectivity recovers.
    if (!previousConnected &&
        updatedHealth.isNetworkConnected &&
        updatedHealth.isServiceRunning) {
      unawaited(_verifyAuthorizationState(onlyStopIfActive: true));
    }
  }

  TrackingHealthMetrics _mergeHealthFromNativeMap(
    TrackingHealthMetrics current,
    Map<String, dynamic> map,
  ) {
    if (map.isEmpty) {
      return current;
    }

    DateTime? parseEpoch(Object? raw) {
      if (raw is num && raw.toInt() > 0) {
        return DateTime.fromMillisecondsSinceEpoch(raw.toInt(), isUtc: true)
            .toLocal();
      }
      return null;
    }

    final double? lat = (map['lastLatitude'] as num?)?.toDouble();
    final double? lng = (map['lastLongitude'] as num?)?.toDouble();
    final double? acc = (map['lastAccuracyMeters'] as num?)?.toDouble();
    final DateTime? fixTs = parseEpoch(map['lastFixTimestampMs']);

    LocationReading? restoredReading = current.lastFixReading;
    LocationReading? restoredVerified = current.lastVerifiedFixReading;
    if (restoredReading == null &&
        lat != null &&
        lng != null &&
        acc != null &&
        fixTs != null) {
      final validated = LocationValidator.validateSample(
        RawLocationSample(
          latitude: lat,
          longitude: lng,
          accuracy: acc,
          timestamp: fixTs,
        ),
        accuracyThresholdMeters: state.accuracyThresholdMeters,
      );
      if (validated.isValid && validated.reading != null) {
        restoredReading = validated.reading;
        if (validated.reading!.canVerifyOfficeEntryOrExit) {
          restoredVerified = validated.reading;
        }
      }
    }

    return current.copyWith(
      isServiceRunning: map['isServiceRunning'] == true,
      startedAt: parseEpoch(map['startedAtMs']) ?? current.startedAt,
      lastHeartbeatAt:
          parseEpoch(map['lastHeartbeatMs']) ?? current.lastHeartbeatAt,
      lastSuccessfulLocationAt: fixTs ?? current.lastSuccessfulLocationAt,
      lastFixReading: restoredReading,
      lastVerifiedFixReading: restoredVerified,
      totalFixesReceived: (map['totalFixes'] as num?)?.toInt() ??
          current.totalFixesReceived,
      hasForegroundPermission: map.containsKey('hasForegroundPermission')
          ? map['hasForegroundPermission'] == true
          : current.hasForegroundPermission,
      hasBackgroundPermission: map.containsKey('hasBackgroundPermission')
          ? map['hasBackgroundPermission'] == true
          : current.hasBackgroundPermission,
      hasNotificationPermission: map.containsKey('hasNotificationPermission')
          ? map['hasNotificationPermission'] == true
          : current.hasNotificationPermission,
      isGpsEnabled: map.containsKey('isGpsEnabled')
          ? map['isGpsEnabled'] == true
          : current.isGpsEnabled,
      isIgnoringBatteryOptimizations:
          map.containsKey('isIgnoringBatteryOptimizations')
              ? map['isIgnoringBatteryOptimizations'] == true
              : current.isIgnoringBatteryOptimizations,
      isBatterySaverEnabled: map.containsKey('isBatterySaverEnabled')
          ? map['isBatterySaverEnabled'] == true
          : current.isBatterySaverEnabled,
      isNetworkConnected: map.containsKey('isNetworkConnected')
          ? map['isNetworkConnected'] == true
          : current.isNetworkConnected,
      wasInterruptedUnexpectedly: map['wasInterruptedUnexpectedly'] == true,
      interruptionReason:
          map['interruptionReason']?.toString() ?? current.interruptionReason,
    );
  }
}

final backgroundTrackingControllerProvider = NotifierProvider<
    BackgroundTrackingController, BackgroundTrackingSnapshot>(
  BackgroundTrackingController.new,
);
