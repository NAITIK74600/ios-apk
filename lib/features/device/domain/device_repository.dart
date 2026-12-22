import 'device_info_entity.dart';
import 'registered_device_session.dart';

abstract interface class DeviceRepository {
  Future<DeviceInfoEntity> loadDeviceInfo({
    bool checkServerHealth = true,
    bool includeRegisteredDevices = true,
  });

  Future<RegisteredDeviceSession> registerCurrentDevice({
    String? expectedEmployeeId,
  });

  Future<RegisteredDeviceSession> verifyCurrentSession();

  Future<List<RegisteredDeviceSession>> listEmployeeDevices();

  Future<void> logoutCurrentDevice();

  Future<RegisteredDeviceSession> revokeDevice({
    required String deviceId,
    String? reason,
  });
}
