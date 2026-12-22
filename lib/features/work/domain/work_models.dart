class WorkTaskSubtask {
  const WorkTaskSubtask({
    required this.id,
    required this.title,
    required this.completed,
  });

  final String id;
  final String title;
  final bool completed;

  factory WorkTaskSubtask.fromJson(Map<String, dynamic> json) {
    return WorkTaskSubtask(
      id: (json['id'] ?? json['_id'] ?? '').toString(),
      title: (json['title'] ?? '').toString(),
      completed: json['completed'] == true,
    );
  }
}

class WorkTaskItem {
  const WorkTaskItem({
    required this.id,
    required this.taskCode,
    required this.title,
    required this.description,
    required this.department,
    required this.priority,
    required this.status,
    required this.progress,
    required this.dueDate,
    this.assigneeName,
    this.assignedByName,
    this.reviewRequired = false,
    this.accepted = true,
    this.subtasks = const <WorkTaskSubtask>[],
  });

  final String id;
  final String taskCode;
  final String title;
  final String description;
  final String department;
  final String priority;
  final String status;
  final num progress;
  final String dueDate;
  final String? assigneeName;
  final String? assignedByName;
  final bool reviewRequired;
  final bool accepted;
  final List<WorkTaskSubtask> subtasks;

  factory WorkTaskItem.fromJson(Map<String, dynamic> json) {
    final assignedBy = json['assignedBy'] as Map<String, dynamic>?;
    final assignees = json['assignees'] as List<dynamic>? ?? const <dynamic>[];
    var isAccepted = true;
    if (assignees.isNotEmpty && assignees.first is Map<String, dynamic>) {
      isAccepted = (assignees.first as Map<String, dynamic>)['accepted'] != false;
    }
    final rawSub = json['subtasks'] as List<dynamic>? ?? const <dynamic>[];
    return WorkTaskItem(
      id: (json['id'] ?? json['_id'] ?? '').toString(),
      taskCode: (json['taskCode'] ?? '').toString(),
      title: (json['title'] ?? 'Task').toString(),
      description: (json['description'] ?? '').toString(),
      department: (json['department'] ?? 'General').toString(),
      priority: (json['priority'] ?? 'Medium').toString(),
      status: (json['status'] ?? 'todo').toString(),
      progress: json['progress'] is num ? json['progress'] as num : 0,
      dueDate: (json['dueDate'] ?? '').toString(),
      assigneeName: json['assigneeName']?.toString(),
      assignedByName: assignedBy?['name']?.toString(),
      reviewRequired: json['reviewRequired'] == true,
      accepted: isAccepted,
      subtasks: rawSub
          .whereType<Map<String, dynamic>>()
          .map(WorkTaskSubtask.fromJson)
          .toList(),
    );
  }
}

class WorkTaskComment {
  const WorkTaskComment({
    required this.authorName,
    required this.authorRole,
    required this.body,
    this.createdAt,
  });

  final String authorName;
  final String authorRole;
  final String body;
  final DateTime? createdAt;

  factory WorkTaskComment.fromJson(Map<String, dynamic> json) {
    return WorkTaskComment(
      authorName: (json['authorName'] ?? 'User').toString(),
      authorRole: (json['authorRole'] ?? '').toString(),
      body: (json['body'] ?? '').toString(),
      createdAt: json['createdAt'] != null
          ? DateTime.tryParse(json['createdAt'].toString())
          : null,
    );
  }
}

class WorkTaskDetail {
  const WorkTaskDetail({
    required this.task,
    required this.comments,
    required this.canManage,
    required this.canApprove,
    required this.isAssignee,
  });

  final WorkTaskItem task;
  final List<WorkTaskComment> comments;
  final bool canManage;
  final bool canApprove;
  final bool isAssignee;

  factory WorkTaskDetail.fromJson(Map<String, dynamic> json) {
    final perms = json['permissions'] as Map<String, dynamic>? ??
        const <String, dynamic>{};
    final rawComments =
        json['comments'] as List<dynamic>? ?? const <dynamic>[];
    return WorkTaskDetail(
      task: WorkTaskItem.fromJson(
        json['task'] as Map<String, dynamic>? ?? const <String, dynamic>{},
      ),
      comments: rawComments
          .whereType<Map<String, dynamic>>()
          .map(WorkTaskComment.fromJson)
          .toList(),
      canManage: perms['canManage'] == true,
      canApprove: perms['canApprove'] == true,
      isAssignee: perms['isAssignee'] == true,
    );
  }
}

class DailyWorkReportItem {
  const DailyWorkReportItem({
    required this.id,
    required this.reportNumber,
    required this.reportDate,
    required this.department,
    required this.status,
    required this.summary,
    required this.challenges,
    required this.remarks,
    this.metrics = const <String, dynamic>{},
  });

  final String id;
  final String reportNumber;
  final String reportDate;
  final String department;
  final String status;
  final String summary;
  final String challenges;
  final String remarks;
  final Map<String, dynamic> metrics;

  factory DailyWorkReportItem.fromJson(Map<String, dynamic> json) {
    final dm = json['departmentMetrics'] as Map<String, dynamic>? ??
        const <String, dynamic>{};
    final dept = (json['department'] ?? 'General').toString();
    final deptKey = dept.toLowerCase();
    final scoped = dm[deptKey] as Map<String, dynamic>? ??
        json['metrics'] as Map<String, dynamic>? ??
        const <String, dynamic>{};

    return DailyWorkReportItem(
      id: (json['id'] ?? json['_id'] ?? '').toString(),
      reportNumber: (json['reportNumber'] ?? '').toString(),
      reportDate: (json['reportDate'] ?? '').toString(),
      department: dept,
      status: (json['status'] ?? 'Draft').toString(),
      summary: (json['summary'] ?? '').toString(),
      challenges: (json['challenges'] ?? '').toString(),
      remarks: (json['remarks'] ?? '').toString(),
      metrics: scoped,
    );
  }
}

class WorkHubSnapshot {
  const WorkHubSnapshot({
    this.myTasks = const <WorkTaskItem>[],
    this.teamTasks = const <WorkTaskItem>[],
    this.myReports = const <DailyWorkReportItem>[],
    this.weeklyCoverageRate = 0,
    this.weeklySubmittedCount = 0,
    this.canManageWork = false,
  });

  final List<WorkTaskItem> myTasks;
  final List<WorkTaskItem> teamTasks;
  final List<DailyWorkReportItem> myReports;
  final num weeklyCoverageRate;
  final int weeklySubmittedCount;
  final bool canManageWork;
}

class DepartmentProductivityRow {
  const DepartmentProductivityRow({
    required this.department,
    required this.total,
    required this.completed,
    required this.overdue,
    required this.inProgress,
    required this.completionRate,
  });

  final String department;
  final int total;
  final int completed;
  final int overdue;
  final int inProgress;
  final int completionRate;

  factory DepartmentProductivityRow.fromJson(Map<String, dynamic> json) {
    int asInt(dynamic v) =>
        v is num ? v.toInt() : (int.tryParse(v?.toString() ?? '0') ?? 0);
    return DepartmentProductivityRow(
      department: (json['department'] ?? 'General').toString(),
      total: asInt(json['total']),
      completed: asInt(json['completed']),
      overdue: asInt(json['overdue']),
      inProgress: asInt(json['inProgress']),
      completionRate: asInt(json['completionRate']),
    );
  }
}

class EmployeeLeaderboardRow {
  const EmployeeLeaderboardRow({
    required this.employeeId,
    required this.name,
    required this.department,
    required this.total,
    required this.completed,
    required this.active,
    required this.overdue,
    required this.completionRate,
  });

  final String employeeId;
  final String name;
  final String department;
  final int total;
  final int completed;
  final int active;
  final int overdue;
  final int completionRate;

  factory EmployeeLeaderboardRow.fromJson(Map<String, dynamic> json) {
    int asInt(dynamic v) =>
        v is num ? v.toInt() : (int.tryParse(v?.toString() ?? '0') ?? 0);
    return EmployeeLeaderboardRow(
      employeeId: (json['employeeId'] ?? '').toString(),
      name: (json['name'] ?? 'Employee').toString(),
      department: (json['department'] ?? 'General').toString(),
      total: asInt(json['total']),
      completed: asInt(json['completed']),
      active: asInt(json['active']),
      overdue: asInt(json['overdue']),
      completionRate: asInt(json['completionRate']),
    );
  }
}

class WorkAnalyticsSnapshot {
  const WorkAnalyticsSnapshot({
    this.totalTasks = 0,
    this.completed = 0,
    this.inProgress = 0,
    this.underReview = 0,
    this.notStarted = 0,
    this.overdue = 0,
    this.onTimeCompletionRate = 0,
    this.departments = const <DepartmentProductivityRow>[],
    this.leaderboard = const <EmployeeLeaderboardRow>[],
  });

  final int totalTasks;
  final int completed;
  final int inProgress;
  final int underReview;
  final int notStarted;
  final int overdue;
  final int onTimeCompletionRate;
  final List<DepartmentProductivityRow> departments;
  final List<EmployeeLeaderboardRow> leaderboard;

  factory WorkAnalyticsSnapshot.fromJson(Map<String, dynamic> json) {
    final s = json['summary'] as Map<String, dynamic>? ??
        const <String, dynamic>{};
    int asInt(dynamic v) =>
        v is num ? v.toInt() : (int.tryParse(v?.toString() ?? '0') ?? 0);

    final depts =
        (json['departmentProductivity'] as List<dynamic>? ?? const <dynamic>[])
            .whereType<Map<String, dynamic>>()
            .map(DepartmentProductivityRow.fromJson)
            .toList();
    final emps =
        (json['employeeProductivity'] as List<dynamic>? ?? const <dynamic>[])
            .whereType<Map<String, dynamic>>()
            .map(EmployeeLeaderboardRow.fromJson)
            .toList()
          ..sort((EmployeeLeaderboardRow a, EmployeeLeaderboardRow b) {
            final byRate = b.completionRate.compareTo(a.completionRate);
            return byRate != 0 ? byRate : b.completed.compareTo(a.completed);
          });

    return WorkAnalyticsSnapshot(
      totalTasks: asInt(s['totalTasks']),
      completed: asInt(s['completed']),
      inProgress: asInt(s['inProgress']),
      underReview: asInt(s['underReview']),
      notStarted: asInt(s['notStarted']),
      overdue: asInt(s['overdue']),
      onTimeCompletionRate: asInt(s['onTimeCompletionRate']),
      departments: depts,
      leaderboard: emps,
    );
  }
}

class HierarchyAssigneeOption {
  const HierarchyAssigneeOption({
    required this.employeeId,
    required this.name,
    required this.department,
    this.role = '',
  });

  final String employeeId;
  final String name;
  final String department;
  final String role;

  factory HierarchyAssigneeOption.fromJson(Map<String, dynamic> json) {
    return HierarchyAssigneeOption(
      employeeId: (json['employeeId'] ?? '').toString(),
      name: (json['name'] ?? json['displayName'] ?? 'Team Member').toString(),
      department: (json['department'] ?? 'General').toString(),
      role: (json['role'] ?? json['designation'] ?? '').toString(),
    );
  }
}

class HierarchyTeamOption {
  const HierarchyTeamOption({
    required this.id,
    required this.name,
    required this.department,
  });

  final String id;
  final String name;
  final String department;

  factory HierarchyTeamOption.fromJson(Map<String, dynamic> json) {
    return HierarchyTeamOption(
      id: (json['teamId'] ?? json['_id'] ?? json['id'] ?? '').toString(),
      name: (json['name'] ?? 'Team').toString(),
      department: (json['department'] ?? 'General').toString(),
    );
  }
}

class TaskHierarchyContextData {
  const TaskHierarchyContextData({
    this.canAssignTasks = false,
    this.selfDepartment = 'General',
    this.delegationRuleLabel = '',
    this.managers = const <HierarchyAssigneeOption>[],
    this.employees = const <HierarchyAssigneeOption>[],
    this.teams = const <HierarchyTeamOption>[],
  });

  final bool canAssignTasks;
  final String selfDepartment;
  final String delegationRuleLabel;
  final List<HierarchyAssigneeOption> managers;
  final List<HierarchyAssigneeOption> employees;
  final List<HierarchyTeamOption> teams;

  List<String> get availableDepartments {
    final set = <String>{
      if (selfDepartment.isNotEmpty) selfDepartment,
      for (final m in managers)
        if (m.department.isNotEmpty) m.department,
      for (final e in employees)
        if (e.department.isNotEmpty) e.department,
    };
    return set.toList()..sort();
  }

  factory TaskHierarchyContextData.fromJson(Map<String, dynamic> json) {
    final mgrs =
        (json['managerOptions'] as List<dynamic>? ?? const <dynamic>[])
            .whereType<Map<String, dynamic>>()
            .map(HierarchyAssigneeOption.fromJson)
            .toList();
    final emps =
        (json['assignableEmployees'] as List<dynamic>? ?? const <dynamic>[])
            .whereType<Map<String, dynamic>>()
            .map(HierarchyAssigneeOption.fromJson)
            .toList();
    final tms =
        (json['assignableTeams'] as List<dynamic>? ?? const <dynamic>[])
            .whereType<Map<String, dynamic>>()
            .map(HierarchyTeamOption.fromJson)
            .toList();

    return TaskHierarchyContextData(
      canAssignTasks: json['canAssignTasks'] == true,
      selfDepartment: (json['selfDepartment'] ?? 'General').toString(),
      delegationRuleLabel: (json['delegationRuleLabel'] ?? '').toString(),
      managers: mgrs,
      employees: emps,
      teams: tms,
    );
  }
}
