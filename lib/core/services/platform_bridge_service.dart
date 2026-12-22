import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class PickedFileData {
  const PickedFileData({
    required this.fileName,
    required this.mimeType,
    required this.sizeBytes,
    required this.base64Data,
    required this.dataUrl,
  });

  final String fileName;
  final String mimeType;
  final int sizeBytes;
  final String base64Data;
  final String dataUrl;

  String get formattedSize {
    if (sizeBytes < 1024) {
      return '$sizeBytes B';
    }
    final kb = sizeBytes / 1024.0;
    if (kb < 1024) {
      return '${kb.toStringAsFixed(1)} KB';
    }
    return '${(kb / 1024.0).toStringAsFixed(1)} MB';
  }
}

class WifiConnectionInfo {
  const WifiConnectionInfo({
    required this.isWifiConnected,
    this.ssid,
    this.bssid,
  });

  final bool isWifiConnected;
  final String? ssid;
  final String? bssid;
}

class PlatformBridgeService {
  const PlatformBridgeService();

  static const MethodChannel _bridgeChannel =
      MethodChannel('com.edufyi.hr_gps_companion/platform_bridge');
  static const MethodChannel _deviceChannel =
      MethodChannel('com.edufyi.hr_gps_companion/device_info');

  Future<PickedFileData?> pickFile({
    bool imagesOnly = false,
    int maxBytes = 10 * 1024 * 1024,
    int compressMaxDim = 1400,
  }) async {
    try {
      final result = await _bridgeChannel.invokeMapMethod<String, dynamic>(
        'pickFile',
        <String, dynamic>{
          'imagesOnly': imagesOnly,
          'maxBytes': maxBytes,
          'compressMaxDim': compressMaxDim,
        },
      );
      if (result == null) {
        return null;
      }
      return PickedFileData(
        fileName: (result['fileName'] ?? 'document').toString(),
        mimeType: (result['mimeType'] ?? 'application/octet-stream').toString(),
        sizeBytes: (result['sizeBytes'] is num)
            ? (result['sizeBytes'] as num).toInt()
            : 0,
        base64Data: (result['base64Data'] ?? '').toString(),
        dataUrl: (result['dataUrl'] ?? '').toString(),
      );
    } on MissingPluginException {
      return null;
    }
  }

  Future<WifiConnectionInfo> getWifiInfo() async {
    try {
      final result =
          await _deviceChannel.invokeMapMethod<String, dynamic>('getWifiInfo');
      if (result == null) {
        return const WifiConnectionInfo(isWifiConnected: false);
      }
      return WifiConnectionInfo(
        isWifiConnected: result['isWifiConnected'] == true,
        ssid: result['ssid'] as String?,
        bssid: result['bssid'] as String?,
      );
    } on MissingPluginException {
      return const WifiConnectionInfo(isWifiConnected: false);
    } catch (_) {
      return const WifiConnectionInfo(isWifiConnected: false);
    }
  }

  Future<bool> printOrSavePayslipHtml({
    required String htmlContent,
    required String jobName,
  }) async {
    try {
      final res = await _bridgeChannel.invokeMethod<bool>(
        'printOrSavePayslipHtml',
        <String, dynamic>{
          'htmlContent': htmlContent,
          'jobName': jobName,
        },
      );
      return res == true;
    } on MissingPluginException {
      return false;
    }
  }

  Future<String?> exportStructuredPayslipPdf(
    Map<String, dynamic> payslipPayload,
  ) async {
    try {
      return await _bridgeChannel.invokeMethod<String>(
        'exportStructuredPayslipPdf',
        payslipPayload,
      );
    } on MissingPluginException {
      return null;
    }
  }

  Future<bool> shareFile({
    required String filePath,
    String mimeType = 'application/pdf',
    String title = 'Share Document',
  }) async {
    try {
      final res = await _bridgeChannel.invokeMethod<bool>(
        'shareFile',
        <String, dynamic>{
          'filePath': filePath,
          'mimeType': mimeType,
          'title': title,
        },
      );
      return res == true;
    } on MissingPluginException {
      return false;
    }
  }

  Future<bool> openFile({
    required String filePath,
    String mimeType = 'application/pdf',
  }) async {
    try {
      final res = await _bridgeChannel.invokeMethod<bool>(
        'openFile',
        <String, dynamic>{
          'filePath': filePath,
          'mimeType': mimeType,
        },
      );
      return res == true;
    } on MissingPluginException {
      return false;
    }
  }

  Future<bool> openExternalUrl(String url) async {
    try {
      final res = await _bridgeChannel.invokeMethod<bool>(
        'openExternalUrl',
        <String, dynamic>{'url': url},
      );
      return res == true;
    } on MissingPluginException {
      return false;
    }
  }

  Future<void> setTrackingContext({
    required String deviceRegistrationId,
    required String trackingSessionId,
  }) async {
    try {
      await _bridgeChannel.invokeMethod<bool>(
        'setTrackingContext',
        <String, dynamic>{
          'deviceRegistrationId': deviceRegistrationId,
          'trackingSessionId': trackingSessionId,
        },
      );
    } on MissingPluginException {
      // No-op on test hosts.
    }
  }

  Future<bool> canCheckBiometrics() async {
    try {
      final res = await _bridgeChannel.invokeMethod<bool>('canCheckBiometrics');
      return res == true;
    } on MissingPluginException {
      return false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> authenticateBiometric({
    String title = 'Edufyi HR ONE Biometric Sign-In',
    String subtitle = 'Touch the fingerprint sensor to sign in securely',
  }) async {
    try {
      final res = await _bridgeChannel.invokeMethod<bool>(
        'authenticateBiometric',
        <String, dynamic>{
          'title': title,
          'subtitle': subtitle,
        },
      );
      return res == true;
    } on MissingPluginException {
      return false;
    }
  }

  Future<void> playNotificationChime({String type = 'notification'}) async {
    try {
      await _bridgeChannel.invokeMethod<bool>(
        'playNotificationChime',
        <String, dynamic>{'type': type},
      );
    } on MissingPluginException {
      // No-op in headless widget tests.
    } catch (_) {}
  }

  Future<void> showLocalNotification({
    required int id,
    required String title,
    required String body,
    bool playSound = true,
    bool enableVibration = true,
  }) async {
    try {
      await _bridgeChannel.invokeMethod<bool>(
        'showLocalNotification',
        <String, dynamic>{
          'id': id,
          'title': title,
          'body': body,
          'playSound': playSound,
          'enableVibration': enableVibration,
        },
      );
    } on MissingPluginException {
      // No-op in headless widget tests.
    } catch (_) {}
  }

  Future<bool> areNotificationsEnabled() async {
    try {
      final res = await _bridgeChannel.invokeMethod<bool>(
        'areNotificationsEnabled',
      );
      return res ?? true;
    } on MissingPluginException {
      return true;
    } catch (_) {
      return true;
    }
  }

  Future<bool> requestNotificationPermission() async {
    try {
      final res = await _bridgeChannel.invokeMethod<bool>(
        'requestNotificationPermission',
      );
      return res == true;
    } on MissingPluginException {
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> syncAppBadgeCount(int count) async {
    try {
      await _bridgeChannel.invokeMethod<bool>(
        'syncAppBadgeCount',
        <String, dynamic>{'count': count < 0 ? 0 : count},
      );
    } on MissingPluginException {
      // No-op in headless tests.
    } catch (_) {}
  }

  Future<bool> openAppNotificationSettings() async {
    try {
      final res = await _bridgeChannel.invokeMethod<bool>(
        'openAppNotificationSettings',
      );
      return res == true;
    } on MissingPluginException {
      return false;
    } catch (_) {
      return false;
    }
  }
}

final platformBridgeProvider = Provider<PlatformBridgeService>((Ref ref) {
  return const PlatformBridgeService();
});
