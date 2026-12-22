import '../../../shared/models/attendance_summary.dart';
import '../../announcements/presentation/announcements_screen.dart';
import '../../leave/domain/leave_models.dart';
import '../../work/domain/work_models.dart';

class HomeLeaveBalanceMini {
  const HomeLeaveBalanceMini({
    required this.leaveType,
    required this.allowance,
    required this.used,
    required this.reserved,
  });

  final String leaveType;
  final num allowance;
  final num used;
  final num reserved;

  num get available => (allowance - used - reserved).clamp(0, 999);

  factory HomeLeaveBalanceMini.fromJson(Map<String, dynamic> json) {
    return HomeLeaveBalanceMini(
      leaveType: (json['leaveType'] ?? 'leave').toString(),
      allowance: json['allowance'] is num ? json['allowance'] as num : 0,
      used: json['used'] is num ? json['used'] as num : 0,
      reserved: json['reserved'] is num ? json['reserved'] as num : 0,
    );
  }
}

class HomeHolidayMini {
  const HomeHolidayMini({
    required this.name,
    required this.date,
    required this.category,
    this.isPaid = true,
  });

  final String name;
  final String date;
  final String category;
  final bool isPaid;

  factory HomeHolidayMini.fromJson(Map<String, dynamic> json) {
    return HomeHolidayMini(
      name: (json['name'] ?? json['title'] ?? 'Holiday').toString(),
      date: (json['date'] ?? '').toString(),
      category: (json['category'] ?? json['type'] ?? 'Public Holiday').toString(),
      isPaid: json['isPaid'] != false,
    );
  }
}

class HomeWorkReportMini {
  const HomeWorkReportMini({
    required this.status,
    required this.reportDate,
    this.reportNumber,
    this.summary,
  });

  final String status;
  final String reportDate;
  final String? reportNumber;
  final String? summary;

  factory HomeWorkReportMini.fromJson(Map<String, dynamic> json) {
    return HomeWorkReportMini(
      status: (json['status'] ?? 'Draft').toString(),
      reportDate: (json['reportDate'] ?? '').toString(),
      reportNumber: json['reportNumber']?.toString(),
      summary: json['summary']?.toString(),
    );
  }
}

class HomeSnapshot {
  const HomeSnapshot({
    this.todayStr = '',
    this.todayAttendance,
    this.leaveBalances = const <HomeLeaveBalanceMini>[],
    this.pendingLeavesCount = 0,
    this.unreadNotificationsCount = 0,
    this.openTasksCount = 0,
    this.overdueTasksCount = 0,
    this.todayWorkReport,
    this.upcomingHolidays = const <HomeHolidayMini>[],
    this.recentAnnouncements = const <AnnouncementItem>[],
    this.focusTasks = const <WorkTaskItem>[],
    this.teamPendingLeaves = const <LeaveRequestItem>[],
    this.pendingRegularisationsCount = 0,
    this.canApproveTeam = false,
    this.loadedAt,
  });

  final String todayStr;
  final AttendanceSummary? todayAttendance;
  final List<HomeLeaveBalanceMini> leaveBalances;
  final int pendingLeavesCount;
  final int unreadNotificationsCount;
  final int openTasksCount;
  final int overdueTasksCount;
  final HomeWorkReportMini? todayWorkReport;
  final List<HomeHolidayMini> upcomingHolidays;
  final List<AnnouncementItem> recentAnnouncements;
  final List<WorkTaskItem> focusTasks;
  final List<LeaveRequestItem> teamPendingLeaves;
  final int pendingRegularisationsCount;
  final bool canApproveTeam;
  final DateTime? loadedAt;

  HomeSnapshot copyWith({
    List<WorkTaskItem>? focusTasks,
    List<LeaveRequestItem>? teamPendingLeaves,
  }) {
    return HomeSnapshot(
      todayStr: todayStr,
      todayAttendance: todayAttendance,
      leaveBalances: leaveBalances,
      pendingLeavesCount: pendingLeavesCount,
      unreadNotificationsCount: unreadNotificationsCount,
      openTasksCount: openTasksCount,
      overdueTasksCount: overdueTasksCount,
      todayWorkReport: todayWorkReport,
      upcomingHolidays: upcomingHolidays,
      recentAnnouncements: recentAnnouncements,
      focusTasks: focusTasks ?? this.focusTasks,
      teamPendingLeaves: teamPendingLeaves ?? this.teamPendingLeaves,
      pendingRegularisationsCount: pendingRegularisationsCount,
      canApproveTeam: canApproveTeam,
      loadedAt: loadedAt,
    );
  }

  num get totalAvailableLeave {
    num sum = 0;
    for (final b in leaveBalances) {
      if (b.leaveType != 'lop') sum += b.available;
    }
    return sum;
  }

  factory HomeSnapshot.fromDashboardJson(Map<String, dynamic> json) {
    final attRaw = json['todayAttendance'];
    final balRaw = json['leaveBalances'] as List<dynamic>? ?? const <dynamic>[];
    final holRaw = json['upcomingHolidays'] as List<dynamic>? ?? const <dynamic>[];
    final annRaw = json['recentAnnouncements'] as List<dynamic>? ?? const <dynamic>[];
    final wrRaw = json['todayWorkReport'];

    return HomeSnapshot(
      todayStr: (json['todayStr'] ?? '').toString(),
      todayAttendance: attRaw is Map<String, dynamic>
          ? AttendanceSummary.fromJson(attRaw)
          : null,
      leaveBalances: balRaw
          .whereType<Map<String, dynamic>>()
          .map(HomeLeaveBalanceMini.fromJson)
          .toList(),
      pendingLeavesCount: json['pendingLeavesCount'] is num
          ? (json['pendingLeavesCount'] as num).toInt()
          : 0,
      unreadNotificationsCount: json['unreadNotificationsCount'] is num
          ? (json['unreadNotificationsCount'] as num).toInt()
          : 0,
      openTasksCount: json['openTasksCount'] is num
          ? (json['openTasksCount'] as num).toInt()
          : 0,
      overdueTasksCount: json['overdueTasksCount'] is num
          ? (json['overdueTasksCount'] as num).toInt()
          : 0,
      todayWorkReport: wrRaw is Map<String, dynamic>
          ? HomeWorkReportMini.fromJson(wrRaw)
          : null,
      upcomingHolidays: holRaw
          .whereType<Map<String, dynamic>>()
          .map(HomeHolidayMini.fromJson)
          .toList(),
      recentAnnouncements: annRaw
          .whereType<Map<String, dynamic>>()
          .map(AnnouncementItem.fromJson)
          .toList(),
      pendingRegularisationsCount: json['pendingRegularisationsCount'] is num
          ? (json['pendingRegularisationsCount'] as num).toInt()
          : 0,
      canApproveTeam: json['canApproveTeam'] == true,
      loadedAt: DateTime.now(),
    );
  }
}
