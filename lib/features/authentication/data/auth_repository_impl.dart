import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/storage/secure_storage_service.dart';
import '../../../core/utils/jwt_utils.dart';
import '../../../shared/models/employee_user.dart';
import '../../device/domain/registered_device_session.dart';
import '../domain/auth_repository.dart';
import '../domain/auth_session.dart';
import 'auth_remote_data_source.dart';

class AuthRepositoryImpl implements AuthRepository {
  const AuthRepositoryImpl({
    required AuthRemoteDataSource remoteDataSource,
    required SecureStorageService storageService,
  })  : _remoteDataSource = remoteDataSource,
        _storageService = storageService;

  final AuthRemoteDataSource _remoteDataSource;
  final SecureStorageService _storageService;

  @override
  Future<AuthSession?> restoreSession() async {
    final token = await _storageService.readAccessToken();
    if (token == null || token.isEmpty) {
      return null;
    }

    final claims = JwtUtils.parseClaims(token);
    if (claims == null || claims.isExpired) {
      await _storageService.clearAuthSession();
      return null;
    }

    final cachedUserMap = await _storageService.readUserMap();
    final cachedUser =
        cachedUserMap != null ? EmployeeUser.fromJson(cachedUserMap) : null;
    final storedEmpId = await _storageService.readVerifiedEmployeeId();
    final cachedDeviceMap = await _storageService.readDeviceSessionMap();
    final cachedDeviceSession = cachedDeviceMap != null
        ? RegisteredDeviceSession.fromJson(cachedDeviceMap)
        : null;

    try {
      final liveUser = await _remoteDataSource.getCurrentUser();
      final verifiedUser = await _enrichAndVerifyEmployee(
        baseUser: liveUser,
        expectedEmployeeId: storedEmpId,
      );
      await _storageService.saveUserMap(verifiedUser.toJson());
      await _storageService.saveVerifiedEmployeeId(verifiedUser.employeeId);
      return AuthSession(
        token: token,
        user: verifiedUser,
        jwtClaims: claims,
        deviceSession: cachedDeviceSession,
        employeeIdVerified: true,
        isOfflineFallback: false,
      );
    } on AppException catch (e) {
      if (e.isUnauthorized ||
          e.code == 'EMPLOYEE_ID_MISMATCH' ||
          e.code == 'EMPLOYEE_ID_REQUIRED') {
        await _storageService.clearAuthSession();
        if (e.code == 'EMPLOYEE_ID_MISMATCH') {
          rethrow;
        }
        return null;
      }
      if (cachedUser != null && cachedUser.employeeId.trim().isNotEmpty) {
        final matchesStored = storedEmpId == null ||
            storedEmpId == cachedUser.employeeId.trim().toUpperCase();
        return AuthSession(
          token: token,
          user: cachedUser,
          jwtClaims: claims,
          deviceSession: cachedDeviceSession,
          employeeIdVerified: matchesStored,
          isOfflineFallback: true,
        );
      }
      rethrow;
    }
  }

  @override
  Future<AuthSession> login({
    required String identifier,
    required String password,
    String? expectedEmployeeId,
  }) async {
    final session = await _remoteDataSource.login(
      identifier: identifier,
      password: password,
    );

    final cleanExpected = expectedEmployeeId?.trim().toUpperCase();
    final actualEmpId = session.user.employeeId.trim().toUpperCase();
    if (cleanExpected != null &&
        cleanExpected.isNotEmpty &&
        cleanExpected != actualEmpId) {
      throw AppException(
        message:
            'Employee ID confirmation mismatch. Account belongs to $actualEmpId, not $cleanExpected.',
        code: 'EMPLOYEE_ID_MISMATCH',
        statusCode: 403,
      );
    }

    // Persist access token and base user snapshot immediately so cached offline
    // restore always has valid user data, even before enrichment finishes.
    await _storageService.saveAccessToken(session.token);
    await _storageService.saveUserMap(session.user.toJson());
    if (actualEmpId.isNotEmpty) {
      await _storageService.saveVerifiedEmployeeId(actualEmpId);
    }

    try {
      final verifiedUser = await _enrichAndVerifyEmployee(
        baseUser: session.user,
        expectedEmployeeId: cleanExpected,
      );
      await _storageService.saveUserMap(verifiedUser.toJson());
      await _storageService.saveVerifiedEmployeeId(verifiedUser.employeeId);

      return session.copyWith(
        user: verifiedUser,
        employeeIdVerified: true,
      );
    } catch (e) {
      await _storageService.clearAuthSession();
      rethrow;
    }
  }

  @override
  Future<AuthSession> refreshCurrentUser() async {
    final token = await _storageService.readAccessToken();
    if (token == null || token.isEmpty) {
      throw const AppException(
        message: 'No active session found.',
        code: 'AUTH_REQUIRED',
        statusCode: 401,
      );
    }
    final claims = JwtUtils.parseClaims(token);
    if (claims == null || claims.isExpired) {
      await _storageService.clearAuthSession();
      throw const AppException(
        message: 'Your session token expired. Please sign in again.',
        code: 'TOKEN_EXPIRED',
        statusCode: 401,
      );
    }

    final storedEmpId = await _storageService.readVerifiedEmployeeId();
    final cachedDeviceMap = await _storageService.readDeviceSessionMap();
    final cachedDeviceSession = cachedDeviceMap != null
        ? RegisteredDeviceSession.fromJson(cachedDeviceMap)
        : null;

    final liveUser = await _remoteDataSource.getCurrentUser();
    final verifiedUser = await _enrichAndVerifyEmployee(
      baseUser: liveUser,
      expectedEmployeeId: storedEmpId,
    );
    await _storageService.saveUserMap(verifiedUser.toJson());
    await _storageService.saveVerifiedEmployeeId(verifiedUser.employeeId);

    return AuthSession(
      token: token,
      user: verifiedUser,
      jwtClaims: claims,
      deviceSession: cachedDeviceSession,
      employeeIdVerified: true,
      isOfflineFallback: false,
    );
  }

  @override
  Future<AuthSession> changePassword({
    String? currentPassword,
    required String newPassword,
  }) async {
    final session = await _remoteDataSource.changePassword(
      currentPassword: currentPassword,
      newPassword: newPassword,
    );
    await _storageService.saveAccessToken(session.token);
    await _storageService.saveUserMap(session.user.toJson());
    if (session.user.employeeId.trim().isNotEmpty) {
      await _storageService.saveVerifiedEmployeeId(session.user.employeeId);
    }
    return session.copyWith(
      employeeIdVerified: session.user.employeeId.trim().isNotEmpty,
    );
  }

  @override
  Future<void> logout() async {
    try {
      await _remoteDataSource.logout();
    } finally {
      await _storageService.clearAuthSession();
    }
  }

  @override
  Future<void> clearLocalSession() async {
    await _storageService.clearAuthSession();
  }

  Future<EmployeeUser> _enrichAndVerifyEmployee({
    required EmployeeUser baseUser,
    String? expectedEmployeeId,
  }) async {
    final baseEmpId = baseUser.employeeId.trim().toUpperCase();
    if (baseEmpId.isEmpty) {
      throw const AppException(
        message:
            'Your account does not have an assigned Employee ID. Contact HR.',
        code: 'EMPLOYEE_ID_REQUIRED',
        statusCode: 403,
      );
    }

    if (expectedEmployeeId != null &&
        expectedEmployeeId.trim().isNotEmpty &&
        expectedEmployeeId.trim().toUpperCase() != baseEmpId) {
      throw AppException(
        message:
            'Employee ID verification failed ($baseEmpId != ${expectedEmployeeId.trim().toUpperCase()}).',
        code: 'EMPLOYEE_ID_MISMATCH',
        statusCode: 403,
      );
    }

    final lookupKey = baseUser.id.trim().isNotEmpty
        ? baseUser.id.trim()
        : baseEmpId;
    try {
      final profile = await _remoteDataSource.getEmployeeProfile(lookupKey);
      final profileEmpId = profile.employeeId.trim().toUpperCase();
      if (profileEmpId.isNotEmpty && profileEmpId != baseEmpId) {
        throw AppException(
          message:
              'Employee directory record ($profileEmpId) does not match authenticated user ($baseEmpId).',
          code: 'EMPLOYEE_ID_MISMATCH',
          statusCode: 403,
        );
      }
      return baseUser.mergeProfile(profile);
    } on AppException catch (e) {
      if (e.code == 'EMPLOYEE_ID_MISMATCH') {
        rethrow;
      }
      // If optional employee directory enrichment fails (e.g., 401/403/404 on restricted
      // role or account without separate directory doc), retain verified /auth/me identity.
      return baseUser;
    }
  }
}

final authRemoteDataSourceProvider = Provider<AuthRemoteDataSource>((Ref ref) {
  return AuthRemoteDataSource(ref.watch(dioClientProvider));
});

final authRepositoryProvider = Provider<AuthRepository>((Ref ref) {
  return AuthRepositoryImpl(
    remoteDataSource: ref.watch(authRemoteDataSourceProvider),
    storageService: ref.watch(secureStorageProvider),
  );
});
