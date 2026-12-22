import '../../attendance/domain/attendance_models.dart';
import '../../leave/domain/leave_models.dart';

class TeamAttendanceMemberRow {
  const TeamAttendanceMemberRow({
    required this.employeeId,
    required this.name,
    required this.department,
    required this.status,
    this.checkIn,
    this.checkOut,
    this.totalHours,
    this.locationLabel,
  });

  final String employeeId;
  final String name;
  final String department;
  final String status;
  final String? checkIn;
  final String? checkOut;
  final String? totalHours;
  final String? locationLabel;

  bool get isCheckedIn {
    final s = status.toLowerCase();
    return (checkIn != null && checkIn!.isNotEmpty && checkIn != '—') ||
        s == 'present' ||
        s == 'checked_in' ||
        s == 'late';
  }

  factory TeamAttendanceMemberRow.fromJson(Map<String, dynamic> json) {
    return TeamAttendanceMemberRow(
      employeeId: (json['employeeId'] ?? '').toString(),
      name: (json['employeeName'] ?? json['name'] ?? 'Employee').toString(),
      department: (json['department'] ?? '').toString(),
      status: (json['status'] ?? 'pending').toString(),
      checkIn: json['checkIn']?.toString(),
      checkOut: json['checkOut']?.toString(),
      totalHours: json['totalHours']?.toString(),
      locationLabel:
          (json['locationName'] ?? json['campus'] ?? json['checkInLocation'])
              ?.toString(),
    );
  }
}

class TeamDailyReportSubmission {
  const TeamDailyReportSubmission({
    required this.id,
    required this.employeeId,
    required this.employeeName,
    required this.department,
    required this.reportDate,
    required this.summary,
    required this.status,
    this.reportNumber,
    this.challenges,
  });

  final String id;
  final String employeeId;
  final String employeeName;
  final String department;
  final String reportDate;
  final String summary;
  final String status;
  final String? reportNumber;
  final String? challenges;

  factory TeamDailyReportSubmission.fromJson(Map<String, dynamic> json) {
    return TeamDailyReportSubmission(
      id: (json['id'] ?? json['_id'] ?? '').toString(),
      employeeId: (json['employeeId'] ?? '').toString(),
      employeeName:
          (json['employeeName'] ?? json['name'] ?? 'Employee').toString(),
      department: (json['department'] ?? '').toString(),
      reportDate: (json['reportDate'] ?? json['date'] ?? '').toString(),
      summary: (json['summary'] ?? json['workSummary'] ?? '').toString(),
      status: (json['status'] ?? 'submitted').toString(),
      reportNumber: json['reportNumber']?.toString(),
      challenges: json['challenges']?.toString(),
    );
  }
}

class ManagerTeamSnapshot {
  final List<TeamAttendanceMemberRow> roster;
  final List<LeaveRequestItem> pendingLeaves;
  final List<AttendanceRegularisationItem> pendingRegularisations;
  final List<TeamDailyReportSubmission> teamReports;
  final int teamMembersCount;
  final int checkedInCount;
  final int onLeaveCount;

  const ManagerTeamSnapshot({
    this.roster = const <TeamAttendanceMemberRow>[],
    this.pendingLeaves = const <LeaveRequestItem>[],
    this.pendingRegularisations = const <AttendanceRegularisationItem>[],
    this.teamReports = const <TeamDailyReportSubmission>[],
    this.teamMembersCount = 0,
    this.checkedInCount = 0,
    this.onLeaveCount = 0,
  });

  int get totalPendingApprovals =>
      pendingLeaves.length + pendingRegularisations.length;
}

class OnboardingQueueEmployee {
  const OnboardingQueueEmployee({
    required this.id,
    required this.employeeId,
    required this.name,
    required this.department,
    required this.designation,
    required this.onboardingStatus,
    required this.documentsCount,
    this.email,
  });

  final String id;
  final String employeeId;
  final String name;
  final String department;
  final String designation;
  final String onboardingStatus;
  final int documentsCount;
  final String? email;

  factory OnboardingQueueEmployee.fromJson(Map<String, dynamic> json) {
    final docs = json['onboardingDocs'];
    int docCount = 0;
    if (docs is Map<String, dynamic>) {
      docCount = docs.values.where((dynamic v) => v is Map).length;
    } else if (json['documentsSubmittedCount'] is num) {
      docCount = (json['documentsSubmittedCount'] as num).toInt();
    }
    return OnboardingQueueEmployee(
      id: (json['id'] ?? json['_id'] ?? json['employeeId'] ?? '').toString(),
      employeeId: (json['employeeId'] ?? '').toString(),
      name: (json['displayName'] ?? json['name'] ?? 'Employee').toString(),
      department: (json['department'] ?? '').toString(),
      designation: (json['designation'] ?? '').toString(),
      onboardingStatus: (json['onboardingStatus'] ?? 'submitted').toString(),
      documentsCount: docCount,
      email: json['email']?.toString(),
    );
  }
}

class WorkspaceExpenseItem {
  const WorkspaceExpenseItem({
    required this.id,
    required this.employeeName,
    required this.employeeId,
    required this.category,
    required this.amount,
    required this.merchant,
    required this.date,
    required this.status,
    this.comments,
  });

  final String id;
  final String employeeName;
  final String employeeId;
  final String category;
  final num amount;
  final String merchant;
  final String date;
  final String status;
  final String? comments;

  factory WorkspaceExpenseItem.fromJson(Map<String, dynamic> json) {
    return WorkspaceExpenseItem(
      id: (json['id'] ?? json['_id'] ?? '').toString(),
      employeeName: (json['employeeName'] ?? 'Employee').toString(),
      employeeId: (json['employeeId'] ?? '').toString(),
      category: (json['category'] ?? 'Travel').toString(),
      amount: json['amount'] is num
          ? json['amount'] as num
          : num.tryParse(json['amount']?.toString() ?? '0') ?? 0,
      merchant: (json['merchant'] ?? '').toString(),
      date: (json['date'] ?? '').toString(),
      status: (json['status'] ?? 'pending').toString(),
      comments: json['comments']?.toString(),
    );
  }
}

class WorkspaceRequisitionItem {
  const WorkspaceRequisitionItem({
    required this.id,
    required this.title,
    required this.department,
    required this.location,
    required this.openings,
    required this.status,
  });

  final String id;
  final String title;
  final String department;
  final String location;
  final int openings;
  final String status;

  factory WorkspaceRequisitionItem.fromJson(Map<String, dynamic> json) {
    return WorkspaceRequisitionItem(
      id: (json['id'] ?? json['_id'] ?? '').toString(),
      title: (json['title'] ?? 'Open Role').toString(),
      department: (json['department'] ?? 'General').toString(),
      location: (json['location'] ?? 'Ignite Campus').toString(),
      openings: json['openings'] is num ? (json['openings'] as num).toInt() : 1,
      status: (json['status'] ?? 'open').toString(),
    );
  }
}

class WorkspaceCourseItem {
  const WorkspaceCourseItem({
    required this.id,
    required this.title,
    required this.category,
    required this.duration,
    this.url,
  });

  final String id;
  final String title;
  final String category;
  final String duration;
  final String? url;

  factory WorkspaceCourseItem.fromJson(Map<String, dynamic> json) {
    return WorkspaceCourseItem(
      id: (json['id'] ?? json['_id'] ?? '').toString(),
      title: (json['title'] ?? 'Course').toString(),
      category: (json['category'] ?? 'Compliance').toString(),
      duration: (json['duration'] ?? '30 min').toString(),
      url: json['url']?.toString(),
    );
  }
}

class HrOperationsSnapshot {
  const HrOperationsSnapshot({
    this.totalEmployees = 0,
    this.presentToday = 0,
    this.absentToday = 0,
    this.onLeaveToday = 0,
    this.onboardingQueue = const <OnboardingQueueEmployee>[],
    this.pendingHrLeaves = const <LeaveRequestItem>[],
    this.expenses = const <WorkspaceExpenseItem>[],
    this.requisitions = const <WorkspaceRequisitionItem>[],
    this.payrollRecordsCount = 0,
    this.payrollTotalNet = 0,
    this.payrollMonthLabel = '',
  });

  final int totalEmployees;
  final int presentToday;
  final int absentToday;
  final int onLeaveToday;
  final List<OnboardingQueueEmployee> onboardingQueue;
  final List<LeaveRequestItem> pendingHrLeaves;
  final List<WorkspaceExpenseItem> expenses;
  final List<WorkspaceRequisitionItem> requisitions;
  final int payrollRecordsCount;
  final num payrollTotalNet;
  final String payrollMonthLabel;
}

class RbacRoleDefinition {
  const RbacRoleDefinition({
    required this.roleKey,
    required this.name,
    required this.description,
    required this.scope,
    required this.permissions,
  });

  final String roleKey;
  final String name;
  final String description;
  final String scope;
  final List<String> permissions;

  RbacRoleDefinition copyWith({List<String>? permissions}) {
    return RbacRoleDefinition(
      roleKey: roleKey,
      name: name,
      description: description,
      scope: scope,
      permissions: permissions ?? this.permissions,
    );
  }

  factory RbacRoleDefinition.fromJson(Map<String, dynamic> json) {
    final rawPerms = json['permissions'] as List<dynamic>? ?? const <dynamic>[];
    return RbacRoleDefinition(
      roleKey:
          (json['roleKey'] ?? json['roleId'] ?? 'employee').toString().toLowerCase(),
      name: (json['name'] ?? json['roleKey'] ?? 'Role').toString(),
      description: (json['description'] ?? '').toString(),
      scope: (json['scope'] ?? 'self').toString(),
      permissions: rawPerms.map((dynamic e) => e.toString()).toList(),
    );
  }
}

class RbacPermissionItem {
  const RbacPermissionItem({
    required this.key,
    required this.moduleName,
    required this.actionName,
    required this.label,
  });

  final String key;
  final String moduleName;
  final String actionName;
  final String label;

  factory RbacPermissionItem.fromJson(Map<String, dynamic> json) {
    final k = (json['key'] ?? json['permissionKey'] ?? '').toString();
    return RbacPermissionItem(
      key: k,
      moduleName: (json['moduleName'] ?? 'General').toString(),
      actionName: (json['actionName'] ?? 'view').toString(),
      label: (json['label'] ?? json['description'] ?? k).toString(),
    );
  }
}

class AuditLogItem {
  const AuditLogItem({
    required this.id,
    required this.timestamp,
    required this.actorName,
    required this.actorRole,
    required this.action,
    required this.details,
    required this.ip,
    required this.actionCategory,
  });

  final String id;
  final String timestamp;
  final String actorName;
  final String actorRole;
  final String action;
  final String details;
  final String ip;
  final String actionCategory;

  factory AuditLogItem.fromJson(Map<String, dynamic> json) {
    return AuditLogItem(
      id: (json['id'] ?? json['_id'] ?? '').toString(),
      timestamp: (json['timestamp'] ?? '').toString(),
      actorName: (json['actorName'] ?? json['actor'] ?? 'System').toString(),
      actorRole: (json['actorRole'] ?? 'SYSTEM').toString(),
      action: (json['action'] ?? 'ACTION').toString(),
      details: (json['details'] ?? '').toString(),
      ip: (json['ip'] ?? '').toString(),
      actionCategory: (json['actionCategory'] ?? 'general').toString(),
    );
  }
}

class AdminRbacSnapshot {
  const AdminRbacSnapshot({
    this.isSystemHealthy = true,
    this.databaseStatus = 'connected',
    this.dbPingMs = 1,
    this.uptimeSec = 0,
    this.departmentCount = 0,
    this.campusCount = 0,
    this.teamCount = 0,
    this.mismatchCount = 0,
    this.roles = const <RbacRoleDefinition>[],
    this.permissions = const <RbacPermissionItem>[],
    this.auditLogs = const <AuditLogItem>[],
  });

  final bool isSystemHealthy;
  final String databaseStatus;
  final int dbPingMs;
  final int uptimeSec;
  final int departmentCount;
  final int campusCount;
  final int teamCount;
  final int mismatchCount;
  final List<RbacRoleDefinition> roles;
  final List<RbacPermissionItem> permissions;
  final List<AuditLogItem> auditLogs;
}
