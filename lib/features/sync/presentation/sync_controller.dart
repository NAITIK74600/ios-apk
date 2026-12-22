import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/storage/secure_storage_service.dart';
import '../../authentication/presentation/auth_controller.dart';
import '../../location/domain/location_reading.dart';
import '../../tracking/domain/background_tracking_state.dart';
import '../../tracking/presentation/background_tracking_controller.dart';
import '../data/sync_repository_impl.dart';
import '../domain/gps_location_event.dart';
import '../domain/sync_repository.dart';

class SyncController extends Notifier<SyncEngineState> {
  bool _initScheduled = false;
  Timer? _retryTimer;

  SyncRepository get _repository => ref.read(syncRepositoryProvider);

  @override
  SyncEngineState build() {
    ref.onDispose(() {
      _retryTimer?.cancel();
    });

    if (!_initScheduled) {
      _initScheduled = true;
      Future<void>.microtask(_initialize);
    }

    return const SyncEngineState();
  }

  Future<void> _initialize() async {
    try {
      await _repository.initialize();
      await refreshQueueState();

      final auth = ref.read(authControllerProvider);
      if (auth.isAuthenticated &&
          auth.isDeviceBound &&
          state.isOnline &&
          state.summary.uploadableCount > 0) {
        await syncNow(forceIgnoreBackoff: false);
      }
    } catch (_) {
      // Safe fallback when SQLite plugin is unavailable in unit widget runners.
    }
  }

  Future<void> refreshQueueState() async {
    try {
      final config = await _repository.getStorageConfig();
      final summary = await _repository.getQueueSummary();
      final recent = await _repository.listRecentEvents(limit: 50);

      state = state.copyWith(
        config: config,
        summary: summary,
        recentEvents: recent,
      );

      _scheduleNextBackoffRetry(summary.nextRetryAt);
    } catch (_) {}
  }

  Future<void> recordCapturedReading({
    required LocationReading reading,
    required String employeeId,
    required String deviceRegistrationId,
    required String trackingSessionId,
    required bool isOnline,
  }) async {
    try {
      final outcome = await _repository.recordLocationReading(
        reading: reading,
        employeeId: employeeId,
        deviceRegistrationId: deviceRegistrationId,
        trackingSessionId: trackingSessionId,
      );

      if (!outcome.stored) {
        state = state.copyWith(
          isOnline: isOnline,
          skippedWritesCount: state.skippedWritesCount + 1,
          lastRunMessage: outcome.skipReason ?? state.lastRunMessage,
        );
        return;
      }

      await refreshQueueState();
      state = state.copyWith(isOnline: isOnline);

      if (isOnline && !state.isSyncing && state.summary.pendingCount > 0) {
        await syncNow(forceIgnoreBackoff: false);
      }
    } catch (_) {}
  }

  Future<void> onConnectivityChanged(bool isOnline) async {
    final wasOnline = state.isOnline;
    state = state.copyWith(isOnline: isOnline);

    if (!isOnline) {
      _retryTimer?.cancel();
      _retryTimer = null;
      state = state.copyWith(
        lastRunMessage:
            'Offline: new location events are queued safely in SQLite.',
      );
      return;
    }

    if (!wasOnline && isOnline) {
      await refreshQueueState();
      if (state.summary.uploadableCount > 0) {
        await syncNow(forceIgnoreBackoff: true);
      }
    }
  }

  Future<void> syncNow({bool forceIgnoreBackoff = true}) async {
    if (state.isSyncing) {
      return;
    }

    final auth = ref.read(authControllerProvider);
    final deviceSession = auth.session?.deviceSession;
    if (!auth.isAuthenticated || deviceSession == null || !deviceSession.isActive) {
      state = state.copyWith(
        lastRunMessage:
            'Sign in with a bound device session to upload buffered events.',
      );
      return;
    }

    state = state.copyWith(isSyncing: true, clearError: true);

    try {
      final deviceId =
          await ref.read(secureStorageProvider).getOrCreateDeviceUuid();
      final outcome = await _repository.flushPendingEvents(
        deviceId: deviceId,
        deviceRegistrationId: deviceSession.registrationId,
        forceIgnoreBackoff: forceIgnoreBackoff,
      );

      final summary = await _repository.getQueueSummary();
      final recent = await _repository.listRecentEvents(limit: 50);

      state = state.copyWith(
        isSyncing: false,
        isOnline: !outcome.isNetworkUnavailable,
        summary: summary,
        recentEvents: recent,
        lastRunMessage: outcome.message,
        lastErrorMessage:
            (outcome.retryableCount > 0 || outcome.permanentlyFailedCount > 0)
                ? outcome.message
                : null,
        clearError: outcome.retryableCount == 0 &&
            outcome.permanentlyFailedCount == 0 &&
            !outcome.requiresReauth,
        lastSyncCompletedAt:
            (outcome.acceptedCount + outcome.duplicateAcknowledgedCount) > 0
                ? DateTime.now()
                : state.lastSyncCompletedAt,
      );

      _scheduleNextBackoffRetry(summary.nextRetryAt);

      if (outcome.shouldStopTracking) {
        await ref.read(backgroundTrackingControllerProvider.notifier).stopTracking(
              reason: outcome.stopReason == 'PUNCHED_OUT'
                  ? TrackingStopReason.punchedOut
                  : TrackingStopReason.notAuthorized,
              message: outcome.stopReason == 'PUNCHED_OUT'
                  ? 'Shift punch-out detected during sync. Background tracking stopped.'
                  : 'Tracking authorization ended on backend.',
            );
      }
    } catch (e) {
      state = state.copyWith(
        isSyncing: false,
        lastErrorMessage: e.toString(),
      );
    }
  }

  Future<void> retryFailed({bool includePermanentlyFailed = false}) async {
    final resetCount = await _repository.retryFailedEvents(
      includePermanentlyFailed: includePermanentlyFailed,
    );
    await refreshQueueState();
    if (resetCount > 0) {
      await syncNow(forceIgnoreBackoff: true);
    }
  }

  Future<int> purgeSyncedHistory() async {
    final deleted = await _repository.purgeSyncedHistory();
    await refreshQueueState();
    state = state.copyWith(
      lastRunMessage:
          'Purged $deleted synced event(s). All unsynchronized events remain safe.',
    );
    return deleted;
  }

  Future<void> updateStorageConfig(SyncStorageConfig newConfig) async {
    final saved = await _repository.saveStorageConfig(newConfig);
    await refreshQueueState();
    state = state.copyWith(
      config: saved,
      lastRunMessage:
          'Updated offline queue limits (Max: ${saved.maxTotalEvents}, Batch: ${saved.batchSize}).',
    );
  }

  void _scheduleNextBackoffRetry(DateTime? nextRetryAt) {
    _retryTimer?.cancel();
    _retryTimer = null;
    if (nextRetryAt == null || !state.isOnline) {
      return;
    }

    final delay = nextRetryAt.difference(DateTime.now());
    final bounded = delay.isNegative
        ? const Duration(seconds: 2)
        : (delay > const Duration(minutes: 10)
            ? const Duration(minutes: 10)
            : delay + const Duration(milliseconds: 250));

    _retryTimer = Timer(bounded, () {
      unawaited(syncNow(forceIgnoreBackoff: false));
    });
  }
}

final syncControllerProvider =
    NotifierProvider<SyncController, SyncEngineState>(
  SyncController.new,
);
