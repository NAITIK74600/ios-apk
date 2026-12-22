import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/services/platform_bridge_service.dart';
import '../../../core/services/sse_event_service.dart';
import '../../../core/storage/secure_storage_service.dart';
import '../../authentication/presentation/auth_controller.dart';
import '../data/notifications_repository.dart';
import '../domain/notification_models.dart';

const Set<String> noisyTelemetryEventTypes = <String>{
  'GPS_RESTORED',
  'OFFICE_LOCATION_VERIFIED',
  'NETWORK_RESTORED',
  'OFFICE_NETWORK_AUTH',
  'ATTENDANCE_RESTORED',
  'RETURN',
  'SYSTEM_DAILY_CUTOFF',
  'TEST_PUSH',
  'ATTENDANCE_WARNING_15',
  'ATTENDANCE_WARNING_60',
};

/// Filters noisy telemetry/test/duplicate/dismissed items cleanly and overlays sticky read state.
List<AppNotificationItem> sanitizeNotificationFeed({
  required List<AppNotificationItem> rawItems,
  Set<String> dismissedIds = const <String>{},
  Set<String> stickyReadIds = const <String>{},
  bool unreadOnly = false,
}) {
  final seenKeys = <String>{};
  final result = <AppNotificationItem>[];

  for (final raw in rawItems) {
    final cleanId = raw.id.trim();
    if (cleanId.isEmpty || dismissedIds.contains(cleanId)) {
      continue;
    }
    final eventTypeUpper = (raw.eventType ?? '').trim().toUpperCase();
    final reasonUpper = (raw.reasonCode ?? '').trim().toUpperCase();
    if (eventTypeUpper.isNotEmpty &&
        (noisyTelemetryEventTypes.contains(eventTypeUpper) ||
            eventTypeUpper.startsWith('GPS_') ||
            eventTypeUpper.startsWith('NETWORK_') ||
            eventTypeUpper.startsWith('TEST_'))) {
      continue;
    }
    if (reasonUpper == 'SYSTEM_DAILY_CUTOFF') {
      continue;
    }
    final cleanTitle = raw.title.trim();
    final cleanMessage = raw.message.trim();
    final titleLower = cleanTitle.toLowerCase();
    if (cleanTitle.isEmpty ||
        cleanMessage.isEmpty ||
        titleLower == 'notification' ||
        titleLower.contains('push test') ||
        titleLower.contains('test notification')) {
      continue;
    }

    final semanticKey =
        '$eventTypeUpper::${cleanTitle.toLowerCase()}::${cleanMessage.toLowerCase()}';
    if (!seenKeys.add(semanticKey)) {
      continue;
    }

    final item = stickyReadIds.contains(cleanId) && !raw.read
        ? raw.copyWith(read: true)
        : raw;

    if (unreadOnly && item.read) {
      continue;
    }
    result.add(item);
  }
  return result;
}

class NotificationsState {
  const NotificationsState({
    this.items = const <AppNotificationItem>[],
    this.unreadCount = 0,
    this.selectedCategory = 'all',
    this.unreadOnly = false,
    this.preferences = const NotificationPreferences(),
    this.soundMuted = false,
    this.vibrationEnabled = true,
    this.osNotificationsEnabled = true,
  });

  final List<AppNotificationItem> items;
  final int unreadCount;
  final String selectedCategory;
  final bool unreadOnly;
  final NotificationPreferences preferences;
  final bool soundMuted;
  final bool vibrationEnabled;
  final bool osNotificationsEnabled;

  NotificationsState copyWith({
    List<AppNotificationItem>? items,
    int? unreadCount,
    String? selectedCategory,
    bool? unreadOnly,
    NotificationPreferences? preferences,
    bool? soundMuted,
    bool? vibrationEnabled,
    bool? osNotificationsEnabled,
  }) {
    return NotificationsState(
      items: items ?? this.items,
      unreadCount: unreadCount ?? this.unreadCount,
      selectedCategory: selectedCategory ?? this.selectedCategory,
      unreadOnly: unreadOnly ?? this.unreadOnly,
      preferences: preferences ?? this.preferences,
      soundMuted: soundMuted ?? this.soundMuted,
      vibrationEnabled: vibrationEnabled ?? this.vibrationEnabled,
      osNotificationsEnabled:
          osNotificationsEnabled ?? this.osNotificationsEnabled,
    );
  }
}

class NotificationsController extends AsyncNotifier<NotificationsState> {
  StreamSubscription<String>? _sseSub;
  Set<String> _knownUnreadIds = <String>{};
  bool _initialLoaded = false;
  bool _osPermissionPrompted = false;

  NotificationsRepository get _repo => ref.read(notificationsRepositoryProvider);

  String get _accountKey {
    final empId = ref.read(authControllerProvider).user?.employeeId ?? '';
    return empId.trim().isEmpty ? 'default' : empId.trim();
  }

  @override
  Future<NotificationsState> build() async {
    _sseSub?.cancel();
    _sseSub = ref.read(realtimeSyncServiceProvider).events.listen((String evt) {
      // Only genuine notification stream pushes may fire sound/local banner alerts.
      // Generic 'changed' ticks refresh the list silently without ghost chimes.
      if (evt == 'notification') {
        unawaited(refresh(fromLivePush: true));
      } else if (evt == 'changed') {
        unawaited(refresh(fromLivePush: false));
      }
    });
    ref.onDispose(() {
      _sseSub?.cancel();
    });
    return _fetch(
      category: 'all',
      unreadOnly: false,
      announceNewArrivals: false,
    );
  }

  Future<NotificationsState> _fetch({
    required String category,
    required bool unreadOnly,
    bool announceNewArrivals = false,
  }) async {
    final feed = await _repo.listNotifications(
      category: category,
      unreadOnly: unreadOnly,
    );
    NotificationPreferences prefs = const NotificationPreferences();
    try {
      prefs = await _repo.getPreferences();
    } catch (_) {}

    final store = ref.read(biometricStorageProvider);
    final bridge = ref.read(platformBridgeProvider);
    final acct = _accountKey;
    final results = await Future.wait<dynamic>(<Future<dynamic>>[
      store.isNotificationSoundMuted(),
      store.isNotificationVibrationEnabled(),
      store.readDismissedNotificationIds(acct),
      store.readLocalReadNotificationIds(acct),
      store.readChimedNotificationIds(acct),
      bridge.areNotificationsEnabled(),
    ]);
    final muted = results[0] as bool;
    final vibe = results[1] as bool;
    final dismissedIds = results[2] as Set<String>;
    final stickyReadIds = results[3] as Set<String>;
    final chimedIds = results[4] as Set<String>;
    final osEnabled = results[5] as bool;

    final cleanedItems = sanitizeNotificationFeed(
      rawItems: feed.items,
      dismissedIds: dismissedIds,
      stickyReadIds: stickyReadIds,
      unreadOnly: unreadOnly,
    );

    final unreadItems =
        cleanedItems.where((AppNotificationItem n) => !n.read).toList();
    final currentUnreadIds =
        unreadItems.map((AppNotificationItem n) => n.id).toSet();

    final now = DateTime.now();
    if (_initialLoaded && announceNewArrivals) {
      final eligibleNewAlerts = unreadItems.where((AppNotificationItem n) {
        if (_knownUnreadIds.contains(n.id) || chimedIds.contains(n.id)) {
          return false;
        }
        final createdAt = n.createdAt;
        if (createdAt == null) return false;
        return now.difference(createdAt).inMinutes.abs() <= 5;
      }).toList();

      if (eligibleNewAlerts.isNotEmpty) {
        await store.addChimedNotificationIds(
          acct,
          eligibleNewAlerts.map((AppNotificationItem n) => n.id),
        );
        final top = eligibleNewAlerts.first;
        final isAnnouncement =
            top.category.toLowerCase().contains('announcement');
        final bridge = ref.read(platformBridgeProvider);
        if (!muted) {
          unawaited(
            bridge.playNotificationChime(
              type: isAnnouncement ? 'announcement' : 'notification',
            ),
          );
        }
        if (vibe) {
          unawaited(HapticFeedback.mediumImpact());
        }
        unawaited(
          bridge.showLocalNotification(
            id: top.id.hashCode & 0x7fffffff,
            title: top.title,
            body: top.message,
            playSound: !muted,
            enableVibration: vibe,
          ),
        );
      }
    }

    _initialLoaded = true;
    _knownUnreadIds = currentUnreadIds;

    final int cleanUnreadCount;
    if (category == 'all') {
      cleanUnreadCount = unreadItems.length;
    } else {
      cleanUnreadCount = mathMaxZero(
        unreadItems.length > feed.unreadCount ? unreadItems.length : feed.unreadCount,
      );
    }

    unawaited(bridge.syncAppBadgeCount(cleanUnreadCount));

    return NotificationsState(
      items: cleanedItems,
      unreadCount: cleanUnreadCount,
      selectedCategory: category,
      unreadOnly: unreadOnly,
      preferences: prefs,
      soundMuted: muted,
      vibrationEnabled: vibe,
      osNotificationsEnabled: osEnabled,
    );
  }

  Future<void> ensureOsPermissionAndSync() async {
    if (_osPermissionPrompted) return;
    _osPermissionPrompted = true;
    final bridge = ref.read(platformBridgeProvider);
    var enabled = await bridge.areNotificationsEnabled();
    if (!enabled) {
      enabled = await bridge.requestNotificationPermission();
    }
    final cur = state.valueOrNull;
    if (cur != null && cur.osNotificationsEnabled != enabled) {
      state = AsyncData<NotificationsState>(
        cur.copyWith(osNotificationsEnabled: enabled),
      );
    }
    await refresh(fromLivePush: false);
  }

  Future<void> recheckOsPermission() async {
    final enabled =
        await ref.read(platformBridgeProvider).areNotificationsEnabled();
    final cur = state.valueOrNull;
    if (cur != null && cur.osNotificationsEnabled != enabled) {
      state = AsyncData<NotificationsState>(
        cur.copyWith(osNotificationsEnabled: enabled),
      );
    }
  }

  Future<bool> enableOsNotifications() async {
    final bridge = ref.read(platformBridgeProvider);
    var enabled = await bridge.requestNotificationPermission();
    if (!enabled) {
      await bridge.openAppNotificationSettings();
      enabled = await bridge.areNotificationsEnabled();
    }
    final cur = state.valueOrNull;
    if (cur != null) {
      state = AsyncData<NotificationsState>(
        cur.copyWith(osNotificationsEnabled: enabled),
      );
      if (enabled && !cur.soundMuted) {
        unawaited(bridge.playNotificationChime(type: 'success'));
      }
    }
    return enabled;
  }

  int mathMaxZero(int v) => v < 0 ? 0 : v;

  Future<void> refresh({bool fromLivePush = false}) async {
    final cur = state.valueOrNull ?? const NotificationsState();
    try {
      final next = await _fetch(
        category: cur.selectedCategory,
        unreadOnly: cur.unreadOnly,
        announceNewArrivals: fromLivePush,
      );
      state = AsyncData<NotificationsState>(next);
    } catch (e, st) {
      if (!state.hasValue) {
        state = AsyncError<NotificationsState>(e, st);
      }
    }
  }

  Future<void> setFilter({String? category, bool? unreadOnly}) async {
    final cur = state.valueOrNull ?? const NotificationsState();
    final nextCat = category ?? cur.selectedCategory;
    final nextUnread = unreadOnly ?? cur.unreadOnly;
    state = AsyncData<NotificationsState>(
      cur.copyWith(selectedCategory: nextCat, unreadOnly: nextUnread),
    );
    final fresh = await _fetch(
      category: nextCat,
      unreadOnly: nextUnread,
      announceNewArrivals: false,
    );
    state = AsyncData<NotificationsState>(fresh);
  }

  Future<void> toggleSoundMuted() async {
    final cur = state.valueOrNull ?? const NotificationsState();
    final nextMuted = !cur.soundMuted;
    await ref.read(biometricStorageProvider).setNotificationSoundMuted(nextMuted);
    state = AsyncData<NotificationsState>(cur.copyWith(soundMuted: nextMuted));
    if (!nextMuted) {
      await ref
          .read(platformBridgeProvider)
          .playNotificationChime(type: 'success');
    }
  }

  Future<void> toggleVibrationEnabled() async {
    final cur = state.valueOrNull ?? const NotificationsState();
    final nextVibe = !cur.vibrationEnabled;
    await ref
        .read(biometricStorageProvider)
        .setNotificationVibrationEnabled(nextVibe);
    state = AsyncData<NotificationsState>(
      cur.copyWith(vibrationEnabled: nextVibe),
    );
    if (nextVibe) {
      await HapticFeedback.lightImpact();
    }
  }

  Future<void> markAsRead(String id) async {
    final cur = state.valueOrNull;
    if (cur == null) return;
    _knownUnreadIds.remove(id);
    await ref
        .read(biometricStorageProvider)
        .addLocalReadNotificationIds(_accountKey, <String>[id]);
    final updated = cur.items
        .map((AppNotificationItem n) => n.id == id ? n.copyWith(read: true) : n)
        .toList();
    final nextUnread = updated.where((AppNotificationItem n) => !n.read).length;
    state = AsyncData<NotificationsState>(
      cur.copyWith(items: updated, unreadCount: nextUnread),
    );
    unawaited(ref.read(platformBridgeProvider).syncAppBadgeCount(nextUnread));
    try {
      await _repo.markAsRead(id);
    } catch (_) {}
  }

  Future<void> markAllAsRead() async {
    final cur = state.valueOrNull;
    if (cur == null) return;
    _knownUnreadIds.clear();
    await ref.read(biometricStorageProvider).addLocalReadNotificationIds(
          _accountKey,
          cur.items.map((AppNotificationItem n) => n.id),
        );
    final updated = cur.items
        .map((AppNotificationItem n) => n.copyWith(read: true))
        .toList();
    state = AsyncData<NotificationsState>(
      cur.copyWith(items: updated, unreadCount: 0),
    );
    unawaited(ref.read(platformBridgeProvider).syncAppBadgeCount(0));
    try {
      await _repo.markAllAsRead();
    } catch (_) {}
  }

  Future<void> deleteItem(String id) async {
    final cur = state.valueOrNull;
    if (cur == null) return;
    _knownUnreadIds.remove(id);
    await ref
        .read(biometricStorageProvider)
        .addDismissedNotificationIds(_accountKey, <String>[id]);
    final updated =
        cur.items.where((AppNotificationItem n) => n.id != id).toList();
    final nextUnread = updated.where((AppNotificationItem n) => !n.read).length;
    state = AsyncData<NotificationsState>(
      cur.copyWith(items: updated, unreadCount: nextUnread),
    );
    unawaited(ref.read(platformBridgeProvider).syncAppBadgeCount(nextUnread));
    try {
      await _repo.deleteNotification(id);
    } catch (_) {}
  }

  Future<void> clearAll() async {
    final cur = state.valueOrNull;
    if (cur == null) return;
    _knownUnreadIds.clear();
    await ref.read(biometricStorageProvider).addDismissedNotificationIds(
          _accountKey,
          cur.items.map((AppNotificationItem n) => n.id),
        );
    state = AsyncData<NotificationsState>(
      cur.copyWith(items: const <AppNotificationItem>[], unreadCount: 0),
    );
    unawaited(ref.read(platformBridgeProvider).syncAppBadgeCount(0));
    try {
      await _repo.clearAll();
    } catch (_) {}
  }

  Future<void> updatePreferences(NotificationPreferences nextPrefs) async {
    final saved = await _repo.updatePreferences(nextPrefs);
    final cur = state.valueOrNull ?? const NotificationsState();
    state = AsyncData<NotificationsState>(cur.copyWith(preferences: saved));
  }
}

final notificationsControllerProvider =
    AsyncNotifierProvider<NotificationsController, NotificationsState>(
  NotificationsController.new,
);
