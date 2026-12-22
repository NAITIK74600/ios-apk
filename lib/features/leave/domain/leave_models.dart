class LeaveBalanceItem {
  const LeaveBalanceItem({
    required this.leaveType,
    required this.allowance,
    required this.used,
    required this.reserved,
    this.month,
  });

  final String leaveType;
  final num allowance;
  final num used;
  final num reserved;
  final String? month;

  num get available => (allowance - used - reserved).clamp(0, 999);

  String get displayName => switch (leaveType.toLowerCase()) {
        'casual' => 'Casual Leave',
        'sick' => 'Sick Leave',
        'earned' => 'Earned Leave',
        'comp_off' => 'Comp Off',
        'maternity' => 'Maternity Leave',
        'lop' => 'Loss of Pay',
        _ => leaveType.replaceAll('_', ' ').toUpperCase(),
      };

  factory LeaveBalanceItem.fromJson(Map<String, dynamic> json) {
    return LeaveBalanceItem(
      leaveType: (json['leaveType'] ?? 'casual').toString(),
      allowance: json['allowance'] is num ? json['allowance'] as num : 0,
      used: json['used'] is num ? json['used'] as num : 0,
      reserved: json['reserved'] is num ? json['reserved'] as num : 0,
      month: json['month']?.toString(),
    );
  }
}

class LeaveCommentItem {
  const LeaveCommentItem({
    required this.actorRole,
    required this.body,
    this.createdAt,
  });

  final String actorRole;
  final String body;
  final DateTime? createdAt;

  factory LeaveCommentItem.fromJson(Map<String, dynamic> json) {
    return LeaveCommentItem(
      actorRole: (json['actorRole'] ?? 'user').toString(),
      body: (json['body'] ?? '').toString(),
      createdAt: json['createdAt'] != null
          ? DateTime.tryParse(json['createdAt'].toString())
          : null,
    );
  }
}

class LeaveRequestItem {
  const LeaveRequestItem({
    required this.id,
    required this.leaveType,
    required this.startDate,
    required this.endDate,
    required this.units,
    required this.paidUnits,
    required this.normalLopUnits,
    required this.doubleLopUnits,
    required this.isHalfDay,
    required this.reason,
    required this.status,
    this.halfDayPeriod,
    this.decisionReason,
    this.employeeName,
    this.employeeCode,
    this.approvedByName,
    this.approvedByDesignation,
    this.comments = const <LeaveCommentItem>[],
    this.createdAt,
  });

  final String id;
  final String leaveType;
  final String startDate;
  final String endDate;
  final num units;
  final num paidUnits;
  final num normalLopUnits;
  final num doubleLopUnits;
  final bool isHalfDay;
  final String reason;
  final String status;
  final String? halfDayPeriod;
  final String? decisionReason;
  final String? employeeName;
  final String? employeeCode;
  final String? approvedByName;
  final String? approvedByDesignation;
  final List<LeaveCommentItem> comments;
  final DateTime? createdAt;

  String? get decisionStamp {
    final name = approvedByName?.trim();
    if (name == null || name.isEmpty) return null;
    final desig = approvedByDesignation?.trim();
    if (desig != null && desig.isNotEmpty) {
      return '$name ($desig)';
    }
    return name;
  }

  bool get isPending => status.startsWith('pending');
  bool get isApproved => status == 'approved';
  bool get canCancel => isPending || isApproved;
  bool get canDelete => status == 'cancelled' || status == 'rejected';

  factory LeaveRequestItem.fromJson(Map<String, dynamic> json) {
    final empRaw = json['employeeId'];
    String? empName = json['employeeName']?.toString();
    String? empCode = json['employeeCode']?.toString();
    if (empRaw is Map<String, dynamic>) {
      empName = empName ?? (empRaw['displayName'] ?? empRaw['name'])?.toString();
      empCode = empCode ?? empRaw['employeeId']?.toString();
    }

    final rawComments = json['comments'] as List<dynamic>? ?? const <dynamic>[];
    return LeaveRequestItem(
      id: (json['id'] ?? json['_id'] ?? '').toString(),
      leaveType: (json['leaveType'] ?? 'casual').toString(),
      startDate: (json['startDate'] ?? '').toString(),
      endDate: (json['endDate'] ?? '').toString(),
      units: json['units'] is num ? json['units'] as num : 1,
      paidUnits: json['paidUnits'] is num ? json['paidUnits'] as num : 0,
      normalLopUnits:
          json['normalLopUnits'] is num ? json['normalLopUnits'] as num : 0,
      doubleLopUnits:
          json['doubleLopUnits'] is num ? json['doubleLopUnits'] as num : 0,
      isHalfDay: json['isHalfDay'] == true,
      reason: (json['reason'] ?? '').toString(),
      status: (json['status'] ?? 'pending_manager').toString(),
      halfDayPeriod: json['halfDayPeriod']?.toString(),
      decisionReason: json['decisionReason']?.toString(),
      employeeName: empName,
      employeeCode: empCode,
      approvedByName: (json['approvedByName'] ??
              json['decisionByName'] ??
              json['hrApprovedBy'] ??
              json['directorApprovedBy'] ??
              json['managerApprovedBy'])
          ?.toString(),
      approvedByDesignation: (json['approvedByDesignation'] ??
              json['decisionByDesignation'] ??
              json['hrApprovedDesignation'] ??
              json['directorApprovedDesignation'] ??
              json['managerApprovedDesignation'])
          ?.toString(),
      comments: rawComments
          .whereType<Map<String, dynamic>>()
          .map(LeaveCommentItem.fromJson)
          .toList(),
      createdAt: json['createdAt'] != null
          ? DateTime.tryParse(json['createdAt'].toString())
          : null,
    );
  }
}

class LeaveEvaluationResult {
  const LeaveEvaluationResult({
    required this.workingDaysCount,
    required this.totalUnits,
    required this.paidUnits,
    required this.unpaidUnits,
    required this.isDoubleLop,
    required this.requiredWorkflow,
    required this.summaryText,
  });

  final num workingDaysCount;
  final num totalUnits;
  final num paidUnits;
  final num unpaidUnits;
  final bool isDoubleLop;
  final String requiredWorkflow;
  final String summaryText;

  factory LeaveEvaluationResult.fromJson(Map<String, dynamic> json) {
    return LeaveEvaluationResult(
      workingDaysCount:
          json['workingDaysCount'] is num ? json['workingDaysCount'] as num : 0,
      totalUnits: json['totalUnits'] is num ? json['totalUnits'] as num : 0,
      paidUnits: json['paidUnits'] is num ? json['paidUnits'] as num : 0,
      unpaidUnits: json['unpaidUnits'] is num ? json['unpaidUnits'] as num : 0,
      isDoubleLop: json['isDoubleLop'] == true,
      requiredWorkflow: (json['requiredWorkflow'] ?? 'manager').toString(),
      summaryText: (json['summaryText'] ?? '').toString(),
    );
  }
}

class LeavePageSnapshot {
  const LeavePageSnapshot({
    this.balances = const <LeaveBalanceItem>[],
    this.myRequests = const <LeaveRequestItem>[],
    this.teamRequests = const <LeaveRequestItem>[],
    this.hrRequests = const <LeaveRequestItem>[],
  });

  final List<LeaveBalanceItem> balances;
  final List<LeaveRequestItem> myRequests;
  final List<LeaveRequestItem> teamRequests;
  final List<LeaveRequestItem> hrRequests;
}
