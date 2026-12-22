import '../../../core/config/app_config.dart';

enum EventSyncStatus {
  pending,
  syncing,
  synced,
  failedRetryable,
  permanentlyFailed,
}

extension EventSyncStatusWire on EventSyncStatus {
  String get wireValue {
    return switch (this) {
      EventSyncStatus.pending => 'pending',
      EventSyncStatus.syncing => 'syncing',
      EventSyncStatus.synced => 'synced',
      EventSyncStatus.failedRetryable => 'failed_retryable',
      EventSyncStatus.permanentlyFailed => 'permanently_failed',
    };
  }

  static EventSyncStatus fromWire(String? raw) {
    return switch (raw?.trim()) {
      'syncing' => EventSyncStatus.syncing,
      'synced' => EventSyncStatus.synced,
      'failed_retryable' => EventSyncStatus.failedRetryable,
      'permanently_failed' => EventSyncStatus.permanentlyFailed,
      _ => EventSyncStatus.pending,
    };
  }
}

class GpsLocationEvent {
  const GpsLocationEvent({
    required this.eventId,
    required this.employeeId,
    required this.deviceRegistrationId,
    required this.latitude,
    required this.longitude,
    required this.accuracy,
    required this.capturedAt,
    required this.trackingSessionId,
    required this.syncStatus,
    this.altitude,
    this.speed,
    this.isMocked = false,
    this.attemptCount = 0,
    this.nextRetryAt,
    this.lastAttemptAt,
    this.syncedAt,
    this.lastErrorCode,
    this.lastErrorMessage,
    required this.createdAt,
  });

  final String eventId;
  final String employeeId;
  final String deviceRegistrationId;
  final double latitude;
  final double longitude;
  final double accuracy;

  /// Exact original fix timestamp captured from the Android location provider.
  final DateTime capturedAt;
  final String trackingSessionId;
  final EventSyncStatus syncStatus;
  final double? altitude;
  final double? speed;
  final bool isMocked;
  final int attemptCount;
  final DateTime? nextRetryAt;
  final DateTime? lastAttemptAt;
  final DateTime? syncedAt;
  final String? lastErrorCode;
  final String? lastErrorMessage;
  final DateTime createdAt;

  bool get isUnsynchronized => syncStatus != EventSyncStatus.synced;

  Map<String, dynamic> toUploadJson() {
    return <String, dynamic>{
      'eventId': eventId,
      'employeeId': employeeId,
      'deviceRegistrationId': deviceRegistrationId,
      'trackingSessionId': trackingSessionId,
      'latitude': latitude,
      'longitude': longitude,
      'accuracy': accuracy,
      if (altitude != null) 'altitude': altitude,
      if (speed != null) 'speed': speed,
      'isMocked': isMocked,
      'capturedAt': capturedAt.toUtc().toIso8601String(),
    };
  }

  Map<String, Object?> toSqliteMap() {
    return <String, Object?>{
      'event_id': eventId,
      'employee_id': employeeId,
      'device_registration_id': deviceRegistrationId,
      'tracking_session_id': trackingSessionId,
      'latitude': latitude,
      'longitude': longitude,
      'accuracy': accuracy,
      'altitude': altitude,
      'speed': speed,
      'is_mocked': isMocked ? 1 : 0,
      'captured_at_ms': capturedAt.toUtc().millisecondsSinceEpoch,
      'captured_at_iso': capturedAt.toUtc().toIso8601String(),
      'sync_status': syncStatus.wireValue,
      'attempt_count': attemptCount,
      'next_retry_at_ms': nextRetryAt?.toUtc().millisecondsSinceEpoch,
      'last_attempt_at_ms': lastAttemptAt?.toUtc().millisecondsSinceEpoch,
      'synced_at_ms': syncedAt?.toUtc().millisecondsSinceEpoch,
      'last_error_code': lastErrorCode,
      'last_error_message': lastErrorMessage,
      'created_at_ms': createdAt.toUtc().millisecondsSinceEpoch,
    };
  }

  factory GpsLocationEvent.fromSqliteMap(Map<String, Object?> row) {
    DateTime? parseEpoch(Object? raw) {
      if (raw is num && raw.toInt() > 0) {
        return DateTime.fromMillisecondsSinceEpoch(raw.toInt(), isUtc: true)
            .toLocal();
      }
      return null;
    }

    final capturedIso = row['captured_at_iso'] as String?;
    final parsedCaptured = (capturedIso != null
            ? DateTime.tryParse(capturedIso)?.toLocal()
            : null) ??
        parseEpoch(row['captured_at_ms']) ??
        DateTime.now();

    return GpsLocationEvent(
      eventId: (row['event_id'] ?? '').toString(),
      employeeId: (row['employee_id'] ?? '').toString(),
      deviceRegistrationId: (row['device_registration_id'] ?? '').toString(),
      trackingSessionId: (row['tracking_session_id'] ?? '').toString(),
      latitude: (row['latitude'] as num).toDouble(),
      longitude: (row['longitude'] as num).toDouble(),
      accuracy: (row['accuracy'] as num).toDouble(),
      altitude: (row['altitude'] as num?)?.toDouble(),
      speed: (row['speed'] as num?)?.toDouble(),
      isMocked: (row['is_mocked'] as num?)?.toInt() == 1,
      capturedAt: parsedCaptured,
      syncStatus: EventSyncStatusWire.fromWire(row['sync_status'] as String?),
      attemptCount: (row['attempt_count'] as num?)?.toInt() ?? 0,
      nextRetryAt: parseEpoch(row['next_retry_at_ms']),
      lastAttemptAt: parseEpoch(row['last_attempt_at_ms']),
      syncedAt: parseEpoch(row['synced_at_ms']),
      lastErrorCode: row['last_error_code'] as String?,
      lastErrorMessage: row['last_error_message'] as String?,
      createdAt: parseEpoch(row['created_at_ms']) ?? parsedCaptured,
    );
  }

  GpsLocationEvent copyWith({
    EventSyncStatus? syncStatus,
    int? attemptCount,
    DateTime? nextRetryAt,
    bool clearNextRetryAt = false,
    DateTime? lastAttemptAt,
    DateTime? syncedAt,
    String? lastErrorCode,
    bool clearError = false,
    String? lastErrorMessage,
  }) {
    return GpsLocationEvent(
      eventId: eventId,
      employeeId: employeeId,
      deviceRegistrationId: deviceRegistrationId,
      latitude: latitude,
      longitude: longitude,
      accuracy: accuracy,
      capturedAt: capturedAt,
      trackingSessionId: trackingSessionId,
      syncStatus: syncStatus ?? this.syncStatus,
      altitude: altitude,
      speed: speed,
      isMocked: isMocked,
      attemptCount: attemptCount ?? this.attemptCount,
      nextRetryAt: clearNextRetryAt ? null : (nextRetryAt ?? this.nextRetryAt),
      lastAttemptAt: lastAttemptAt ?? this.lastAttemptAt,
      syncedAt: syncedAt ?? this.syncedAt,
      lastErrorCode: clearError ? null : (lastErrorCode ?? this.lastErrorCode),
      lastErrorMessage:
          clearError ? null : (lastErrorMessage ?? this.lastErrorMessage),
      createdAt: createdAt,
    );
  }
}

class SyncRejectedItem {
  const SyncRejectedItem({
    required this.eventId,
    required this.code,
    required this.message,
    required this.permanent,
  });

  final String eventId;
  final String code;
  final String message;
  final bool permanent;

  factory SyncRejectedItem.fromJson(Map<String, dynamic> json) {
    return SyncRejectedItem(
      eventId: (json['eventId'] ?? '').toString(),
      code: (json['code'] ?? 'REJECTED').toString(),
      message: (json['message'] ?? 'Rejected by server.').toString(),
      permanent: json['permanent'] != false,
    );
  }
}

class SyncBatchResponse {
  const SyncBatchResponse({
    required this.processedCount,
    required this.acceptedIds,
    required this.duplicateIds,
    required this.rejected,
    required this.retryableIds,
    this.shouldStopTracking = false,
    this.stopReason,
    this.serverTime,
  });

  final int processedCount;
  final List<String> acceptedIds;
  final List<String> duplicateIds;
  final List<SyncRejectedItem> rejected;
  final List<String> retryableIds;
  final bool shouldStopTracking;
  final String? stopReason;
  final DateTime? serverTime;

  factory SyncBatchResponse.fromJson(Map<String, dynamic> json) {
    List<String> parseStrings(dynamic raw) {
      if (raw is List) {
        return raw.map((dynamic e) => e.toString()).toList(growable: false);
      }
      return const <String>[];
    }

    final rawRejected = json['rejected'];
    final rejectedList = rawRejected is List
        ? rawRejected
            .whereType<Map<String, dynamic>>()
            .map(SyncRejectedItem.fromJson)
            .toList(growable: false)
        : const <SyncRejectedItem>[];

    final rawServerTime = json['serverTime']?.toString();
    return SyncBatchResponse(
      processedCount: (json['processedCount'] as num?)?.toInt() ?? 0,
      acceptedIds: parseStrings(json['acceptedIds']),
      duplicateIds: parseStrings(json['duplicateIds']),
      rejected: rejectedList,
      retryableIds: parseStrings(json['retryableIds']),
      shouldStopTracking: json['shouldStopTracking'] == true,
      stopReason: json['stopReason'] as String?,
      serverTime:
          rawServerTime != null ? DateTime.tryParse(rawServerTime) : null,
    );
  }
}

class SyncStorageConfig {
  const SyncStorageConfig({
    this.maxTotalEvents = 5000,
    this.batchSize = 25,
    this.syncedRetentionHours = 72,
    this.baseBackoffSeconds = 15,
    this.maxBackoffSeconds = 600,
    this.minWriteIntervalSeconds = 5,
    this.minWriteDistanceMeters = 2.0,
    this.locationIntervalSeconds =
        AppConfig.defaultLocationUpdateIntervalSeconds,
  });

  final int maxTotalEvents;
  final int batchSize;
  final int syncedRetentionHours;
  final int baseBackoffSeconds;
  final int maxBackoffSeconds;
  final int minWriteIntervalSeconds;
  final double minWriteDistanceMeters;
  final int locationIntervalSeconds;

  SyncStorageConfig copyWith({
    int? maxTotalEvents,
    int? batchSize,
    int? syncedRetentionHours,
    int? baseBackoffSeconds,
    int? maxBackoffSeconds,
    int? minWriteIntervalSeconds,
    double? minWriteDistanceMeters,
    int? locationIntervalSeconds,
  }) {
    return SyncStorageConfig(
      maxTotalEvents: maxTotalEvents ?? this.maxTotalEvents,
      batchSize: batchSize ?? this.batchSize,
      syncedRetentionHours: syncedRetentionHours ?? this.syncedRetentionHours,
      baseBackoffSeconds: baseBackoffSeconds ?? this.baseBackoffSeconds,
      maxBackoffSeconds: maxBackoffSeconds ?? this.maxBackoffSeconds,
      minWriteIntervalSeconds:
          minWriteIntervalSeconds ?? this.minWriteIntervalSeconds,
      minWriteDistanceMeters:
          minWriteDistanceMeters ?? this.minWriteDistanceMeters,
      locationIntervalSeconds:
          locationIntervalSeconds ?? this.locationIntervalSeconds,
    );
  }
}

class SyncQueueSummary {
  const SyncQueueSummary({
    this.totalEvents = 0,
    this.pendingCount = 0,
    this.syncingCount = 0,
    this.syncedCount = 0,
    this.failedRetryableCount = 0,
    this.permanentlyFailedCount = 0,
    this.oldestPendingAt,
    this.lastSyncedAt,
    this.nextRetryAt,
    this.isStorageLimitReached = false,
    this.storageWarningMessage,
  });

  final int totalEvents;
  final int pendingCount;
  final int syncingCount;
  final int syncedCount;
  final int failedRetryableCount;
  final int permanentlyFailedCount;
  final DateTime? oldestPendingAt;
  final DateTime? lastSyncedAt;
  final DateTime? nextRetryAt;
  final bool isStorageLimitReached;
  final String? storageWarningMessage;

  int get unsynchronizedCount =>
      pendingCount + syncingCount + failedRetryableCount;

  int get uploadableCount => pendingCount + failedRetryableCount;
}

class SyncEngineState {
  const SyncEngineState({
    this.summary = const SyncQueueSummary(),
    this.recentEvents = const <GpsLocationEvent>[],
    this.config = const SyncStorageConfig(),
    this.isSyncing = false,
    this.isOnline = true,
    this.skippedWritesCount = 0,
    this.lastRunMessage = 'Offline queue initialized.',
    this.lastErrorMessage,
    this.lastSyncCompletedAt,
  });

  final SyncQueueSummary summary;
  final List<GpsLocationEvent> recentEvents;
  final SyncStorageConfig config;
  final bool isSyncing;
  final bool isOnline;
  final int skippedWritesCount;
  final String lastRunMessage;
  final String? lastErrorMessage;
  final DateTime? lastSyncCompletedAt;

  SyncEngineState copyWith({
    SyncQueueSummary? summary,
    List<GpsLocationEvent>? recentEvents,
    SyncStorageConfig? config,
    bool? isSyncing,
    bool? isOnline,
    int? skippedWritesCount,
    String? lastRunMessage,
    String? lastErrorMessage,
    bool clearError = false,
    DateTime? lastSyncCompletedAt,
  }) {
    return SyncEngineState(
      summary: summary ?? this.summary,
      recentEvents: recentEvents ?? this.recentEvents,
      config: config ?? this.config,
      isSyncing: isSyncing ?? this.isSyncing,
      isOnline: isOnline ?? this.isOnline,
      skippedWritesCount: skippedWritesCount ?? this.skippedWritesCount,
      lastRunMessage: lastRunMessage ?? this.lastRunMessage,
      lastErrorMessage:
          clearError ? null : (lastErrorMessage ?? this.lastErrorMessage),
      lastSyncCompletedAt: lastSyncCompletedAt ?? this.lastSyncCompletedAt,
    );
  }
}
