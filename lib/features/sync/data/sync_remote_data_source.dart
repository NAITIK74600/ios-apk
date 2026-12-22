import 'package:dio/dio.dart';

import '../../../core/constants/api_constants.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/network/api_response.dart';
import '../domain/gps_location_event.dart';

class SyncRemoteDataSource {
  const SyncRemoteDataSource(this._dio);

  final Dio _dio;

  Future<SyncBatchResponse> uploadEventBatch({
    required String deviceId,
    required String deviceRegistrationId,
    required List<GpsLocationEvent> events,
  }) async {
    try {
      final cleanDeviceId = deviceId.trim();
      final response = await _dio.post<dynamic>(
        ApiConstants.gpsEventsBatch,
        data: <String, dynamic>{
          'deviceId': cleanDeviceId,
          'deviceRegistrationId': deviceRegistrationId.trim(),
          'events':
              events.map((GpsLocationEvent e) => e.toUploadJson()).toList(),
        },
        options: Options(headers: <String, dynamic>{'X-Device-Id': cleanDeviceId}),
      );
      final data = ApiResponseParser.extractDataMap(response.data);
      return SyncBatchResponse.fromJson(data);
    } on DioException catch (e) {
      throw AppException.fromDioException(e);
    }
  }
}
