import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/storage/secure_storage_service.dart';
import '../../location/domain/location_reading.dart';
import '../domain/gps_location_event.dart';
import '../domain/local_event_store.dart';
import '../domain/sync_repository.dart';
import 'sqflite_event_store.dart';
import 'sync_remote_data_source.dart';

class SyncRepositoryImpl implements SyncRepository {
  SyncRepositoryImpl({
    required LocalEventStore store,
    required SyncRemoteDataSource remoteDataSource,
    required SecureStorageService storageService,
  })  : _store = store,
        _remoteDataSource = remoteDataSource,
        _storageService = storageService;

  final LocalEventStore _store;
  final SyncRemoteDataSource _remoteDataSource;
  final SecureStorageService _storageService;

  SyncStorageConfig _cachedConfig = const SyncStorageConfig();
  bool _initialized = false;
  bool _syncInFlight = false;

  @override
  Future<void> initialize() async {
    if (_initialized) {
      return;
    }
    await _store.initialize();
    _cachedConfig = await getStorageConfig();
    _initialized = true;
  }

  @override
  Future<SyncStorageConfig> getStorageConfig() async {
    final prefs = await _storageService.readSyncPreferences();
    final maxEvents = (prefs['maxEvents'] ?? 5000).clamp(100, 50000);
    final batchSize = (prefs['batchSize'] ?? 25).clamp(1, 100);
    final retentionHours = (prefs['retentionHours'] ?? 72).clamp(1, 720);
    final intervalSeconds =
        await _storageService.readLocationIntervalSeconds() ??
            _cachedConfig.locationIntervalSeconds;

    _cachedConfig = _cachedConfig.copyWith(
      maxTotalEvents: maxEvents,
      batchSize: batchSize,
      syncedRetentionHours: retentionHours,
      locationIntervalSeconds: intervalSeconds,
    );
    return _cachedConfig;
  }

  @override
  Future<SyncStorageConfig> saveStorageConfig(SyncStorageConfig config) async {
    final sanitized = config.copyWith(
      maxTotalEvents: config.maxTotalEvents.clamp(100, 50000),
      batchSize: config.batchSize.clamp(1, 100),
      syncedRetentionHours: config.syncedRetentionHours.clamp(1, 720),
    );
    await _storageService.saveSyncPreferences(
      maxEvents: sanitized.maxTotalEvents,
      batchSize: sanitized.batchSize,
      retentionHours: sanitized.syncedRetentionHours,
    );
    _cachedConfig = sanitized;
    return sanitized;
  }

  @override
  Future<RecordEventOutcome> recordLocationReading({
    required LocationReading reading,
    required String employeeId,
    required String deviceRegistrationId,
    required String trackingSessionId,
  }) async {
    await initialize();

    if (reading.isMocked ||
        !reading.latitude.isFinite ||
        !reading.longitude.isFinite ||
        (reading.latitude == 0.0 && reading.longitude == 0.0) ||
        reading.accuracyMeters < 0) {
      return const RecordEventOutcome(
        stored: false,
        skipReason: 'Invalid or mocked reading skipped from sync queue.',
      );
    }

    final cleanEmployeeId = employeeId.trim().toUpperCase();
    final latest = await _store.getLatestCapturedEvent(cleanEmployeeId);

    if (latest != null) {
      if (latest.capturedAt.toUtc().millisecondsSinceEpoch ==
          reading.timestamp.toUtc().millisecondsSinceEpoch) {
        return const RecordEventOutcome(
          stored: false,
          skipReason: 'Duplicate timestamp avoided.',
        );
      }

      if (latest.trackingSessionId == trackingSessionId) {
        final elapsedSec =
            reading.timestamp.difference(latest.capturedAt).inSeconds.abs();
        final movedMeters = _haversineMeters(
          latest.latitude,
          latest.longitude,
          reading.latitude,
          reading.longitude,
        );
        final accuracyImproved =
            (latest.accuracy - reading.accuracyMeters) >= 3.0;

        if (elapsedSec < _cachedConfig.minWriteIntervalSeconds &&
            movedMeters < _cachedConfig.minWriteDistanceMeters &&
            !accuracyImproved) {
          return const RecordEventOutcome(
            stored: false,
            skipReason: 'Stationary burst within deduplication threshold.',
          );
        }
      }
    }

    final eventId = await _storageService.createEventUuid();
    final now = DateTime.now();
    final event = GpsLocationEvent(
      eventId: eventId,
      employeeId: cleanEmployeeId,
      deviceRegistrationId: deviceRegistrationId.trim(),
      trackingSessionId: trackingSessionId.trim(),
      latitude: reading.latitude,
      longitude: reading.longitude,
      accuracy: reading.accuracyMeters,
      altitude: reading.altitudeMeters,
      speed: reading.speedMetersPerSecond,
      isMocked: reading.isMocked,
      capturedAt: reading.timestamp,
      syncStatus: EventSyncStatus.pending,
      createdAt: now,
    );

    await _store.insertEvent(event);
    await _store.pruneSyncedEventsOnly(
      maxTotalEvents: _cachedConfig.maxTotalEvents,
      syncedRetentionHours: _cachedConfig.syncedRetentionHours,
      now: now,
    );

    return RecordEventOutcome(stored: true, event: event);
  }

  @override
  Future<SyncRunOutcome> flushPendingEvents({
    required String deviceId,
    required String deviceRegistrationId,
    bool forceIgnoreBackoff = false,
  }) async {
    await initialize();
    if (_syncInFlight) {
      return const SyncRunOutcome(
        acceptedCount: 0,
        duplicateAcknowledgedCount: 0,
        retryableCount: 0,
        permanentlyFailedCount: 0,
        requiresReauth: false,
        isNetworkUnavailable: false,
        message: 'Sync already in progress.',
      );
    }

    _syncInFlight = true;
    int totalAccepted = 0;
    int totalDuplicates = 0;
    int totalRetryable = 0;
    int totalPermanent = 0;
    bool requiresReauth = false;
    bool networkUnavailable = false;
    bool shouldStopTracking = false;
    String? stopReason;
    String finalMessage = 'No due events waiting for upload.';

    try {
      const maxBatchLoops = 20;
      for (int pass = 0; pass < maxBatchLoops; pass++) {
        final now = DateTime.now();
        final batch = await _store.fetchUploadBatch(
          limit: _cachedConfig.batchSize,
          now: now,
          ignoreRetryDelay: forceIgnoreBackoff,
        );
        if (batch.isEmpty) {
          break;
        }

        final batchIds = batch.map((GpsLocationEvent e) => e.eventId).toList();
        await _store.markEventsSyncing(batchIds, now);

        try {
          final response = await _remoteDataSource.uploadEventBatch(
            deviceId: deviceId,
            deviceRegistrationId: deviceRegistrationId,
            events: batch,
          );

          final ackAt = response.serverTime ?? DateTime.now();
          if (response.acceptedIds.isNotEmpty) {
            await _store.markEventsSynced(response.acceptedIds, ackAt);
            totalAccepted += response.acceptedIds.length;
          }
          if (response.duplicateIds.isNotEmpty) {
            await _store.markEventsSynced(response.duplicateIds, ackAt);
            totalDuplicates += response.duplicateIds.length;
          }

          for (final rej in response.rejected) {
            if (rej.eventId.isEmpty) {
              continue;
            }
            if (rej.permanent) {
              await _store.markEventPermanentlyFailed(
                eventId: rej.eventId,
                code: rej.code,
                message: rej.message,
                now: DateTime.now(),
              );
              totalPermanent += 1;
            } else {
              await _store.markEventsRetryable(
                <String>[rej.eventId],
                code: rej.code,
                message: rej.message,
                baseBackoffSeconds: _cachedConfig.baseBackoffSeconds,
                maxBackoffSeconds: _cachedConfig.maxBackoffSeconds,
                now: DateTime.now(),
              );
              totalRetryable += 1;
            }
          }

          if (response.retryableIds.isNotEmpty) {
            await _store.markEventsRetryable(
              response.retryableIds,
              code: 'SERVER_RETRYABLE',
              message: 'Server requested deferred retry.',
              baseBackoffSeconds: _cachedConfig.baseBackoffSeconds,
              maxBackoffSeconds: _cachedConfig.maxBackoffSeconds,
              now: DateTime.now(),
            );
            totalRetryable += response.retryableIds.length;
          }

          // Reconcile any unmentioned event IDs safely back to pending.
          final accountedIds = <String>{
            ...response.acceptedIds,
            ...response.duplicateIds,
            ...response.rejected.map((SyncRejectedItem r) => r.eventId),
            ...response.retryableIds,
          };
          final unaccounted = batchIds
              .where((String id) => !accountedIds.contains(id))
              .toList(growable: false);
          if (unaccounted.isNotEmpty) {
            await _store.revertSyncingToPending(unaccounted);
          }

          finalMessage =
              'Synced $totalAccepted new, $totalDuplicates idempotent duplicate(s).';
          if (response.shouldStopTracking) {
            shouldStopTracking = true;
            stopReason = response.stopReason;
          }
          if (totalPermanent > 0) {
            finalMessage =
                '$finalMessage $totalPermanent permanently failed validation.';
          }
        } on AppException catch (e) {
          if (e.isUnauthorized || e.statusCode == 403) {
            await _store.revertSyncingToPending(batchIds);
            requiresReauth = true;
            finalMessage = e.message;
            break;
          }

          if (e.statusCode == 400 || e.statusCode == 422) {
            for (final id in batchIds) {
              await _store.markEventPermanentlyFailed(
                eventId: id,
                code: e.code,
                message: e.message,
                now: DateTime.now(),
              );
              totalPermanent += 1;
            }
            finalMessage = e.message;
            continue;
          }

          await _store.markEventsRetryable(
            batchIds,
            code: e.code,
            message: e.message,
            baseBackoffSeconds: _cachedConfig.baseBackoffSeconds,
            maxBackoffSeconds: _cachedConfig.maxBackoffSeconds,
            now: DateTime.now(),
          );
          totalRetryable += batchIds.length;
          networkUnavailable = e.isNetworkError;
          finalMessage = e.isNetworkError
              ? 'Offline: queued ${batchIds.length} event(s) with backoff retry.'
              : 'Server error (${e.statusCode ?? e.code}): scheduled exponential backoff retry.';
          break;
        }
      }

      await _store.pruneSyncedEventsOnly(
        maxTotalEvents: _cachedConfig.maxTotalEvents,
        syncedRetentionHours: _cachedConfig.syncedRetentionHours,
        now: DateTime.now(),
      );
    } finally {
      _syncInFlight = false;
    }

    return SyncRunOutcome(
      acceptedCount: totalAccepted,
      duplicateAcknowledgedCount: totalDuplicates,
      retryableCount: totalRetryable,
      permanentlyFailedCount: totalPermanent,
      requiresReauth: requiresReauth,
      isNetworkUnavailable: networkUnavailable,
      shouldStopTracking: shouldStopTracking,
      stopReason: stopReason,
      message: finalMessage,
    );
  }

  @override
  Future<int> retryFailedEvents({bool includePermanentlyFailed = false}) async {
    await initialize();
    return _store.resetEventsForRetry(
      includePermanentlyFailed: includePermanentlyFailed,
    );
  }

  @override
  Future<int> purgeSyncedHistory() async {
    await initialize();
    return _store.pruneSyncedEventsOnly(
      maxTotalEvents: 0,
      syncedRetentionHours: 0,
      now: DateTime.now().add(const Duration(seconds: 1)),
    );
  }

  @override
  Future<SyncQueueSummary> getQueueSummary() async {
    await initialize();
    return _store.readSummary(config: _cachedConfig);
  }

  @override
  Future<List<GpsLocationEvent>> listRecentEvents({
    EventSyncStatus? filter,
    int limit = 60,
  }) async {
    await initialize();
    return _store.listRecentEvents(filter: filter, limit: limit);
  }

  double _haversineMeters(
    double lat1,
    double lon1,
    double lat2,
    double lon2,
  ) {
    const double earthRadiusMeters = 6371000.0;
    final double dLat = (lat2 - lat1) * pi / 180.0;
    final double dLon = (lon2 - lon1) * pi / 180.0;
    final double a = sin(dLat / 2) * sin(dLat / 2) +
        cos(lat1 * pi / 180.0) *
            cos(lat2 * pi / 180.0) *
            sin(dLon / 2) *
            sin(dLon / 2);
    final double c = 2 * atan2(sqrt(a), sqrt(1 - a));
    return earthRadiusMeters * c;
  }
}

final localEventStoreProvider = Provider<LocalEventStore>(
  (Ref ref) => SqfliteEventStore(),
);

final syncRemoteDataSourceProvider = Provider<SyncRemoteDataSource>(
  (Ref ref) => SyncRemoteDataSource(ref.watch(dioClientProvider)),
);

final syncRepositoryProvider = Provider<SyncRepository>((Ref ref) {
  return SyncRepositoryImpl(
    store: ref.watch(localEventStoreProvider),
    remoteDataSource: ref.watch(syncRemoteDataSourceProvider),
    storageService: ref.watch(secureStorageProvider),
  );
});
