import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/device_repository_impl.dart';
import '../domain/device_info_entity.dart';
import '../domain/registered_device_session.dart';

class DeviceController extends AsyncNotifier<DeviceInfoEntity> {
  @override
  Future<DeviceInfoEntity> build() async {
    return ref.read(deviceRepositoryProvider).loadDeviceInfo();
  }

  Future<void> refresh({
    bool checkServerHealth = true,
    bool includeRegisteredDevices = true,
  }) async {
    state = const AsyncLoading<DeviceInfoEntity>();
    state = await AsyncValue.guard(
      () => ref.read(deviceRepositoryProvider).loadDeviceInfo(
            checkServerHealth: checkServerHealth,
            includeRegisteredDevices: includeRegisteredDevices,
          ),
    );
  }

  Future<RegisteredDeviceSession?> registerDevice({
    String? expectedEmployeeId,
  }) async {
    final registered = await ref
        .read(deviceRepositoryProvider)
        .registerCurrentDevice(expectedEmployeeId: expectedEmployeeId);
    await refresh(
      checkServerHealth: true,
      includeRegisteredDevices: true,
    );
    return registered;
  }

  Future<RegisteredDeviceSession> revokeDevice({
    required String deviceId,
    String? reason,
  }) async {
    final revoked = await ref
        .read(deviceRepositoryProvider)
        .revokeDevice(deviceId: deviceId, reason: reason);
    await refresh(
      checkServerHealth: false,
      includeRegisteredDevices: true,
    );
    return revoked;
  }
}

final deviceControllerProvider =
    AsyncNotifierProvider<DeviceController, DeviceInfoEntity>(
  DeviceController.new,
);
