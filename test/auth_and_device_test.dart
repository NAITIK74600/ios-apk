import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:edufyi_hr_gps_companion/core/constants/api_constants.dart';
import 'package:edufyi_hr_gps_companion/core/errors/app_exception.dart';
import 'package:edufyi_hr_gps_companion/core/network/auth_interceptor.dart';
import 'package:edufyi_hr_gps_companion/core/network/dio_client.dart';
import 'package:edufyi_hr_gps_companion/core/storage/secure_storage_service.dart';
import 'package:edufyi_hr_gps_companion/core/utils/jwt_utils.dart';
import 'package:edufyi_hr_gps_companion/core/utils/validators.dart';
import 'package:edufyi_hr_gps_companion/features/authentication/data/auth_remote_data_source.dart';
import 'package:edufyi_hr_gps_companion/features/authentication/data/auth_repository_impl.dart';
import 'package:edufyi_hr_gps_companion/features/authentication/domain/auth_repository.dart';
import 'package:edufyi_hr_gps_companion/features/authentication/domain/auth_session.dart';
import 'package:edufyi_hr_gps_companion/features/authentication/domain/auth_state.dart';
import 'package:edufyi_hr_gps_companion/features/authentication/presentation/auth_controller.dart';
import 'package:edufyi_hr_gps_companion/features/device/data/device_info_data_source.dart';
import 'package:edufyi_hr_gps_companion/features/device/data/device_remote_data_source.dart';
import 'package:edufyi_hr_gps_companion/features/device/data/device_repository_impl.dart';
import 'package:edufyi_hr_gps_companion/features/device/domain/device_info_entity.dart';
import 'package:edufyi_hr_gps_companion/features/device/domain/device_repository.dart';
import 'package:edufyi_hr_gps_companion/features/device/domain/registered_device_session.dart';
import 'package:edufyi_hr_gps_companion/shared/models/employee_user.dart';

class _InMemorySecureStorage implements SecureStorageService {
  String? _token;
  Map<String, dynamic>? _userMap;
  String? _verifiedEmployeeId;
  Map<String, dynamic>? _deviceSessionMap;
  String _deviceUuid = 'companion-test-uuid-0001';
  String? _apiBaseUrl;
  int? _locationIntervalSeconds;
  double? _locationAccuracyThresholdMeters;

  @override
  Future<void> clearAuthSession() async {
    _token = null;
    _userMap = null;
    _verifiedEmployeeId = null;
    _deviceSessionMap = null;
  }

  @override
  Future<String> getOrCreateDeviceUuid() async => _deviceUuid;

  @override
  Future<String?> readAccessToken() async => _token;

  @override
  Future<String?> readApiBaseUrl() async => _apiBaseUrl;

  @override
  Future<Map<String, dynamic>?> readDeviceSessionMap() async =>
      _deviceSessionMap;

  @override
  Future<Map<String, dynamic>?> readUserMap() async => _userMap;

  @override
  Future<String?> readVerifiedEmployeeId() async => _verifiedEmployeeId;

  @override
  Future<void> saveAccessToken(String token) async {
    _token = token;
  }

  @override
  Future<void> saveApiBaseUrl(String? url) async {
    _apiBaseUrl = url;
  }

  @override
  Future<void> saveDeviceSessionMap(Map<String, dynamic> sessionMap) async {
    _deviceSessionMap = Map<String, dynamic>.from(sessionMap);
  }

  @override
  Future<void> saveUserMap(Map<String, dynamic> user) async {
    _userMap = Map<String, dynamic>.from(user);
  }

  @override
  Future<void> saveVerifiedEmployeeId(String employeeId) async {
    _verifiedEmployeeId = employeeId.trim().toUpperCase();
  }

  @override
  Future<int?> readLocationIntervalSeconds() async => _locationIntervalSeconds;

  @override
  Future<void> saveLocationIntervalSeconds(int seconds) async {
    _locationIntervalSeconds = seconds;
  }

  @override
  Future<double?> readLocationAccuracyThresholdMeters() async =>
      _locationAccuracyThresholdMeters;

  @override
  Future<void> saveLocationAccuracyThresholdMeters(double meters) async {
    _locationAccuracyThresholdMeters = meters;
  }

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

typedef _MockResponder = Future<ResponseBody> Function(
  RequestOptions options,
  dynamic decodedBody,
);

class _StubHttpClientAdapter implements HttpClientAdapter {
  _StubHttpClientAdapter(this._responder);

  final _MockResponder _responder;
  final List<RequestOptions> recordedRequests = <RequestOptions>[];

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    recordedRequests.add(options);
    dynamic body = options.data;
    if (body is String && body.isNotEmpty) {
      try {
        body = jsonDecode(body);
      } catch (_) {}
    }
    return _responder(options, body);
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

String _makeSyntheticJwt({
  required String sub,
  required String jti,
  required DateTime expiresAt,
}) {
  final header = base64Url.encode(
    utf8.encode(jsonEncode(<String, dynamic>{'alg': 'HS256', 'typ': 'JWT'})),
  ).replaceAll('=', '');
  final payload = base64Url.encode(
    utf8.encode(
      jsonEncode(<String, dynamic>{
        'sub': sub,
        'role': 'employee',
        'version': 0,
        'jti': jti,
        'iat': DateTime.now().toUtc().millisecondsSinceEpoch ~/ 1000,
        'exp': expiresAt.toUtc().millisecondsSinceEpoch ~/ 1000,
      }),
    ),
  ).replaceAll('=', '');
  return '$header.$payload.test_signature_placeholder';
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('JwtUtils & Validators', () {
    test('parses valid and expired JWT claims accurately', () {
      final validJwt = _makeSyntheticJwt(
        sub: 'emp-100',
        jti: 'jti-valid-001',
        expiresAt: DateTime.now().add(const Duration(days: 7)),
      );
      final validClaims = JwtUtils.parseClaims(validJwt);
      expect(validClaims, isNotNull);
      expect(validClaims!.sub, 'emp-100');
      expect(validClaims.jti, 'jti-valid-001');
      expect(validClaims.isExpired, isFalse);

      final expiredJwt = _makeSyntheticJwt(
        sub: 'emp-100',
        jti: 'jti-expired-001',
        expiresAt: DateTime.now().subtract(const Duration(minutes: 5)),
      );
      final expiredClaims = JwtUtils.parseClaims(expiredJwt);
      expect(expiredClaims, isNotNull);
      expect(expiredClaims!.isExpired, isTrue);
    });

    test('enforces HTTPS for remote server endpoints', () {
      expect(
        Validators.validateApiUrl('http://edufyione.edufyitech.in/api/v1'),
        isNotNull,
      );
      expect(
        Validators.validateApiUrl('https://edufyione.edufyitech.in/api/v1'),
        isNull,
      );
    });
  });

  group('Auth & Device Flows', () {
    late _InMemorySecureStorage storage;
    late Dio dio;
    late AuthInterceptor interceptor;
    String? expiredCallbackReason;

    Dio buildDio(_StubHttpClientAdapter adapter) {
      interceptor = AuthInterceptor(
        storageService: storage,
        onSessionExpired: (String reason) async {
          expiredCallbackReason = reason;
        },
      );
      final client = Dio(
        BaseOptions(baseUrl: 'https://edufyione.edufyitech.in/api/v1'),
      );
      client.httpClientAdapter = adapter;
      client.interceptors.add(interceptor);
      return client;
    }

    setUp(() {
      storage = _InMemorySecureStorage();
      expiredCallbackReason = null;
    });

    test('valid login verifies Employee ID, persists session, and registers device',
        () async {
      final validToken = _makeSyntheticJwt(
        sub: 'user-1',
        jti: 'jti-login-1',
        expiresAt: DateTime.now().add(const Duration(days: 30)),
      );
      final adapter = _StubHttpClientAdapter((RequestOptions options, dynamic body) async {
        if (options.path.endsWith(ApiConstants.login)) {
          expect(body['portal'], 'mobile');
          return _jsonResponse(200, <String, dynamic>{
            'success': true,
            'data': <String, dynamic>{
              'token': validToken,
              'expiresIn': '30d',
              'user': <String, dynamic>{
                'id': 'user-1',
                'employeeId': 'ETS21201',
                'name': 'Aarav Sharma',
                'email': 'aarav@edufyitech.in',
                'role': 'employee',
                'department': 'Engineering',
                'designation': 'Software Engineer',
                'campus': 'Ignite Campus',
                'status': 'active',
              },
            },
          });
        }
        if (options.path == ApiConstants.employeeById('user-1')) {
          return _jsonResponse(200, <String, dynamic>{
            'success': true,
            'data': <String, dynamic>{
              'id': 'user-1',
              'employeeId': 'ETS21201',
              'name': 'Aarav Sharma',
              'managerName': 'Priya Nair',
            },
          });
        }
        if (options.path.endsWith(ApiConstants.gpsDeviceRegister)) {
          expect(options.headers['X-Device-Id'], 'companion-test-uuid-0001');
          return _jsonResponse(200, <String, dynamic>{
            'success': true,
            'data': <String, dynamic>{
              'bindingVerified': true,
              'employeeId': 'ETS21201',
              'deviceSession': <String, dynamic>{
                'employeeId': 'ETS21201',
                'userId': 'user-1',
                'deviceId': 'companion-test-uuid-0001',
                'deviceModel': 'Pixel 8',
                'androidVersion': 'Android 14',
                'appVersion': '1.0.0+1',
                'platform': 'android',
                'status': 'active',
                'sessionBound': true,
                'isCurrentDevice': true,
                'registeredAt': DateTime.now().toUtc().toIso8601String(),
                'lastActiveAt': DateTime.now().toUtc().toIso8601String(),
              },
            },
          });
        }
        return _jsonResponse(404, <String, dynamic>{'success': false});
      });

      dio = buildDio(adapter);
      final authRepo = AuthRepositoryImpl(
        remoteDataSource: AuthRemoteDataSource(dio),
        storageService: storage,
      );
      final deviceRepo = DeviceRepositoryImpl(
        dataSource: const DeviceInfoDataSource(),
        remoteDataSource: DeviceRemoteDataSource(dio),
        storageService: storage,
        dio: dio,
      );

      final session = await authRepo.login(
        identifier: 'aarav@edufyitech.in',
        password: 'placeholder-credential',
        expectedEmployeeId: 'ETS21201',
      );
      expect(session.employeeIdVerified, isTrue);
      expect(session.user.managerName, 'Priya Nair');
      expect(await storage.readVerifiedEmployeeId(), 'ETS21201');

      final deviceSession = await deviceRepo.registerCurrentDevice(
        expectedEmployeeId: session.user.employeeId,
      );
      expect(deviceSession.isActive, isTrue);
      expect(deviceSession.sessionBound, isTrue);
      expect(await storage.readDeviceSessionMap(), isNotNull);
    });

    test('blocks Employee ID mismatch without leaving token in storage', () async {
      final validToken = _makeSyntheticJwt(
        sub: 'user-1',
        jti: 'jti-login-2',
        expiresAt: DateTime.now().add(const Duration(days: 30)),
      );
      final adapter = _StubHttpClientAdapter((RequestOptions options, dynamic _) async {
        return _jsonResponse(200, <String, dynamic>{
          'success': true,
          'data': <String, dynamic>{
            'token': validToken,
            'user': <String, dynamic>{
              'id': 'user-1',
              'employeeId': 'ETS21201',
              'name': 'Aarav Sharma',
              'email': 'aarav@edufyitech.in',
              'role': 'employee',
              'status': 'active',
            },
          },
        });
      });

      dio = buildDio(adapter);
      final authRepo = AuthRepositoryImpl(
        remoteDataSource: AuthRemoteDataSource(dio),
        storageService: storage,
      );

      await expectLater(
        () => authRepo.login(
          identifier: 'aarav@edufyitech.in',
          password: 'placeholder-credential',
          expectedEmployeeId: 'ETS99999',
        ),
        throwsA(
          isA<AppException>().having(
            (AppException e) => e.code,
            'code',
            'EMPLOYEE_ID_MISMATCH',
          ),
        ),
      );
      expect(await storage.readAccessToken(), isNull);
    });

    test('clears expired token locally before calling backend', () async {
      final expiredJwt = _makeSyntheticJwt(
        sub: 'user-1',
        jti: 'jti-exp-2',
        expiresAt: DateTime.now().subtract(const Duration(minutes: 10)),
      );
      await storage.saveAccessToken(expiredJwt);
      final adapter = _StubHttpClientAdapter((
        RequestOptions _options,
        dynamic _body,
      ) async {
        fail('Network call should not happen when token is already expired.');
      });
      dio = buildDio(adapter);
      final authRepo = AuthRepositoryImpl(
        remoteDataSource: AuthRemoteDataSource(dio),
        storageService: storage,
      );

      final restored = await authRepo.restoreSession();
      expect(restored, isNull);
      expect(await storage.readAccessToken(), isNull);
    });

    test('handles 401 unauthorized via AuthInterceptor and logout wipes state',
        () async {
      final validToken = _makeSyntheticJwt(
        sub: 'user-1',
        jti: 'jti-revoked-3',
        expiresAt: DateTime.now().add(const Duration(days: 5)),
      );
      await storage.saveAccessToken(validToken);
      final adapter = _StubHttpClientAdapter((RequestOptions options, dynamic _) async {
        return _jsonResponse(401, <String, dynamic>{
          'success': false,
          'error': <String, dynamic>{
            'code': 'DEVICE_SESSION_REVOKED',
            'message': 'This device session was revoked.',
          },
        });
      });
      dio = buildDio(adapter);
      final deviceRepo = DeviceRepositoryImpl(
        dataSource: const DeviceInfoDataSource(),
        remoteDataSource: DeviceRemoteDataSource(dio),
        storageService: storage,
        dio: dio,
      );

      await expectLater(
        deviceRepo.verifyCurrentSession,
        throwsA(isA<AppException>().having((AppException e) => e.isUnauthorized, '401', isTrue)),
      );
      expect(expiredCallbackReason, 'This device session was revoked.');
      expect(await storage.readAccessToken(), isNull);
    });

    test('logout unbinds device and clears encrypted storage', () async {
      final validToken = _makeSyntheticJwt(
        sub: 'user-1',
        jti: 'jti-logout-4',
        expiresAt: DateTime.now().add(const Duration(days: 5)),
      );
      await storage.saveAccessToken(validToken);
      await storage.saveVerifiedEmployeeId('ETS21201');
      final calledPaths = <String>[];
      final adapter = _StubHttpClientAdapter((RequestOptions options, dynamic _) async {
        calledPaths.add(options.path);
        return _jsonResponse(200, <String, dynamic>{'success': true, 'data': <String, dynamic>{}});
      });
      dio = buildDio(adapter);
      final deviceRepo = DeviceRepositoryImpl(
        dataSource: const DeviceInfoDataSource(),
        remoteDataSource: DeviceRemoteDataSource(dio),
        storageService: storage,
        dio: dio,
      );
      final authRepo = AuthRepositoryImpl(
        remoteDataSource: AuthRemoteDataSource(dio),
        storageService: storage,
      );

      await deviceRepo.logoutCurrentDevice();
      await authRepo.logout();

      expect(calledPaths, containsAll(<String>[ApiConstants.gpsDeviceLogout, ApiConstants.logout]));
      expect(await storage.readAccessToken(), isNull);
      expect(await storage.readVerifiedEmployeeId(), isNull);
      expect(await storage.readDeviceSessionMap(), isNull);
    });

    test('AuthInterceptor preserves token on recoverable DEVICE_SESSION_MISMATCH',
        () async {
      final validToken = _makeSyntheticJwt(
        sub: 'user-1',
        jti: 'jti-mismatch-5',
        expiresAt: DateTime.now().add(const Duration(days: 5)),
      );
      await storage.saveAccessToken(validToken);
      final adapter = _StubHttpClientAdapter((RequestOptions options, dynamic _) async {
        return _jsonResponse(401, <String, dynamic>{
          'success': false,
          'error': <String, dynamic>{
            'code': 'DEVICE_SESSION_MISMATCH',
            'message': 'Token JTI rotated; re-bind required.',
          },
        });
      });
      dio = buildDio(adapter);
      final deviceRepo = DeviceRepositoryImpl(
        dataSource: const DeviceInfoDataSource(),
        remoteDataSource: DeviceRemoteDataSource(dio),
        storageService: storage,
        dio: dio,
      );

      await expectLater(
        deviceRepo.verifyCurrentSession,
        throwsA(isA<AppException>().having(
          (AppException e) => e.code,
          'code',
          'DEVICE_SESSION_MISMATCH',
        )),
      );
      expect(expiredCallbackReason, isNull);
      expect(await storage.readAccessToken(), validToken);
    });

    test('restoreSession preserves HR login when /employees lookup returns 403',
        () async {
      final validToken = _makeSyntheticJwt(
        sub: 'user-1',
        jti: 'jti-restore-6',
        expiresAt: DateTime.now().add(const Duration(days: 5)),
      );
      await storage.saveAccessToken(validToken);
      await storage.saveVerifiedEmployeeId('ETS21201');
      final adapter = _StubHttpClientAdapter((RequestOptions options, dynamic _) async {
        if (options.path.endsWith(ApiConstants.me)) {
          return _jsonResponse(200, <String, dynamic>{
            'success': true,
            'data': <String, dynamic>{
              'user': <String, dynamic>{
                'id': 'user-1',
                'employeeId': 'ETS21201',
                'name': 'Aarav Sharma',
                'email': 'aarav@edufyitech.in',
                'role': 'employee',
                'status': 'active',
              },
            },
          });
        }
        return _jsonResponse(403, <String, dynamic>{
          'success': false,
          'error': <String, dynamic>{
            'code': 'FORBIDDEN',
            'message': 'Directory lookup restricted.',
          },
        });
      });
      dio = buildDio(adapter);
      final authRepo = AuthRepositoryImpl(
        remoteDataSource: AuthRemoteDataSource(dio),
        storageService: storage,
      );

      final restored = await authRepo.restoreSession();
      expect(restored, isNotNull);
      expect(restored!.user.employeeId, 'ETS21201');
      expect(await storage.readAccessToken(), validToken);
    });

    test('AuthController keeps session authenticated on reopen despite device 403/mismatch',
        () async {
      final validToken = _makeSyntheticJwt(
        sub: 'user-1',
        jti: 'jti-reopen-7',
        expiresAt: DateTime.now().add(const Duration(days: 15)),
      );
      final session = AuthSession(
        token: validToken,
        user: const EmployeeUser(
          id: 'user-1',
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
        jwtClaims: JwtUtils.parseClaims(validToken),
        deviceSession: const RegisteredDeviceSession(
          deviceId: 'companion-test-uuid-0001',
          employeeId: 'ETS21201',
          userId: 'user-1',
          deviceModel: 'Pixel',
          androidVersion: 'Android 14',
          appVersion: '2.0.0',
          platform: 'android',
          status: 'active',
          sessionBound: true,
          isCurrentDevice: true,
        ),
        employeeIdVerified: true,
      );

      final fakeAuthRepo = _PersistedAuthRepository(session);
      final fakeDeviceRepo = _DeviceMismatchThen403Repository();
      final container = ProviderContainer(
        overrides: [
          secureStorageProvider.overrideWithValue(storage),
          dioClientProvider.overrideWithValue(Dio()),
          authInterceptorProvider.overrideWithValue(
            AuthInterceptor(storageService: storage),
          ),
          authRepositoryProvider.overrideWithValue(fakeAuthRepo),
          deviceRepositoryProvider.overrideWithValue(fakeDeviceRepo),
        ],
      );
      addTearDown(container.dispose);

      container.read(authControllerProvider);
      await Future<void>.delayed(const Duration(milliseconds: 700));
      final authState = container.read(authControllerProvider);

      expect(authState.status, AuthStatus.authenticated);
      expect(authState.session?.user.employeeId, 'ETS21201');
      expect(authState.session?.deviceBindingPending, isTrue);
      expect(fakeAuthRepo.clearedCount, 0);
    });

    test(
        'AuthInterceptor preserves valid session on SSE and secondary 401 AUTH_REQUIRED and attaches X-Device-Id to refresh',
        () async {
      final validToken = _makeSyntheticJwt(
        sub: 'user-1',
        jti: 'jti-sse-guard-1',
        expiresAt: DateTime.now().add(const Duration(days: 5)),
      );
      await storage.saveAccessToken(validToken);
      String? refreshDeviceHeader;

      final adapter =
          _StubHttpClientAdapter((RequestOptions options, dynamic _) async {
        if (options.path.endsWith('/mobile/auth/refresh')) {
          refreshDeviceHeader = options.headers['X-Device-Id']?.toString();
          return _jsonResponse(200, <String, dynamic>{
            'success': true,
            'data': <String, dynamic>{'token': validToken},
          });
        }
        return _jsonResponse(401, <String, dynamic>{
          'success': false,
          'error': <String, dynamic>{
            'code': 'AUTH_REQUIRED',
            'message': 'Authentication is required.',
          },
        });
      });

      dio = buildDio(adapter);
      await expectLater(
        () => dio.get<dynamic>('/notifications/stream'),
        throwsA(isA<DioException>()),
      );
      await expectLater(
        () => dio.get<dynamic>('/tasks/my-tasks'),
        throwsA(isA<DioException>()),
      );
      await dio.post<dynamic>('/mobile/auth/refresh');

      expect(expiredCallbackReason, isNull);
      expect(await storage.readAccessToken(), validToken);
      expect(refreshDeviceHeader, isNotEmpty);
    });
  });
}

class _PersistedAuthRepository implements AuthRepository {
  _PersistedAuthRepository(this._session);

  final AuthSession _session;
  int clearedCount = 0;

  @override
  Future<void> clearLocalSession() async {
    clearedCount += 1;
  }

  @override
  Future<AuthSession> changePassword({
    String? currentPassword,
    required String newPassword,
  }) async =>
      _session;

  @override
  Future<AuthSession> login({
    required String identifier,
    required String password,
    String? expectedEmployeeId,
  }) async =>
      _session;

  @override
  Future<void> logout() async {}

  @override
  Future<AuthSession> refreshCurrentUser() async => _session;

  @override
  Future<AuthSession?> restoreSession() async => _session;
}

class _DeviceMismatchThen403Repository implements DeviceRepository {
  @override
  Future<List<RegisteredDeviceSession>> listEmployeeDevices() async =>
      const <RegisteredDeviceSession>[];

  @override
  Future<DeviceInfoEntity> loadDeviceInfo({
    bool checkServerHealth = true,
    bool includeRegisteredDevices = true,
  }) {
    throw UnimplementedError();
  }

  @override
  Future<void> logoutCurrentDevice() async {}

  @override
  Future<RegisteredDeviceSession> registerCurrentDevice({
    String? expectedEmployeeId,
  }) async {
    throw const AppException(
      message: 'HTTPS transport is strictly required for GPS companion endpoints.',
      code: 'HTTPS_REQUIRED',
      statusCode: 403,
    );
  }

  @override
  Future<RegisteredDeviceSession> revokeDevice({
    required String deviceId,
    String? reason,
  }) {
    throw UnimplementedError();
  }

  @override
  Future<RegisteredDeviceSession> verifyCurrentSession() async {
    throw const AppException(
      message: 'Session JTI mismatch.',
      code: 'DEVICE_SESSION_MISMATCH',
      statusCode: 401,
    );
  }
}
