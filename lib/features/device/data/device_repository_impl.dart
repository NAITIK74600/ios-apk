import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/api_constants.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/network/api_response.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/storage/secure_storage_service.dart';
import '../../../shared/models/health_status.dart';
import '../domain/device_info_entity.dart';
import '../domain/device_repository.dart';
import '../domain/registered_device_session.dart';
import 'device_info_data_source.dart';
import 'device_remote_data_source.dart';

class DeviceRepositoryImpl implements DeviceRepository {
  const DeviceRepositoryImpl({
    required DeviceInfoDataSource dataSource,
    required DeviceRemoteDataSource remoteDataSource,
    required SecureStorageService storageService,
    required Dio dio,
  })  : _dataSource = dataSource,
        _remoteDataSource = remoteDataSource,
        _storageService = storageService,
        _dio = dio;

  final DeviceInfoDataSource _dataSource;
  final DeviceRemoteDataSource _remoteDataSource;
  final SecureStorageService _storageService;
  final Dio _dio;

  @override
  Future<DeviceInfoEntity> loadDeviceInfo({
    bool checkServerHealth = true,
    bool includeRegisteredDevices = true,
  }) async {
    final nativeFuture = _dataSource.readNativeDeviceInfo();
    final uuidFuture = _storageService.getOrCreateDeviceUuid();
    final cachedSessionFuture = _storageService.readDeviceSessionMap();

    HealthStatus? healthStatus;
    if (checkServerHealth) {
      try {
        final response = await _dio.get<dynamic>(ApiConstants.health);
        final data = ApiResponseParser.extractDataMap(response.data);
        healthStatus = HealthStatus.fromJson(data);
      } catch (_) {
        healthStatus = null;
      }
    }

    final native = await nativeFuture;
    final deviceUuid = await uuidFuture;
    final cachedSessionMap = await cachedSessionFuture;
    final sdkRaw = native['sdkInt'];

    RegisteredDeviceSession? registeredSession = cachedSessionMap != null
        ? RegisteredDeviceSession.fromJson(cachedSessionMap)
        : null;
    List<RegisteredDeviceSession> registeredDevices =
        const <RegisteredDeviceSession>[];
    String? registrationError;

    if (includeRegisteredDevices) {
      final token = await _storageService.readAccessToken();
      if (token != null && token.isNotEmpty) {
        try {
          registeredDevices = await _remoteDataSource.listDevices(
            currentDeviceId: deviceUuid,
          );
          for (final device in registeredDevices) {
            if (device.deviceId == deviceUuid || device.isCurrentDevice) {
              registeredSession = device;
              await _storageService.saveDeviceSessionMap(device.toJson());
              break;
            }
          }
        } on AppException catch (e) {
          registrationError = e.message;
        } catch (_) {
          // Offline or temporary failure keeps cached registration metadata.
        }
      }
    }

    return DeviceInfoEntity(
      companionDeviceId: deviceUuid,
      platform: (native['platform'] ?? 'Android').toString(),
      manufacturer: (native['manufacturer'] ?? 'Unknown').toString(),
      brand: (native['brand'] ?? 'Unknown').toString(),
      model: (native['model'] ?? 'Unknown').toString(),
      device: (native['device'] ?? 'unknown').toString(),
      hardware: (native['hardware'] ?? 'unknown').toString(),
      osVersion: (native['osVersion'] ?? 'Unknown').toString(),
      sdkInt: sdkRaw is num ? sdkRaw.toInt() : null,
      securityPatch: native['securityPatch'] as String?,
      packageName:
          (native['packageName'] ?? 'com.edufyi.hr_gps_companion').toString(),
      appVersion: (native['appVersion'] ?? '1.0.0').toString(),
      buildNumber: (native['buildNumber'] ?? '1').toString(),
      isPhysicalDevice: native['isPhysicalDevice'] != false,
      healthStatus: healthStatus,
      activeApiBaseUrl: _dio.options.baseUrl,
      registeredSession: registeredSession,
      registeredDevices: registeredDevices,
      registrationError: registrationError,
      loadedAt: DateTime.now(),
    );
  }

  @override
  Future<RegisteredDeviceSession> registerCurrentDevice({
    String? expectedEmployeeId,
  }) async {
    final nativeFuture = _dataSource.readNativeDeviceInfo();
    final info = await loadDeviceInfo(
      checkServerHealth: false,
      includeRegisteredDevices: false,
    );
    final native = await nativeFuture;
    final hasFg = native['hasForegroundPermission'] == true;
    final hasBg = native['hasBackgroundPermission'] == true;
    final gpsEnabled = native['isLocationServiceEnabled'] as bool?;
    final String? permissionStatus = native.containsKey('hasForegroundPermission')
        ? (hasBg ? 'granted' : (hasFg ? 'foreground_only' : 'denied'))
        : null;

    final session = await _remoteDataSource.registerDevice(
      deviceId: info.companionDeviceId,
      deviceModel: info.displayDeviceName,
      androidVersion: info.androidVersionLabel,
      appVersion: info.fullAppVersionLabel,
      employeeId: expectedEmployeeId,
      registeredAt: DateTime.now().toUtc(),
      permissionStatus: permissionStatus,
      backgroundLocationGranted:
          native.containsKey('hasBackgroundPermission') ? hasBg : null,
      locationServicesEnabled: gpsEnabled,
    );
    await _storageService.saveDeviceSessionMap(session.toJson());
    return session;
  }

  @override
  Future<RegisteredDeviceSession> verifyCurrentSession() async {
    final deviceUuid = await _storageService.getOrCreateDeviceUuid();
    final session = await _remoteDataSource.verifyDeviceSession(
      deviceId: deviceUuid,
    );
    await _storageService.saveDeviceSessionMap(session.toJson());
    return session;
  }

  @override
  Future<List<RegisteredDeviceSession>> listEmployeeDevices() async {
    final deviceUuid = await _storageService.getOrCreateDeviceUuid();
    return _remoteDataSource.listDevices(currentDeviceId: deviceUuid);
  }

  @override
  Future<void> logoutCurrentDevice() async {
    final deviceUuid = await _storageService.getOrCreateDeviceUuid();
    await _remoteDataSource.logoutDevice(deviceId: deviceUuid);
  }

  @override
  Future<RegisteredDeviceSession> revokeDevice({
    required String deviceId,
    String? reason,
  }) async {
    final revoked = await _remoteDataSource.revokeDevice(
      deviceId: deviceId,
      reason: reason,
    );
    final currentUuid = await _storageService.getOrCreateDeviceUuid();
    if (deviceId.trim() == currentUuid) {
      await _storageService.saveDeviceSessionMap(revoked.toJson());
    }
    return revoked;
  }
}

final deviceInfoDataSourceProvider = Provider<DeviceInfoDataSource>(
  (Ref ref) => const DeviceInfoDataSource(),
);

final deviceRemoteDataSourceProvider = Provider<DeviceRemoteDataSource>(
  (Ref ref) => DeviceRemoteDataSource(ref.watch(dioClientProvider)),
);

final deviceRepositoryProvider = Provider<DeviceRepository>((Ref ref) {
  return DeviceRepositoryImpl(
    dataSource: ref.watch(deviceInfoDataSourceProvider),
    remoteDataSource: ref.watch(deviceRemoteDataSourceProvider),
    storageService: ref.watch(secureStorageProvider),
    dio: ref.watch(dioClientProvider),
  );
});
