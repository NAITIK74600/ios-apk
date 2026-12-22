import 'package:dio/dio.dart';

class AppException implements Exception {
  const AppException({
    required this.message,
    this.code = 'UNKNOWN_ERROR',
    this.statusCode,
    this.retryAfterSeconds,
    this.fieldErrors = const <String, String>{},
  });

  final String message;
  final String code;
  final int? statusCode;
  final int? retryAfterSeconds;
  final Map<String, String> fieldErrors;

  bool get isUnauthorized => statusCode == 401 || code == 'AUTH_REQUIRED';

  bool get isNetworkError =>
      code == 'NETWORK_ERROR' || code == 'TIMEOUT_ERROR';

  factory AppException.fromDioException(DioException error) {
    switch (error.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
        return const AppException(
          message: 'Connection timed out. Please check your network and retry.',
          code: 'TIMEOUT_ERROR',
        );
      case DioExceptionType.connectionError:
        return const AppException(
          message: 'Unable to reach Edufyi HR server. Check internet access.',
          code: 'NETWORK_ERROR',
        );
      case DioExceptionType.cancel:
        return const AppException(
          message: 'The request was cancelled.',
          code: 'REQUEST_CANCELLED',
        );
      case DioExceptionType.badCertificate:
        return const AppException(
          message: 'Secure TLS verification failed for the server.',
          code: 'TLS_ERROR',
        );
      case DioExceptionType.badResponse:
        return _fromBadResponse(error.response);
      case DioExceptionType.transformTimeout:
      case DioExceptionType.unknown:
        return const AppException(
          message: 'A network communication error occurred.',
          code: 'NETWORK_ERROR',
        );
    }
  }

  static AppException _fromBadResponse(Response<dynamic>? response) {
    final statusCode = response?.statusCode;
    final data = response?.data;

    if (data is Map<String, dynamic>) {
      final rawError = data['error'];
      String? message;
      String? code;
      int? retryAfter;
      final fields = <String, String>{};

      if (rawError is Map<String, dynamic>) {
        message = rawError['message'] as String?;
        code = rawError['code'] as String?;
        final rawRetry = rawError['retryAfterSeconds'];
        if (rawRetry is num) {
          retryAfter = rawRetry.toInt();
        }
        final rawFields = rawError['fields'];
        if (rawFields is Map<String, dynamic>) {
          for (final entry in rawFields.entries) {
            if (entry.value != null) {
              fields[entry.key] = entry.value.toString();
            }
          }
        }
      } else if (rawError is String) {
        message = rawError;
      }

      message ??= data['message'] as String?;
      code ??= data['code'] as String?;

      if (statusCode == 429 && retryAfter != null) {
        message ??=
            'Too many requests. Please try again in $retryAfter seconds.';
      }

      return AppException(
        message: message ?? _defaultMessageForStatus(statusCode),
        code: code ?? _defaultCodeForStatus(statusCode),
        statusCode: statusCode,
        retryAfterSeconds: retryAfter,
        fieldErrors: fields,
      );
    }

    return AppException(
      message: _defaultMessageForStatus(statusCode),
      code: _defaultCodeForStatus(statusCode),
      statusCode: statusCode,
    );
  }

  static String _defaultMessageForStatus(int? statusCode) {
    return switch (statusCode) {
      400 => 'Invalid request details. Please verify your inputs.',
      401 => 'Invalid credentials or your session has expired.',
      403 => 'You do not have permission to perform this action.',
      404 => 'The requested resource was not found.',
      409 => 'A record conflict occurred.',
      429 => 'Too many attempts. Please wait a moment and try again.',
      503 => 'Edufyi HR service or database is temporarily unavailable.',
      _ => 'Server error occurred${statusCode != null ? ' ($statusCode)' : ''}.',
    };
  }

  static String _defaultCodeForStatus(int? statusCode) {
    return switch (statusCode) {
      400 => 'VALIDATION_ERROR',
      401 => 'AUTH_REQUIRED',
      403 => 'FORBIDDEN',
      404 => 'NOT_FOUND',
      409 => 'CONFLICT',
      429 => 'RATE_LIMIT_EXCEEDED',
      503 => 'SERVICE_UNAVAILABLE',
      _ => 'HTTP_ERROR',
    };
  }

  @override
  String toString() => 'AppException($code, $statusCode): $message';
}
