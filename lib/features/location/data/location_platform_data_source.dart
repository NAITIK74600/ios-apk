import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart' as ph;

import '../domain/location_permission_state.dart';
import '../domain/location_validator.dart';

class PermissionStatusSnapshot {
  const PermissionStatusSnapshot({
    required this.level,
    this.backgroundPermissionDeniedOrRestricted = false,
  });

  final LocationPermissionLevel level;
  final bool backgroundPermissionDeniedOrRestricted;
}

abstract interface class LocationPlatformGateway {
  Future<LocationServiceState> checkServiceStatus();

  Stream<LocationServiceState> watchServiceStatus();

  Future<PermissionStatusSnapshot> checkPermissions();

  Future<PermissionStatusSnapshot> requestForegroundPermission();

  Future<PermissionStatusSnapshot> requestBackgroundPermission();

  Future<RawLocationSample> getCurrentPosition({
    required Duration timeout,
  });

  Stream<RawLocationSample> getPositionStream({
    required Duration interval,
  });

  Future<bool> openLocationSettings();

  Future<bool> openAppSettings();
}

class GeolocatorPlatformDataSource implements LocationPlatformGateway {
  const GeolocatorPlatformDataSource();

  @override
  Future<LocationServiceState> checkServiceStatus() async {
    final enabled = await Geolocator.isLocationServiceEnabled();
    return enabled
        ? LocationServiceState.enabled
        : LocationServiceState.disabled;
  }

  @override
  Stream<LocationServiceState> watchServiceStatus() {
    return Geolocator.getServiceStatusStream().map(
      (ServiceStatus status) => status == ServiceStatus.enabled
          ? LocationServiceState.enabled
          : LocationServiceState.disabled,
    );
  }

  @override
  Future<PermissionStatusSnapshot> checkPermissions() async {
    final geoPermission = await Geolocator.checkPermission();
    final ph.PermissionStatus whenInUseStatus =
        await ph.Permission.locationWhenInUse.status;
    final ph.PermissionStatus alwaysStatus =
        await ph.Permission.locationAlways.status;

    return _resolvePermissionSnapshot(
      geoPermission: geoPermission,
      whenInUseStatus: whenInUseStatus,
      alwaysStatus: alwaysStatus,
    );
  }

  @override
  Future<PermissionStatusSnapshot> requestForegroundPermission() async {
    final whenInUseStatus = await ph.Permission.locationWhenInUse.request();
    final geoPermission = await Geolocator.checkPermission();
    final alwaysStatus = await ph.Permission.locationAlways.status;

    return _resolvePermissionSnapshot(
      geoPermission: geoPermission,
      whenInUseStatus: whenInUseStatus,
      alwaysStatus: alwaysStatus,
    );
  }

  @override
  Future<PermissionStatusSnapshot> requestBackgroundPermission() async {
    // Android 10+ requires foreground location permission BEFORE requesting
    // ACCESS_BACKGROUND_LOCATION; otherwise the OS ignores the request.
    var whenInUseStatus = await ph.Permission.locationWhenInUse.status;
    if (!whenInUseStatus.isGranted) {
      whenInUseStatus = await ph.Permission.locationWhenInUse.request();
      if (!whenInUseStatus.isGranted) {
        final geoPermission = await Geolocator.checkPermission();
        return _resolvePermissionSnapshot(
          geoPermission: geoPermission,
          whenInUseStatus: whenInUseStatus,
          alwaysStatus: ph.PermissionStatus.denied,
        );
      }
    }

    final alwaysStatus = await ph.Permission.locationAlways.request();
    final geoPermission = await Geolocator.checkPermission();

    return _resolvePermissionSnapshot(
      geoPermission: geoPermission,
      whenInUseStatus: whenInUseStatus,
      alwaysStatus: alwaysStatus,
    );
  }

  @override
  Future<RawLocationSample> getCurrentPosition({
    required Duration timeout,
  }) async {
    final Position position = await Geolocator.getCurrentPosition(
      locationSettings: _buildLocationSettings(
        interval: const Duration(seconds: 10),
        timeout: timeout,
      ),
    );
    return _toSample(position);
  }

  @override
  Stream<RawLocationSample> getPositionStream({
    required Duration interval,
  }) {
    final int safeTimeoutSeconds =
        interval.inSeconds + 20 < 30 ? 30 : interval.inSeconds + 20;
    return Geolocator.getPositionStream(
      locationSettings: _buildLocationSettings(
        interval: interval,
        timeout: Duration(seconds: safeTimeoutSeconds),
      ),
    ).map(_toSample);
  }

  @override
  Future<bool> openLocationSettings() {
    return Geolocator.openLocationSettings();
  }

  @override
  Future<bool> openAppSettings() {
    return ph.openAppSettings();
  }

  LocationSettings _buildLocationSettings({
    required Duration interval,
    Duration? timeout,
  }) {
    // Foreground-active settings only in Phase 04 (no foregroundNotificationConfig
    // or persistent background service yet).
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return AndroidSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 0,
        intervalDuration: interval,
        timeLimit: timeout,
      );
    }
    return LocationSettings(
      accuracy: LocationAccuracy.high,
      distanceFilter: 0,
      timeLimit: timeout,
    );
  }

  PermissionStatusSnapshot _resolvePermissionSnapshot({
    required LocationPermission geoPermission,
    required ph.PermissionStatus whenInUseStatus,
    required ph.PermissionStatus alwaysStatus,
  }) {
    if (geoPermission == LocationPermission.always || alwaysStatus.isGranted) {
      return const PermissionStatusSnapshot(
        level: LocationPermissionLevel.alwaysGranted,
        backgroundPermissionDeniedOrRestricted: false,
      );
    }

    if (geoPermission == LocationPermission.whileInUse ||
        whenInUseStatus.isGranted ||
        whenInUseStatus.isLimited) {
      return PermissionStatusSnapshot(
        level: LocationPermissionLevel.foregroundOnly,
        backgroundPermissionDeniedOrRestricted:
            alwaysStatus.isPermanentlyDenied || alwaysStatus.isRestricted,
      );
    }

    if (geoPermission == LocationPermission.deniedForever ||
        whenInUseStatus.isPermanentlyDenied) {
      return const PermissionStatusSnapshot(
        level: LocationPermissionLevel.permanentlyDenied,
      );
    }

    return const PermissionStatusSnapshot(
      level: LocationPermissionLevel.denied,
    );
  }

  RawLocationSample _toSample(Position position) {
    return RawLocationSample(
      latitude: position.latitude,
      longitude: position.longitude,
      accuracy: position.accuracy,
      timestamp: position.timestamp,
      altitude: position.altitude,
      altitudeAccuracy: position.altitudeAccuracy,
      speed: position.speed,
      speedAccuracy: position.speedAccuracy,
      isMocked: position.isMocked,
    );
  }
}
