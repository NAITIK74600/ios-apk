class RegisteredDeviceSession {
  const RegisteredDeviceSession({
    this.id,
    required this.employeeId,
    required this.userId,
    required this.deviceId,
    required this.deviceModel,
    required this.androidVersion,
    required this.appVersion,
    required this.platform,
    required this.status,
    required this.sessionBound,
    required this.isCurrentDevice,
    this.registeredAt,
    this.lastActiveAt,
    this.loggedOutAt,
    this.revokedAt,
    this.revokedReason,
  });

  final String? id;
  final String employeeId;
  final String userId;
  final String deviceId;

  String get registrationId => (id != null && id!.isNotEmpty) ? id! : deviceId;
  final String deviceModel;
  final String androidVersion;
  final String appVersion;
  final String platform;
  final String status;
  final bool sessionBound;
  final bool isCurrentDevice;
  final DateTime? registeredAt;
  final DateTime? lastActiveAt;
  final DateTime? loggedOutAt;
  final DateTime? revokedAt;
  final String? revokedReason;

  bool get isActive => status == 'active';
  bool get isRevoked => status == 'revoked';
  bool get isLoggedOut => status == 'logged_out';

  static DateTime? _parseDate(Object? raw) {
    if (raw is DateTime) {
      return raw;
    }
    if (raw is String && raw.trim().isNotEmpty) {
      return DateTime.tryParse(raw.trim());
    }
    return null;
  }

  factory RegisteredDeviceSession.fromJson(Map<String, dynamic> json) {
    return RegisteredDeviceSession(
      id: (json['id'] ?? json['_id'])?.toString(),
      employeeId: (json['employeeId'] ?? '').toString().trim().toUpperCase(),
      userId: (json['userId'] ?? '').toString().trim(),
      deviceId: (json['deviceId'] ?? '').toString().trim(),
      deviceModel: (json['deviceModel'] ?? '').toString().trim(),
      androidVersion: (json['androidVersion'] ?? '').toString().trim(),
      appVersion: (json['appVersion'] ?? '').toString().trim(),
      platform: (json['platform'] ?? 'android').toString().trim(),
      status: (json['status'] ?? 'active').toString().trim(),
      sessionBound: json['sessionBound'] == true,
      isCurrentDevice: json['isCurrentDevice'] == true,
      registeredAt: _parseDate(json['registeredAt']),
      lastActiveAt: _parseDate(json['lastActiveAt']),
      loggedOutAt: _parseDate(json['loggedOutAt']),
      revokedAt: _parseDate(json['revokedAt']),
      revokedReason: json['revokedReason'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      if (id != null) 'id': id,
      'employeeId': employeeId,
      'userId': userId,
      'deviceId': deviceId,
      'deviceModel': deviceModel,
      'androidVersion': androidVersion,
      'appVersion': appVersion,
      'platform': platform,
      'status': status,
      'sessionBound': sessionBound,
      'isCurrentDevice': isCurrentDevice,
      if (registeredAt != null)
        'registeredAt': registeredAt!.toUtc().toIso8601String(),
      if (lastActiveAt != null)
        'lastActiveAt': lastActiveAt!.toUtc().toIso8601String(),
      if (loggedOutAt != null)
        'loggedOutAt': loggedOutAt!.toUtc().toIso8601String(),
      if (revokedAt != null)
        'revokedAt': revokedAt!.toUtc().toIso8601String(),
      if (revokedReason != null) 'revokedReason': revokedReason,
    };
  }
}
