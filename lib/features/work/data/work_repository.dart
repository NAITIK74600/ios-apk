import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/api_constants.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/network/api_response.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/services/platform_bridge_service.dart';
import '../domain/work_models.dart';

class WorkRepository {
  const WorkRepository(this._dio);

  final Dio _dio;

  Future<WorkHubSnapshot> loadHub({required bool includeTeam}) async {
    try {
      final results = await Future.wait<dynamic>(<Future<dynamic>>[
        _dio.get<dynamic>(ApiConstants.tasksMyTasks),
        includeTeam
            ? _dio.get<dynamic>(ApiConstants.tasks)
            : Future<Response<dynamic>?>.value(null),
        _dio.get<dynamic>(ApiConstants.workReportsMyDaily),
        _dio
            .get<dynamic>(ApiConstants.workReportsWeekly)
            .catchError((_) => Response<dynamic>(requestOptions: RequestOptions())),
      ]);

      final myTasksData =
          ApiResponseParser.extractDataMap((results[0] as Response<dynamic>).data);
      final myTasks = (myTasksData['items'] as List<dynamic>? ?? const <dynamic>[])
          .whereType<Map<String, dynamic>>()
          .map(WorkTaskItem.fromJson)
          .toList();

      var teamTasks = const <WorkTaskItem>[];
      if (results[1] != null) {
        final tData = ApiResponseParser.extractDataMap(
            (results[1] as Response<dynamic>).data);
        teamTasks = (tData['items'] as List<dynamic>? ?? const <dynamic>[])
            .whereType<Map<String, dynamic>>()
            .map(WorkTaskItem.fromJson)
            .toList();
      }

      final reportsData =
          ApiResponseParser.extractDataMap((results[2] as Response<dynamic>).data);
      final myReports =
          (reportsData['reports'] as List<dynamic>? ?? const <dynamic>[])
              .whereType<Map<String, dynamic>>()
              .map(DailyWorkReportItem.fromJson)
              .toList();

      num coverage = 0;
      int submittedCount = 0;
      final weeklyRes = results[3] as Response<dynamic>;
      if (weeklyRes.data is Map<String, dynamic>) {
        final wMap = ApiResponseParser.extractDataMap(weeklyRes.data);
        coverage = wMap['coverageRate'] is num ? wMap['coverageRate'] as num : 0;
        submittedCount = wMap['submittedCount'] is num
            ? (wMap['submittedCount'] as num).toInt()
            : 0;
      }

      return WorkHubSnapshot(
        myTasks: myTasks,
        teamTasks: teamTasks,
        myReports: myReports,
        weeklyCoverageRate: coverage,
        weeklySubmittedCount: submittedCount,
        canManageWork: includeTeam,
      );
    } on DioException catch (e) {
      throw AppException.fromDioException(e);
    }
  }

  Future<WorkTaskDetail> getTaskDetail(String id) async {
    try {
      final res = await _dio.get<dynamic>(ApiConstants.taskById(id));
      return WorkTaskDetail.fromJson(ApiResponseParser.extractDataMap(res.data));
    } on DioException catch (e) {
      throw AppException.fromDioException(e);
    }
  }

  Future<void> acceptTask(String id) async {
    try {
      await _dio.post<dynamic>(ApiConstants.taskAccept(id));
    } on DioException catch (e) {
      throw AppException.fromDioException(e);
    }
  }

  Future<void> updateTaskStatus(String id, String status) async {
    try {
      await _dio.patch<dynamic>(
        ApiConstants.taskStatus(id),
        data: <String, dynamic>{'status': status},
      );
    } on DioException catch (e) {
      throw AppException.fromDioException(e);
    }
  }

  Future<void> logTaskProgress({
    required String id,
    required int progress,
    required String workDescription,
    double? hoursSpent,
  }) async {
    try {
      await _dio.patch<dynamic>(
        ApiConstants.taskProgress(id),
        data: <String, dynamic>{
          'progress': progress,
          'workDescription': workDescription,
          if (hoursSpent != null) 'hoursSpent': hoursSpent,
        },
      );
    } on DioException catch (e) {
      throw AppException.fromDioException(e);
    }
  }

  Future<void> toggleSubtask(String taskId, String subId, bool completed) async {
    try {
      await _dio.patch<dynamic>(
        ApiConstants.taskSubtask(taskId, subId),
        data: <String, dynamic>{'completed': completed},
      );
    } on DioException catch (e) {
      throw AppException.fromDioException(e);
    }
  }

  Future<void> addTaskComment(String id, String body) async {
    try {
      await _dio.post<dynamic>(
        ApiConstants.taskComments(id),
        data: <String, dynamic>{'body': body},
      );
    } on DioException catch (e) {
      throw AppException.fromDioException(e);
    }
  }

  Future<void> uploadTaskAttachment(String id, PickedFileData file) async {
    try {
      await _dio.post<dynamic>(
        ApiConstants.taskAttachments(id),
        data: <String, dynamic>{
          'fileName': file.fileName,
          'mimeType': file.mimeType,
          'base64Data': file.base64Data,
        },
      );
    } on DioException catch (e) {
      throw AppException.fromDioException(e);
    }
  }

  Future<void> submitTaskForReview(String id, {String? comment}) async {
    try {
      await _dio.post<dynamic>(
        ApiConstants.taskSubmitReview(id),
        data: <String, dynamic>{if (comment != null) 'comment': comment},
      );
    } on DioException catch (e) {
      throw AppException.fromDioException(e);
    }
  }

  Future<void> approveTask(String id, {String? comment}) async {
    try {
      await _dio.post<dynamic>(
        ApiConstants.taskApprove(id),
        data: <String, dynamic>{if (comment != null) 'comment': comment},
      );
    } on DioException catch (e) {
      throw AppException.fromDioException(e);
    }
  }

  Future<void> requestTaskExtension({
    required String id,
    required String requestedDueDate,
    required String reason,
  }) async {
    try {
      await _dio.post<dynamic>(
        ApiConstants.taskExtensions(id),
        data: <String, dynamic>{
          'requestedDueDate': requestedDueDate,
          'reason': reason,
        },
      );
    } on DioException catch (e) {
      throw AppException.fromDioException(e);
    }
  }

  Future<DailyWorkReportItem> saveOrSubmitWorkReport({
    required bool submit,
    required String reportDate,
    required String department,
    required Map<String, dynamic> metrics,
    required String summary,
    String challenges = '',
    String remarks = '',
  }) async {
    try {
      final res = await _dio.post<dynamic>(
        submit ? ApiConstants.workReportsSubmit : ApiConstants.workReportsDraft,
        data: <String, dynamic>{
          'reportDate': reportDate,
          'department': department,
          'metrics': metrics,
          'summary': summary,
          'challenges': challenges,
          'remarks': remarks,
        },
      );
      return DailyWorkReportItem.fromJson(
          ApiResponseParser.extractDataMap(res.data));
    } on DioException catch (e) {
      throw AppException.fromDioException(e);
    }
  }

  Future<WorkAnalyticsSnapshot> getAnalytics() async {
    try {
      final res = await _dio.get<dynamic>(ApiConstants.tasksAnalytics);
      return WorkAnalyticsSnapshot.fromJson(
          ApiResponseParser.extractDataMap(res.data));
    } on DioException catch (e) {
      throw AppException.fromDioException(e);
    }
  }

  Future<TaskHierarchyContextData> getHierarchyContext() async {
    try {
      final res = await _dio.get<dynamic>(ApiConstants.tasksHierarchyContext);
      return TaskHierarchyContextData.fromJson(
          ApiResponseParser.extractDataMap(res.data));
    } on DioException catch (e) {
      throw AppException.fromDioException(e);
    }
  }

  Future<void> createTask({
    required String title,
    required String department,
    required String dueDate,
    String? managerId,
    String? managerName,
    String? quarter,
    String? quarterlyTarget,
    String? monthlyTarget,
    String? assigneeId,
    String? assignToTeamId,
    String? description,
  }) async {
    try {
      await _dio.post<dynamic>(
        ApiConstants.tasks,
        data: <String, dynamic>{
          'title': title,
          'department': department,
          'dueDate': dueDate,
          if (managerId != null && managerId.isNotEmpty) 'managerId': managerId,
          if (managerName != null && managerName.isNotEmpty)
            'managerName': managerName,
          if (quarter != null && quarter.isNotEmpty) 'quarter': quarter,
          if (quarterlyTarget != null && quarterlyTarget.isNotEmpty)
            'quarterlyTarget': quarterlyTarget,
          if (monthlyTarget != null && monthlyTarget.isNotEmpty)
            'monthlyTarget': monthlyTarget,
          if (assigneeId != null && assigneeId.isNotEmpty)
            'assigneeIds': <String>[assigneeId],
          if (assignToTeamId != null && assignToTeamId.isNotEmpty)
            'assignToTeamId': assignToTeamId,
          if (description != null && description.isNotEmpty)
            'description': description,
        },
      );
    } on DioException catch (e) {
      throw AppException.fromDioException(e);
    }
  }

  Future<void> requestTaskRevision(String id, {String? comment}) async {
    try {
      await _dio.post<dynamic>(
        ApiConstants.taskRevision(id),
        data: <String, dynamic>{
          if (comment != null && comment.isNotEmpty) 'comment': comment,
        },
      );
    } on DioException catch (e) {
      throw AppException.fromDioException(e);
    }
  }
}

final workRepositoryProvider = Provider<WorkRepository>((Ref ref) {
  return WorkRepository(ref.watch(dioClientProvider));
});
