import '../../../shared/models/health_status.dart';
import 'registered_device_session.dart';

class DeviceInfoEntity {
  const DeviceInfoEntity({
    required this.companionDeviceId,
    required this.platform,
    required this.manufacturer,
    required this.brand,
    required this.model,
    required this.device,
    required this.hardware,
    required this.osVersion,
    required this.sdkInt,
    required this.packageName,
    required this.appVersion,
    required this.buildNumber,
    required this.isPhysicalDevice,
    this.securityPatch,
    this.healthStatus,
    this.activeApiBaseUrl = '',
    this.registeredSession,
    this.registeredDevices = const <RegisteredDeviceSession>[],
    this.registrationError,
    required this.loadedAt,
  });

  final String companionDeviceId;
  final String platform;
  final String manufacturer;
  final String brand;
  final String model;
  final String device;
  final String hardware;
  final String osVersion;
  final int? sdkInt;
  final String packageName;
  final String appVersion;
  final String buildNumber;
  final bool isPhysicalDevice;
  final String? securityPatch;
  final HealthStatus? healthStatus;
  final String activeApiBaseUrl;
  final RegisteredDeviceSession? registeredSession;
  final List<RegisteredDeviceSession> registeredDevices;
  final String? registrationError;
  final DateTime loadedAt;

  String get osVersionLabel {
    if (platform.trim().toLowerCase() == 'ios') {
      return 'iOS $osVersion';
    }
    return sdkInt != null ? 'Android $osVersion (SDK $sdkInt)' : 'Android $osVersion';
  }

  String get androidVersionLabel => osVersionLabel;

  String get fullAppVersionLabel => '$appVersion+$buildNumber';

  bool get isDeviceRegisteredAndActive =>
      registeredSession != null && registeredSession!.isActive;

  DeviceInfoEntity copyWith({
    HealthStatus? healthStatus,
    String? activeApiBaseUrl,
    RegisteredDeviceSession? registeredSession,
    bool clearRegisteredSession = false,
    List<RegisteredDeviceSession>? registeredDevices,
    String? registrationError,
    bool clearRegistrationError = false,
    DateTime? loadedAt,
  }) {
    return DeviceInfoEntity(
      companionDeviceId: companionDeviceId,
      platform: platform,
      manufacturer: manufacturer,
      brand: brand,
      model: model,
      device: device,
      hardware: hardware,
      osVersion: osVersion,
      sdkInt: sdkInt,
      packageName: packageName,
      appVersion: appVersion,
      buildNumber: buildNumber,
      isPhysicalDevice: isPhysicalDevice,
      securityPatch: securityPatch,
      healthStatus: healthStatus ?? this.healthStatus,
      activeApiBaseUrl: activeApiBaseUrl ?? this.activeApiBaseUrl,
      registeredSession: clearRegisteredSession
          ? null
          : (registeredSession ?? this.registeredSession),
      registeredDevices: registeredDevices ?? this.registeredDevices,
      registrationError: clearRegistrationError
          ? null
          : (registrationError ?? this.registrationError),
      loadedAt: loadedAt ?? this.loadedAt,
    );
  }

  String get displayDeviceName {
    final mfg = manufacturer.trim();
    final mdl = model.trim();
    if (mfg.isEmpty && mdl.isEmpty) {
      return platform.trim().toLowerCase() == 'ios'
          ? 'Apple iPhone'
          : 'Android Device';
    }
    if (mfg.isEmpty) {
      return mdl;
    }
    final capMfg = '${mfg[0].toUpperCase()}${mfg.substring(1)}';
    if (mdl.isEmpty) {
      return capMfg;
    }
    if (mdl.toLowerCase().startsWith(mfg.toLowerCase())) {
      return mdl;
    }
    return '$capMfg $mdl';
  }
}
