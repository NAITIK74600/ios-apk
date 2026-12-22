class HealthStatus {
  const HealthStatus({
    required this.service,
    required this.status,
    required this.database,
    required this.dbPingMs,
    required this.codeVersion,
    required this.checkedAt,
  });

  final String service;
  final String status;
  final String database;
  final int dbPingMs;
  final String codeVersion;
  final DateTime checkedAt;

  bool get isHealthy => status == 'ok' && database == 'connected';

  factory HealthStatus.fromJson(Map<String, dynamic> json) {
    return HealthStatus(
      service: (json['service'] ?? 'edufyi-one-hr').toString(),
      status: (json['status'] ?? 'unknown').toString(),
      database: (json['database'] ?? 'unknown').toString(),
      dbPingMs: (json['dbPingMs'] is num) ? (json['dbPingMs'] as num).toInt() : 0,
      codeVersion: (json['codeVersion'] ?? 'unknown').toString(),
      checkedAt: DateTime.now(),
    );
  }
}
