import 'dart:math';

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../domain/gps_location_event.dart';
import '../domain/local_event_store.dart';

class SqfliteEventStore implements LocalEventStore {
  SqfliteEventStore({this.databaseName = 'edufyi_gps_events.db'});

  static const String _tableName = 'gps_location_events';
  static const int _schemaVersion = 1;

  final String databaseName;
  Database? _db;

  Future<Database> _ensureDb() async {
    if (_db != null && _db!.isOpen) {
      return _db!;
    }
    final dbDir = await getDatabasesPath();
    final dbPath = p.join(dbDir, databaseName);

    _db = await openDatabase(
      dbPath,
      version: _schemaVersion,
      onCreate: (Database db, int version) async {
        final batch = db.batch();
        batch.execute('''
          CREATE TABLE $_tableName (
            event_id TEXT PRIMARY KEY,
            employee_id TEXT NOT NULL,
            device_registration_id TEXT NOT NULL,
            tracking_session_id TEXT NOT NULL,
            latitude REAL NOT NULL,
            longitude REAL NOT NULL,
            accuracy REAL NOT NULL,
            altitude REAL,
            speed REAL,
            is_mocked INTEGER NOT NULL DEFAULT 0,
            captured_at_ms INTEGER NOT NULL,
            captured_at_iso TEXT NOT NULL,
            sync_status TEXT NOT NULL,
            attempt_count INTEGER NOT NULL DEFAULT 0,
            next_retry_at_ms INTEGER,
            last_attempt_at_ms INTEGER,
            synced_at_ms INTEGER,
            last_error_code TEXT,
            last_error_message TEXT,
            created_at_ms INTEGER NOT NULL
          )
        ''');
        batch.execute(
          'CREATE INDEX idx_gps_events_sync_due ON $_tableName (sync_status, next_retry_at_ms, captured_at_ms)',
        );
        batch.execute(
          'CREATE INDEX idx_gps_events_emp_time ON $_tableName (employee_id, captured_at_ms DESC)',
        );
        batch.execute(
          'CREATE INDEX idx_gps_events_session ON $_tableName (tracking_session_id)',
        );
        await batch.commit(noResult: true);
      },
    );

    // Recover any records left in `syncing` state if app crashed mid-upload.
    await _db!.rawUpdate(
      'UPDATE $_tableName SET sync_status = ? WHERE sync_status = ?',
      <Object?>[
        EventSyncStatus.pending.wireValue,
        EventSyncStatus.syncing.wireValue,
      ],
    );

    return _db!;
  }

  @override
  Future<void> initialize() async {
    await _ensureDb();
  }

  @override
  Future<GpsLocationEvent?> getLatestCapturedEvent(String employeeId) async {
    final db = await _ensureDb();
    final rows = await db.query(
      _tableName,
      where: 'employee_id = ?',
      whereArgs: <Object?>[employeeId.trim().toUpperCase()],
      orderBy: 'captured_at_ms DESC',
      limit: 1,
    );
    if (rows.isEmpty) {
      return null;
    }
    return GpsLocationEvent.fromSqliteMap(rows.first);
  }

  @override
  Future<void> insertEvent(GpsLocationEvent event) async {
    final db = await _ensureDb();
    await db.insert(
      _tableName,
      event.toSqliteMap(),
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
  }

  @override
  Future<List<GpsLocationEvent>> fetchUploadBatch({
    required int limit,
    required DateTime now,
    bool ignoreRetryDelay = false,
  }) async {
    final db = await _ensureDb();
    final nowMs = now.toUtc().millisecondsSinceEpoch;
    final rows = ignoreRetryDelay
        ? await db.query(
            _tableName,
            where: 'sync_status IN (?, ?)',
            whereArgs: <Object?>[
              EventSyncStatus.pending.wireValue,
              EventSyncStatus.failedRetryable.wireValue,
            ],
            orderBy: 'captured_at_ms ASC',
            limit: limit,
          )
        : await db.query(
            _tableName,
            where:
                '(sync_status = ?) OR (sync_status = ? AND (next_retry_at_ms IS NULL OR next_retry_at_ms <= ?))',
            whereArgs: <Object?>[
              EventSyncStatus.pending.wireValue,
              EventSyncStatus.failedRetryable.wireValue,
              nowMs,
            ],
            orderBy: 'captured_at_ms ASC',
            limit: limit,
          );

    return rows.map(GpsLocationEvent.fromSqliteMap).toList(growable: false);
  }

  @override
  Future<void> markEventsSyncing(
    List<String> eventIds,
    DateTime attemptTime,
  ) async {
    if (eventIds.isEmpty) {
      return;
    }
    final db = await _ensureDb();
    final attemptMs = attemptTime.toUtc().millisecondsSinceEpoch;
    final batch = db.batch();
    for (final id in eventIds) {
      batch.update(
        _tableName,
        <String, Object?>{
          'sync_status': EventSyncStatus.syncing.wireValue,
          'last_attempt_at_ms': attemptMs,
        },
        where: 'event_id = ?',
        whereArgs: <Object?>[id],
      );
    }
    await batch.commit(noResult: true);
  }

  @override
  Future<void> markEventsSynced(
    List<String> eventIds,
    DateTime syncedAt,
  ) async {
    if (eventIds.isEmpty) {
      return;
    }
    final db = await _ensureDb();
    final syncedMs = syncedAt.toUtc().millisecondsSinceEpoch;
    final batch = db.batch();
    for (final id in eventIds) {
      batch.update(
        _tableName,
        <String, Object?>{
          'sync_status': EventSyncStatus.synced.wireValue,
          'synced_at_ms': syncedMs,
          'next_retry_at_ms': null,
          'last_error_code': null,
          'last_error_message': null,
        },
        where: 'event_id = ?',
        whereArgs: <Object?>[id],
      );
    }
    await batch.commit(noResult: true);
  }

  @override
  Future<void> revertSyncingToPending(List<String> eventIds) async {
    if (eventIds.isEmpty) {
      return;
    }
    final db = await _ensureDb();
    final batch = db.batch();
    for (final id in eventIds) {
      batch.update(
        _tableName,
        <String, Object?>{'sync_status': EventSyncStatus.pending.wireValue},
        where: 'event_id = ? AND sync_status = ?',
        whereArgs: <Object?>[id, EventSyncStatus.syncing.wireValue],
      );
    }
    await batch.commit(noResult: true);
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
    if (eventIds.isEmpty) {
      return;
    }
    final db = await _ensureDb();
    final placeholders = List<String>.filled(eventIds.length, '?').join(',');
    final rows = await db.rawQuery(
      'SELECT event_id, attempt_count FROM $_tableName WHERE event_id IN ($placeholders)',
      eventIds,
    );

    final nowMs = now.toUtc().millisecondsSinceEpoch;
    final batch = db.batch();
    for (final row in rows) {
      final id = (row['event_id'] ?? '').toString();
      final nextAttempt = ((row['attempt_count'] as num?)?.toInt() ?? 0) + 1;
      final expSeconds = min(
        maxBackoffSeconds,
        baseBackoffSeconds * (1 << min(nextAttempt - 1, 10)),
      );
      final nextRetryMs = nowMs + expSeconds * 1000;

      batch.update(
        _tableName,
        <String, Object?>{
          'sync_status': EventSyncStatus.failedRetryable.wireValue,
          'attempt_count': nextAttempt,
          'next_retry_at_ms': nextRetryMs,
          'last_attempt_at_ms': nowMs,
          'last_error_code': code,
          'last_error_message': message,
        },
        where: 'event_id = ?',
        whereArgs: <Object?>[id],
      );
    }
    await batch.commit(noResult: true);
  }

  @override
  Future<void> markEventPermanentlyFailed({
    required String eventId,
    required String code,
    required String message,
    required DateTime now,
  }) async {
    final db = await _ensureDb();
    final nowMs = now.toUtc().millisecondsSinceEpoch;
    await db.rawUpdate(
      '''
      UPDATE $_tableName
      SET sync_status = ?,
          attempt_count = attempt_count + 1,
          next_retry_at_ms = NULL,
          last_attempt_at_ms = ?,
          last_error_code = ?,
          last_error_message = ?
      WHERE event_id = ?
      ''',
      <Object?>[
        EventSyncStatus.permanentlyFailed.wireValue,
        nowMs,
        code,
        message,
        eventId,
      ],
    );
  }

  @override
  Future<int> resetEventsForRetry({
    bool includePermanentlyFailed = false,
  }) async {
    final db = await _ensureDb();
    if (includePermanentlyFailed) {
      return db.rawUpdate(
        '''
        UPDATE $_tableName
        SET sync_status = ?, next_retry_at_ms = NULL
        WHERE sync_status IN (?, ?)
        ''',
        <Object?>[
          EventSyncStatus.pending.wireValue,
          EventSyncStatus.failedRetryable.wireValue,
          EventSyncStatus.permanentlyFailed.wireValue,
        ],
      );
    }
    return db.rawUpdate(
      '''
      UPDATE $_tableName
      SET sync_status = ?, next_retry_at_ms = NULL
      WHERE sync_status = ?
      ''',
      <Object?>[
        EventSyncStatus.pending.wireValue,
        EventSyncStatus.failedRetryable.wireValue,
      ],
    );
  }

  @override
  Future<int> pruneSyncedEventsOnly({
    required int maxTotalEvents,
    required int syncedRetentionHours,
    required DateTime now,
  }) async {
    final db = await _ensureDb();
    int removed = 0;

    final cutoffMs = now
        .toUtc()
        .subtract(Duration(hours: syncedRetentionHours))
        .millisecondsSinceEpoch;
    removed += await db.delete(
      _tableName,
      where: 'sync_status = ? AND captured_at_ms < ?',
      whereArgs: <Object?>[EventSyncStatus.synced.wireValue, cutoffMs],
    );

    final totalCount = Sqflite.firstIntValue(
          await db.rawQuery('SELECT COUNT(*) FROM $_tableName'),
        ) ??
        0;

    if (totalCount > maxTotalEvents) {
      final excess = totalCount - maxTotalEvents;
      removed += await db.rawDelete(
        '''
        DELETE FROM $_tableName
        WHERE event_id IN (
          SELECT event_id FROM $_tableName
          WHERE sync_status = ?
          ORDER BY captured_at_ms ASC
          LIMIT ?
        )
        ''',
        <Object?>[EventSyncStatus.synced.wireValue, excess],
      );
    }

    return removed;
  }

  @override
  Future<SyncQueueSummary> readSummary({
    required SyncStorageConfig config,
  }) async {
    final db = await _ensureDb();
    final countsRows = await db.rawQuery(
      'SELECT sync_status, COUNT(*) AS cnt FROM $_tableName GROUP BY sync_status',
    );
    final counts = <String, int>{};
    for (final row in countsRows) {
      final k = (row['sync_status'] ?? '').toString();
      final c = (row['cnt'] as num?)?.toInt() ?? 0;
      counts[k] = c;
    }

    final pending = counts[EventSyncStatus.pending.wireValue] ?? 0;
    final syncing = counts[EventSyncStatus.syncing.wireValue] ?? 0;
    final synced = counts[EventSyncStatus.synced.wireValue] ?? 0;
    final retryable = counts[EventSyncStatus.failedRetryable.wireValue] ?? 0;
    final permFailed =
        counts[EventSyncStatus.permanentlyFailed.wireValue] ?? 0;
    final total = pending + syncing + synced + retryable + permFailed;

    DateTime? readAggDate(List<Map<String, Object?>> rows, String col) {
      if (rows.isEmpty) {
        return null;
      }
      final raw = rows.first[col];
      if (raw is num && raw.toInt() > 0) {
        return DateTime.fromMillisecondsSinceEpoch(raw.toInt(), isUtc: true)
            .toLocal();
      }
      return null;
    }

    final oldestUnsynced = await db.rawQuery(
      'SELECT MIN(captured_at_ms) AS m FROM $_tableName WHERE sync_status IN (?, ?, ?)',
      <Object?>[
        EventSyncStatus.pending.wireValue,
        EventSyncStatus.syncing.wireValue,
        EventSyncStatus.failedRetryable.wireValue,
      ],
    );
    final lastSynced = await db.rawQuery(
      'SELECT MAX(synced_at_ms) AS m FROM $_tableName WHERE sync_status = ?',
      <Object?>[EventSyncStatus.synced.wireValue],
    );
    final nextRetry = await db.rawQuery(
      'SELECT MIN(next_retry_at_ms) AS m FROM $_tableName WHERE sync_status = ? AND next_retry_at_ms IS NOT NULL',
      <Object?>[EventSyncStatus.failedRetryable.wireValue],
    );

    final unsyncedAndPermCount = total - synced;
    final bool limitReached = unsyncedAndPermCount >= config.maxTotalEvents;

    return SyncQueueSummary(
      totalEvents: total,
      pendingCount: pending,
      syncingCount: syncing,
      syncedCount: synced,
      failedRetryableCount: retryable,
      permanentlyFailedCount: permFailed,
      oldestPendingAt: readAggDate(oldestUnsynced, 'm'),
      lastSyncedAt: readAggDate(lastSynced, 'm'),
      nextRetryAt: readAggDate(nextRetry, 'm'),
      isStorageLimitReached: limitReached,
      storageWarningMessage: limitReached
          ? 'Offline queue has reached ${config.maxTotalEvents} unsynchronized/retained events. Unsynced events are preserved and never silently dropped.'
          : null,
    );
  }

  @override
  Future<List<GpsLocationEvent>> listRecentEvents({
    EventSyncStatus? filter,
    int limit = 60,
  }) async {
    final db = await _ensureDb();
    final rows = filter != null
        ? await db.query(
            _tableName,
            where: 'sync_status = ?',
            whereArgs: <Object?>[filter.wireValue],
            orderBy: 'captured_at_ms DESC',
            limit: limit,
          )
        : await db.query(
            _tableName,
            orderBy: 'captured_at_ms DESC',
            limit: limit,
          );
    return rows.map(GpsLocationEvent.fromSqliteMap).toList(growable: false);
  }

  @override
  Future<void> close() async {
    final existing = _db;
    _db = null;
    if (existing != null && existing.isOpen) {
      await existing.close();
    }
  }
}
