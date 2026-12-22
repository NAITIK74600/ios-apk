class AttendanceSummary {
  const AttendanceSummary({
    this.id,
    required this.date,
    this.checkIn,
    this.checkOut,
    required this.status,
    required this.totalHours,
    this.shift,
    this.locationName,
    this.geofenceStatus = 'unknown',
    this.isOnBreak = false,
    this.autoPunchOut = false,
    this.totalBreakMinutes = 0,
    this.offCampusDurationMinutes = 0,
    this.wifiVerified = false,
    this.gpsVerified = false,
    this.ipVerified = false,
    this.distanceMeters,
    this.lastConnectedAt,
  });

  final String? id;
  final String date;
  final String? checkIn;
  final String? checkOut;
  final String status;
  final String totalHours;
  final String? shift;
  final String? locationName;
  final String geofenceStatus;
  final bool isOnBreak;
  final bool autoPunchOut;
  final int totalBreakMinutes;
  final int offCampusDurationMinutes;
  final bool wifiVerified;
  final bool gpsVerified;
  final bool ipVerified;
  final int? distanceMeters;
  final DateTime? lastConnectedAt;

  bool get hasCheckedIn =>
      checkIn != null &&
      checkIn!.trim().isNotEmpty &&
      checkIn!.trim() != '—' &&
      checkIn!.trim() != '-';

  bool get hasCheckedOut =>
      checkOut != null &&
      checkOut!.trim().isNotEmpty &&
      checkOut!.trim() != '—' &&
      checkOut!.trim() != '-';

  bool get isSessionActive => hasCheckedIn && !hasCheckedOut;

  factory AttendanceSummary.fromJson(Map<String, dynamic> json) {
    final liveLocation = json['liveLocation'];
    final liveGeoStatus = liveLocation is Map<String, dynamic>
        ? (liveLocation['geofenceStatus'] as String?)
        : null;
    final rawDist = json['distanceMeters'];
    final parsedLastConn = json['lastConnectedAt'] != null
        ? DateTime.tryParse(json['lastConnectedAt'].toString())
        : null;

    return AttendanceSummary(
      id: (json['id'] ?? json['_id'])?.toString(),
      date: (json['date'] ?? '').toString(),
      checkIn: json['checkIn'] as String?,
      checkOut: json['checkOut'] as String?,
      status: (json['status'] ?? 'not_punched').toString(),
      totalHours: (json['totalHours'] ?? 'Active (Live)').toString(),
      shift: json['shift'] as String?,
      locationName: json['locationName'] as String?,
      geofenceStatus:
          (liveGeoStatus ?? json['geofenceStatus'] ?? 'unknown').toString(),
      isOnBreak: json['isOnBreak'] == true,
      autoPunchOut: json['autoPunchOut'] == true,
      totalBreakMinutes: (json['totalBreakMinutes'] is num)
          ? (json['totalBreakMinutes'] as num).toInt()
          : 0,
      offCampusDurationMinutes: (json['offCampusDurationMinutes'] is num)
          ? (json['offCampusDurationMinutes'] as num).toInt()
          : 0,
      wifiVerified: json['wifiVerified'] == true,
      gpsVerified: json['gpsVerified'] == true,
      ipVerified: json['ipVerified'] == true,
      distanceMeters: rawDist is num ? rawDist.toInt() : null,
      lastConnectedAt: parsedLastConn,
    );
  }
}
