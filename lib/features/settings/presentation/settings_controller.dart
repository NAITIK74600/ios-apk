import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_config.dart';
import '../../../core/constants/api_constants.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/network/api_response.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/storage/secure_storage_service.dart';
import '../../../shared/models/health_status.dart';

class SettingsState {
  const SettingsState({
    required this.activeApiBaseUrl,
    this.isCheckingHealth = false,
    this.lastHealthStatus,
    this.healthError,
  });

  final String activeApiBaseUrl;
  final bool isCheckingHealth;
  final HealthStatus? lastHealthStatus;
  final String? healthError;

  SettingsState copyWith({
    String? activeApiBaseUrl,
    bool? isCheckingHealth,
    HealthStatus? lastHealthStatus,
    bool clearHealth = false,
    String? healthError,
    bool clearHealthError = false,
  }) {
    return SettingsState(
      activeApiBaseUrl: activeApiBaseUrl ?? this.activeApiBaseUrl,
      isCheckingHealth: isCheckingHealth ?? this.isCheckingHealth,
      lastHealthStatus:
          clearHealth ? null : (lastHealthStatus ?? this.lastHealthStatus),
      healthError:
          clearHealthError ? null : (healthError ?? this.healthError),
    );
  }
}

class SettingsController extends Notifier<SettingsState> {
  @override
  SettingsState build() {
    final currentBaseUrl = ref.read(dioClientProvider).options.baseUrl;
    return SettingsState(activeApiBaseUrl: currentBaseUrl);
  }

  Future<void> checkServerHealth() async {
    state = state.copyWith(isCheckingHealth: true, clearHealthError: true);
    try {
      final dio = ref.read(dioClientProvider);
      final response = await dio.get<dynamic>(ApiConstants.health);
      final data = ApiResponseParser.extractDataMap(response.data);
      final health = HealthStatus.fromJson(data);
      state = state.copyWith(
        isCheckingHealth: false,
        lastHealthStatus: health,
        clearHealthError: true,
      );
    } on DioException catch (e) {
      state = state.copyWith(
        isCheckingHealth: false,
        healthError: AppException.fromDioException(e).message,
      );
    } on AppException catch (e) {
      state = state.copyWith(
        isCheckingHealth: false,
        healthError: e.message,
      );
    } catch (_) {
      state = state.copyWith(
        isCheckingHealth: false,
        healthError: 'Unable to verify server connectivity.',
      );
    }
  }

  Future<void> updateApiBaseUrl(String? rawUrl) async {
    final trimmed = rawUrl?.trim() ?? '';
    final resolved = trimmed.isEmpty ? AppConfig.defaultBaseUrl : trimmed;
    await ref.read(secureStorageProvider).saveApiBaseUrl(
          trimmed.isEmpty ? null : resolved,
        );
    ref.read(dioClientProvider).options.baseUrl = resolved;
    state = state.copyWith(
      activeApiBaseUrl: resolved,
      clearHealth: true,
      clearHealthError: true,
    );
  }
}

final settingsControllerProvider =
    NotifierProvider<SettingsController, SettingsState>(
  SettingsController.new,
);
