import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/api_constants.dart';
import '../../../core/network/api_response.dart';
import '../../../core/network/dio_client.dart';
import '../../../shared/models/attendance_summary.dart';
import '../../announcements/presentation/announcements_screen.dart';
import '../../leave/domain/leave_models.dart';
import '../../work/domain/work_models.dart';
import '../domain/home_snapshot.dart';

class HomeRepository {
  const HomeRepository(this._dio);

  final Dio _dio;

  Future<HomeSnapshot> fetchHomeSnapshot({required bool canApproveTeam}) async {
    HomeSnapshot base;
    try {
      final response = await _dio.get<dynamic>(ApiConstants.mobileDashboard);
      final map = ApiResponseParser.extractDataMap(response.data);
      base = HomeSnapshot.fromDashboardJson(map);
    } on DioException {
      base = await _assembleFallbackSnapshot(canApproveTeam: canApproveTeam);
    }

    final extraFutures = await Future.wait<dynamic>(<Future<dynamic>>[
      _dio
          .get<dynamic>(ApiConstants.tasksMyTasks)
          .then((Response<dynamic> r) {
            final d = ApiResponseParser.extractDataMap(r.data);
            return (d['items'] as List<dynamic>? ?? const <dynamic>[])
                .whereType<Map<String, dynamic>>()
                .map(WorkTaskItem.fromJson)
                .where((WorkTaskItem t) => t.status != 'completed')
                .toList();
          })
          .catchError((_) => const <WorkTaskItem>[]),
      canApproveTeam
          ? _dio
              .get<dynamic>(ApiConstants.leaveTeam)
              .then(
                (Response<dynamic> r) => ApiResponseParser.extractDataList(r.data)
                    .map(LeaveRequestItem.fromJson)
                    .where((LeaveRequestItem l) => l.isPending)
                    .toList(),
              )
              .catchError((_) => const <LeaveRequestItem>[])
          : Future<List<LeaveRequestItem>>.value(const <LeaveRequestItem>[]),
    ]);

    return base.copyWith(
      focusTasks: extraFutures[0] as List<WorkTaskItem>,
      teamPendingLeaves: extraFutures[1] as List<LeaveRequestItem>,
    );
  }

  Future<HomeSnapshot> _assembleFallbackSnapshot({
    required bool canApproveTeam,
  }) async {
    final now = DateTime.now();
    final todayIso =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';

    AttendanceSummary? todayAttendance;
    var balances = const <HomeLeaveBalanceMini>[];
    var pendingLeaves = 0;
    var unreadNotifs = 0;
    var openTasks = 0;
    HomeWorkReportMini? todayReport;
    var holidays = const <HomeHolidayMini>[];
    var announcements = const <AnnouncementItem>[];

    await Future.wait<void>(<Future<void>>[
      _dio.get<dynamic>(ApiConstants.attendanceToday).then((Response<dynamic> r) {
        final d = ApiResponseParser.extractNullableDataMap(r.data);
        if (d != null) todayAttendance = AttendanceSummary.fromJson(d);
      }).catchError((_) {}),
      _dio
          .get<dynamic>(
            ApiConstants.leaveBalances,
            queryParameters: const <String, dynamic>{'scope': 'self'},
          )
          .then((Response<dynamic> r) {
        balances = ApiResponseParser.extractDataList(r.data)
            .map(HomeLeaveBalanceMini.fromJson)
            .toList();
      }).catchError((_) {}),
      _dio.get<dynamic>(ApiConstants.leaveSelf).then((Response<dynamic> r) {
        final list = ApiResponseParser.extractDataList(r.data);
        pendingLeaves = list
            .where((Map<String, dynamic> e) =>
                (e['status'] ?? '').toString().startsWith('pending'))
            .length;
      }).catchError((_) {}),
      _dio
          .get<dynamic>(
            ApiConstants.notifications,
            queryParameters: const <String, dynamic>{
              'unreadOnly': 'true',
              'limit': 5,
            },
          )
          .then((Response<dynamic> r) {
        final body = r.data;
        if (body is Map<String, dynamic> && body['meta'] is Map<String, dynamic>) {
          final meta = body['meta'] as Map<String, dynamic>;
          if (meta['unreadCount'] is num) {
            unreadNotifs = (meta['unreadCount'] as num).toInt();
            return;
          }
        }
        unreadNotifs = ApiResponseParser.extractDataList(r.data).length;
      }).catchError((_) {}),
      _dio.get<dynamic>(ApiConstants.tasksMyTasks).then((Response<dynamic> r) {
        final data = ApiResponseParser.extractDataMap(r.data);
        final items = data['items'] as List<dynamic>? ?? const <dynamic>[];
        openTasks = items
            .whereType<Map<String, dynamic>>()
            .where((Map<String, dynamic> t) =>
                (t['status'] ?? '') != 'completed')
            .length;
      }).catchError((_) {}),
      _dio
          .get<dynamic>(
            ApiConstants.workReportsMyDaily,
            queryParameters: <String, dynamic>{'date': todayIso},
          )
          .then((Response<dynamic> r) {
        final data = ApiResponseParser.extractDataMap(r.data);
        final reports = data['reports'] as List<dynamic>? ?? const <dynamic>[];
        if (reports.isNotEmpty && reports.first is Map<String, dynamic>) {
          todayReport =
              HomeWorkReportMini.fromJson(reports.first as Map<String, dynamic>);
        }
      }).catchError((_) {}),
      _dio.get<dynamic>(ApiConstants.calendarWidgets).then((Response<dynamic> r) {
        final data = ApiResponseParser.extractDataMap(r.data);
        final list =
            data['upcomingHolidays'] as List<dynamic>? ?? const <dynamic>[];
        holidays = list
            .whereType<Map<String, dynamic>>()
            .take(3)
            .map(HomeHolidayMini.fromJson)
            .toList();
      }).catchError((_) {}),
      _dio
          .get<dynamic>(ApiConstants.workspaceAnnouncements)
          .then((Response<dynamic> r) {
        announcements = ApiResponseParser.extractDataList(r.data)
            .take(3)
            .map(AnnouncementItem.fromJson)
            .toList();
      }).catchError((_) {}),
    ]);

    return HomeSnapshot(
      todayStr: todayIso,
      todayAttendance: todayAttendance,
      leaveBalances: balances,
      pendingLeavesCount: pendingLeaves,
      unreadNotificationsCount: unreadNotifs,
      openTasksCount: openTasks,
      todayWorkReport: todayReport,
      upcomingHolidays: holidays,
      recentAnnouncements: announcements,
      canApproveTeam: canApproveTeam,
      loadedAt: DateTime.now(),
    );
  }
}

final homeRepositoryProvider = Provider<HomeRepository>((Ref ref) {
  return HomeRepository(ref.watch(dioClientProvider));
});
