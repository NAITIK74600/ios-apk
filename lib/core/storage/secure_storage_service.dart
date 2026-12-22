import 'dart:convert';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../constants/storage_keys.dart';

class SecureStorageService {
  SecureStorageService({FlutterSecureStorage? storage})
      : _hasInjectedStorage = storage != null,
        _storage = storage ??
            const FlutterSecureStorage(
              aOptions: AndroidOptions(
                encryptedSharedPreferences: true,
                resetOnError: true,
              ),
            );

  static const FlutterSecureStorage _legacyStorage = FlutterSecureStorage(
    aOptions: AndroidOptions(),
  );

  final FlutterSecureStorage _storage;
  final bool _hasInjectedStorage;

  Future<String?> _safeRead(String key) async {
    try {
      final primary = await _storage.read(key: key);
      if (primary != null && primary.isNotEmpty) {
        return primary;
      }
    } on PlatformException {
      await Future<void>.delayed(const Duration(milliseconds: 60));
      try {
        final retry = await _storage.read(key: key);
        if (retry != null && retry.isNotEmpty) {
          return retry;
        }
      } on PlatformException {
        // Fall through to legacy migration check below.
      }
    }

    if (_hasInjectedStorage) {
      return null;
    }

    // Transparently migrate keys persisted before encryptedSharedPreferences was enabled.
    try {
      final legacyVal = await _legacyStorage.read(key: key);
      if (legacyVal != null && legacyVal.isNotEmpty) {
        try {
          await _storage.write(key: key, value: legacyVal);
          await _legacyStorage.delete(key: key);
        } catch (_) {}
        return legacyVal;
      }
    } catch (_) {}
    return null;
  }

  Future<void> saveAccessToken(String token) async {
    await _storage.write(key: StorageKeys.accessToken, value: token);
  }

  Future<String?> readAccessToken() async {
    final token = await _safeRead(StorageKeys.accessToken);
    if (token == null || token.trim().isEmpty) {
      return null;
    }
    return token.trim();
  }

  Future<void> saveUserMap(Map<String, dynamic> user) async {
    await _storage.write(
      key: StorageKeys.cachedUser,
      value: jsonEncode(user),
    );
  }

  Future<Map<String, dynamic>?> readUserMap() async {
    final raw = await _safeRead(StorageKeys.cachedUser);
    if (raw == null || raw.trim().isEmpty) {
      return null;
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return decoded;
      }
    } catch (_) {
      await _storage.delete(key: StorageKeys.cachedUser);
    }
    return null;
  }

  Future<void> saveVerifiedEmployeeId(String employeeId) async {
    await _storage.write(
      key: StorageKeys.verifiedEmployeeId,
      value: employeeId.trim().toUpperCase(),
    );
  }

  Future<String?> readVerifiedEmployeeId() async {
    final value = await _safeRead(StorageKeys.verifiedEmployeeId);
    if (value == null || value.trim().isEmpty) {
      return null;
    }
    return value.trim().toUpperCase();
  }

  Future<void> saveDeviceSessionMap(Map<String, dynamic> sessionMap) async {
    await _storage.write(
      key: StorageKeys.deviceSession,
      value: jsonEncode(sessionMap),
    );
  }

  Future<Map<String, dynamic>?> readDeviceSessionMap() async {
    final raw = await _safeRead(StorageKeys.deviceSession);
    if (raw == null || raw.trim().isEmpty) {
      return null;
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return decoded;
      }
    } catch (_) {
      await _storage.delete(key: StorageKeys.deviceSession);
    }
    return null;
  }

  Future<String> getOrCreateDeviceUuid() async {
    final existing = await _safeRead(StorageKeys.deviceUuid);
    if (existing != null && existing.trim().isNotEmpty) {
      return existing.trim();
    }
    final generated = _generateUuidV4();
    await _storage.write(key: StorageKeys.deviceUuid, value: generated);
    return generated;
  }

  Future<String?> readApiBaseUrl() async {
    final value = await _safeRead(StorageKeys.apiBaseUrl);
    if (value == null || value.trim().isEmpty) {
      return null;
    }
    return value.trim();
  }

  Future<void> saveApiBaseUrl(String? url) async {
    if (url == null || url.trim().isEmpty) {
      await _storage.delete(key: StorageKeys.apiBaseUrl);
      return;
    }
    await _storage.write(key: StorageKeys.apiBaseUrl, value: url.trim());
  }

  Future<int?> readLocationIntervalSeconds() async {
    final raw = await _safeRead(
      StorageKeys.locationUpdateIntervalSeconds,
    );
    if (raw == null || raw.trim().isEmpty) {
      return null;
    }
    return int.tryParse(raw.trim());
  }

  Future<void> saveLocationIntervalSeconds(int seconds) async {
    await _storage.write(
      key: StorageKeys.locationUpdateIntervalSeconds,
      value: seconds.toString(),
    );
  }

  Future<double?> readLocationAccuracyThresholdMeters() async {
    final raw = await _safeRead(
      StorageKeys.locationAccuracyThresholdMeters,
    );
    if (raw == null || raw.trim().isEmpty) {
      return null;
    }
    return double.tryParse(raw.trim());
  }

  Future<void> saveLocationAccuracyThresholdMeters(double meters) async {
    await _storage.write(
      key: StorageKeys.locationAccuracyThresholdMeters,
      value: meters.toString(),
    );
  }

  Future<String?> readActiveTrackingSessionId() async {
    final value = await _safeRead(
      StorageKeys.activeTrackingSessionId,
    );
    if (value == null || value.trim().isEmpty) {
      return null;
    }
    return value.trim();
  }

  Future<void> saveActiveTrackingSessionId(String? sessionId) async {
    if (sessionId == null || sessionId.trim().isEmpty) {
      await _storage.delete(key: StorageKeys.activeTrackingSessionId);
      return;
    }
    await _storage.write(
      key: StorageKeys.activeTrackingSessionId,
      value: sessionId.trim(),
    );
  }

  Future<String> getOrCreateTrackingSessionId() async {
    final existing = await readActiveTrackingSessionId();
    if (existing != null && existing.isNotEmpty) {
      return existing;
    }
    final created = 'trk_${_generateUuidV4()}';
    await saveActiveTrackingSessionId(created);
    return created;
  }

  Future<String> createEventUuid() async => 'evt_${_generateUuidV4()}';

  Future<Map<String, int>> readSyncPreferences() async {
    final rawMax = await _safeRead(StorageKeys.syncMaxEventsLimit);
    final rawBatch = await _safeRead(StorageKeys.syncBatchSize);
    final rawRetention = await _safeRead(StorageKeys.syncRetentionHours);
    return <String, int>{
      if (int.tryParse(rawMax ?? '') != null)
        'maxEvents': int.parse(rawMax!),
      if (int.tryParse(rawBatch ?? '') != null)
        'batchSize': int.parse(rawBatch!),
      if (int.tryParse(rawRetention ?? '') != null)
        'retentionHours': int.parse(rawRetention!),
    };
  }

  Future<void> saveSyncPreferences({
    required int maxEvents,
    required int batchSize,
    required int retentionHours,
  }) async {
    await Future.wait<void>(<Future<void>>[
      _storage.write(
        key: StorageKeys.syncMaxEventsLimit,
        value: maxEvents.toString(),
      ),
      _storage.write(
        key: StorageKeys.syncBatchSize,
        value: batchSize.toString(),
      ),
      _storage.write(
        key: StorageKeys.syncRetentionHours,
        value: retentionHours.toString(),
      ),
    ]);
  }

  Future<void> clearAuthSession() async {
    await Future.wait<void>(<Future<void>>[
      _storage.delete(key: StorageKeys.accessToken),
      _storage.delete(key: StorageKeys.cachedUser),
      _storage.delete(key: StorageKeys.verifiedEmployeeId),
      _storage.delete(key: StorageKeys.deviceSession),
      _storage.delete(key: StorageKeys.activeTrackingSessionId),
    ]);
  }

  String _generateUuidV4() {
    final random = Random.secure();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;

    String hex(int byte) => byte.toRadixString(16).padLeft(2, '0');
    final buffer = StringBuffer();
    for (var i = 0; i < 16; i++) {
      if (i == 4 || i == 6 || i == 8 || i == 10) {
        buffer.write('-');
      }
      buffer.write(hex(bytes[i]));
    }
    return buffer.toString();
  }
}

/// Separate preference store for Remember Me, Biometric Passkeys & Sound Alerts
/// so mock `SecureStorageService` fakes in unit tests stay untouched.
class BiometricAndPreferenceStorage {
  BiometricAndPreferenceStorage({FlutterSecureStorage? storage})
      : _hasInjectedStorage = storage != null,
        _storage = storage ??
            const FlutterSecureStorage(
              aOptions: AndroidOptions(
                encryptedSharedPreferences: true,
                resetOnError: true,
              ),
            );

  static const FlutterSecureStorage _legacyStorage = FlutterSecureStorage(
    aOptions: AndroidOptions(),
  );

  final FlutterSecureStorage _storage;
  final bool _hasInjectedStorage;

  Future<String?> _safeRead(String key) async {
    try {
      final primary = await _storage.read(key: key);
      if (primary != null && primary.isNotEmpty) {
        return primary;
      }
    } catch (_) {}

    if (_hasInjectedStorage) {
      return null;
    }

    try {
      final legacyVal = await _legacyStorage.read(key: key);
      if (legacyVal != null && legacyVal.isNotEmpty) {
        try {
          await _storage.write(key: key, value: legacyVal);
          await _legacyStorage.delete(key: key);
        } catch (_) {}
        return legacyVal;
      }
    } catch (_) {}
    return null;
  }

  Future<void> saveRememberMeIdentifier(String? identifier) async {
    try {
      final clean = identifier?.trim() ?? '';
      if (clean.isEmpty) {
        await _storage.delete(key: StorageKeys.rememberMeIdentifier);
        return;
      }
      await _storage.write(
        key: StorageKeys.rememberMeIdentifier,
        value: clean,
      );
    } catch (_) {}
  }

  Future<String?> readRememberMeIdentifier() async {
    final value = await _safeRead(StorageKeys.rememberMeIdentifier);
    if (value == null || value.trim().isEmpty) return null;
    return value.trim();
  }

  Future<void> saveBiometricCredentials({
    required String identifier,
    required String password,
  }) async {
    try {
      await Future.wait<void>(<Future<void>>[
        _storage.write(key: StorageKeys.biometricEnabled, value: 'true'),
        _storage.write(
          key: StorageKeys.biometricIdentifier,
          value: identifier.trim(),
        ),
        _storage.write(key: StorageKeys.biometricPassword, value: password),
      ]);
    } catch (_) {}
  }

  Future<({String identifier, String password})?>
      readBiometricCredentials() async {
    if (!await isBiometricUnlockEnabled()) return null;
    final id = await _safeRead(StorageKeys.biometricIdentifier);
    final pass = await _safeRead(StorageKeys.biometricPassword);
    if (id == null || id.trim().isEmpty || pass == null || pass.isEmpty) {
      return null;
    }
    return (identifier: id.trim(), password: pass);
  }

  Future<bool> isBiometricUnlockEnabled() async {
    return (await _safeRead(StorageKeys.biometricEnabled)) == 'true';
  }

  Future<void> clearBiometricCredentials() async {
    try {
      await Future.wait<void>(<Future<void>>[
        _storage.delete(key: StorageKeys.biometricEnabled),
        _storage.delete(key: StorageKeys.biometricIdentifier),
        _storage.delete(key: StorageKeys.biometricPassword),
      ]);
    } catch (_) {}
  }

  Future<bool> isNotificationSoundMuted() async {
    return (await _safeRead(StorageKeys.notificationSoundMuted)) == 'true';
  }

  Future<void> setNotificationSoundMuted(bool muted) async {
    try {
      await _storage.write(
        key: StorageKeys.notificationSoundMuted,
        value: muted ? 'true' : 'false',
      );
    } catch (_) {}
  }

  Future<bool> isNotificationVibrationEnabled() async {
    final val = await _safeRead(StorageKeys.notificationVibrationEnabled);
    return val != 'false';
  }

  Future<void> setNotificationVibrationEnabled(bool enabled) async {
    try {
      await _storage.write(
        key: StorageKeys.notificationVibrationEnabled,
        value: enabled ? 'true' : 'false',
      );
    } catch (_) {}
  }

  String _scopedKey(String baseKey, String accountKey) {
    final clean = accountKey.trim().toUpperCase().replaceAll(
          RegExp(r'[^A-Z0-9_-]'),
          '_',
        );
    return clean.isEmpty ? baseKey : '${baseKey}_$clean';
  }

  Future<Set<String>> _readIdSet(String key) async {
    final raw = await _safeRead(key);
    if (raw == null || raw.isEmpty) return <String>{};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List<dynamic>) {
        return decoded
            .map((dynamic e) => e.toString().trim())
            .where((String e) => e.isNotEmpty)
            .toSet();
      }
    } catch (_) {}
    return <String>{};
  }

  Future<void> _addIdsToSet(String key, Iterable<String> ids) async {
    final incoming =
        ids.map((String s) => s.trim()).where((String s) => s.isNotEmpty);
    if (incoming.isEmpty) return;
    try {
      final existing = (await _readIdSet(key)).toList();
      final combined = <String>[...existing];
      for (final id in incoming) {
        if (!combined.contains(id)) combined.add(id);
      }
      final trimmed = combined.length > 300
          ? combined.sublist(combined.length - 300)
          : combined;
      await _storage.write(key: key, value: jsonEncode(trimmed));
    } catch (_) {}
  }

  Future<Set<String>> readDismissedNotificationIds(String accountKey) =>
      _readIdSet(_scopedKey(StorageKeys.dismissedNotificationIds, accountKey));

  Future<void> addDismissedNotificationIds(
    String accountKey,
    Iterable<String> ids,
  ) =>
      _addIdsToSet(
        _scopedKey(StorageKeys.dismissedNotificationIds, accountKey),
        ids,
      );

  Future<Set<String>> readLocalReadNotificationIds(String accountKey) =>
      _readIdSet(_scopedKey(StorageKeys.readNotificationIds, accountKey));

  Future<void> addLocalReadNotificationIds(
    String accountKey,
    Iterable<String> ids,
  ) =>
      _addIdsToSet(
        _scopedKey(StorageKeys.readNotificationIds, accountKey),
        ids,
      );

  Future<Set<String>> readChimedNotificationIds(String accountKey) =>
      _readIdSet(_scopedKey(StorageKeys.chimedNotificationIds, accountKey));

  Future<void> addChimedNotificationIds(
    String accountKey,
    Iterable<String> ids,
  ) =>
      _addIdsToSet(
        _scopedKey(StorageKeys.chimedNotificationIds, accountKey),
        ids,
      );
}

final secureStorageProvider = Provider<SecureStorageService>(
  (Ref ref) => SecureStorageService(),
);

final biometricStorageProvider = Provider<BiometricAndPreferenceStorage>(
  (Ref ref) => BiometricAndPreferenceStorage(),
);
