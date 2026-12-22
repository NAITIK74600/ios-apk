import 'package:dio/dio.dart';

import '../../../core/constants/api_constants.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/network/api_response.dart';
import '../../../core/utils/jwt_utils.dart';
import '../../../shared/models/employee_user.dart';
import '../domain/auth_session.dart';

class AuthRemoteDataSource {
  const AuthRemoteDataSource(this._dio);

  final Dio _dio;

  Future<AuthSession> login({
    required String identifier,
    required String password,
  }) async {
    try {
      final cleanId = identifier.trim();
      final response = await _dio.post<dynamic>(
        ApiConstants.login,
        data: <String, dynamic>{
          'identifier': cleanId,
          'email': cleanId,
          'username': cleanId,
          'password': password,
          'portal': 'mobile',
        },
      );
      final data = ApiResponseParser.extractDataMap(response.data);
      final token = (data['token'] as String?)?.trim();
      final userMap = data['user'];

      if (token == null || token.isEmpty || userMap is! Map<String, dynamic>) {
        throw const AppException(
          message: 'Incomplete authentication response received from server.',
          code: 'INVALID_AUTH_PAYLOAD',
        );
      }

      final claims = JwtUtils.parseClaims(token);
      if (claims == null) {
        throw const AppException(
          message: 'Server returned an unreadable session token.',
          code: 'INVALID_TOKEN',
        );
      }
      if (claims.isExpired) {
        throw const AppException(
          message: 'Server returned an already-expired session token.',
          code: 'TOKEN_EXPIRED',
          statusCode: 401,
        );
      }

      final user = EmployeeUser.fromJson(userMap);
      if (user.employeeId.trim().isEmpty) {
        throw const AppException(
          message:
              'Your account does not have an assigned Employee ID. Contact HR.',
          code: 'EMPLOYEE_ID_REQUIRED',
          statusCode: 403,
        );
      }

      return AuthSession(
        token: token,
        user: user,
        expiresIn: data['expiresIn'] as String?,
        jwtClaims: claims,
      );
    } on DioException catch (e) {
      throw AppException.fromDioException(e);
    }
  }

  Future<EmployeeUser> getCurrentUser() async {
    try {
      final response = await _dio.get<dynamic>(ApiConstants.me);
      final data = ApiResponseParser.extractDataMap(response.data);
      final userMap = data['user'];
      if (userMap is! Map<String, dynamic>) {
        throw const AppException(
          message: 'User profile was missing from /auth/me response.',
          code: 'INVALID_USER_PAYLOAD',
        );
      }
      return EmployeeUser.fromJson(userMap);
    } on DioException catch (e) {
      throw AppException.fromDioException(e);
    }
  }

  Future<EmployeeUser> getEmployeeProfile(String idOrEmployeeId) async {
    try {
      final cleanId = idOrEmployeeId.trim();
      final response = await _dio.get<dynamic>(
        ApiConstants.employeeById(cleanId),
      );
      final data = ApiResponseParser.extractDataMap(response.data);
      if (data.isEmpty) {
        throw const AppException(
          message: 'Employee profile record was empty.',
          code: 'INVALID_EMPLOYEE_PROFILE',
        );
      }
      return EmployeeUser.fromJson(data);
    } on DioException catch (e) {
      throw AppException.fromDioException(e);
    }
  }

  Future<AuthSession> changePassword({
    String? currentPassword,
    required String newPassword,
  }) async {
    try {
      final response = await _dio.post<dynamic>(
        ApiConstants.changePassword,
        data: <String, dynamic>{
          if (currentPassword != null && currentPassword.isNotEmpty)
            'currentPassword': currentPassword,
          'newPassword': newPassword.trim(),
        },
      );
      final data = ApiResponseParser.extractDataMap(response.data);
      final token = (data['token'] as String?)?.trim();
      final userMap = data['user'];

      if (token == null || token.isEmpty || userMap is! Map<String, dynamic>) {
        throw const AppException(
          message: 'Password updated, but session refresh payload was invalid.',
          code: 'INVALID_AUTH_PAYLOAD',
        );
      }

      return AuthSession(
        token: token,
        user: EmployeeUser.fromJson(userMap),
        expiresIn: data['expiresIn'] as String?,
        jwtClaims: JwtUtils.parseClaims(token),
      );
    } on DioException catch (e) {
      throw AppException.fromDioException(e);
    }
  }

  Future<void> logout() async {
    try {
      await _dio.post<dynamic>(ApiConstants.logout);
    } on DioException {
      // Best-effort token revocation; local session is always wiped.
    }
  }

  Future<String> requestPasswordReset(String identifier) async {
    try {
      final response = await _dio.post<dynamic>(
        ApiConstants.requestPasswordReset,
        data: <String, dynamic>{
          'identifier': identifier.trim(),
          'email': identifier.trim(),
        },
      );
      final map = response.data;
      if (map is Map<String, dynamic> && map['message'] is String) {
        return map['message'] as String;
      }
      return 'Verification code sent to your registered email if active.';
    } on DioException catch (e) {
      throw AppException.fromDioException(e);
    }
  }

  Future<String> resetPasswordWithOtp({
    required String identifier,
    required String otp,
    required String newPassword,
  }) async {
    try {
      final response = await _dio.post<dynamic>(
        ApiConstants.resetPassword,
        data: <String, dynamic>{
          'identifier': identifier.trim(),
          'email': identifier.trim(),
          'otp': otp.trim(),
          'code': otp.trim(),
          'newPassword': newPassword.trim(),
        },
      );
      final map = response.data;
      if (map is Map<String, dynamic> && map['message'] is String) {
        return map['message'] as String;
      }
      return 'Password reset successfully. Sign in with your new password.';
    } on DioException catch (e) {
      throw AppException.fromDioException(e);
    }
  }

  Future<AuthSession?> refreshSessionToken() async {
    try {
      final response = await _dio.post<dynamic>(ApiConstants.mobileAuthRefresh);
      final data = ApiResponseParser.extractDataMap(response.data);
      final token = (data['token'] as String?)?.trim();
      final userMap = data['user'];
      if (token == null || token.isEmpty || userMap is! Map<String, dynamic>) {
        return null;
      }
      return AuthSession(
        token: token,
        user: EmployeeUser.fromJson(userMap),
        expiresIn: data['expiresIn'] as String?,
        jwtClaims: JwtUtils.parseClaims(token),
      );
    } on DioException {
      return null;
    }
  }
}
