import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/api_constants.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/network/api_response.dart';
import '../../../core/network/dio_client.dart';
import '../../../shared/models/attendance_summary.dart';
import '../domain/attendance_models.dart';

class AttendanceRepository {
  const AttendanceRepository(this._dio);

  final Dio _dio;

  Future<AttendanceSummary?> getToday() async {
    try {
      final response = await _dio.get<dynamic>(ApiConstants.attendanceToday);
      final map = ApiResponseParser.extractNullableDataMap(response.data);
      return map != null ? AttendanceSummary.fromJson(map) : null;
    } on DioException catch (e) {
      throw AppException.fromDioException(e);
    }
  }

  Future<({List<OfficeGeofenceLocation> locations, String? clientIp})>
      getConfig() async {
    try {
      final response = await _dio.get<dynamic>(ApiConstants.attendanceConfig);
      final data = ApiResponseParser.extractDataMap(response.data);
      final rawLocs = data['locations'] as List<dynamic>? ?? const <dynamic>[];
      final locs = rawLocs
          .whereType<Map<String, dynamic>>()
          .map(OfficeGeofenceLocation.fromJson)
          .toList();
      return (locations: locs, clientIp: data['clientIp']?.toString());
    } on DioException catch (e) {
      throw AppException.fromDioException(e);
    }
  }

  Future<AttendanceVerificationResult> verify({
    double? latitude,
    double? longitude,
    double? accuracy,
    String? wifiSsid,
    String? bssid,
  }) async {
    try {
      final response = await _dio.post<dynamic>(
        ApiConstants.attendanceVerify,
        data: <String, dynamic>{
          if (latitude != null) 'latitude': latitude,
          if (longitude != null) 'longitude': longitude,
          if (accuracy != null) 'accuracy': accuracy,
          if (wifiSsid != null && wifiSsid.isNotEmpty) 'wifiSSID': wifiSsid,
          if (bssid != null && bssid.isNotEmpty) 'bssid': bssid,
        },
      );
      final data = ApiResponseParser.extractDataMap(response.data);
      return AttendanceVerificationResult.fromJson(data);
    } on DioException catch (e) {
      throw AppException.fromDioException(e);
    }
  }

  Future<AttendanceSummary> checkIn({
    double? latitude,
    double? longitude,
    double? accuracy,
    String? wifiSsid,
    String? bssid,
  }) async {
    try {
      final response = await _dio.post<dynamic>(
        ApiConstants.attendanceCheckIn,
        data: <String, dynamic>{
          if (latitude != null) 'latitude': latitude,
          if (longitude != null) 'longitude': longitude,
          if (accuracy != null) 'accuracy': accuracy,
          if (wifiSsid != null && wifiSsid.isNotEmpty) 'wifiSSID': wifiSsid,
          if (bssid != null && bssid.isNotEmpty) 'bssid': bssid,
        },
      );
      final data = ApiResponseParser.extractDataMap(response.data);
      return AttendanceSummary.fromJson(data);
    } on DioException catch (e) {
      throw AppException.fromDioException(e);
    }
  }

  Future<AttendanceSummary> startBreak({String type = 'lunch'}) async {
    try {
      final response = await _dio.post<dynamic>(
        ApiConstants.attendanceBreakStart,
        data: <String, dynamic>{'type': type},
      );
      final data = ApiResponseParser.extractDataMap(response.data);
      return AttendanceSummary.fromJson(data);
    } on DioException catch (e) {
      throw AppException.fromDioException(e);
    }
  }

  Future<AttendanceSummary> endBreak() async {
    try {
      final response = await _dio.post<dynamic>(
        ApiConstants.attendanceBreakEnd,
        data: const <String, dynamic>{},
      );
      final data = ApiResponseParser.extractDataMap(response.data);
      return AttendanceSummary.fromJson(data);
    } on DioException catch (e) {
      throw AppException.fromDioException(e);
    }
  }

  Future<AttendanceSummary> checkOut() async {
    try {
      final response = await _dio.post<dynamic>(
        ApiConstants.attendanceCheckOut,
        data: const <String, dynamic>{},
      );
      final data = ApiResponseParser.extractDataMap(response.data);
      return AttendanceSummary.fromJson(data);
    } on DioException catch (e) {
      throw AppException.fromDioException(e);
    }
  }

  Future<void> sendPresence({
    double? latitude,
    double? longitude,
    double? accuracy,
    String? wifiSsid,
    String? bssid,
    String? networkType,
  }) async {
    try {
      await _dio.post<dynamic>(
        ApiConstants.attendancePresence,
        data: <String, dynamic>{
          if (latitude != null) 'latitude': latitude,
          if (longitude != null) 'longitude': longitude,
          if (accuracy != null) 'accuracy': accuracy,
          if (wifiSsid != null && wifiSsid.isNotEmpty) 'wifiSSID': wifiSsid,
          if (bssid != null && bssid.isNotEmpty) 'bssid': bssid,
          if (networkType != null) 'networkType': networkType,
          'locationPermission': 'granted',
        },
      );
    } on DioException {
      // Best-effort heartbeat.
    }
  }

  Future<List<AttendanceSummary>> getSelfHistory({
    String? month,
    int limit = 60,
  }) async {
    try {
      final response = await _dio.get<dynamic>(
        ApiConstants.attendanceSelf,
        queryParameters: <String, dynamic>{
          if (month != null && month.isNotEmpty) 'month': month,
          'limit': limit,
        },
      );
      final raw = ApiResponseParser.extractDataList(response.data);
      return raw.map(AttendanceSummary.fromJson).toList();
    } on DioException catch (e) {
      throw AppException.fromDioException(e);
    }
  }

  Future<List<ShiftDefinition>> getShifts() async {
    try {
      final response = await _dio.get<dynamic>(ApiConstants.attendanceShifts);
      final raw = ApiResponseParser.extractDataList(response.data);
      return raw.map(ShiftDefinition.fromJson).toList();
    } on DioException catch (e) {
      throw AppException.fromDioException(e);
    }
  }

  Future<GeofencePremisesStatus?> getGeofenceDashboardStatus() async {
    try {
      final response =
          await _dio.get<dynamic>(ApiConstants.gpsDashboardStatus);
      final data = ApiResponseParser.extractNullableDataMap(response.data);
      return data != null ? GeofencePremisesStatus.fromJson(data) : null;
    } on DioException {
      return null;
    }
  }

  Future<({List<AttendanceRegularisationItem> items, bool supported})>
      listRegularisations({String scope = 'self'}) async {
    try {
      final response = await _dio.get<dynamic>(
        ApiConstants.mobileRegularisations,
        queryParameters: <String, dynamic>{'scope': scope},
      );
      final raw = ApiResponseParser.extractDataList(response.data);
      return (
        items: raw.map(AttendanceRegularisationItem.fromJson).toList(),
        supported: true,
      );
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) {
        return (items: const <AttendanceRegularisationItem>[], supported: false);
      }
      return (items: const <AttendanceRegularisationItem>[], supported: true);
    }
  }

  Future<AttendanceRegularisationItem> submitRegularisation({
    required String date,
    required String requestType,
    String? requestedCheckIn,
    String? requestedCheckOut,
    required String reason,
  }) async {
    try {
      final response = await _dio.post<dynamic>(
        ApiConstants.mobileRegularisations,
        data: <String, dynamic>{
          'date': date,
          'requestType': requestType,
          if (requestedCheckIn != null && requestedCheckIn.isNotEmpty)
            'requestedCheckIn': requestedCheckIn,
          if (requestedCheckOut != null && requestedCheckOut.isNotEmpty)
            'requestedCheckOut': requestedCheckOut,
          'reason': reason,
        },
      );
      final data = ApiResponseParser.extractDataMap(response.data);
      return AttendanceRegularisationItem.fromJson(data);
    } on DioException catch (e) {
      throw AppException.fromDioException(e);
    }
  }

  Future<AttendanceRegularisationItem> reviewRegularisation({
    required String id,
    required String decision,
    String? comment,
  }) async {
    try {
      final response = await _dio.post<dynamic>(
        ApiConstants.mobileRegularisationReview(id),
        data: <String, dynamic>{
          'decision': decision,
          if (comment != null && comment.isNotEmpty) 'comment': comment,
        },
      );
      final data = ApiResponseParser.extractDataMap(response.data);
      return AttendanceRegularisationItem.fromJson(data);
    } on DioException catch (e) {
      throw AppException.fromDioException(e);
    }
  }

  Future<List<TeamAttendanceEmployeeSummary>> getTeamMonthlySummary(
    String month,
  ) async {
    try {
      final response = await _dio.get<dynamic>(
        ApiConstants.attendanceMonthlySummary,
        queryParameters: <String, dynamic>{'month': month},
      );
      final data = ApiResponseParser.extractDataMap(response.data);
      final emps = data['employees'] as List<dynamic>? ?? const <dynamic>[];
      return emps
          .whereType<Map<String, dynamic>>()
          .map(TeamAttendanceEmployeeSummary.fromJson)
          .toList();
    } on DioException {
      return const <TeamAttendanceEmployeeSummary>[];
    }
  }

  Future<List<WorkforceGpsMember>> getWorkforceGpsOverview() async {
    try {
      final response = await _dio.get<dynamic>(ApiConstants.gpsAdminOverview);
      final data = ApiResponseParser.extractDataMap(response.data);
      final rows = data['employees'] as List<dynamic>? ??
          data['rows'] as List<dynamic>? ??
          const <dynamic>[];
      return rows
          .whereType<Map<String, dynamic>>()
          .map(WorkforceGpsMember.fromJson)
          .toList();
    } on DioException {
      return const <WorkforceGpsMember>[];
    }
  }
}

final attendanceRepositoryProvider = Provider<AttendanceRepository>((Ref ref) {
  return AttendanceRepository(ref.watch(dioClientProvider));
});
