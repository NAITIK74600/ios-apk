import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class DeviceInfoDataSource {
  const DeviceInfoDataSource({MethodChannel? channel})
      : _channel = channel ??
            const MethodChannel('com.edufyi.hr_gps_companion/device_info');

  final MethodChannel _channel;

  Future<Map<String, dynamic>> readNativeDeviceInfo() async {
    try {
      final result = await _channel.invokeMapMethod<String, dynamic>(
        'getDeviceInfo',
      );
      if (result != null) {
        return result;
      }
    } on MissingPluginException {
      // Fallback for unit/widget tests or non-Android runners.
    } on PlatformException {
      // Fallback gracefully if platform call fails.
    }

    return <String, dynamic>{
      'platform': defaultTargetPlatform == TargetPlatform.android
          ? 'Android'
          : defaultTargetPlatform.name,
      'manufacturer': 'Generic',
      'brand': 'Android',
      'model': 'Companion Client',
      'device': 'unknown',
      'hardware': 'unknown',
      'osVersion': 'Unknown',
      'sdkInt': null,
      'securityPatch': null,
      'packageName': 'com.edufyi.hr_gps_companion',
      'appVersion': '1.0.0',
      'buildNumber': '1',
      'isPhysicalDevice': true,
    };
  }
}
