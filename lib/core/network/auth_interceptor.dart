import 'package:dio/dio.dart';

import '../constants/api_constants.dart';
import '../storage/secure_storage_service.dart';
import '../utils/jwt_utils.dart';

typedef SessionExpiredCallback = Future<void> Function(String reason);

class AuthInterceptor extends QueuedInterceptor {
  AuthInterceptor({
    required SecureStorageService storageService,
    SessionExpiredCallback? onSessionExpired,
  })  : _storageService = storageService,
        _onSessionExpired = onSessionExpired;

  final SecureStorageService _storageService;
  SessionExpiredCallback? _onSessionExpired;

  set onSessionExpired(SessionExpiredCallback? callback) {
    _onSessionExpired = callback;
  }

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    final uri = options.uri;
    final isLoopback = uri.host == 'localhost' ||
        uri.host == '127.0.0.1' ||
        uri.host == '10.0.2.2';
    if (uri.scheme != 'https' && !isLoopback) {
      handler.reject(
        DioException(
          requestOptions: options,
          type: DioExceptionType.badCertificate,
          message: 'Blocked insecure non-HTTPS request.',
        ),
      );
      return;
    }

    options.headers['Accept'] = 'application/json';
    if (!options.headers.containsKey('Content-Type')) {
      options.headers['Content-Type'] = 'application/json';
    }

    final isLoginCall = options.path.endsWith(ApiConstants.login);
    final isRefreshCall = options.path.endsWith(ApiConstants.mobileAuthRefresh);
    if (!isLoginCall) {
      final token = await _storageService.readAccessToken();
      if (token != null && token.isNotEmpty) {
        final claims = JwtUtils.parseClaims(token);
        if (!isRefreshCall && claims != null && claims.isExpired) {
          // Only expire locally when token is strictly past expiry and not a refresh probe.
          final overdue = DateTime.now().difference(claims.expiresAt ?? DateTime.now());
          if (overdue > const Duration(hours: 12)) {
            await _storageService.clearAuthSession();
            final callback = _onSessionExpired;
            if (callback != null) {
              await callback('Your session token expired. Please sign in again.');
            }
            handler.reject(
              DioException(
                requestOptions: options,
                type: DioExceptionType.badResponse,
                response: Response<dynamic>(
                  requestOptions: options,
                  statusCode: 401,
                  data: const <String, dynamic>{
                    'success': false,
                    'error': <String, dynamic>{
                      'code': 'TOKEN_EXPIRED',
                      'message': 'Your session token expired. Please sign in again.',
                    },
                  },
                ),
              ),
            );
            return;
          }
        }
        options.headers['Authorization'] = 'Bearer $token';
      }

      if (options.path.contains('/gps/') || isRefreshCall) {
        final deviceId = await _storageService.getOrCreateDeviceUuid();
        options.headers['X-Device-Id'] = deviceId;
      }
    }

    handler.next(options);
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final statusCode = err.response?.statusCode;
    final path = err.requestOptions.path;
    final isLogoutCall = path.endsWith(ApiConstants.logout) ||
        path.endsWith(ApiConstants.gpsDeviceLogout);
    final isLoginCall = path.endsWith(ApiConstants.login);

    if (statusCode == 401 && !isLoginCall && !isLogoutCall) {
      String message = 'Your session expired. Please sign in again.';
      String? errorCode;
      final data = err.response?.data;
      if (data is Map<String, dynamic> &&
          data['error'] is Map<String, dynamic>) {
        final errMap = data['error'] as Map<String, dynamic>;
        errorCode = errMap['code'] as String?;
        final serverMsg = errMap['message'] as String?;
        if (serverMsg != null && serverMsg.trim().isNotEmpty) {
          message = serverMsg;
        }
      }

      // Recoverable device mismatches or SSE background streams must never wipe a valid HR session.
      final isRecoverableDeviceMismatch =
          errorCode == 'DEVICE_SESSION_MISMATCH' ||
              errorCode == 'DEVICE_NOT_REGISTERED' ||
              path.endsWith(ApiConstants.gpsDeviceRegister);
      final isSseStream = path.endsWith(ApiConstants.eventsSse) ||
          path.endsWith(ApiConstants.notificationsStream);
      final isCoreAuthCheck = path.endsWith(ApiConstants.me) ||
          path.endsWith(ApiConstants.mobileAuthRefresh);

      // Only terminate the entire session when the backend explicitly revokes the device/token
      // or when core identity verification itself fails with a fatal revocation/expiry.
      final isHardAuthFailure = errorCode == 'DEVICE_SESSION_REVOKED' ||
          errorCode == 'TOKEN_EXPIRED' ||
          errorCode == 'INVALID_TOKEN' ||
          errorCode == 'SESSION_EXPIRED' ||
          errorCode == 'USER_NOT_FOUND' ||
          errorCode == 'ACCOUNT_INACTIVE' ||
          errorCode == 'ACCOUNT_DISABLED' ||
          (isCoreAuthCheck && errorCode == 'AUTH_REQUIRED');

      if (!isSseStream && !isRecoverableDeviceMismatch && isHardAuthFailure) {
        await _storageService.clearAuthSession();
        final callback = _onSessionExpired;
        if (callback != null) {
          await callback(message);
        }
      }
    }

    handler.next(err);
  }
}
