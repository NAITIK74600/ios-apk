import 'gps_location_event.dart';

abstract interface class LocalEventStore {
  Future<void> initialize();

  Future<GpsLocationEvent?> getLatestCapturedEvent(String employeeId);

  Future<void> insertEvent(GpsLocationEvent event);

  Future<List<GpsLocationEvent>> fetchUploadBatch({
    required int limit,
    required DateTime now,
    bool ignoreRetryDelay = false,
  });

  Future<void> markEventsSyncing(List<String> eventIds, DateTime attemptTime);

  Future<void> markEventsSynced(List<String> eventIds, DateTime syncedAt);

  Future<void> revertSyncingToPending(List<String> eventIds);

  Future<void> markEventsRetryable(
    List<String> eventIds, {
    required String code,
    required String message,
    required int baseBackoffSeconds,
    required int maxBackoffSeconds,
    required DateTime now,
  });

  Future<void> markEventPermanentlyFailed({
    required String eventId,
    required String code,
    required String message,
    required DateTime now,
  });

  Future<int> resetEventsForRetry({bool includePermanentlyFailed = false});

  /// Prunes ONLY already-synced events beyond retention/capacity limits.
  /// Must NEVER silently discard unsynchronized events.
  Future<int> pruneSyncedEventsOnly({
    required int maxTotalEvents,
    required int syncedRetentionHours,
    required DateTime now,
  });

  Future<SyncQueueSummary> readSummary({required SyncStorageConfig config});

  Future<List<GpsLocationEvent>> listRecentEvents({
    EventSyncStatus? filter,
    int limit = 60,
  });

  Future<void> close();
}
