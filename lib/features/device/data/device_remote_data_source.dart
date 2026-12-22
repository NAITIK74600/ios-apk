import 'package:dio/dio.dart';

import '../../../core/constants/api_constants.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/network/api_response.dart';
import '../domain/registered_device_session.dart';

class DeviceRemoteDataSource {
  const DeviceRemoteDataSource(this._dio);

  final Dio _dio;

  Future<RegisteredDeviceSession> registerDevice({
    required String deviceId,
    required String deviceModel,
    required String androidVersion,
    required String appVersion,
    String? employeeId,
    DateTime? registeredAt,
    String? permissionStatus,
    bool? backgroundLocationGranted,
    bool? locationServicesEnabled,
  }) async {
    try {
      final response = await _dio.post<dynamic>(
        ApiConstants.gpsDeviceRegister,
        data: <String, dynamic>{
          'deviceId': deviceId.trim(),
          'deviceModel': deviceModel.trim(),
          'androidVersion': androidVersion.trim(),
          'appVersion': appVersion.trim(),
          'registeredAt': (registeredAt ?? DateTime.now()).toUtc().toIso8601String(),
          if (employeeId != null && employeeId.trim().isNotEmpty)
            'employeeId': employeeId.trim().toUpperCase(),
          if (permissionStatus != null) 'permissionStatus': permissionStatus,
          if (backgroundLocationGranted != null)
            'backgroundLocationGranted': backgroundLocationGranted,
          if (locationServicesEnabled != null)
            'locationServicesEnabled': locationServicesEnabled,
        },
      );
      final data = ApiResponseParser.extractDataMap(response.data);
      final sessionMap = data['deviceSession'];
      if (data['bindingVerified'] != true ||
          sessionMap is! Map<String, dynamic>) {
        throw const AppException(
          message: 'Server returned an invalid device registration payload.',
          code: 'INVALID_DEVICE_SESSION',
        );
      }
      return RegisteredDeviceSession.fromJson(sessionMap);
    } on DioException catch (e) {
      throw AppException.fromDioException(e);
    }
  }

  Future<RegisteredDeviceSession> verifyDeviceSession({
    required String deviceId,
  }) async {
    try {
      final cleanId = deviceId.trim();
      final response = await _dio.get<dynamic>(
        ApiConstants.gpsDeviceSession,
        queryParameters: <String, dynamic>{'deviceId': cleanId},
        options: Options(headers: <String, dynamic>{'X-Device-Id': cleanId}),
      );
      final data = ApiResponseParser.extractDataMap(response.data);
      final sessionMap = data['deviceSession'];
      if (data['valid'] != true || sessionMap is! Map<String, dynamic>) {
        throw const AppException(
          message: 'Device session verification failed.',
          code: 'DEVICE_SESSION_INVALID',
          statusCode: 401,
        );
      }
      return RegisteredDeviceSession.fromJson(sessionMap);
    } on DioException catch (e) {
      throw AppException.fromDioException(e);
    }
  }

  Future<List<RegisteredDeviceSession>> listDevices({
    required String currentDeviceId,
  }) async {
    try {
      final cleanId = currentDeviceId.trim();
      final response = await _dio.get<dynamic>(
        ApiConstants.gpsDevices,
        options: Options(headers: <String, dynamic>{'X-Device-Id': cleanId}),
      );
      final list = ApiResponseParser.extractDataList(response.data);
      return list
          .map(RegisteredDeviceSession.fromJson)
          .toList(growable: false);
    } on DioException catch (e) {
      throw AppException.fromDioException(e);
    }
  }

  Future<void> logoutDevice({required String deviceId}) async {
    try {
      final cleanId = deviceId.trim();
      await _dio.post<dynamic>(
        ApiConstants.gpsDeviceLogout,
        data: <String, dynamic>{'deviceId': cleanId},
        options: Options(headers: <String, dynamic>{'X-Device-Id': cleanId}),
      );
    } on DioException {
      // Best-effort server-side device logout; local credentials are always cleared.
    }
  }

  Future<RegisteredDeviceSession> revokeDevice({
    required String deviceId,
    String? reason,
  }) async {
    try {
      final cleanId = deviceId.trim();
      final response = await _dio.post<dynamic>(
        ApiConstants.gpsDeviceRevoke(cleanId),
        data: <String, dynamic>{
          if (reason != null && reason.trim().isNotEmpty) 'reason': reason.trim(),
        },
      );
      final data = ApiResponseParser.extractDataMap(response.data);
      final sessionMap = data['deviceSession'];
      if (sessionMap is! Map<String, dynamic>) {
        throw const AppException(
          message: 'Server returned an invalid revocation response.',
          code: 'INVALID_DEVICE_SESSION',
        );
      }
      return RegisteredDeviceSession.fromJson(sessionMap);
    } on DioException catch (e) {
      throw AppException.fromDioException(e);
    }
  }
}
