import '../../../shared/models/attendance_summary.dart';

class OfficeGeofenceLocation {
  const OfficeGeofenceLocation({
    required this.name,
    required this.city,
    required this.lat,
    required this.lng,
    required this.radiusMeters,
  });

  final String name;
  final String city;
  final double? lat;
  final double? lng;
  final double radiusMeters;

  factory OfficeGeofenceLocation.fromJson(Map<String, dynamic> json) {
    return OfficeGeofenceLocation(
      name: (json['name'] ?? 'Office').toString(),
      city: (json['city'] ?? '').toString(),
      lat: json['lat'] is num ? (json['lat'] as num).toDouble() : null,
      lng: json['lng'] is num ? (json['lng'] as num).toDouble() : null,
      radiusMeters: json['radiusMeters'] is num
          ? (json['radiusMeters'] as num).toDouble()
          : 50.0,
    );
  }
}

class AttendanceVerificationResult {
  const AttendanceVerificationResult({
    required this.isEligible,
    required this.isGpsVerified,
    required this.isIpVerified,
    required this.isSsidKnown,
    required this.isBssidVerified,
    required this.requireOfficeNetworkAndGps,
    required this.strictGeofenceRequired,
    required this.maxAllowedRadius,
    required this.nearestLocation,
    required this.method,
    required this.message,
    this.distanceMeters,
    this.failureReason,
    this.matchedNetworkLabel,
    this.clientIp,
  });

  final bool isEligible;
  final bool isGpsVerified;
  final bool isIpVerified;
  final bool isSsidKnown;
  final bool isBssidVerified;
  final bool requireOfficeNetworkAndGps;
  final bool strictGeofenceRequired;
  final int maxAllowedRadius;
  final String nearestLocation;
  final String method;
  final String message;
  final double? distanceMeters;
  final String? failureReason;
  final String? matchedNetworkLabel;
  final String? clientIp;

  factory AttendanceVerificationResult.fromJson(Map<String, dynamic> json) {
    return AttendanceVerificationResult(
      isEligible: json['isEligible'] == true,
      isGpsVerified: json['isGpsVerified'] == true,
      isIpVerified: json['isIpVerified'] == true,
      isSsidKnown: json['isSsidKnown'] == true,
      isBssidVerified: json['isBssidVerified'] == true,
      requireOfficeNetworkAndGps: json['requireOfficeNetworkAndGps'] != false,
      strictGeofenceRequired: json['strictGeofenceRequired'] == true,
      maxAllowedRadius: json['maxAllowedRadius'] is num
          ? (json['maxAllowedRadius'] as num).toInt()
          : 50,
      nearestLocation: (json['nearestLocation'] ?? 'Office Campus').toString(),
      method: (json['method'] ?? 'remote').toString(),
      message: (json['message'] ?? '').toString(),
      distanceMeters: json['distanceMeters'] is num
          ? (json['distanceMeters'] as num).toDouble()
          : null,
      failureReason: json['failureReason']?.toString(),
      matchedNetworkLabel: json['matchedNetworkLabel']?.toString(),
      clientIp: json['clientIp']?.toString(),
    );
  }
}

class ShiftDefinition {
  const ShiftDefinition({
    required this.shiftId,
    required this.name,
    required this.startTime,
    required this.endTime,
    required this.gracePeriodMinutes,
    required this.requiredCampusHours,
    required this.isDefault,
  });

  final String shiftId;
  final String name;
  final String startTime;
  final String endTime;
  final int gracePeriodMinutes;
  final int requiredCampusHours;
  final bool isDefault;

  factory ShiftDefinition.fromJson(Map<String, dynamic> json) {
    return ShiftDefinition(
      shiftId: (json['shiftId'] ?? json['code'] ?? 'GENERAL').toString(),
      name: (json['name'] ?? 'General Shift').toString(),
      startTime: (json['startTime'] ?? '09:30').toString(),
      endTime: (json['endTime'] ?? '18:30').toString(),
      gracePeriodMinutes: json['gracePeriodMinutes'] is num
          ? (json['gracePeriodMinutes'] as num).toInt()
          : 15,
      requiredCampusHours: json['requiredCampusHours'] is num
          ? (json['requiredCampusHours'] as num).toInt()
          : 4,
      isDefault: json['isDefault'] == true,
    );
  }
}

class GeofencePremisesStatus {
  const GeofencePremisesStatus({
    required this.geofenceStatus,
    required this.currentOutsideDurationMinutes,
    required this.completedTripsCount,
    required this.totalOutsideMinutes,
    this.outsideStartTime,
    this.officeName,
  });

  final String geofenceStatus;
  final int currentOutsideDurationMinutes;
  final int completedTripsCount;
  final int totalOutsideMinutes;
  final DateTime? outsideStartTime;
  final String? officeName;

  factory GeofencePremisesStatus.fromJson(Map<String, dynamic> json) {
    final completedTrips = json['completedOutsideTrips'];
    final currentOutsideSec = json['currentOutsideDurationSeconds'] is num
        ? (json['currentOutsideDurationSeconds'] as num).toInt()
        : 0;
    final totalOutsideSec = json['totalOutsideDurationSeconds'] is num
        ? (json['totalOutsideDurationSeconds'] as num).toInt()
        : 0;
    return GeofencePremisesStatus(
      geofenceStatus:
          (json['currentGeofenceStatus'] ?? json['geofenceStatus'] ?? 'unknown')
              .toString(),
      currentOutsideDurationMinutes:
          json['currentOutsideDurationMinutes'] is num
              ? (json['currentOutsideDurationMinutes'] as num).toInt()
              : (currentOutsideSec / 60).round(),
      completedTripsCount: completedTrips is List ? completedTrips.length : 0,
      totalOutsideMinutes: json['totalOutsideDurationMinutes'] is num
          ? (json['totalOutsideDurationMinutes'] as num).toInt()
          : (totalOutsideSec / 60).round(),
      outsideStartTime: json['outsideStartTime'] != null
          ? DateTime.tryParse(json['outsideStartTime'].toString())
          : null,
      officeName: json['officeName']?.toString(),
    );
  }
}

class AttendanceRegularisationItem {
  const AttendanceRegularisationItem({
    required this.id,
    required this.employeeId,
    required this.employeeName,
    required this.date,
    required this.requestType,
    required this.reason,
    required this.status,
    this.requestedCheckIn,
    this.requestedCheckOut,
    this.reviewComment,
    this.reviewerName,
    this.createdAt,
  });

  final String id;
  final String employeeId;
  final String employeeName;
  final String date;
  final String requestType;
  final String reason;
  final String status;
  final String? requestedCheckIn;
  final String? requestedCheckOut;
  final String? reviewComment;
  final String? reviewerName;
  final DateTime? createdAt;

  factory AttendanceRegularisationItem.fromJson(Map<String, dynamic> json) {
    return AttendanceRegularisationItem(
      id: (json['id'] ?? json['_id'] ?? '').toString(),
      employeeId: (json['employeeId'] ?? '').toString(),
      employeeName: (json['employeeName'] ?? '').toString(),
      date: (json['date'] ?? '').toString(),
      requestType: (json['requestType'] ?? 'missed_checkout').toString(),
      reason: (json['reason'] ?? '').toString(),
      status: (json['status'] ?? 'pending').toString(),
      requestedCheckIn: json['requestedCheckIn']?.toString(),
      requestedCheckOut: json['requestedCheckOut']?.toString(),
      reviewComment: json['reviewComment']?.toString(),
      reviewerName: json['reviewerName']?.toString(),
      createdAt: json['createdAt'] != null
          ? DateTime.tryParse(json['createdAt'].toString())
          : null,
    );
  }
}

class TeamAttendanceEmployeeSummary {
  const TeamAttendanceEmployeeSummary({
    required this.employeeId,
    required this.employeeName,
    required this.department,
    required this.presentDays,
    required this.lateLoginsCount,
    required this.totalLopDays,
    required this.payableDays,
  });

  final String employeeId;
  final String employeeName;
  final String department;
  final num presentDays;
  final int lateLoginsCount;
  final num totalLopDays;
  final num payableDays;

  factory TeamAttendanceEmployeeSummary.fromJson(Map<String, dynamic> json) {
    return TeamAttendanceEmployeeSummary(
      employeeId: (json['employeeId'] ?? '').toString(),
      employeeName: (json['employeeName'] ?? '').toString(),
      department: (json['department'] ?? '').toString(),
      presentDays: json['presentDays'] is num ? json['presentDays'] as num : 0,
      lateLoginsCount: json['lateLoginsCount'] is num
          ? (json['lateLoginsCount'] as num).toInt()
          : 0,
      totalLopDays:
          json['totalLopDays'] is num ? json['totalLopDays'] as num : 0,
      payableDays: json['payableDays'] is num ? json['payableDays'] as num : 0,
    );
  }
}

class WorkforceGpsMember {
  const WorkforceGpsMember({
    required this.employeeId,
    required this.employeeName,
    required this.department,
    required this.trackingActive,
    required this.geofenceStatus,
    required this.outsideMinutes,
    required this.outsideTripsCount,
    this.lastLocationUpdate,
  });

  final String employeeId;
  final String employeeName;
  final String department;
  final bool trackingActive;
  final String geofenceStatus;
  final int outsideMinutes;
  final int outsideTripsCount;
  final DateTime? lastLocationUpdate;

  factory WorkforceGpsMember.fromJson(Map<String, dynamic> json) {
    return WorkforceGpsMember(
      employeeId: (json['employeeId'] ?? '').toString(),
      employeeName: (json['employeeName'] ?? json['name'] ?? '').toString(),
      department: (json['department'] ?? '').toString(),
      trackingActive: json['trackingActive'] == true || json['isActive'] == true,
      geofenceStatus: (json['geofenceStatus'] ?? 'unknown').toString(),
      outsideMinutes: json['outsideDurationMinutes'] is num
          ? (json['outsideDurationMinutes'] as num).toInt()
          : (json['totalOutsideMinutes'] is num
              ? (json['totalOutsideMinutes'] as num).toInt()
              : 0),
      outsideTripsCount: json['todayTripsCount'] is num
          ? (json['todayTripsCount'] as num).toInt()
          : 0,
      lastLocationUpdate: json['lastLocationAt'] != null
          ? DateTime.tryParse(json['lastLocationAt'].toString())
          : null,
    );
  }
}

class AttendancePageSnapshot {
  const AttendancePageSnapshot({
    this.today,
    this.verification,
    this.geofenceSummary,
    this.locations = const <OfficeGeofenceLocation>[],
    this.history = const <AttendanceSummary>[],
    this.shifts = const <ShiftDefinition>[],
    this.regularisations = const <AttendanceRegularisationItem>[],
    this.teamRegularisations = const <AttendanceRegularisationItem>[],
    this.teamSummary = const <TeamAttendanceEmployeeSummary>[],
    this.workforceGps = const <WorkforceGpsMember>[],
    this.clientIp,
    this.wifiSsid,
    this.wifiBssid,
    this.selectedMonth = '',
    this.isRegularisationSupported = true,
  });

  final AttendanceSummary? today;
  final AttendanceVerificationResult? verification;
  final GeofencePremisesStatus? geofenceSummary;
  final List<OfficeGeofenceLocation> locations;
  final List<AttendanceSummary> history;
  final List<ShiftDefinition> shifts;
  final List<AttendanceRegularisationItem> regularisations;
  final List<AttendanceRegularisationItem> teamRegularisations;
  final List<TeamAttendanceEmployeeSummary> teamSummary;
  final List<WorkforceGpsMember> workforceGps;
  final String? clientIp;
  final String? wifiSsid;
  final String? wifiBssid;
  final String selectedMonth;
  final bool isRegularisationSupported;

  AttendancePageSnapshot copyWith({
    AttendanceSummary? today,
    bool clearToday = false,
    AttendanceVerificationResult? verification,
    GeofencePremisesStatus? geofenceSummary,
    List<OfficeGeofenceLocation>? locations,
    List<AttendanceSummary>? history,
    List<ShiftDefinition>? shifts,
    List<AttendanceRegularisationItem>? regularisations,
    List<AttendanceRegularisationItem>? teamRegularisations,
    List<TeamAttendanceEmployeeSummary>? teamSummary,
    List<WorkforceGpsMember>? workforceGps,
    String? clientIp,
    String? wifiSsid,
    String? wifiBssid,
    String? selectedMonth,
    bool? isRegularisationSupported,
  }) {
    return AttendancePageSnapshot(
      today: clearToday ? null : (today ?? this.today),
      verification: verification ?? this.verification,
      geofenceSummary: geofenceSummary ?? this.geofenceSummary,
      locations: locations ?? this.locations,
      history: history ?? this.history,
      shifts: shifts ?? this.shifts,
      regularisations: regularisations ?? this.regularisations,
      teamRegularisations: teamRegularisations ?? this.teamRegularisations,
      teamSummary: teamSummary ?? this.teamSummary,
      workforceGps: workforceGps ?? this.workforceGps,
      clientIp: clientIp ?? this.clientIp,
      wifiSsid: wifiSsid ?? this.wifiSsid,
      wifiBssid: wifiBssid ?? this.wifiBssid,
      selectedMonth: selectedMonth ?? this.selectedMonth,
      isRegularisationSupported:
          isRegularisationSupported ?? this.isRegularisationSupported,
    );
  }
}
