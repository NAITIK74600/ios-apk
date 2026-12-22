import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/api_constants.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/network/api_response.dart';
import '../../../core/network/dio_client.dart';
import '../../attendance/domain/attendance_models.dart';
import '../../leave/domain/leave_models.dart';
import '../domain/portal_models.dart';

class PortalRepository {
  const PortalRepository(this._dio);

  final Dio _dio;

  Future<Response<dynamic>?> _safeGet(
    String path, {
    Map<String, dynamic>? queryParameters,
  }) async {
    try {
      return await _dio.get<dynamic>(path, queryParameters: queryParameters);
    } on DioException {
      return null;
    }
  }

  Future<ManagerTeamSnapshot> fetchManagerTeamSnapshot() async {
    final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
    final res = await Future.wait<Response<dynamic>?>(<Future<Response<dynamic>?>>[
      _safeGet(
        ApiConstants.attendance,
        queryParameters: <String, dynamic>{'date': today, 'limit': 200},
      ),
      _safeGet(ApiConstants.leaveTeam),
      _safeGet(
        ApiConstants.mobileRegularisations,
        queryParameters: <String, dynamic>{'scope': 'team'},
      ),
      _safeGet(
        ApiConstants.workReportsTeamSubmissions,
        queryParameters: <String, dynamic>{'date': today},
      ),
    ]);

    final roster = res[0] != null
        ? ApiResponseParser.extractDataList(res[0]!.data)
            .whereType<Map<String, dynamic>>()
            .map(TeamAttendanceMemberRow.fromJson)
            .toList()
        : const <TeamAttendanceMemberRow>[];

    final allTeamLeaves = res[1] != null
        ? ApiResponseParser.extractDataList(res[1]!.data)
            .whereType<Map<String, dynamic>>()
            .map(LeaveRequestItem.fromJson)
            .toList()
        : const <LeaveRequestItem>[];
    final pendingLeaves =
        allTeamLeaves.where((LeaveRequestItem r) => r.isPending).toList();

    final allRegs = res[2] != null
        ? ApiResponseParser.extractDataList(res[2]!.data)
            .whereType<Map<String, dynamic>>()
            .map(AttendanceRegularisationItem.fromJson)
            .toList()
        : const <AttendanceRegularisationItem>[];
    final pendingRegs = allRegs
        .where((AttendanceRegularisationItem r) =>
            r.status.toLowerCase().contains('pending'))
        .toList();

    var reportMaps = <dynamic>[];
    if (res[3] != null) {
      final raw = res[3]!.data;
      final dMap = ApiResponseParser.extractDataMap(raw);
      if (dMap['submissions'] is List<dynamic>) {
        reportMaps = dMap['submissions'] as List<dynamic>;
      } else if (dMap['reports'] is List<dynamic>) {
        reportMaps = dMap['reports'] as List<dynamic>;
      } else {
        reportMaps = ApiResponseParser.extractDataList(raw);
      }
    }
    final teamReports = reportMaps
        .whereType<Map<String, dynamic>>()
        .map(TeamDailyReportSubmission.fromJson)
        .toList();

    final checkedIn = roster.where((TeamAttendanceMemberRow m) => m.isCheckedIn).length;
    final onLeave = roster
        .where((TeamAttendanceMemberRow m) =>
            m.status.toLowerCase().contains('leave'))
        .length;

    return ManagerTeamSnapshot(
      roster: roster,
      pendingLeaves: pendingLeaves,
      pendingRegularisations: pendingRegs,
      teamReports: teamReports,
      teamMembersCount: roster.length,
      checkedInCount: checkedIn,
      onLeaveCount: onLeave,
    );
  }

  Future<void> decideTeamLeave({
    required String id,
    required bool approve,
    String? reason,
  }) async {
    try {
      await _dio.post<dynamic>(
        approve
            ? ApiConstants.leaveTeamApprove(id)
            : ApiConstants.leaveTeamReject(id),
        data: <String, dynamic>{
          if (reason != null && reason.trim().isNotEmpty)
            'reason': reason.trim(),
        },
      );
    } on DioException catch (e) {
      throw AppException.fromDioException(e);
    }
  }

  Future<void> reviewRegularisation({
    required String id,
    required bool approve,
    String? comment,
  }) async {
    try {
      await _dio.post<dynamic>(
        ApiConstants.mobileRegularisationReview(id),
        data: <String, dynamic>{
          'decision': approve ? 'approved' : 'rejected',
          if (comment != null && comment.trim().isNotEmpty)
            'reviewComment': comment.trim(),
        },
      );
    } on DioException catch (e) {
      throw AppException.fromDioException(e);
    }
  }

  Future<void> editTeamWorkReport({
    required String id,
    required String summary,
    String? challenges,
  }) async {
    try {
      await _dio.put<dynamic>(
        ApiConstants.workReportById(id),
        data: <String, dynamic>{
          'summary': summary,
          if (challenges != null) 'challenges': challenges,
        },
      );
    } on DioException catch (e) {
      throw AppException.fromDioException(e);
    }
  }

  Future<HrOperationsSnapshot> fetchHrOperationsSnapshot() async {
    final now = DateTime.now();
    final today = DateFormat('yyyy-MM-dd').format(now);
    final monthKey = DateFormat('yyyy-MM').format(now);
    final monthLabel = DateFormat('MMMM yyyy').format(now);

    final res = await Future.wait<Response<dynamic>?>(<Future<Response<dynamic>?>>[
      _safeGet(
        ApiConstants.attendanceSummary,
        queryParameters: <String, dynamic>{'date': today},
      ),
      _safeGet(
        ApiConstants.employees,
        queryParameters: <String, dynamic>{'limit': 250},
      ),
      _safeGet(ApiConstants.leaveHrRequests),
      _safeGet(
        ApiConstants.payroll,
        queryParameters: <String, dynamic>{'month': monthKey},
      ),
      _safeGet(ApiConstants.workspaceExpenses),
      _safeGet(ApiConstants.workspaceRequisitions),
    ]);

    final summaryMap = res[0] != null
        ? ApiResponseParser.extractDataMap(res[0]!.data)
        : const <String, dynamic>{};

    final employeeMaps = res[1] != null
        ? ApiResponseParser.extractDataList(res[1]!.data)
            .whereType<Map<String, dynamic>>()
            .toList()
        : const <Map<String, dynamic>>[];

    final onboardingQueue = employeeMaps
        .where((Map<String, dynamic> e) {
          final st = (e['onboardingStatus'] ?? '').toString().toLowerCase();
          return st == 'submitted' ||
              st == 'pending' ||
              st == 'revision_requested' ||
              st == 'action_required';
        })
        .map(OnboardingQueueEmployee.fromJson)
        .toList();

    final hrLeaves = res[2] != null
        ? ApiResponseParser.extractDataList(res[2]!.data)
            .whereType<Map<String, dynamic>>()
            .map(LeaveRequestItem.fromJson)
            .where((LeaveRequestItem l) => l.isPending)
            .toList()
        : const <LeaveRequestItem>[];

    final payrollList = res[3] != null
        ? ApiResponseParser.extractDataList(res[3]!.data)
            .whereType<Map<String, dynamic>>()
            .toList()
        : const <Map<String, dynamic>>[];
    num totalNet = 0;
    for (final p in payrollList) {
      final net = p['netPay'];
      totalNet += net is num ? net : num.tryParse(net?.toString() ?? '0') ?? 0;
    }

    final expenses = res[4] != null
        ? ApiResponseParser.extractDataList(res[4]!.data)
            .whereType<Map<String, dynamic>>()
            .map(WorkspaceExpenseItem.fromJson)
            .toList()
        : const <WorkspaceExpenseItem>[];

    final requisitions = res[5] != null
        ? ApiResponseParser.extractDataList(res[5]!.data)
            .whereType<Map<String, dynamic>>()
            .map(WorkspaceRequisitionItem.fromJson)
            .toList()
        : const <WorkspaceRequisitionItem>[];

    int asInt(dynamic v, [int fallback = 0]) =>
        v is num ? v.toInt() : (int.tryParse(v?.toString() ?? '') ?? fallback);

    final totalEmp = asInt(
      summaryMap['totalEmployees'] ?? summaryMap['total'],
      employeeMaps.length,
    );
    final present = asInt(summaryMap['present'] ?? summaryMap['checkedIn']);
    final absent = asInt(summaryMap['absent']);
    final onLeave = asInt(summaryMap['onLeave'] ?? summaryMap['leave']);

    return HrOperationsSnapshot(
      totalEmployees: totalEmp,
      presentToday: present,
      absentToday: absent,
      onLeaveToday: onLeave,
      onboardingQueue: onboardingQueue,
      pendingHrLeaves: hrLeaves,
      expenses: expenses,
      requisitions: requisitions,
      payrollRecordsCount: payrollList.length,
      payrollTotalNet: totalNet,
      payrollMonthLabel: monthLabel,
    );
  }

  Future<void> decideOnboarding({
    required String employeeId,
    required bool approve,
    String? reason,
  }) async {
    try {
      await _dio.post<dynamic>(
        approve
            ? ApiConstants.employeeOnboardingApprove(employeeId)
            : ApiConstants.employeeOnboardingReject(employeeId),
        data: <String, dynamic>{
          if (reason != null && reason.trim().isNotEmpty)
            'reason': reason.trim(),
        },
      );
    } on DioException catch (e) {
      throw AppException.fromDioException(e);
    }
  }

  Future<void> decideHrLeave({
    required String id,
    required bool approve,
    String? reason,
  }) async {
    try {
      await _dio.post<dynamic>(
        approve
            ? ApiConstants.leaveHrApprove(id)
            : ApiConstants.leaveHrReject(id),
        data: <String, dynamic>{
          if (reason != null && reason.trim().isNotEmpty)
            'reason': reason.trim(),
        },
      );
    } on DioException catch (e) {
      throw AppException.fromDioException(e);
    }
  }

  Future<void> reviewExpense({
    required String id,
    required String status,
    String? rejectionReason,
  }) async {
    try {
      await _dio.patch<dynamic>(
        ApiConstants.workspaceExpenseById(id),
        data: <String, dynamic>{
          'status': status,
          if (rejectionReason != null) 'rejectionReason': rejectionReason,
        },
      );
    } on DioException catch (e) {
      throw AppException.fromDioException(e);
    }
  }

  Future<void> publishAnnouncement({
    required String title,
    required String content,
    String category = 'General',
    String priority = 'Normal',
  }) async {
    try {
      await _dio.post<dynamic>(
        ApiConstants.workspaceAnnouncements,
        data: <String, dynamic>{
          'title': title,
          'content': content,
          'category': category,
          'priority': priority,
        },
      );
    } on DioException catch (e) {
      throw AppException.fromDioException(e);
    }
  }

  Future<List<WorkspaceExpenseItem>> fetchMyExpenses() async {
    final res = await _safeGet(ApiConstants.workspaceExpenses);
    if (res == null) return const <WorkspaceExpenseItem>[];
    return ApiResponseParser.extractDataList(res.data)
        .whereType<Map<String, dynamic>>()
        .map(WorkspaceExpenseItem.fromJson)
        .toList();
  }

  Future<void> submitExpense({
    required String category,
    required num amount,
    required String merchant,
    required String date,
    String comments = '',
  }) async {
    try {
      await _dio.post<dynamic>(
        ApiConstants.workspaceExpenses,
        data: <String, dynamic>{
          'category': category,
          'amount': amount,
          'merchant': merchant,
          'date': date,
          'comments': comments,
        },
      );
    } on DioException catch (e) {
      throw AppException.fromDioException(e);
    }
  }

  Future<List<WorkspaceCourseItem>> fetchCourses() async {
    final res = await _safeGet(ApiConstants.workspaceCourses);
    if (res == null) return const <WorkspaceCourseItem>[];
    return ApiResponseParser.extractDataList(res.data)
        .whereType<Map<String, dynamic>>()
        .map(WorkspaceCourseItem.fromJson)
        .toList();
  }

  Future<AdminRbacSnapshot> fetchAdminRbacSnapshot() async {
    final res = await Future.wait<Response<dynamic>?>(<Future<Response<dynamic>?>>[
      _safeGet(ApiConstants.health),
      _safeGet(ApiConstants.orgMasters),
      _safeGet(ApiConstants.orgPermissionsMatrix),
      _safeGet(
        ApiConstants.auditLogs,
        queryParameters: <String, dynamic>{'limit': 40},
      ),
    ]);

    final healthMap = res[0] != null
        ? ApiResponseParser.extractDataMap(res[0]!.data)
        : const <String, dynamic>{};

    final mastersMap = res[1] != null
        ? ApiResponseParser.extractDataMap(res[1]!.data)
        : const <String, dynamic>{};

    final matrixMap = res[2] != null
        ? ApiResponseParser.extractDataMap(res[2]!.data)
        : const <String, dynamic>{};

    final rawRoles = (matrixMap['roles'] as List<dynamic>?) ??
        (mastersMap['roles'] as List<dynamic>?) ??
        const <dynamic>[];
    final roles = rawRoles
        .whereType<Map<String, dynamic>>()
        .map(RbacRoleDefinition.fromJson)
        .toList();

    final rawPerms =
        (matrixMap['permissions'] as List<dynamic>?) ?? const <dynamic>[];
    final permissions = rawPerms
        .whereType<Map<String, dynamic>>()
        .map(RbacPermissionItem.fromJson)
        .toList();

    final auditLogs = res[3] != null
        ? ApiResponseParser.extractDataList(res[3]!.data)
            .whereType<Map<String, dynamic>>()
            .map(AuditLogItem.fromJson)
            .toList()
        : const <AuditLogItem>[];

    final depts = (mastersMap['departments'] as List<dynamic>?) ?? const [];
    final campuses = (mastersMap['campuses'] as List<dynamic>?) ?? const [];
    final teams = (mastersMap['teams'] as List<dynamic>?) ?? const [];
    final mismatch = mastersMap['mismatchCount'] is num
        ? (mastersMap['mismatchCount'] as num).toInt()
        : 0;

    return AdminRbacSnapshot(
      isSystemHealthy:
          (healthMap['status'] ?? 'ok').toString().toLowerCase() == 'ok',
      databaseStatus: (healthMap['database'] ?? 'connected').toString(),
      dbPingMs: healthMap['dbPingMs'] is num
          ? (healthMap['dbPingMs'] as num).toInt()
          : 1,
      uptimeSec: healthMap['uptimeSec'] is num
          ? (healthMap['uptimeSec'] as num).toInt()
          : 0,
      departmentCount: depts.length,
      campusCount: campuses.length,
      teamCount: teams.length,
      mismatchCount: mismatch,
      roles: roles,
      permissions: permissions,
      auditLogs: auditLogs,
    );
  }

  Future<void> updateRolePermissions({
    required String roleKey,
    required List<String> permissions,
  }) async {
    try {
      await _dio.put<dynamic>(
        ApiConstants.orgRolePermissions(roleKey),
        data: <String, dynamic>{'permissions': permissions},
      );
    } on DioException catch (e) {
      throw AppException.fromDioException(e);
    }
  }
}

final portalRepositoryProvider = Provider<PortalRepository>(
  (Ref ref) => PortalRepository(ref.watch(dioClientProvider)),
);
