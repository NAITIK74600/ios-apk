import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_config.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/services/platform_bridge_service.dart';
import '../../../core/storage/secure_storage_service.dart';
import '../../../core/utils/jwt_utils.dart';
import '../../../shared/models/employee_user.dart';
import '../../device/data/device_repository_impl.dart';
import '../../device/domain/device_repository.dart';
import '../../device/presentation/device_controller.dart';
import '../../location/presentation/location_controller.dart';
import '../../tracking/presentation/background_tracking_controller.dart';
import '../data/auth_repository_impl.dart';
import '../domain/auth_repository.dart';
import '../domain/auth_session.dart';
import '../domain/auth_state.dart';

class AuthController extends Notifier<AuthState> {
  bool _bootstrapScheduled = false;
  bool _isVerifyingResume = false;

  AuthRepository get _repository => ref.read(authRepositoryProvider);
  DeviceRepository get _deviceRepository => ref.read(deviceRepositoryProvider);

  @override
  AuthState build() {
    ref.read(authInterceptorProvider).onSessionExpired = (String reason) async {
      await ref.read(locationControllerProvider.notifier).stopMonitoring();
      await ref
          .read(backgroundTrackingControllerProvider.notifier)
          .handleSessionRevokedStop(reason);
      state = AuthState.unauthenticated(errorMessage: reason);
      ref.invalidate(deviceControllerProvider);
    };

    if (!_bootstrapScheduled) {
      _bootstrapScheduled = true;
      Future<void>.microtask(bootstrapSession);
    }

    return const AuthState.initializing();
  }

  Future<void> bootstrapSession() async {
    state = const AuthState.initializing();
    try {
      final storage = ref.read(secureStorageProvider);
      final customUrl = await storage.readApiBaseUrl();
      if (customUrl != null && customUrl.isNotEmpty) {
        ref.read(dioClientProvider).options.baseUrl = customUrl;
      } else {
        ref.read(dioClientProvider).options.baseUrl = AppConfig.defaultBaseUrl;
      }

      final AuthSession? session = await _repository.restoreSession();

      if (session == null) {
        state = const AuthState.unauthenticated();
        return;
      }

      if (session.isOfflineFallback) {
        state = AuthState.authenticated(
          session.copyWith(
            deviceBindingPending: session.deviceSession == null ||
                !session.deviceSession!.isActive,
          ),
        );
        return;
      }

      var activeSession = session;
      if (activeSession.jwtClaims?.isExpiringWithin(const Duration(days: 10)) ==
          true) {
        final renewed = await ref
            .read(authRemoteDataSourceProvider)
            .refreshSessionToken();
        if (renewed != null) {
          await storage.saveAccessToken(renewed.token);
          await storage.saveUserMap(renewed.user.toJson());
          if (renewed.user.employeeId.isNotEmpty) {
            await storage.saveVerifiedEmployeeId(renewed.user.employeeId);
          }
          activeSession = renewed.copyWith(
            deviceSession: activeSession.deviceSession,
            employeeIdVerified: activeSession.employeeIdVerified,
          );
        }
      }

      final boundSession = await _verifyOrBindDeviceOnBootstrap(activeSession);
      if (boundSession == null) {
        return;
      }
      state = AuthState.authenticated(boundSession);
      ref.invalidate(deviceControllerProvider);
    } on AppException catch (e) {
      final isFatalAuthError = e.code == 'DEVICE_SESSION_REVOKED' ||
          e.code == 'TOKEN_EXPIRED' ||
          e.code == 'INVALID_TOKEN' ||
          e.code == 'ACCOUNT_INACTIVE' ||
          e.code == 'ACCOUNT_DISABLED' ||
          e.code == 'EMPLOYEE_ID_MISMATCH' ||
          e.code == 'EMPLOYEE_ID_REQUIRED';
      if (isFatalAuthError) {
        await _repository.clearLocalSession();
        state = AuthState.unauthenticated(errorMessage: e.message);
        return;
      }
      // Recover gracefully into cached session if valid credentials remain stored.
      final storage = ref.read(secureStorageProvider);
      final token = await storage.readAccessToken();
      final userMap = await storage.readUserMap();
      if (token != null &&
          token.isNotEmpty &&
          userMap != null &&
          !(JwtUtils.parseClaims(token)?.isExpired ?? true)) {
        state = AuthState.authenticated(
          AuthSession(
            token: token,
            user: EmployeeUser.fromJson(userMap),
            jwtClaims: JwtUtils.parseClaims(token),
            deviceBindingPending: true,
            isOfflineFallback: true,
            deviceErrorMessage: e.message,
          ),
        );
        return;
      }
      state = AuthState.unauthenticated(errorMessage: e.message);
    } catch (_) {
      final storage = ref.read(secureStorageProvider);
      final token = await storage.readAccessToken();
      final userMap = await storage.readUserMap();
      if (token != null &&
          token.isNotEmpty &&
          userMap != null &&
          !(JwtUtils.parseClaims(token)?.isExpired ?? true)) {
        state = AuthState.authenticated(
          AuthSession(
            token: token,
            user: EmployeeUser.fromJson(userMap),
            jwtClaims: JwtUtils.parseClaims(token),
            deviceBindingPending: true,
            isOfflineFallback: true,
          ),
        );
        return;
      }
      state = const AuthState.unauthenticated(
        errorMessage: 'Unable to initialize your session. Please sign in.',
      );
    }
  }

  Future<bool> login({
    required String identifier,
    required String password,
    String? expectedEmployeeId,
    bool rememberMe = true,
    bool enableBiometric = false,
  }) async {
    state = state.copyWith(isSubmitting: true, clearError: true);
    try {
      final session = await _repository.login(
        identifier: identifier,
        password: password,
        expectedEmployeeId: expectedEmployeeId,
      );

      final boundSession = await _registerDeviceAfterLogin(
        session: session,
        expectedEmployeeId: expectedEmployeeId,
      );
      if (boundSession == null) {
        return false;
      }

      final storage = ref.read(biometricStorageProvider);
      if (rememberMe) {
        await storage.saveRememberMeIdentifier(identifier);
        final canBiometric =
            enableBiometric || await ref.read(platformBridgeProvider).canCheckBiometrics();
        if (canBiometric) {
          await storage.saveBiometricCredentials(
            identifier: identifier,
            password: password,
          );
        }
      } else {
        await storage.saveRememberMeIdentifier(null);
        await storage.clearBiometricCredentials();
      }

      state = AuthState.authenticated(boundSession);
      ref.invalidate(deviceControllerProvider);
      return true;
    } on AppException catch (e) {
      await _repository.clearLocalSession();
      state = AuthState.unauthenticated(errorMessage: e.message);
      return false;
    } catch (_) {
      await _repository.clearLocalSession();
      state = const AuthState.unauthenticated(
        errorMessage: 'Unexpected error during sign-in. Please retry.',
      );
      return false;
    }
  }

  Future<bool> loginWithBiometrics() async {
    if (state.isSubmitting) return false;
    final bridge = ref.read(platformBridgeProvider);
    final storage = ref.read(biometricStorageProvider);

    final supported = await bridge.canCheckBiometrics();
    if (!supported) {
      state = state.copyWith(
        errorMessage:
            'Biometric hardware is unavailable or no fingerprint is enrolled on this device.',
      );
      return false;
    }

    final saved = await storage.readBiometricCredentials();
    if (saved == null) {
      state = state.copyWith(
        errorMessage:
            'Sign in once with "Remember Me" checked to link fingerprint sign-in.',
      );
      return false;
    }

    try {
      final verified = await bridge.authenticateBiometric(
        title: 'Edufyi HR ONE',
        subtitle: 'Verify your fingerprint to unlock your workspace',
      );
      if (!verified) {
        return false;
      }
    } catch (e) {
      state = state.copyWith(
        errorMessage: 'Fingerprint verification failed. Sign in with password.',
      );
      return false;
    }

    return login(
      identifier: saved.identifier,
      password: saved.password,
      rememberMe: true,
      enableBiometric: true,
    );
  }

  Future<bool> isBiometricPasskeyLinked() {
    return ref.read(biometricStorageProvider).isBiometricUnlockEnabled();
  }

  Future<void> disableBiometricPasskey() {
    return ref.read(biometricStorageProvider).clearBiometricCredentials();
  }

  Future<String?> linkBiometricPasskey({required String password}) async {
    final user = state.user;
    if (user == null) {
      return 'Sign in first before linking fingerprint unlock.';
    }
    final cleanPassword = password.trim();
    if (cleanPassword.isEmpty) {
      return 'Enter your account password to verify ownership.';
    }
    final bridge = ref.read(platformBridgeProvider);
    final supported = await bridge.canCheckBiometrics();
    if (!supported) {
      return 'No fingerprint or biometric sensor is configured on this device.';
    }
    try {
      final identifier = user.email.isNotEmpty ? user.email : user.employeeId;
      await ref.read(authRemoteDataSourceProvider).login(
            identifier: identifier,
            password: cleanPassword,
          );
      final verified = await bridge.authenticateBiometric(
        title: 'Link Fingerprint to Edufyi HR ONE',
        subtitle: 'Confirm your fingerprint for 1-tap secure sign-in',
      );
      if (!verified) {
        return 'Fingerprint verification was cancelled.';
      }
      final storage = ref.read(biometricStorageProvider);
      await storage.saveRememberMeIdentifier(identifier);
      await storage.saveBiometricCredentials(
        identifier: identifier,
        password: cleanPassword,
      );
      return null;
    } on AppException catch (e) {
      return e.message;
    } catch (_) {
      return 'Unable to verify fingerprint right now.';
    }
  }

  Future<String?> readRememberedIdentifier() {
    return ref.read(biometricStorageProvider).readRememberMeIdentifier();
  }

  Future<void> verifySessionOnResume() async {
    if (_isVerifyingResume || !state.isAuthenticated || state.isSubmitting) {
      return;
    }
    final currentSession = state.session;
    if (currentSession == null) {
      return;
    }

    final claims = JwtUtils.parseClaims(currentSession.token);
    if (claims == null || claims.isExpired) {
      // Attempt a final silent token refresh before kicking back to login.
      final renewed =
          await ref.read(authRemoteDataSourceProvider).refreshSessionToken();
      if (renewed != null) {
        final storage = ref.read(secureStorageProvider);
        await storage.saveAccessToken(renewed.token);
        await storage.saveUserMap(renewed.user.toJson());
        if (renewed.user.employeeId.isNotEmpty) {
          await storage.saveVerifiedEmployeeId(renewed.user.employeeId);
        }
        state = AuthState.authenticated(
          renewed.copyWith(deviceSession: currentSession.deviceSession),
        );
        return;
      }
      await _repository.clearLocalSession();
      state = const AuthState.unauthenticated(
        errorMessage:
            'Your session expired while the app was inactive. Please sign in again.',
      );
      ref.invalidate(deviceControllerProvider);
      return;
    }

    _isVerifyingResume = true;
    try {
      var active = currentSession;
      if (claims.isExpiringWithin(const Duration(days: 10))) {
        final renewed = await ref
            .read(authRemoteDataSourceProvider)
            .refreshSessionToken();
        if (renewed != null) {
          final storage = ref.read(secureStorageProvider);
          await storage.saveAccessToken(renewed.token);
          await storage.saveUserMap(renewed.user.toJson());
          if (renewed.user.employeeId.isNotEmpty) {
            await storage.saveVerifiedEmployeeId(renewed.user.employeeId);
          }
          active = renewed.copyWith(deviceSession: currentSession.deviceSession);
          state = AuthState.authenticated(active);
          try {
            await _deviceRepository.registerCurrentDevice(
              expectedEmployeeId: renewed.user.employeeId,
            );
          } catch (_) {
            // Device binding retry is handled below by _verifyOrBindDeviceOnBootstrap.
          }
        }
      }
      final refreshed = await _repository.refreshCurrentUser();
      final verified = await _verifyOrBindDeviceOnBootstrap(refreshed);
      if (verified != null && state.isAuthenticated) {
        state = AuthState.authenticated(verified);
      }
    } on AppException catch (e) {
      if (e.code == 'AUTH_REQUIRED' || e.isUnauthorized) {
        // Attempt silent token renewal once before treating as expired.
        final renewed = await ref
            .read(authRemoteDataSourceProvider)
            .refreshSessionToken();
        if (renewed != null && state.isAuthenticated) {
          final storage = ref.read(secureStorageProvider);
          await storage.saveAccessToken(renewed.token);
          await storage.saveUserMap(renewed.user.toJson());
          state = AuthState.authenticated(
            renewed.copyWith(deviceSession: currentSession.deviceSession),
          );
          return;
        }
      }
      final isHardRevocation = e.code == 'DEVICE_SESSION_REVOKED' ||
          e.code == 'TOKEN_EXPIRED' ||
          e.code == 'INVALID_TOKEN' ||
          e.code == 'ACCOUNT_INACTIVE' ||
          e.code == 'ACCOUNT_DISABLED' ||
          e.code == 'EMPLOYEE_ID_MISMATCH' ||
          e.code == 'EMPLOYEE_ID_REQUIRED';
      if (isHardRevocation) {
        await _repository.clearLocalSession();
        state = AuthState.unauthenticated(errorMessage: e.message);
        ref.invalidate(deviceControllerProvider);
      }
    } finally {
      _isVerifyingResume = false;
    }
  }

  Future<void> refreshUserProfile() async {
    if (!state.isAuthenticated) {
      return;
    }
    try {
      final refreshed = await _repository.refreshCurrentUser();
      final verified = await _verifyOrBindDeviceOnBootstrap(refreshed);
      if (verified != null) {
        state = AuthState.authenticated(verified);
        ref.invalidate(deviceControllerProvider);
      }
    } on AppException catch (e) {
      if (e.isUnauthorized ||
          e.code == 'EMPLOYEE_ID_MISMATCH' ||
          e.code == 'EMPLOYEE_ID_REQUIRED') {
        await _repository.clearLocalSession();
        state = AuthState.unauthenticated(errorMessage: e.message);
        ref.invalidate(deviceControllerProvider);
      } else if (state.session != null) {
        state = AuthState.authenticated(
          state.session!.copyWith(deviceErrorMessage: e.message),
        );
      }
    }
  }

  Future<String?> retryDeviceRegistration() async {
    final currentSession = state.session;
    if (!state.isAuthenticated || currentSession == null) {
      return 'Sign in required before registering this device.';
    }
    try {
      final registered = await _deviceRepository.registerCurrentDevice(
        expectedEmployeeId: currentSession.user.employeeId,
      );
      state = AuthState.authenticated(
        currentSession.copyWith(
          deviceSession: registered,
          deviceBindingPending: false,
          clearDeviceError: true,
        ),
      );
      ref.invalidate(deviceControllerProvider);
      return null;
    } on AppException catch (e) {
      state = AuthState.authenticated(
        currentSession.copyWith(
          deviceBindingPending: true,
          deviceErrorMessage: e.message,
        ),
      );
      return e.message;
    } catch (_) {
      return 'Unable to register device session right now.';
    }
  }

  Future<String?> changePassword({
    String? currentPassword,
    required String newPassword,
  }) async {
    try {
      final updated = await _repository.changePassword(
        currentPassword: currentPassword,
        newPassword: newPassword,
      );
      final rebound = await _registerDeviceAfterLogin(
        session: updated,
        expectedEmployeeId: updated.user.employeeId,
      );
      if (rebound != null) {
        state = AuthState.authenticated(rebound);
        ref.invalidate(deviceControllerProvider);
      }
      return null;
    } on AppException catch (e) {
      return e.message;
    } catch (_) {
      return 'Unable to update password right now.';
    }
  }

  Future<String> requestPasswordResetOtp(String identifier) async {
    return ref
        .read(authRemoteDataSourceProvider)
        .requestPasswordReset(identifier);
  }

  Future<String> completePasswordResetOtp({
    required String identifier,
    required String otp,
    required String newPassword,
  }) async {
    return ref.read(authRemoteDataSourceProvider).resetPasswordWithOtp(
          identifier: identifier,
          otp: otp,
          newPassword: newPassword,
        );
  }

  Future<void> logout() async {
    state = state.copyWith(isSubmitting: true, clearError: true);
    await ref.read(locationControllerProvider.notifier).stopMonitoring();
    await ref
        .read(backgroundTrackingControllerProvider.notifier)
        .handleLogoutPolicyStop();
    try {
      await _deviceRepository.logoutCurrentDevice();
    } catch (_) {
      // Proceed to core auth logout & storage wipe even if device logout fails.
    }
    await _repository.logout();
    state = const AuthState.unauthenticated();
    ref.invalidate(deviceControllerProvider);
  }

  void clearError() {
    if (state.errorMessage != null) {
      state = state.copyWith(clearError: true);
    }
  }

  Future<AuthSession?> _registerDeviceAfterLogin({
    required AuthSession session,
    String? expectedEmployeeId,
  }) async {
    try {
      final deviceSession = await _deviceRepository.registerCurrentDevice(
        expectedEmployeeId:
            expectedEmployeeId ?? session.user.employeeId,
      );
      return session.copyWith(
        deviceSession: deviceSession,
        deviceBindingPending: false,
        clearDeviceError: true,
      );
    } on AppException catch (e) {
      if (e.code == 'DEVICE_SESSION_REVOKED' ||
          e.code == 'ACCOUNT_INACTIVE' ||
          e.code == 'ACCOUNT_DISABLED' ||
          e.code == 'EMPLOYEE_ID_MISMATCH' ||
          e.code == 'EMPLOYEE_ID_REQUIRED') {
        await _repository.clearLocalSession();
        state = AuthState.unauthenticated(errorMessage: e.message);
        return null;
      }
      return session.copyWith(
        deviceBindingPending: true,
        deviceErrorMessage: e.message,
      );
    }
  }

  Future<AuthSession?> _verifyOrBindDeviceOnBootstrap(
    AuthSession session,
  ) async {
    if (session.deviceSession == null || !session.deviceSession!.isActive) {
      return _registerDeviceAfterLogin(
        session: session,
        expectedEmployeeId: session.user.employeeId,
      );
    }
    try {
      final verifiedDevice = await _deviceRepository.verifyCurrentSession();
      return session.copyWith(
        deviceSession: verifiedDevice,
        deviceBindingPending: false,
        clearDeviceError: true,
      );
    } on AppException catch (e) {
      if (e.code == 'DEVICE_NOT_REGISTERED' ||
          e.code == 'DEVICE_SESSION_MISMATCH' ||
          e.code == 'AUTH_REQUIRED') {
        return _registerDeviceAfterLogin(
          session: session,
          expectedEmployeeId: session.user.employeeId,
        );
      }
      final isHardRevocation = e.code == 'DEVICE_SESSION_REVOKED' ||
          e.code == 'TOKEN_EXPIRED' ||
          e.code == 'INVALID_TOKEN' ||
          e.code == 'ACCOUNT_INACTIVE' ||
          e.code == 'ACCOUNT_DISABLED';
      if (isHardRevocation) {
        await _repository.clearLocalSession();
        state = AuthState.unauthenticated(errorMessage: e.message);
        ref.invalidate(deviceControllerProvider);
        return null;
      }
      return session.copyWith(
        deviceBindingPending:
            session.deviceSession == null || !session.deviceSession!.isActive,
        deviceErrorMessage: e.message,
      );
    }
  }
}

class SplashIntroGateNotifier extends Notifier<bool> {
  @override
  bool build() => false;

  void markComplete() {
    if (!state) {
      state = true;
    }
  }
}

final splashIntroCompleteProvider =
    NotifierProvider<SplashIntroGateNotifier, bool>(
  SplashIntroGateNotifier.new,
);

final authControllerProvider = NotifierProvider<AuthController, AuthState>(
  AuthController.new,
);

class RouterRefreshListenable extends ChangeNotifier {
  RouterRefreshListenable(Ref ref) {
    ref.listen<AuthState>(
      authControllerProvider,
      (AuthState? previous, AuthState next) {
        notifyListeners();
      },
    );
    ref.listen<bool>(
      splashIntroCompleteProvider,
      (bool? previous, bool next) {
        notifyListeners();
      },
    );
  }
}

final routerRefreshListenableProvider = Provider<RouterRefreshListenable>(
  RouterRefreshListenable.new,
);
