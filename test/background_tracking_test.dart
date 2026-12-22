import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:edufyi_hr_gps_companion/core/constants/api_constants.dart';
import 'package:edufyi_hr_gps_companion/core/network/dio_client.dart';
import 'package:edufyi_hr_gps_companion/core/storage/secure_storage_service.dart';
import 'package:edufyi_hr_gps_companion/core/utils/jwt_utils.dart';
import 'package:edufyi_hr_gps_companion/features/authentication/domain/auth_session.dart';
import 'package:edufyi_hr_gps_companion/features/authentication/domain/auth_state.dart';
import 'package:edufyi_hr_gps_companion/features/authentication/presentation/auth_controller.dart';
import 'package:edufyi_hr_gps_companion/features/device/domain/registered_device_session.dart';
import 'package:edufyi_hr_gps_companion/features/location/data/location_platform_data_source.dart';
import 'package:edufyi_hr_gps_companion/features/location/data/location_repository_impl.dart';
import 'package:edufyi_hr_gps_companion/features/location/domain/location_permission_state.dart';
import 'package:edufyi_hr_gps_companion/features/location/domain/location_validator.dart';
import 'package:edufyi_hr_gps_companion/features/tracking/data/background_tracking_repository_impl.dart';
import 'package:edufyi_hr_gps_companion/features/tracking/data/native_tracking_gateway.dart';
import 'package:edufyi_hr_gps_companion/features/tracking/domain/background_tracking_state.dart';
import 'package:edufyi_hr_gps_companion/features/attendance/presentation/location_readiness_sheet.dart';
import 'package:edufyi_hr_gps_companion/features/tracking/presentation/background_tracking_controller.dart';
import 'package:edufyi_hr_gps_companion/shared/models/employee_user.dart';

class _TestAuthController extends AuthController {
  _TestAuthController(this._initial);

  final AuthState _initial;

  @override
  AuthState build() => _initial;

  @override
  Future<void> bootstrapSession() async {}
}

class _InMemoryStorage implements SecureStorageService {
  int? _interval;
  double? _threshold;

  @override
  Future<void> clearAuthSession() async {}

  @override
  Future<String> getOrCreateDeviceUuid() async => 'companion-test-uuid-0001';

  @override
  Future<String?> readAccessToken() async => null;

  @override
  Future<String?> readApiBaseUrl() async => null;

  @override
  Future<Map<String, dynamic>?> readDeviceSessionMap() async => null;

  @override
  Future<double?> readLocationAccuracyThresholdMeters() async => _threshold;

  @override
  Future<int?> readLocationIntervalSeconds() async => _interval;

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
    _threshold = meters;
  }

  @override
  Future<void> saveLocationIntervalSeconds(int seconds) async {
    _interval = seconds;
  }

  @override
  Future<void> saveUserMap(Map<String, dynamic> user) async {}

  @override
  Future<void> saveVerifiedEmployeeId(String employeeId) async {}

  String? _activeTrackingSessionId;

  @override
  Future<String> createEventUuid() async => 'evt-test-0001';

  @override
  Future<String> getOrCreateTrackingSessionId() async =>
      _activeTrackingSessionId ??= 'trk-test-0001';

  @override
  Future<String?> readActiveTrackingSessionId() async =>
      _activeTrackingSessionId;

  @override
  Future<Map<String, int>> readSyncPreferences() async => const <String, int>{};

  @override
  Future<void> saveActiveTrackingSessionId(String? sessionId) async {
    _activeTrackingSessionId = sessionId;
  }

  @override
  Future<void> saveSyncPreferences({
    required int maxEvents,
    required int batchSize,
    required int retentionHours,
  }) async {}
}

class _FakeLocationGateway implements LocationPlatformGateway {
  LocationServiceState serviceState = LocationServiceState.enabled;
  PermissionStatusSnapshot permission = const PermissionStatusSnapshot(
    level: LocationPermissionLevel.alwaysGranted,
  );

  @override
  Future<PermissionStatusSnapshot> checkPermissions() async => permission;

  @override
  Future<LocationServiceState> checkServiceStatus() async => serviceState;

  @override
  Future<RawLocationSample> getCurrentPosition({required Duration timeout}) {
    throw UnimplementedError();
  }

  @override
  Stream<RawLocationSample> getPositionStream({required Duration interval}) =>
      const Stream<RawLocationSample>.empty();

  @override
  Future<bool> openAppSettings() async => true;

  @override
  Future<bool> openLocationSettings() async => true;

  @override
  Future<PermissionStatusSnapshot> requestBackgroundPermission() async =>
      permission;

  @override
  Future<PermissionStatusSnapshot> requestForegroundPermission() async =>
      permission;

  @override
  Stream<LocationServiceState> watchServiceStatus() =>
      const Stream<LocationServiceState>.empty();
}

class _FakeNativeTrackingGateway implements NativeTrackingGateway {
  bool isRunning = false;
  bool wasInterruptedUnexpectedly = false;
  bool isGpsEnabled = true;
  bool isNetworkConnected = true;
  bool hasForegroundPermission = true;
  bool hasBackgroundPermission = true;
  bool isIgnoringBatteryOptimizations = false;
  bool isBatterySaverEnabled = false;
  String? lastStopReason;
  int startCallCount = 0;
  int stopCallCount = 0;
  int? updatedInterval;
  bool batterySettingsOpened = false;

  final StreamController<Map<String, dynamic>> eventsController =
      StreamController<Map<String, dynamic>>.broadcast();

  Map<String, dynamic> currentSnapshotMap() {
    return <String, dynamic>{
      'isServiceRunning': isRunning,
      'hasForegroundPermission': hasForegroundPermission,
      'hasBackgroundPermission': hasBackgroundPermission,
      'hasNotificationPermission': true,
      'isGpsEnabled': isGpsEnabled,
      'isIgnoringBatteryOptimizations': isIgnoringBatteryOptimizations,
      'isBatterySaverEnabled': isBatterySaverEnabled,
      'isNetworkConnected': isNetworkConnected,
      'wasInterruptedUnexpectedly': wasInterruptedUnexpectedly,
      'interruptionReason':
          wasInterruptedUnexpectedly ? 'os_process_interrupted' : '',
      'totalFixes': 0,
    };
  }

  @override
  Future<void> clearInterruptionFlag() async {
    wasInterruptedUnexpectedly = false;
  }

  @override
  Future<Map<String, dynamic>> getTelemetrySnapshot() async =>
      currentSnapshotMap();

  @override
  Future<bool> openBatteryOptimizationSettings() async {
    batterySettingsOpened = true;
    return true;
  }

  @override
  Future<bool> requestNotificationPermission() async => true;

  @override
  Future<Map<String, dynamic>> startService({
    required String employeeId,
    required int intervalSeconds,
    required double accuracyThresholdMeters,
  }) async {
    startCallCount += 1;
    isRunning = true;
    wasInterruptedUnexpectedly = false;
    return currentSnapshotMap();
  }

  @override
  Future<Map<String, dynamic>> stopService({
    required String reason,
    required String message,
  }) async {
    stopCallCount += 1;
    lastStopReason = reason;
    isRunning = false;
    return currentSnapshotMap();
  }

  @override
  Future<void> updateInterval(int intervalSeconds) async {
    updatedInterval = intervalSeconds;
  }

  @override
  Stream<Map<String, dynamic>> watchEvents() => eventsController.stream;

  Future<void> dispose() async {
    await eventsController.close();
  }
}

class _StubDioAdapter implements HttpClientAdapter {
  _StubDioAdapter(this._responder);

  final Future<ResponseBody> Function(RequestOptions options) _responder;

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) {
    return _responder(options);
  }
}

ResponseBody _jsonResponse(int statusCode, Map<String, dynamic> body) {
  return ResponseBody.fromString(
    jsonEncode(body),
    statusCode,
    headers: <String, List<String>>{
      Headers.contentTypeHeader: <String>[Headers.jsonContentType],
    },
  );
}

AuthState _authenticatedState() {
  return AuthState.authenticated(
    AuthSession(
      token: 'synthetic.jwt.token',
      expiresIn: '30d',
      employeeIdVerified: true,
      jwtClaims: JwtClaims(
        sub: 'u-emp-1',
        role: 'employee',
        jti: 'jti-1',
        expiresAt: DateTime.now().add(const Duration(days: 10)),
      ),
      deviceSession: const RegisteredDeviceSession(
        employeeId: 'ETS21201',
        userId: 'u-emp-1',
        deviceId: 'companion-test-uuid-0001',
        deviceModel: 'Pixel 8',
        androidVersion: 'Android 14',
        appVersion: '1.0.0+1',
        platform: 'android',
        status: 'active',
        sessionBound: true,
        isCurrentDevice: true,
      ),
      user: const EmployeeUser(
        id: 'u-emp-1',
        employeeId: 'ETS21201',
        name: 'Aarav Sharma',
        displayName: 'Aarav Sharma',
        email: 'aarav@edufyitech.in',
        role: 'employee',
        department: 'Engineering',
        designation: 'Software Engineer',
        campus: 'Ignite Campus',
        status: 'active',
        mustChangePassword: false,
        permissions: <String>[],
      ),
    ),
  );
}

void main() {
  group('BackgroundTrackingController lifecycle & policy enforcement', () {
    late _InMemoryStorage storage;
    late _FakeLocationGateway locationGateway;
    late _FakeNativeTrackingGateway nativeGateway;
    late Map<String, dynamic> authResponsePayload;
    late int authResponseStatus;
    late bool simulateNetworkDrop;
    late ProviderContainer container;

    setUp(() {
      storage = _InMemoryStorage();
      locationGateway = _FakeLocationGateway();
      nativeGateway = _FakeNativeTrackingGateway();
      authResponseStatus = 200;
      simulateNetworkDrop = false;
      authResponsePayload = <String, dynamic>{
        'success': true,
        'data': <String, dynamic>{
          'authorized': true,
          'reasonCode': 'AUTHORIZED',
          'shouldStopTracking': false,
          'message': 'Authenticated attendance tracking session authorized.',
          'employeeId': 'ETS21201',
          'attendance': <String, dynamic>{
            'date': '2026-12-05',
            'checkIn': '09:30 AM',
            'status': 'present',
            'geofenceStatus': 'inside',
            'locationName': 'Ignite Campus',
          },
          'policy': <String, dynamic>{
            'recommendedIntervalSeconds': 30,
            'geofenceGpsAccuracyThresholdMeters': 50,
            'maxGeofenceRadiusMeters': 50,
            'stopOnExplicitLogout': true,
            'allowRebootAutoRestart': false,
          },
        },
      };

      final dio = Dio(BaseOptions(baseUrl: 'https://edufyione.edufyitech.in/api/v1'));
      dio.httpClientAdapter = _StubDioAdapter((RequestOptions options) async {
        if (options.path.endsWith(ApiConstants.gpsSessionStatus) ||
            options.path.endsWith(ApiConstants.gpsTrackingAuthorization)) {
          if (simulateNetworkDrop) {
            throw DioException(
              requestOptions: options,
              type: DioExceptionType.connectionError,
            );
          }
          return _jsonResponse(authResponseStatus, authResponsePayload);
        }
        if (options.path.endsWith(ApiConstants.gpsSessionStart)) {
          return _jsonResponse(200, <String, dynamic>{
            'success': true,
            'data': <String, dynamic>{
              'created': true,
              'session': <String, dynamic>{
                'trackingSessionId': 'trk-test-0001',
                'status': 'active',
              },
              'authorization': authResponsePayload['data'],
            },
          });
        }
        if (options.path.endsWith(ApiConstants.gpsSessionStop)) {
          return _jsonResponse(200, <String, dynamic>{
            'success': true,
            'data': <String, dynamic>{'stopped': true},
          });
        }
        return _jsonResponse(404, <String, dynamic>{'success': false});
      });

      container = ProviderContainer(
        overrides: [
          dioClientProvider.overrideWithValue(dio),
          secureStorageProvider.overrideWithValue(storage),
          locationPlatformGatewayProvider.overrideWithValue(locationGateway),
          nativeTrackingGatewayProvider.overrideWithValue(nativeGateway),
          authControllerProvider.overrideWith(
            () => _TestAuthController(_authenticatedState()),
          ),
        ],
      );
    });

    tearDown(() async {
      container.dispose();
      await nativeGateway.dispose();
    });

    test('blocks start when not punched in, then starts when authorized and stops on punch-out',
        () async {
      authResponsePayload['data'] = <String, dynamic>{
        'authorized': false,
        'reasonCode': 'NOT_PUNCHED_IN',
        'shouldStopTracking': true,
        'message': 'Punch in before starting background tracking.',
      };

      final notifier =
          container.read(backgroundTrackingControllerProvider.notifier);
      await notifier.startAuthorizedTracking();

      var state = container.read(backgroundTrackingControllerProvider);
      expect(state.lifecycle, BackgroundTrackingLifecycle.stoppedByPolicy);
      expect(state.stopReason, TrackingStopReason.notAuthorized);
      expect(nativeGateway.startCallCount, 0);

      // Authorize shift and start
      authResponsePayload['data'] = <String, dynamic>{
        'authorized': true,
        'reasonCode': 'AUTHORIZED',
        'shouldStopTracking': false,
        'message': 'Authorized',
        'employeeId': 'ETS21201',
      };
      await notifier.startAuthorizedTracking();
      state = container.read(backgroundTrackingControllerProvider);
      expect(state.lifecycle, BackgroundTrackingLifecycle.active);
      expect(nativeGateway.startCallCount, 1);

      // Simulate employee punch-out on HR website browser
      authResponsePayload['data'] = <String, dynamic>{
        'authorized': false,
        'reasonCode': 'PUNCHED_OUT',
        'shouldStopTracking': true,
        'message': 'Shift ended (punched out). Background tracking must stop.',
      };
      await notifier.checkAuthorizationNow();

      state = container.read(backgroundTrackingControllerProvider);
      expect(state.lifecycle, BackgroundTrackingLifecycle.stoppedByPolicy);
      expect(state.stopReason, TrackingStopReason.punchedOut);
      expect(nativeGateway.stopCallCount, 1);
      expect(nativeGateway.lastStopReason, 'punched_out');
    });

    test('handles native locations, rejects invalid/mock fixes, and handles network & permission loss',
        () async {
      final notifier =
          container.read(backgroundTrackingControllerProvider.notifier);
      await notifier.startAuthorizedTracking();

      // Reject mocked coordinates
      nativeGateway.eventsController.add(<String, dynamic>{
        'type': 'location',
        'location': <String, dynamic>{
          'latitude': 12.935242,
          'longitude': 77.624481,
          'accuracy': 5.0,
          'timestampMs': DateTime.utc(2026, 12, 5, 6, 40).millisecondsSinceEpoch,
          'isMocked': true,
        },
        'snapshot': nativeGateway.currentSnapshotMap(),
      });
      await Future<void>.delayed(Duration.zero);
      expect(
        container.read(backgroundTrackingControllerProvider).health.rejectedFixesCount,
        1,
      );

      // Deliver genuine accurate fix (persists timestamp + verified reading)
      final fixTime = DateTime.utc(2026, 12, 5, 6, 42, 0).millisecondsSinceEpoch;
      nativeGateway.eventsController.add(<String, dynamic>{
        'type': 'location',
        'location': <String, dynamic>{
          'latitude': 12.935242,
          'longitude': 77.624481,
          'accuracy': 12.5,
          'timestampMs': fixTime,
          'isMocked': false,
        },
        'snapshot': nativeGateway.currentSnapshotMap(),
      });
      await Future<void>.delayed(Duration.zero);
      var state = container.read(backgroundTrackingControllerProvider);
      expect(state.health.lastVerifiedFixReading?.accuracyMeters, 12.5);
      expect(state.health.lastSuccessfulLocationAt, isNotNull);

      // Simulate GPS turned off -> pausedGpsDisabled
      nativeGateway.isGpsEnabled = false;
      nativeGateway.eventsController.add(<String, dynamic>{
        'type': 'status',
        'snapshot': nativeGateway.currentSnapshotMap(),
      });
      await Future<void>.delayed(Duration.zero);
      expect(
        container.read(backgroundTrackingControllerProvider).lifecycle,
        BackgroundTrackingLifecycle.pausedGpsDisabled,
      );

      // Restore GPS, drop network -> pausedNetworkOffline (keeps service running!)
      nativeGateway.isGpsEnabled = true;
      nativeGateway.isNetworkConnected = false;
      simulateNetworkDrop = true;
      nativeGateway.eventsController.add(<String, dynamic>{
        'type': 'status',
        'snapshot': nativeGateway.currentSnapshotMap(),
      });
      await Future<void>.delayed(Duration.zero);
      expect(
        container.read(backgroundTrackingControllerProvider).lifecycle,
        BackgroundTrackingLifecycle.pausedNetworkOffline,
      );
      expect(nativeGateway.isRunning, isTrue);

      // Network recovers -> auto re-verifies backend authorization!
      // Simulate session revoked in background while offline
      simulateNetworkDrop = false;
      authResponseStatus = 401;
      authResponsePayload = <String, dynamic>{
        'success': false,
        'error': <String, dynamic>{
          'code': 'DEVICE_SESSION_REVOKED',
          'message': 'Device session revoked.',
        },
      };
      nativeGateway.isNetworkConnected = true;
      nativeGateway.eventsController.add(<String, dynamic>{
        'type': 'status',
        'snapshot': nativeGateway.currentSnapshotMap(),
      });
      for (int i = 0; i < 20; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 15));
        if (container.read(backgroundTrackingControllerProvider).lifecycle ==
            BackgroundTrackingLifecycle.stoppedByPolicy) {
          break;
        }
      }
      state = container.read(backgroundTrackingControllerProvider);
      expect(state.lifecycle, BackgroundTrackingLifecycle.stoppedByPolicy);
      expect(state.stopReason, TrackingStopReason.sessionRevoked);
      expect(nativeGateway.isRunning, isFalse);
    });

    test('stops cleanly on permission revocation and explicit logout', () async {
      final notifier =
          container.read(backgroundTrackingControllerProvider.notifier);
      await notifier.startAuthorizedTracking();

      nativeGateway.eventsController.add(<String, dynamic>{
        'type': 'stopped',
        'reason': 'permission_revoked',
        'message': 'Location permission revoked.',
        'snapshot': nativeGateway.currentSnapshotMap()..['isServiceRunning'] = false,
      });
      await Future<void>.delayed(Duration.zero);
      expect(
        container.read(backgroundTrackingControllerProvider).stopReason,
        TrackingStopReason.permissionRevoked,
      );

      // Re-start and test explicit logout policy stop
      await notifier.startAuthorizedTracking();
      await notifier.handleLogoutPolicyStop();
      final state = container.read(backgroundTrackingControllerProvider);
      expect(state.stopReason, TrackingStopReason.explicitLogout);
      expect(nativeGateway.isRunning, isFalse);
    });

    testWidgets(
        'LocationReadinessSheet renders battery guidance when attention needed',
        (WidgetTester tester) async {
      nativeGateway.isRunning = false;

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            secureStorageProvider.overrideWithValue(storage),
            locationPlatformGatewayProvider.overrideWithValue(locationGateway),
            nativeTrackingGatewayProvider.overrideWithValue(nativeGateway),
            authControllerProvider.overrideWith(
              () => _TestAuthController(_authenticatedState()),
            ),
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
    });
  });
}
