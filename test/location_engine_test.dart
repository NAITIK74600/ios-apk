import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:edufyi_hr_gps_companion/core/config/app_config.dart';
import 'package:edufyi_hr_gps_companion/core/storage/secure_storage_service.dart';
import 'package:edufyi_hr_gps_companion/features/location/data/location_platform_data_source.dart';
import 'package:edufyi_hr_gps_companion/features/location/data/location_repository_impl.dart';
import 'package:edufyi_hr_gps_companion/features/location/domain/location_permission_state.dart';
import 'package:edufyi_hr_gps_companion/features/location/domain/location_reading.dart';
import 'package:edufyi_hr_gps_companion/features/location/domain/location_validator.dart';
import 'package:edufyi_hr_gps_companion/features/location/presentation/location_controller.dart';
import 'package:edufyi_hr_gps_companion/features/attendance/presentation/location_readiness_sheet.dart';

class _InMemoryLocationStorage implements SecureStorageService {
  int? _intervalSeconds;
  double? _accuracyThreshold;

  @override
  Future<void> clearAuthSession() async {}

  @override
  Future<String> getOrCreateDeviceUuid() async => 'test-device-uuid';

  @override
  Future<String?> readAccessToken() async => null;

  @override
  Future<String?> readApiBaseUrl() async => null;

  @override
  Future<Map<String, dynamic>?> readDeviceSessionMap() async => null;

  @override
  Future<double?> readLocationAccuracyThresholdMeters() async =>
      _accuracyThreshold;

  @override
  Future<int?> readLocationIntervalSeconds() async => _intervalSeconds;

  @override
  Future<Map<String, dynamic>?> readUserMap() async => null;

  @override
  Future<String?> readVerifiedEmployeeId() async => null;

  @override
  Future<void> saveAccessToken(String token) async {}

  @override
  Future<void> saveApiBaseUrl(String? url) async {}

  @override
  Future<void> saveDeviceSessionMap(Map<String, dynamic> sessionMap) async {}

  @override
  Future<void> saveLocationAccuracyThresholdMeters(double meters) async {
    _accuracyThreshold = meters;
  }

  @override
  Future<void> saveLocationIntervalSeconds(int seconds) async {
    _intervalSeconds = seconds;
  }

  @override
  Future<void> saveUserMap(Map<String, dynamic> user) async {}

  @override
  Future<void> saveVerifiedEmployeeId(String employeeId) async {}

  @override
  Future<String> createEventUuid() async => 'evt-test-0001';

  @override
  Future<String> getOrCreateTrackingSessionId() async => 'trk-test-0001';

  @override
  Future<String?> readActiveTrackingSessionId() async => null;

  @override
  Future<Map<String, int>> readSyncPreferences() async => const <String, int>{};

  @override
  Future<void> saveActiveTrackingSessionId(String? sessionId) async {}

  @override
  Future<void> saveSyncPreferences({
    required int maxEvents,
    required int batchSize,
    required int retentionHours,
  }) async {}
}

class _FakeLocationPlatformGateway implements LocationPlatformGateway {
  LocationServiceState serviceState = LocationServiceState.enabled;
  PermissionStatusSnapshot permission = const PermissionStatusSnapshot(
    level: LocationPermissionLevel.foregroundOnly,
  );
  PermissionStatusSnapshot nextForegroundResult =
      const PermissionStatusSnapshot(
    level: LocationPermissionLevel.foregroundOnly,
  );
  PermissionStatusSnapshot nextBackgroundResult =
      const PermissionStatusSnapshot(
    level: LocationPermissionLevel.alwaysGranted,
  );

  Future<RawLocationSample> Function(Duration timeout)? onGetCurrentPosition;
  Duration? lastStreamInterval;
  bool openedLocationSettings = false;
  bool openedAppSettings = false;

  final StreamController<LocationServiceState> serviceStreamController =
      StreamController<LocationServiceState>.broadcast();
  final StreamController<RawLocationSample> positionStreamController =
      StreamController<RawLocationSample>.broadcast();

  @override
  Future<PermissionStatusSnapshot> checkPermissions() async => permission;

  @override
  Future<LocationServiceState> checkServiceStatus() async => serviceState;

  @override
  Future<RawLocationSample> getCurrentPosition({required Duration timeout}) {
    final handler = onGetCurrentPosition;
    if (handler != null) {
      return handler(timeout);
    }
    return Future<RawLocationSample>.value(
      RawLocationSample(
        latitude: 12.935242,
        longitude: 77.624481,
        accuracy: 14.5,
        timestamp: DateTime.utc(2026, 12, 5, 6, 30, 0),
        altitude: 915.2,
        altitudeAccuracy: 4.0,
        speed: 1.4,
        speedAccuracy: 0.3,
      ),
    );
  }

  @override
  Stream<RawLocationSample> getPositionStream({required Duration interval}) {
    lastStreamInterval = interval;
    return positionStreamController.stream;
  }

  @override
  Future<bool> openAppSettings() async {
    openedAppSettings = true;
    return true;
  }

  @override
  Future<bool> openLocationSettings() async {
    openedLocationSettings = true;
    return true;
  }

  @override
  Future<PermissionStatusSnapshot> requestBackgroundPermission() async {
    permission = nextBackgroundResult;
    return permission;
  }

  @override
  Future<PermissionStatusSnapshot> requestForegroundPermission() async {
    permission = nextForegroundResult;
    return permission;
  }

  @override
  Stream<LocationServiceState> watchServiceStatus() =>
      serviceStreamController.stream;

  Future<void> dispose() async {
    await serviceStreamController.close();
    await positionStreamController.close();
  }
}

void main() {
  group('LocationValidator', () {
    test('accepts accurate outdoor fix with original timestamp and telemetry', () {
      final originalTs = DateTime.utc(2026, 12, 5, 5, 15, 10);
      final result = LocationValidator.validateSample(
        RawLocationSample(
          latitude: 12.971598,
          longitude: 77.594566,
          accuracy: 12.0,
          timestamp: originalTs,
          altitude: 920.5,
          altitudeAccuracy: 3.5,
          speed: 1.6,
          speedAccuracy: 0.4,
        ),
        now: originalTs.add(const Duration(seconds: 2)),
      );

      expect(result.isValid, isTrue);
      expect(result.issue, isNull);
      expect(result.reading, isNotNull);
      expect(result.reading!.timestamp, originalTs);
      expect(result.reading!.accuracyMeters, 12.0);
      expect(result.reading!.altitudeMeters, 920.5);
      expect(result.reading!.speedMetersPerSecond, 1.6);
      expect(result.reading!.canVerifyOfficeEntryOrExit, isTrue);
      expect(result.reading!.accuracyQuality, LocationAccuracyQuality.excellent);
    });

    test('flags poor indoor accuracy and blocks office entry/exit verification', () {
      final ts = DateTime.utc(2026, 12, 5, 5, 20, 0);
      final result = LocationValidator.validateSample(
        RawLocationSample(
          latitude: 12.971598,
          longitude: 77.594566,
          accuracy: 135.0,
          timestamp: ts,
          altitude: 0.0,
          altitudeAccuracy: 0.0,
          speed: -1.0,
          speedAccuracy: 0.0,
        ),
        accuracyThresholdMeters: 50.0,
        now: ts,
      );

      expect(result.isValid, isTrue);
      expect(result.reading, isNotNull);
      expect(result.reading!.altitudeMeters, isNull);
      expect(result.reading!.speedMetersPerSecond, isNull);
      expect(result.reading!.canVerifyOfficeEntryOrExit, isFalse);
      expect(
        result.reading!.verificationEligibility,
        GeofenceVerificationEligibility.inaccurateFix,
      );
      expect(result.issue?.kind, LocationIssueKind.inaccurateLocation);
    });

    test('rejects invalid (0,0), out-of-range, NaN, and mock coordinates', () {
      final ts = DateTime.utc(2026, 12, 5, 5, 25, 0);

      final zeroResult = LocationValidator.validateSample(
        RawLocationSample(
          latitude: 0.0,
          longitude: 0.0,
          accuracy: 10.0,
          timestamp: ts,
        ),
        now: ts,
      );
      expect(zeroResult.isValid, isFalse);
      expect(zeroResult.reading, isNull);
      expect(zeroResult.issue?.kind, LocationIssueKind.invalidCoordinates);

      final outOfRangeResult = LocationValidator.validateSample(
        RawLocationSample(
          latitude: 95.0,
          longitude: 77.5,
          accuracy: 10.0,
          timestamp: ts,
        ),
        now: ts,
      );
      expect(outOfRangeResult.isValid, isFalse);
      expect(outOfRangeResult.reading, isNull);

      final nanResult = LocationValidator.validateSample(
        RawLocationSample(
          latitude: double.nan,
          longitude: 77.5,
          accuracy: 10.0,
          timestamp: ts,
        ),
        now: ts,
      );
      expect(nanResult.isValid, isFalse);

      final mockResult = LocationValidator.validateSample(
        RawLocationSample(
          latitude: 12.9716,
          longitude: 77.5946,
          accuracy: 5.0,
          timestamp: ts,
          isMocked: true,
        ),
        now: ts,
      );
      expect(mockResult.isValid, isFalse);
      expect(mockResult.reading, isNull);
      expect(mockResult.issue?.kind, LocationIssueKind.mockLocationDetected);
    });
  });

  group('LocationController scenarios', () {
    late _FakeLocationPlatformGateway gateway;
    late _InMemoryLocationStorage storage;
    late ProviderContainer container;

    setUp(() {
      gateway = _FakeLocationPlatformGateway();
      storage = _InMemoryLocationStorage();
      container = ProviderContainer(
        overrides: [
          secureStorageProvider.overrideWithValue(storage),
          locationPlatformGatewayProvider.overrideWithValue(gateway),
        ],
      );
    });

    tearDown(() async {
      container.dispose();
      await gateway.dispose();
    });

    test('defaults to 30s interval and updates interval dynamically', () async {
      container.read(locationControllerProvider);
      await Future<void>.delayed(Duration.zero);

      final initial = container.read(locationControllerProvider);
      expect(
        initial.updateIntervalSeconds,
        AppConfig.defaultLocationUpdateIntervalSeconds,
      );
      expect(initial.updateIntervalSeconds, 30);

      await container
          .read(locationControllerProvider.notifier)
          .setUpdateIntervalSeconds(15);
      expect(
        container.read(locationControllerProvider).updateIntervalSeconds,
        15,
      );
      expect(await storage.readLocationIntervalSeconds(), 15);
    });

    test('handles outdoor accurate then indoor inaccurate fix without corrupting verified fix',
        () async {
      final outdoorTs = DateTime.utc(2026, 12, 5, 6, 0, 0);
      final indoorTs = DateTime.utc(2026, 12, 5, 6, 1, 0);
      gateway.onGetCurrentPosition = (_) async => RawLocationSample(
            latitude: 12.935242,
            longitude: 77.624481,
            accuracy: 11.2,
            timestamp: outdoorTs,
          );

      final notifier = container.read(locationControllerProvider.notifier);
      await notifier.refreshEnvironmentStatus();
      await notifier.fetchCurrentLocation();

      var state = container.read(locationControllerProvider);
      expect(state.currentReading?.timestamp, outdoorTs);
      expect(state.lastVerifiedReading?.timestamp, outdoorTs);
      expect(state.activeIssue, isNull);

      gateway.onGetCurrentPosition = (_) async => RawLocationSample(
            latitude: 12.935900,
            longitude: 77.625100,
            accuracy: 145.0,
            timestamp: indoorTs,
          );
      await notifier.fetchCurrentLocation();

      state = container.read(locationControllerProvider);
      expect(state.currentReading?.timestamp, indoorTs);
      expect(state.currentReading?.canVerifyOfficeEntryOrExit, isFalse);
      expect(state.activeIssue?.kind, LocationIssueKind.inaccurateLocation);
      expect(state.lastVerifiedReading?.timestamp, outdoorTs);
      expect(state.lastVerifiedReading?.accuracyMeters, 11.2);
    });

    test('handles permission denial, permanent denial, GPS disabled, and timeout cleanly',
        () async {
      gateway.permission = const PermissionStatusSnapshot(
        level: LocationPermissionLevel.denied,
      );
      final notifier = container.read(locationControllerProvider.notifier);
      await notifier.refreshEnvironmentStatus();

      await notifier.fetchCurrentLocation();
      var state = container.read(locationControllerProvider);
      expect(state.fetchStatus, LocationFetchStatus.permissionRequired);
      expect(state.currentReading, isNull);

      gateway.nextForegroundResult = const PermissionStatusSnapshot(
        level: LocationPermissionLevel.permanentlyDenied,
      );
      await notifier.requestForegroundPermission();
      state = container.read(locationControllerProvider);
      expect(state.permissionLevel, LocationPermissionLevel.permanentlyDenied);
      expect(
        state.activeIssue?.kind,
        LocationIssueKind.permissionPermanentlyDenied,
      );

      gateway.permission = const PermissionStatusSnapshot(
        level: LocationPermissionLevel.alwaysGranted,
      );
      gateway.serviceState = LocationServiceState.disabled;
      await notifier.refreshEnvironmentStatus();
      await notifier.fetchCurrentLocation();
      state = container.read(locationControllerProvider);
      expect(state.fetchStatus, LocationFetchStatus.serviceDisabled);
      expect(state.currentReading, isNull);

      gateway.serviceState = LocationServiceState.enabled;
      gateway.onGetCurrentPosition =
          (_) async => throw TimeoutException('GPS timeout');
      await notifier.refreshEnvironmentStatus();
      await notifier.fetchCurrentLocation();
      state = container.read(locationControllerProvider);
      expect(state.fetchStatus, LocationFetchStatus.timeout);
      expect(state.activeIssue?.kind, LocationIssueKind.timeout);
      expect(state.currentReading, isNull);
    });

    test('stops active monitoring immediately when GPS service is turned off',
        () async {
      gateway.permission = const PermissionStatusSnapshot(
        level: LocationPermissionLevel.alwaysGranted,
      );
      final notifier = container.read(locationControllerProvider.notifier);
      await Future<void>.delayed(Duration.zero);
      await notifier.startMonitoring();

      expect(container.read(locationControllerProvider).isMonitoring, isTrue);
      expect(gateway.lastStreamInterval, const Duration(seconds: 30));

      gateway.serviceStreamController.add(LocationServiceState.disabled);
      await Future<void>.delayed(Duration.zero);

      final state = container.read(locationControllerProvider);
      expect(state.isMonitoring, isFalse);
      expect(state.fetchStatus, LocationFetchStatus.serviceDisabled);
      expect(state.activeIssue?.kind, LocationIssueKind.gpsServiceDisabled);
    });
  });

  group('LocationReadinessSheet UI', () {
    testWidgets('displays permission, service status, and verification check',
        (WidgetTester tester) async {
      final gateway = _FakeLocationPlatformGateway()
        ..permission = const PermissionStatusSnapshot(
          level: LocationPermissionLevel.foregroundOnly,
        )
        ..serviceState = LocationServiceState.enabled;
      final storage = _InMemoryLocationStorage();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            secureStorageProvider.overrideWithValue(storage),
            locationPlatformGatewayProvider.overrideWithValue(gateway),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: LocationReadinessSheet(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Location & Permissions'), findsOneWidget);
      expect(find.text('Permission: While Using App'), findsOneWidget);
      expect(find.text('Device GPS: Enabled'), findsOneWidget);

      final verifyButton = find.text('Verify Current Location');
      await tester.ensureVisible(verifyButton);
      await tester.pumpAndSettle();
      await tester.tap(verifyButton);
      await tester.pumpAndSettle();

      expect(find.textContaining('Office Location Verified'), findsOneWidget);

      await gateway.dispose();
    });
  });
}
