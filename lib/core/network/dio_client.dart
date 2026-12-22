import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/app_config.dart';
import '../storage/secure_storage_service.dart';
import 'auth_interceptor.dart';

final authInterceptorProvider = Provider<AuthInterceptor>((Ref ref) {
  final storage = ref.watch(secureStorageProvider);
  return AuthInterceptor(storageService: storage);
});

final dioClientProvider = Provider<Dio>((Ref ref) {
  final authInterceptor = ref.watch(authInterceptorProvider);
  final dio = Dio(
    BaseOptions(
      baseUrl: AppConfig.defaultBaseUrl,
      connectTimeout: AppConfig.connectTimeout,
      receiveTimeout: AppConfig.receiveTimeout,
      sendTimeout: AppConfig.sendTimeout,
      responseType: ResponseType.json,
      headers: const <String, dynamic>{
        'Accept': 'application/json',
        'Content-Type': 'application/json',
      },
    ),
  );
  dio.interceptors.add(authInterceptor);
  return dio;
});
