import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/api_constants.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/network/api_response.dart';
import '../../../core/network/dio_client.dart';
import '../domain/background_tracking_repository.dart';
import '../domain/tracking_authorization.dart';
import 'native_tracking_gateway.dart';

class BackgroundTrackingRepositoryImpl implements BackgroundTrackingRepository {
  const BackgroundTrackingRepositoryImpl({
    required Dio dio,
    required NativeTrackingGateway gateway,
  })  : _dio = dio,
        _gateway = gateway;

  final Dio _dio;
  final NativeTrackingGateway _gateway;

  @override
  Future<TrackingAuthorizationResult> checkBackendAuthorization() async {
    try {
      final response = await _dio.get<dynamic>(
        ApiConstants.gpsSessionStatus,
      );
      final data = ApiResponseParser.extractDataMap(response.data);
      return TrackingAuthorizationResult.fromJson(data);
    } on DioException catch (e) {
      final ex = AppException.fromDioException(e);
      if (ex.isUnauthorized || ex.statusCode == 403) {
        return TrackingAuthorizationResult(
          authorized: false,
          reasonCode: ex.code,
          message: ex.message,
          shouldStopTracking: true,
          verifiedAt: DateTime.now(),
        );
      }
      throw ex;
    }
  }

  @override
  Future<TrackingAuthorizationResult> startBackendTrackingSession({
    required String trackingSessionId,
    required int intervalSeconds,
    required double accuracyThresholdMeters,
  }) async {
    try {
      final response = await _dio.post<dynamic>(
        ApiConstants.gpsSessionStart,
        data: <String, dynamic>{
          'trackingSessionId': trackingSessionId,
          'intervalSeconds': intervalSeconds,
          'accuracyThresholdMeters': accuracyThresholdMeters,
        },
      );
      final data = ApiResponseParser.extractDataMap(response.data);
      final authzMap = data['authorization'] is Map<String, dynamic>
          ? data['authorization'] as Map<String, dynamic>
          : data;
      return TrackingAuthorizationResult.fromJson(authzMap);
    } on DioException catch (e) {
      throw AppException.fromDioException(e);
    }
  }

  @override
  Future<void> stopBackendTrackingSession({
    required String trackingSessionId,
    required String reason,
  }) async {
    try {
      await _dio.post<dynamic>(
        ApiConstants.gpsSessionStop,
        data: <String, dynamic>{
          'trackingSessionId': trackingSessionId,
          'reason': reason,
        },
      );
    } on DioException {
      // Best-effort remote session close; offline/logged-out device still stops locally.
    }
  }

  @override
  Future<Map<String, dynamic>> startNativeForegroundService({
    required String employeeId,
    required int intervalSeconds,
    required double accuracyThresholdMeters,
  }) {
    return _gateway.startService(
      employeeId: employeeId,
      intervalSeconds: intervalSeconds,
      accuracyThresholdMeters: accuracyThresholdMeters,
    );
  }

  @override
  Future<Map<String, dynamic>> stopNativeForegroundService({
    required String reason,
    required String message,
  }) {
    return _gateway.stopService(reason: reason, message: message);
  }

  @override
  Future<void> updateNativeServiceInterval(int intervalSeconds) {
    return _gateway.updateInterval(intervalSeconds);
  }

  @override
  Future<Map<String, dynamic>> readNativeTelemetrySnapshot() {
    return _gateway.getTelemetrySnapshot();
  }

  @override
  Future<void> clearNativeInterruptionFlag() {
    return _gateway.clearInterruptionFlag();
  }

  @override
  Stream<Map<String, dynamic>> watchNativeTrackingEvents() {
    return _gateway.watchEvents();
  }

  @override
  Future<bool> requestNotificationPermission() {
    return _gateway.requestNotificationPermission();
  }

  @override
  Future<bool> openBatteryOptimizationSettings() {
    return _gateway.openBatteryOptimizationSettings();
  }
}

final nativeTrackingGatewayProvider = Provider<NativeTrackingGateway>(
  (Ref ref) => const MethodChannelNativeTrackingGateway(),
);

final backgroundTrackingRepositoryProvider =
    Provider<BackgroundTrackingRepository>((Ref ref) {
  return BackgroundTrackingRepositoryImpl(
    dio: ref.watch(dioClientProvider),
    gateway: ref.watch(nativeTrackingGatewayProvider),
  );
});
