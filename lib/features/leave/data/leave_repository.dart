import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/api_constants.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/network/api_response.dart';
import '../../../core/network/dio_client.dart';
import '../domain/leave_models.dart';

class LeaveRepository {
  const LeaveRepository(this._dio);

  final Dio _dio;

  Future<List<LeaveBalanceItem>> getMyBalances() async {
    try {
      final response = await _dio.get<dynamic>(
        ApiConstants.leaveBalances,
        queryParameters: const <String, dynamic>{'scope': 'self'},
      );
      return ApiResponseParser.extractDataList(response.data)
          .map(LeaveBalanceItem.fromJson)
          .toList();
    } on DioException catch (e) {
      throw AppException.fromDioException(e);
    }
  }

  Future<List<LeaveRequestItem>> getMyRequests() async {
    try {
      final response = await _dio.get<dynamic>(ApiConstants.leaveSelf);
      return ApiResponseParser.extractDataList(response.data)
          .map(LeaveRequestItem.fromJson)
          .toList();
    } on DioException catch (e) {
      throw AppException.fromDioException(e);
    }
  }

  Future<List<LeaveRequestItem>> getTeamRequests() async {
    try {
      final response = await _dio.get<dynamic>(ApiConstants.leaveTeam);
      return ApiResponseParser.extractDataList(response.data)
          .map(LeaveRequestItem.fromJson)
          .toList();
    } on DioException {
      return const <LeaveRequestItem>[];
    }
  }

  Future<List<LeaveRequestItem>> getHrRequests() async {
    try {
      final response = await _dio.get<dynamic>(ApiConstants.leaveHrRequests);
      return ApiResponseParser.extractDataList(response.data)
          .map(LeaveRequestItem.fromJson)
          .toList();
    } on DioException {
      return const <LeaveRequestItem>[];
    }
  }

  Future<LeaveEvaluationResult> evaluateLeave({
    required String leaveType,
    required String startDate,
    String? endDate,
    bool isHalfDay = false,
    String? halfDayPeriod,
  }) async {
    try {
      final response = await _dio.post<dynamic>(
        ApiConstants.leaveEvaluate,
        data: <String, dynamic>{
          'leaveType': leaveType,
          'startDate': startDate,
          if (endDate != null && endDate.isNotEmpty) 'endDate': endDate,
          'isHalfDay': isHalfDay,
          if (isHalfDay && halfDayPeriod != null) 'halfDayPeriod': halfDayPeriod,
        },
      );
      final data = ApiResponseParser.extractDataMap(response.data);
      return LeaveEvaluationResult.fromJson(data);
    } on DioException catch (e) {
      throw AppException.fromDioException(e);
    }
  }

  Future<LeaveRequestItem> submitLeave({
    required String leaveType,
    required String startDate,
    String? endDate,
    bool isHalfDay = false,
    String? halfDayPeriod,
    required String reason,
    bool replaceOverlap = false,
  }) async {
    try {
      final response = await _dio.post<dynamic>(
        ApiConstants.leaveRequests,
        data: <String, dynamic>{
          'leaveType': leaveType,
          'startDate': startDate,
          if (endDate != null && endDate.isNotEmpty) 'endDate': endDate,
          'isHalfDay': isHalfDay,
          if (isHalfDay && halfDayPeriod != null) 'halfDayPeriod': halfDayPeriod,
          'reason': reason,
          'replaceOverlap': replaceOverlap,
        },
      );
      final data = ApiResponseParser.extractDataMap(response.data);
      return LeaveRequestItem.fromJson(data);
    } on DioException catch (e) {
      throw AppException.fromDioException(e);
    }
  }

  Future<void> cancelRequest(String id) async {
    try {
      await _dio.post<dynamic>(ApiConstants.leaveRequestCancel(id));
    } on DioException catch (e) {
      throw AppException.fromDioException(e);
    }
  }

  Future<void> deleteRequest(String id) async {
    try {
      await _dio.delete<dynamic>(ApiConstants.leaveRequestById(id));
    } on DioException catch (e) {
      throw AppException.fromDioException(e);
    }
  }

  Future<void> addComment({
    required String id,
    required String body,
    String scope = 'self',
  }) async {
    try {
      await _dio.post<dynamic>(
        ApiConstants.leaveRequestComments(id),
        data: <String, dynamic>{'body': body, 'scope': scope},
      );
    } on DioException catch (e) {
      throw AppException.fromDioException(e);
    }
  }

  Future<void> decideLeave({
    required String id,
    required String status,
    required bool approve,
    required bool isHrUser,
    required bool isAdminUser,
    String? reason,
  }) async {
    String path;
    if (status == 'pending_admin' && isAdminUser) {
      path = approve
          ? ApiConstants.leaveAdminApprove(id)
          : ApiConstants.leaveAdminReject(id);
    } else if (status == 'pending_hr' && (isHrUser || isAdminUser)) {
      path = approve
          ? ApiConstants.leaveHrApprove(id)
          : ApiConstants.leaveHrReject(id);
    } else {
      path = approve
          ? ApiConstants.leaveTeamApprove(id)
          : ApiConstants.leaveTeamReject(id);
    }

    try {
      await _dio.post<dynamic>(
        path,
        data: <String, dynamic>{
          if (reason != null && reason.isNotEmpty) ...<String, dynamic>{
            'reason': reason,
            'comment': reason,
          },
        },
      );
    } on DioException catch (e) {
      throw AppException.fromDioException(e);
    }
  }
}

final leaveRepositoryProvider = Provider<LeaveRepository>((Ref ref) {
  return LeaveRepository(ref.watch(dioClientProvider));
});
