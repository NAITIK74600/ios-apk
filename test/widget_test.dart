import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:edufyi_hr_gps_companion/app/app.dart';
import 'package:edufyi_hr_gps_companion/features/authentication/data/auth_repository_impl.dart';
import 'package:edufyi_hr_gps_companion/features/authentication/domain/auth_repository.dart';
import 'package:edufyi_hr_gps_companion/features/authentication/domain/auth_session.dart';
import 'package:edufyi_hr_gps_companion/features/device/data/device_repository_impl.dart';
import 'package:edufyi_hr_gps_companion/features/device/domain/device_info_entity.dart';
import 'package:edufyi_hr_gps_companion/features/device/domain/device_repository.dart';
import 'package:edufyi_hr_gps_companion/features/device/domain/registered_device_session.dart';

class _FakeAuthRepository implements AuthRepository {
  @override
  Future<void> clearLocalSession() async {}

  @override
  Future<AuthSession> changePassword({
    String? currentPassword,
    required String newPassword,
  }) {
    throw UnimplementedError();
  }

  @override
  Future<AuthSession> login({
    required String identifier,
    required String password,
    String? expectedEmployeeId,
  }) {
    throw UnimplementedError();
  }

  @override
  Future<void> logout() async {}

  @override
  Future<AuthSession> refreshCurrentUser() {
    throw UnimplementedError();
  }

  @override
  Future<AuthSession?> restoreSession() async => null;
}

class _FakeDeviceRepository implements DeviceRepository {
  @override
  Future<List<RegisteredDeviceSession>> listEmployeeDevices() async =>
      const <RegisteredDeviceSession>[];

  @override
  Future<DeviceInfoEntity> loadDeviceInfo({
    bool checkServerHealth = true,
    bool includeRegisteredDevices = true,
  }) {
    throw UnimplementedError();
  }

  @override
  Future<void> logoutCurrentDevice() async {}

  @override
  Future<RegisteredDeviceSession> registerCurrentDevice({
    String? expectedEmployeeId,
  }) {
    throw UnimplementedError();
  }

  @override
  Future<RegisteredDeviceSession> revokeDevice({
    required String deviceId,
    String? reason,
  }) {
    throw UnimplementedError();
  }

  @override
  Future<RegisteredDeviceSession> verifyCurrentSession() {
    throw UnimplementedError();
  }
}

void main() {
  testWidgets('Transitions from splash to HR ONE login when signed out', (
    WidgetTester tester,
  ) async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
      (MethodCall methodCall) async => null,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(_FakeAuthRepository()),
          deviceRepositoryProvider.overrideWithValue(_FakeDeviceRepository()),
        ],
        child: const EdufyiHrOneApp(),
      ),
    );

    expect(find.text('EDUFYI'), findsOneWidget);
    expect(find.text('HR ONE'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 950));
    await tester.pumpAndSettle();

    expect(find.text('Edufyi HR ONE'), findsOneWidget);
    expect(find.widgetWithText(ElevatedButton, 'Sign In'), findsOneWidget);
    expect(find.text('Forgot password?'), findsOneWidget);
  });
}
