import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:edufyi_hr_gps_companion/core/constants/api_constants.dart';
import 'package:edufyi_hr_gps_companion/core/network/dio_client.dart';
import 'package:edufyi_hr_gps_companion/core/storage/secure_storage_service.dart';
import 'package:edufyi_hr_gps_companion/core/utils/jwt_utils.dart';
import 'package:edufyi_hr_gps_companion/features/authentication/domain/auth_session.dart';
import 'package:edufyi_hr_gps_companion/features/authentication/domain/auth_state.dart';
import 'package:edufyi_hr_gps_companion/features/authentication/presentation/auth_controller.dart';
import 'package:edufyi_hr_gps_companion/features/device/domain/registered_device_session.dart';
import 'package:edufyi_hr_gps_companion/features/location/domain/location_reading.dart';
import 'package:edufyi_hr_gps_companion/features/sync/data/sync_remote_data_source.dart';
import 'package:edufyi_hr_gps_companion/features/sync/data/sync_repository_impl.dart';
import 'package:edufyi_hr_gps_companion/features/sync/domain/gps_location_event.dart';
import 'package:edufyi_hr_gps_companion/features/sync/domain/local_event_store.dart';
import 'package:edufyi_hr_gps_companion/features/sync/presentation/sync_controller.dart';
import 'package:edufyi_hr_gps_companion/shared/models/employee_user.dart';

class _TestAuthController extends AuthController {
  _TestAuthController(this._initial);

  final AuthState _initial;

  @override
  AuthState build() => _initial;

  @override
  Future<void> bootstrapSession() async {}
}

class _InMemorySyncStorage implements SecureStorageService {
  int _seq = 1;
  int? _maxEvents;
  int? _batchSize;
  int? _retentionHours;

  @override
  Future<void> clearAuthSession() async {}

  @override
  Future<String> createEventUuid() async => 'evt-unit-${_seq++}';

  @override
  Future<String> getOrCreateDeviceUuid() async => 'companion-test-uuid-0001';

  @override
  Future<String> getOrCreateTrackingSessionId() async => 'trk-test-session-1';

  @override
  Future<String?> readAccessToken() async => null;

  @override
  Future<String?> readActiveTrackingSessionId() async => 'trk-test-session-1';

  @override
  Future<String?> readApiBaseUrl() async => null;

  @override
  Future<Map<String, dynamic>?> readDeviceSessionMap() async => null;

  @override
  Future<double?> readLocationAccuracyThresholdMeters() async => 50.0;

  @override
  Future<int?> readLocationIntervalSeconds() async => 30;

  @override
  Future<Map<String, int>> readSyncPreferences() async => <String, int>{
        if (_maxEvents != null) 'maxEvents': _maxEvents!,
        if (_batchSize != null) 'batchSize': _batchSize!,
        if (_retentionHours != null) 'retentionHours': _retentionHours!,
      };

  @override
  Future<Map<String, dynamic>?> readUserMap() async => null;

  @override
  Future<String?> readVerifiedEmployeeId() async => 'ETS21201';

  @override
  Future<void> saveAccessToken(String token) async {}

  @override
  Future<void> saveActiveTrackingSessionId(String? sessionId) async {}

  @override
  Future<void> saveApiBaseUrl(String? url) async {}

  @override
  Future<void> saveDeviceSessionMap(Map<String, dynamic> sessionMap) async {}

  @override
  Future<void> saveLocationAccuracyThresholdMeters(double meters) async {}

  @override
  Future<void> saveLocationIntervalSeconds(int seconds) async {}

  @override
  Future<void> saveSyncPreferences({
    required int maxEvents,
    required int batchSize,
    required int retentionHours,
  }) async {
    _maxEvents = maxEvents;
    _batchSize = batchSize;
    _retentionHours = retentionHours;
  }

  @override
  Future<void> saveUserMap(Map<String, dynamic> user) async {}

  @override
  Future<void> saveVerifiedEmployeeId(String employeeId) async {}
}

class _InMemoryLocalEventStore implements LocalEventStore {
  final Map<String, GpsLocationEvent> _rows = <String, GpsLocationEvent>{};

  @override
  Future<void> initialize() async {
    for (final entry in _rows.entries.toList()) {
      if (entry.value.syncStatus == EventSyncStatus.syncing) {
        _rows[entry.key] = entry.value.copyWith(
          syncStatus: EventSyncStatus.pending,
        );
      }
    }
  }

  @override
  Future<void> insertEvent(GpsLocationEvent event) async {
    _rows.putIfAbsent(event.eventId, () => event);
  }

  @override
  Future<GpsLocationEvent?> getLatestCapturedEvent(String employeeId) async {
    final matching = _rows.values
        .where(
          (GpsLocationEvent e) =>
              e.employeeId == employeeId.trim().toUpperCase(),
        )
        .toList()
      ..sort(
        (GpsLocationEvent a, GpsLocationEvent b) =>
            b.capturedAt.compareTo(a.capturedAt),
      );
    return matching.isEmpty ? null : matching.first;
  }

  @override
  Future<List<GpsLocationEvent>> fetchUploadBatch({
    required int limit,
    required DateTime now,
    bool ignoreRetryDelay = false,
  }) async {
    final candidates = _rows.values.where((GpsLocationEvent e) {
      if (e.syncStatus == EventSyncStatus.pending) {
        return true;
      }
      if (e.syncStatus == EventSyncStatus.failedRetryable) {
        if (ignoreRetryDelay || e.nextRetryAt == null) {
          return true;
        }
        return !e.nextRetryAt!.isAfter(now);
      }
      return false;
    }).toList()
      ..sort(
        (GpsLocationEvent a, GpsLocationEvent b) =>
            a.capturedAt.compareTo(b.capturedAt),
      );

    return candidates.take(limit).toList(growable: false);
  }

  @override
  Future<void> markEventsSyncing(
    List<String> eventIds,
    DateTime attemptTime,
  ) async {
    for (final id in eventIds) {
      final row = _rows[id];
      if (row != null) {
        _rows[id] = row.copyWith(
          syncStatus: EventSyncStatus.syncing,
          lastAttemptAt: attemptTime,
        );
      }
    }
  }

  @override
  Future<void> markEventsSynced(
    List<String> eventIds,
    DateTime syncedAt,
  ) async {
    for (final id in eventIds) {
      final row = _rows[id];
      if (row != null) {
        _rows[id] = row.copyWith(
          syncStatus: EventSyncStatus.synced,
          syncedAt: syncedAt,
          clearNextRetryAt: true,
          clearError: true,
        );
      }
    }
  }

  @override
  Future<void> revertSyncingToPending(List<String> eventIds) async {
    for (final id in eventIds) {
      final row = _rows[id];
      if (row != null && row.syncStatus == EventSyncStatus.syncing) {
        _rows[id] = row.copyWith(syncStatus: EventSyncStatus.pending);
      }
    }
  }

  @override
  Future<void> markEventsRetryable(
    List<String> eventIds, {
    required String code,
    required String message,
    required int baseBackoffSeconds,
    required int maxBackoffSeconds,
    required DateTime now,
  }) async {
    for (final id in eventIds) {
      final row = _rows[id];
      if (row != null) {
        final nextAttempt = row.attemptCount + 1;
        final delaySec = min(
          maxBackoffSeconds,
          baseBackoffSeconds * (1 << min(nextAttempt - 1, 10)),
        );
        _rows[id] = row.copyWith(
          syncStatus: EventSyncStatus.failedRetryable,
          attemptCount: nextAttempt,
          nextRetryAt: now.add(Duration(seconds: delaySec)),
          lastAttemptAt: now,
          lastErrorCode: code,
          lastErrorMessage: message,
        );
      }
    }
  }

  @override
  Future<void> markEventPermanentlyFailed({
    required String eventId,
    required String code,
    required String message,
    required DateTime now,
  }) async {
    final row = _rows[eventId];
    if (row != null) {
      _rows[eventId] = row.copyWith(
        syncStatus: EventSyncStatus.permanentlyFailed,
        attemptCount: row.attemptCount + 1,
        clearNextRetryAt: true,
        lastAttemptAt: now,
        lastErrorCode: code,
        lastErrorMessage: message,
      );
    }
  }

  @override
  Future<int> resetEventsForRetry({
    bool includePermanentlyFailed = false,
  }) async {
    int count = 0;
    for (final entry in _rows.entries.toList()) {
      final status = entry.value.syncStatus;
      if (status == EventSyncStatus.failedRetryable ||
          (includePermanentlyFailed &&
              status == EventSyncStatus.permanentlyFailed)) {
        _rows[entry.key] = entry.value.copyWith(
          syncStatus: EventSyncStatus.pending,
          clearNextRetryAt: true,
        );
        count += 1;
      }
    }
    return count;
  }

  @override
  Future<int> pruneSyncedEventsOnly({
    required int maxTotalEvents,
    required int syncedRetentionHours,
    required DateTime now,
  }) async {
    int removed = 0;
    final cutoff = now.subtract(Duration(hours: syncedRetentionHours));
    _rows.removeWhere((String _, GpsLocationEvent e) {
      if (e.syncStatus == EventSyncStatus.synced &&
          e.capturedAt.isBefore(cutoff)) {
        removed += 1;
        return true;
      }
      return false;
    });

    if (_rows.length > maxTotalEvents) {
      final excess = _rows.length - maxTotalEvents;
      final syncedOldestFirst = _rows.values
          .where((GpsLocationEvent e) => e.syncStatus == EventSyncStatus.synced)
          .toList()
        ..sort(
          (GpsLocationEvent a, GpsLocationEvent b) =>
              a.capturedAt.compareTo(b.capturedAt),
        );

      for (final item in syncedOldestFirst.take(excess)) {
        _rows.remove(item.eventId);
        removed += 1;
      }
    }
    return removed;
  }

  @override
  Future<SyncQueueSummary> readSummary({required SyncStorageConfig config}) async {
    int pending = 0;
    int syncing = 0;
    int synced = 0;
    int retryable = 0;
    int permFailed = 0;
    DateTime? oldestPending;
    DateTime? lastSynced;
    DateTime? nextRetry;

    for (final e in _rows.values) {
      switch (e.syncStatus) {
        case EventSyncStatus.pending:
          pending += 1;
          if (oldestPending == null || e.capturedAt.isBefore(oldestPending)) {
            oldestPending = e.capturedAt;
          }
          break;
        case EventSyncStatus.syncing:
          syncing += 1;
          if (oldestPending == null || e.capturedAt.isBefore(oldestPending)) {
            oldestPending = e.capturedAt;
          }
          break;
        case EventSyncStatus.synced:
          synced += 1;
          if (e.syncedAt != null &&
              (lastSynced == null || e.syncedAt!.isAfter(lastSynced))) {
            lastSynced = e.syncedAt;
          }
          break;
        case EventSyncStatus.failedRetryable:
          retryable += 1;
          if (e.nextRetryAt != null &&
              (nextRetry == null || e.nextRetryAt!.isBefore(nextRetry))) {
            nextRetry = e.nextRetryAt;
          }
          break;
        case EventSyncStatus.permanentlyFailed:
          permFailed += 1;
          break;
      }
    }

    final unsyncedTotal = _rows.length - synced;
    final limitReached = unsyncedTotal >= config.maxTotalEvents;

    return SyncQueueSummary(
      totalEvents: _rows.length,
      pendingCount: pending,
      syncingCount: syncing,
      syncedCount: synced,
      failedRetryableCount: retryable,
      permanentlyFailedCount: permFailed,
      oldestPendingAt: oldestPending,
      lastSyncedAt: lastSynced,
      nextRetryAt: nextRetry,
      isStorageLimitReached: limitReached,
      storageWarningMessage: limitReached
          ? 'Offline queue has reached ${config.maxTotalEvents} retained/unsynced events. Unsynced events are preserved.'
          : null,
    );
  }

  @override
  Future<List<GpsLocationEvent>> listRecentEvents({
    EventSyncStatus? filter,
    int limit = 60,
  }) async {
    final rows = _rows.values
        .where((GpsLocationEvent e) => filter == null || e.syncStatus == filter)
        .toList()
      ..sort(
        (GpsLocationEvent a, GpsLocationEvent b) =>
            b.capturedAt.compareTo(a.capturedAt),
      );
    return rows.take(limit).toList(growable: false);
  }

  @override
  Future<void> close() async {}
}

class _StubSyncAdapter implements HttpClientAdapter {
  _StubSyncAdapter(this._handler);

  final Future<ResponseBody> Function(RequestOptions opts, dynamic body)
      _handler;

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    dynamic decoded = options.data;
    if (decoded is String && decoded.isNotEmpty) {
      try {
        decoded = jsonDecode(decoded);
      } catch (_) {}
    }
    return _handler(options, decoded);
  }
}

ResponseBody _jsonResponse(int statusCode, Map<String, dynamic> body) {
  return ResponseBody.fromString(
    jsonEncode(body),
    statusCode,
    headers: <String, List<String>>{
      Headers.contentTypeHeader: <String>[Headers.jsonContentType],
    },
  );
}

LocationReading _sampleReading(
  DateTime timestamp, {
  double lat = 12.935242,
  double lng = 77.624481,
  double accuracy = 14.0,
}) {
  return LocationReading(
    latitude: lat,
    longitude: lng,
    accuracyMeters: accuracy,
    timestamp: timestamp,
    receivedAt: timestamp,
    accuracyThresholdMeters: 50.0,
    accuracyQuality: LocationAccuracyQuality.good,
    verificationEligibility: GeofenceVerificationEligibility.verifiedFix,
  );
}

AuthState _signedInState() {
  return AuthState.authenticated(
    AuthSession(
      token: 'synthetic.jwt.token',
      employeeIdVerified: true,
      jwtClaims: JwtClaims(
        sub: 'u-emp-1',
        role: 'employee',
        jti: 'jti-sync-1',
        expiresAt: DateTime.now().add(const Duration(days: 10)),
      ),
      deviceSession: const RegisteredDeviceSession(
        id: 'reg-device-001',
        employeeId: 'ETS21201',
        userId: 'u-emp-1',
        deviceId: 'companion-test-uuid-0001',
        deviceModel: 'Pixel 8',
        androidVersion: 'Android 14',
        appVersion: '1.0.0+1',
        platform: 'android',
        status: 'active',
        sessionBound: true,
        isCurrentDevice: true,
      ),
      user: const EmployeeUser(
        id: 'u-emp-1',
        employeeId: 'ETS21201',
        name: 'Aarav Sharma',
        displayName: 'Aarav Sharma',
        email: 'aarav@edufyitech.in',
        role: 'employee',
        department: 'Engineering',
        designation: 'Software Engineer',
        campus: 'Ignite Campus',
        status: 'active',
        mustChangePassword: false,
        permissions: <String>[],
      ),
    ),
  );
}

void main() {
  group('Offline Storage & Sync Engine', () {
    late _InMemoryLocalEventStore store;
    late _InMemorySyncStorage secureStorage;

    setUp(() {
      store = _InMemoryLocalEventStore();
      secureStorage = _InMemorySyncStorage();
    });

    test('deduplicates redundant stationary writes and queues offline fixes cleanly',
        () async {
      final dio = Dio(BaseOptions(baseUrl: 'https://edufyione.edufyitech.in/api/v1'));
      final repo = SyncRepositoryImpl(
        store: store,
        remoteDataSource: SyncRemoteDataSource(dio),
        storageService: secureStorage,
      );

      final t0 = DateTime.utc(2026, 12, 5, 6, 0, 0);
      final r1 = await repo.recordLocationReading(
        reading: _sampleReading(t0),
        employeeId: 'ETS21201',
        deviceRegistrationId: 'reg-device-001',
        trackingSessionId: 'trk-1',
      );
      expect(r1.stored, isTrue);

      // Exact duplicate timestamp skipped
      final dupTs = await repo.recordLocationReading(
        reading: _sampleReading(t0),
        employeeId: 'ETS21201',
        deviceRegistrationId: 'reg-device-001',
        trackingSessionId: 'trk-1',
      );
      expect(dupTs.stored, isFalse);

      // Stationary burst (<5s & <2m) skipped
      final stationaryBurst = await repo.recordLocationReading(
        reading: _sampleReading(t0.add(const Duration(seconds: 2))),
        employeeId: 'ETS21201',
        deviceRegistrationId: 'reg-device-001',
        trackingSessionId: 'trk-1',
      );
      expect(stationaryBurst.stored, isFalse);

      // Distinct fix 30s later stored cleanly with preserved original timestamp
      final t1 = t0.add(const Duration(seconds: 30));
      final r2 = await repo.recordLocationReading(
        reading: _sampleReading(t1, lat: 12.935500),
        employeeId: 'ETS21201',
        deviceRegistrationId: 'reg-device-001',
        trackingSessionId: 'trk-1',
      );
      expect(r2.stored, isTrue);
      expect(r2.event?.capturedAt, t1);

      final summary = await repo.getQueueSummary();
      expect(summary.pendingCount, 2);
      expect(summary.syncedCount, 0);
    });

    test('handles batch sync, server duplicates, permanent failures, exponential backoff, and app restart',
        () async {
      int httpCalls = 0;
      bool forceServerError = true;

      final dio = Dio(BaseOptions(baseUrl: 'https://edufyione.edufyitech.in/api/v1'));
      dio.httpClientAdapter = _StubSyncAdapter((RequestOptions opts, dynamic body) async {
        httpCalls += 1;
        if (forceServerError) {
          return _jsonResponse(503, <String, dynamic>{
            'success': false,
            'error': <String, dynamic>{
              'code': 'SERVICE_UNAVAILABLE',
              'message': 'Mongo temporarily busy.',
            },
          });
        }
        final sent = (body['events'] as List<dynamic>).cast<Map<String, dynamic>>();
        expect(sent.length, 3);
        return _jsonResponse(200, <String, dynamic>{
          'success': true,
          'data': <String, dynamic>{
            'processedCount': 3,
            'acceptedIds': <String>[sent[0]['eventId'] as String],
            'duplicateIds': <String>[sent[1]['eventId'] as String],
            'rejected': <Map<String, dynamic>>[
              <String, dynamic>{
                'eventId': sent[2]['eventId'] as String,
                'code': 'INVALID_COORDINATES',
                'message': 'Test permanent rejection',
                'permanent': true,
              },
            ],
            'retryableIds': const <String>[],
          },
        });
      });

      final repo = SyncRepositoryImpl(
        store: store,
        remoteDataSource: SyncRemoteDataSource(dio),
        storageService: secureStorage,
      );

      final base = DateTime.now().toUtc().subtract(const Duration(minutes: 10));
      await repo.recordLocationReading(
        reading: _sampleReading(base),
        employeeId: 'ETS21201',
        deviceRegistrationId: 'reg-device-001',
        trackingSessionId: 'trk-1',
      );
      await repo.recordLocationReading(
        reading: _sampleReading(base.add(const Duration(seconds: 30))),
        employeeId: 'ETS21201',
        deviceRegistrationId: 'reg-device-001',
        trackingSessionId: 'trk-1',
      );
      await repo.recordLocationReading(
        reading: _sampleReading(base.add(const Duration(seconds: 60))),
        employeeId: 'ETS21201',
        deviceRegistrationId: 'reg-device-001',
        trackingSessionId: 'trk-1',
      );

      // First upload hits 503 -> exponential backoff scheduled
      final failOutcome = await repo.flushPendingEvents(
        deviceId: 'companion-test-uuid-0001',
        deviceRegistrationId: 'reg-device-001',
      );
      expect(failOutcome.retryableCount, 3);
      var summary = await repo.getQueueSummary();
      expect(summary.failedRetryableCount, 3);
      expect(summary.nextRetryAt, isNotNull);

      // Calling without forceIgnoreBackoff respects backoff timer (zero HTTP calls!)
      final callsBefore = httpCalls;
      await repo.flushPendingEvents(
        deviceId: 'companion-test-uuid-0001',
        deviceRegistrationId: 'reg-device-001',
        forceIgnoreBackoff: false,
      );
      expect(httpCalls, callsBefore);

      // Simulate app restart recovery of a crashed `syncing` event
      await store.markEventsSyncing(<String>['evt-unit-1'], DateTime.now());
      final restartedRepo = SyncRepositoryImpl(
        store: store,
        remoteDataSource: SyncRemoteDataSource(dio),
        storageService: secureStorage,
      );
      await restartedRepo.initialize();
      final afterRestart = await restartedRepo.listRecentEvents();
      expect(
        afterRestart.every(
          (GpsLocationEvent e) => e.syncStatus != EventSyncStatus.syncing,
        ),
        isTrue,
      );

      // Server recovers -> batch processes 1 accepted, 1 idempotent duplicate, 1 permanent fail
      forceServerError = false;
      final successOutcome = await restartedRepo.flushPendingEvents(
        deviceId: 'companion-test-uuid-0001',
        deviceRegistrationId: 'reg-device-001',
        forceIgnoreBackoff: true,
      );
      expect(successOutcome.acceptedCount, 1);
      expect(successOutcome.duplicateAcknowledgedCount, 1);
      expect(successOutcome.permanentlyFailedCount, 1);

      summary = await restartedRepo.getQueueSummary();
      expect(summary.syncedCount, 2);
      expect(summary.permanentlyFailedCount, 1);
      expect(summary.uploadableCount, 0);
    });

    test('storage limits prune synced history only and never silently discard unsynced events',
        () async {
      await store.initialize();
      final config = const SyncStorageConfig(maxTotalEvents: 2);
      final t0 = DateTime.utc(2026, 12, 5, 8, 0, 0);

      for (int i = 0; i < 4; i++) {
        await store.insertEvent(
          GpsLocationEvent(
            eventId: 'evt-unsynced-$i',
            employeeId: 'ETS21201',
            deviceRegistrationId: 'reg-device-001',
            latitude: 12.935 + i * 0.001,
            longitude: 77.624,
            accuracy: 10.0,
            capturedAt: t0.add(Duration(seconds: i * 30)),
            trackingSessionId: 'trk-1',
            syncStatus: EventSyncStatus.pending,
            createdAt: t0,
          ),
        );
      }

      final pruned = await store.pruneSyncedEventsOnly(
        maxTotalEvents: config.maxTotalEvents,
        syncedRetentionHours: 72,
        now: DateTime.now(),
      );
      expect(pruned, 0);

      final summary = await store.readSummary(config: config);
      expect(summary.pendingCount, 4);
      expect(summary.isStorageLimitReached, isTrue);
      expect(summary.storageWarningMessage, isNotNull);
    });

    test('SyncController queues offline events and auto-flushes on reconnect',
        () async {
      int batchUploadCount = 0;
      final dio = Dio(BaseOptions(baseUrl: 'https://edufyione.edufyitech.in/api/v1'));
      dio.httpClientAdapter = _StubSyncAdapter((RequestOptions opts, dynamic body) async {
        expect(opts.path.endsWith(ApiConstants.gpsEventsBatch), isTrue);
        batchUploadCount += 1;
        final events = (body['events'] as List<dynamic>).cast<Map<String, dynamic>>();
        return _jsonResponse(200, <String, dynamic>{
          'success': true,
          'data': <String, dynamic>{
            'processedCount': events.length,
            'acceptedIds': events.map((Map<String, dynamic> e) => e['eventId'] as String).toList(),
            'duplicateIds': const <String>[],
            'rejected': const <Map<String, dynamic>>[],
            'retryableIds': const <String>[],
          },
        });
      });

      final container = ProviderContainer(
        overrides: [
          dioClientProvider.overrideWithValue(dio),
          secureStorageProvider.overrideWithValue(secureStorage),
          localEventStoreProvider.overrideWithValue(store),
          authControllerProvider.overrideWith(
            () => _TestAuthController(_signedInState()),
          ),
        ],
      );
      addTearDown(container.dispose);

      final notifier = container.read(syncControllerProvider.notifier);
      await Future<void>.delayed(Duration.zero);

      await notifier.onConnectivityChanged(false);
      final t0 = DateTime.now().toUtc().subtract(const Duration(minutes: 10));
      await notifier.recordCapturedReading(
        reading: _sampleReading(t0),
        employeeId: 'ETS21201',
        deviceRegistrationId: 'reg-device-001',
        trackingSessionId: 'trk-test-session-1',
        isOnline: false,
      );
      await notifier.recordCapturedReading(
        reading: _sampleReading(t0.add(const Duration(seconds: 30)), lat: 12.936),
        employeeId: 'ETS21201',
        deviceRegistrationId: 'reg-device-001',
        trackingSessionId: 'trk-test-session-1',
        isOnline: false,
      );

      expect(batchUploadCount, 0);
      expect(container.read(syncControllerProvider).summary.pendingCount, 2);

      // Reconnecting automatically flushes the offline queue in one batch
      await notifier.onConnectivityChanged(true);
      expect(batchUploadCount, 1);
      final finalState = container.read(syncControllerProvider);
      expect(finalState.summary.pendingCount, 0);
      expect(finalState.summary.syncedCount, 2);
    });

    test('permanently failed event ledger retains server error metadata cleanly',
        () async {
      final t0 = DateTime.utc(2026, 12, 5, 9, 0, 0);
      await store.insertEvent(
        GpsLocationEvent(
          eventId: 'evt-perm-fail-999',
          employeeId: 'ETS21201',
          deviceRegistrationId: 'reg-device-001',
          latitude: 12.935242,
          longitude: 77.624481,
          accuracy: 14.0,
          capturedAt: t0,
          trackingSessionId: 'trk-1',
          syncStatus: EventSyncStatus.permanentlyFailed,
          attemptCount: 1,
          lastErrorCode: 'MOCK_LOCATION_REJECTED',
          lastErrorMessage: 'Rejected mock provider fix.',
          createdAt: t0,
        ),
      );

      final summary = await store.readSummary(config: const SyncStorageConfig());
      expect(summary.permanentlyFailedCount, 1);
      final recent = await store.listRecentEvents(limit: 5);
      expect(recent.first.lastErrorCode, 'MOCK_LOCATION_REJECTED');
      expect(recent.first.lastErrorMessage, 'Rejected mock provider fix.');
    });
  });
}
