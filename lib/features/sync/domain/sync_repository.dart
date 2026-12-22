import '../../location/domain/location_reading.dart';
import 'gps_location_event.dart';

class RecordEventOutcome {
  const RecordEventOutcome({
    required this.stored,
    this.event,
    this.skipReason,
  });

  final bool stored;
  final GpsLocationEvent? event;
  final String? skipReason;
}

class SyncRunOutcome {
  const SyncRunOutcome({
    required this.acceptedCount,
    required this.duplicateAcknowledgedCount,
    required this.retryableCount,
    required this.permanentlyFailedCount,
    required this.requiresReauth,
    required this.isNetworkUnavailable,
    this.shouldStopTracking = false,
    this.stopReason,
    required this.message,
  });

  final int acceptedCount;
  final int duplicateAcknowledgedCount;
  final int retryableCount;
  final int permanentlyFailedCount;
  final bool requiresReauth;
  final bool isNetworkUnavailable;
  final bool shouldStopTracking;
  final String? stopReason;
  final String message;
}

abstract interface class SyncRepository {
  Future<void> initialize();

  Future<SyncStorageConfig> getStorageConfig();

  Future<SyncStorageConfig> saveStorageConfig(SyncStorageConfig config);

  Future<RecordEventOutcome> recordLocationReading({
    required LocationReading reading,
    required String employeeId,
    required String deviceRegistrationId,
    required String trackingSessionId,
  });

  Future<SyncRunOutcome> flushPendingEvents({
    required String deviceId,
    required String deviceRegistrationId,
    bool forceIgnoreBackoff = false,
  });

  Future<int> retryFailedEvents({bool includePermanentlyFailed = false});

  Future<int> purgeSyncedHistory();

  Future<SyncQueueSummary> getQueueSummary();

  Future<List<GpsLocationEvent>> listRecentEvents({
    EventSyncStatus? filter,
    int limit = 60,
  });
}
