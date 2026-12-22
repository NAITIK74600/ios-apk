class EmployeeUser {
  const EmployeeUser({
    required this.id,
    required this.employeeId,
    required this.name,
    required this.displayName,
    required this.email,
    required this.role,
    required this.department,
    required this.designation,
    required this.campus,
    required this.status,
    required this.mustChangePassword,
    required this.permissions,
    this.avatarUrl,
    this.reportingManager,
    this.managerName,
    this.phone,
    this.team,
    this.squad,
    this.employmentType,
    this.joiningDate,
    this.dob,
    this.isManagerFlag = false,
    this.hasDirectReports = false,
  });

  final String id;
  final String employeeId;
  final String name;
  final String displayName;
  final String email;
  final String role;
  final String department;
  final String designation;
  final String campus;
  final String status;
  final bool mustChangePassword;
  final List<String> permissions;
  final String? avatarUrl;
  final String? reportingManager;
  final String? managerName;
  final String? phone;
  final String? team;
  final String? squad;
  final String? employmentType;
  final String? joiningDate;
  final String? dob;
  final bool isManagerFlag;
  final bool hasDirectReports;

  String get initials {
    final parts = displayName
        .trim()
        .split(RegExp(r'\s+'))
        .where((String p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) {
      return 'E';
    }
    if (parts.length == 1) {
      return parts.first.substring(0, 1).toUpperCase();
    }
    return (parts.first.substring(0, 1) + parts.last.substring(0, 1))
        .toUpperCase();
  }

  String get formattedRole {
    return role
        .replaceAll('_', ' ')
        .split(' ')
        .where((String s) => s.isNotEmpty)
        .map(
          (String word) =>
              '${word[0].toUpperCase()}${word.substring(1).toLowerCase()}',
        )
        .join(' ');
  }

  bool get isAdmin {
    final r = role.toLowerCase().trim();
    return r == 'admin' || isWildcardAdmin;
  }

  bool get isHr {
    final r = role.toLowerCase().trim();
    return r == 'hr' ||
        r == 'hr_executive' ||
        hasAnyPermission(<String>['hr.dashboard.read', 'leave.hr.review']);
  }

  bool get isWildcardAdmin {
    final r = role.toLowerCase().trim();
    return r == 'admin' ||
        r == 'managing_director' ||
        permissions.contains('*') ||
        permissions.contains('admin.access');
  }

  bool hasPermission(String permission) {
    if (isWildcardAdmin || permissions.contains(permission)) {
      return true;
    }
    if (permission == 'leave.team.read' || permission == 'leave.team.approve') {
      final r = role.toLowerCase().trim();
      if (isManagerFlag ||
          hasDirectReports ||
          const <String>{
            'manager',
            'team_lead',
            'team_leader',
            'vertical_head',
            'director',
            'managing_director',
            'co_founder',
            'senior_manager',
            'head_of_sales',
            'head_of_marketing',
            'revenue_growth_manager',
            'hr',
            'hr_executive',
          }.contains(r)) {
        return true;
      }
    }
    return false;
  }

  bool hasAnyPermission(List<String> list) {
    return list.any(hasPermission);
  }

  bool get canApproveTeamLeave =>
      hasAnyPermission(<String>[
        'leave.team.approve',
        'leave.hr.review',
        'admin.access',
      ]) ||
      isManagerFlag ||
      hasDirectReports;

  bool get canViewHrLeaves =>
      hasAnyPermission(<String>['leave.hr.read', 'leave.hr.review']);

  bool get canViewTeamAttendance =>
      hasAnyPermission(<String>[
        'attendance.team.read',
        'attendance.read',
        'hr.dashboard.read',
      ]) ||
      isManagerFlag ||
      hasDirectReports;

  bool get canViewDirectory => true;

  bool get isLeadershipOrHrOrManager {
    final r = role.toLowerCase().trim();
    return isWildcardAdmin ||
        isManagerFlag ||
        hasDirectReports ||
        r == 'hr' ||
        r.startsWith('hr_') ||
        r.contains('manager') ||
        r.contains('director') ||
        r.contains('lead') ||
        r.contains('head') ||
        r.contains('founder');
  }

  EmployeeUser mergeProfile(EmployeeUser profile) {
    return EmployeeUser(
      id: id.isNotEmpty ? id : profile.id,
      employeeId: employeeId.isNotEmpty ? employeeId : profile.employeeId,
      name: profile.name.isNotEmpty ? profile.name : name,
      displayName:
          profile.displayName.isNotEmpty ? profile.displayName : displayName,
      email: profile.email.isNotEmpty ? profile.email : email,
      role: role.isNotEmpty ? role : profile.role,
      department:
          profile.department.isNotEmpty ? profile.department : department,
      designation:
          profile.designation.isNotEmpty ? profile.designation : designation,
      campus: profile.campus.isNotEmpty ? profile.campus : campus,
      status: profile.status.isNotEmpty ? profile.status : status,
      mustChangePassword: mustChangePassword || profile.mustChangePassword,
      permissions: permissions.isNotEmpty ? permissions : profile.permissions,
      avatarUrl: profile.avatarUrl ?? avatarUrl,
      reportingManager: profile.reportingManager ?? reportingManager,
      managerName: profile.managerName ?? managerName,
      phone: profile.phone ?? phone,
      team: profile.team ?? team,
      squad: profile.squad ?? squad,
      employmentType: profile.employmentType ?? employmentType,
      joiningDate: profile.joiningDate ?? joiningDate,
      dob: profile.dob ?? dob,
      isManagerFlag: isManagerFlag || profile.isManagerFlag,
      hasDirectReports: hasDirectReports || profile.hasDirectReports,
    );
  }

  factory EmployeeUser.fromJson(Map<String, dynamic> json) {
    final rawPermissions = json['permissions'];
    final permissionsList = rawPermissions is List<dynamic>
        ? rawPermissions.map((dynamic e) => e.toString()).toList()
        : const <String>[];

    final resolvedName = (json['name'] as String?)?.trim() ??
        (json['displayName'] as String?)?.trim() ??
        'Employee';
    final resolvedDisplayName =
        (json['displayName'] as String?)?.trim() ?? resolvedName;

    String? extractManagerName(dynamic rawManager) {
      if (rawManager is String && rawManager.trim().isNotEmpty) {
        return rawManager.trim();
      }
      if (rawManager is Map<String, dynamic>) {
        final mName = rawManager['name'] ?? rawManager['displayName'];
        if (mName is String && mName.trim().isNotEmpty) {
          return mName.trim();
        }
      }
      return null;
    }

    return EmployeeUser(
      id: (json['id'] ?? json['_id'] ?? '').toString(),
      employeeId: (json['employeeId'] ?? '').toString().trim().toUpperCase(),
      name: resolvedName,
      displayName: resolvedDisplayName,
      email: (json['email'] ?? '').toString().trim(),
      role: (json['role'] ?? 'employee').toString().trim(),
      department: (json['department'] ?? 'General').toString().trim(),
      designation: (json['designation'] ?? 'Staff Member').toString().trim(),
      campus: (json['campus'] ?? json['location'] ?? 'Ignite Campus')
          .toString()
          .trim(),
      status: (json['status'] ?? 'active').toString().trim(),
      mustChangePassword: json['mustChangePassword'] == true,
      permissions: permissionsList,
      avatarUrl: json['avatarUrl'] as String?,
      reportingManager: json['reportingManager']?.toString(),
      managerName: extractManagerName(json['managerName']) ??
          extractManagerName(json['manager']) ??
          extractManagerName(json['reportingManagerName']),
      phone: (json['phone'] as String?)?.trim(),
      team: (json['team'] as String?)?.trim(),
      squad: (json['squad'] as String?)?.trim(),
      employmentType: (json['employmentType'] as String?)?.trim(),
      joiningDate: json['joiningDate']?.toString(),
      dob: json['dob']?.toString(),
      isManagerFlag: json['isManager'] == true,
      hasDirectReports: json['hasDirectReports'] == true,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'employeeId': employeeId,
      'name': name,
      'displayName': displayName,
      'email': email,
      'role': role,
      'department': department,
      'designation': designation,
      'campus': campus,
      'status': status,
      'mustChangePassword': mustChangePassword,
      'permissions': permissions,
      'avatarUrl': avatarUrl,
      if (reportingManager != null) 'reportingManager': reportingManager,
      if (managerName != null) 'managerName': managerName,
      if (phone != null) 'phone': phone,
      if (team != null) 'team': team,
      if (squad != null) 'squad': squad,
      if (employmentType != null) 'employmentType': employmentType,
      if (joiningDate != null) 'joiningDate': joiningDate,
      if (dob != null) 'dob': dob,
      if (isManagerFlag) 'isManager': true,
      if (hasDirectReports) 'hasDirectReports': true,
    };
  }
}
