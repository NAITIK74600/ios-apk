import '../errors/app_exception.dart';

class ApiResponseParser {
  const ApiResponseParser._();

  static Map<String, dynamic> extractDataMap(dynamic body) {
    if (body is! Map<String, dynamic>) {
      throw const AppException(
        message: 'Unexpected response format from server.',
        code: 'INVALID_RESPONSE',
      );
    }

    if (body['success'] == false) {
      final rawError = body['error'];
      if (rawError is Map<String, dynamic>) {
        throw AppException(
          message:
              (rawError['message'] as String?) ?? 'Request could not complete.',
          code: (rawError['code'] as String?) ?? 'REQUEST_FAILED',
        );
      }
      throw AppException(
        message: (body['message'] as String?) ?? 'Request could not complete.',
        code: (body['code'] as String?) ?? 'REQUEST_FAILED',
      );
    }

    final data = body['data'];
    if (data is Map<String, dynamic>) {
      return data;
    }
    return <String, dynamic>{};
  }

  static Map<String, dynamic>? extractNullableDataMap(dynamic body) {
    if (body is! Map<String, dynamic>) {
      throw const AppException(
        message: 'Unexpected response format from server.',
        code: 'INVALID_RESPONSE',
      );
    }
    if (body['success'] == false) {
      extractDataMap(body);
    }
    final data = body['data'];
    if (data == null) {
      return null;
    }
    if (data is Map<String, dynamic>) {
      return data;
    }
    return null;
  }

  static List<Map<String, dynamic>> extractDataList(dynamic body) {
    if (body is! Map<String, dynamic>) {
      throw const AppException(
        message: 'Unexpected response format from server.',
        code: 'INVALID_RESPONSE',
      );
    }

    if (body['success'] == false) {
      extractDataMap(body);
    }

    final data = body['data'];
    if (data is! List<dynamic>) {
      return const <Map<String, dynamic>>[];
    }

    return data
        .whereType<Map<String, dynamic>>()
        .toList(growable: false);
  }
}
