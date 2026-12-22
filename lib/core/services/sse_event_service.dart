import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../constants/api_constants.dart';
import '../network/dio_client.dart';
import '../storage/secure_storage_service.dart';

class RealtimeSyncService {
  RealtimeSyncService(this._dio, this._storage);

  final Dio _dio;
  final SecureStorageService _storage;

  final StreamController<String> _controller =
      StreamController<String>.broadcast();
  CancelToken? _cancelToken;
  CancelToken? _notifCancelToken;
  bool _running = false;
  bool _disposed = false;

  Stream<String> get events => _controller.stream;

  void start() {
    if (_disposed || _running) {
      return;
    }
    _running = true;
    unawaited(_connectLoop());
    unawaited(_connectNotificationStreamLoop());
  }

  void stop() {
    _running = false;
    _cancelToken?.cancel('stopped');
    _cancelToken = null;
    _notifCancelToken?.cancel('stopped');
    _notifCancelToken = null;
  }

  void dispose() {
    _disposed = true;
    stop();
    _controller.close();
  }

  Future<void> _connectLoop() async {
    while (_running && !_disposed) {
      final token = await _storage.readAccessToken();
      if (token == null || token.isEmpty) {
        await Future<void>.delayed(const Duration(seconds: 5));
        continue;
      }

      final cancelToken = CancelToken();
      _cancelToken = cancelToken;

      try {
        final response = await _dio.get<ResponseBody>(
          ApiConstants.eventsSse,
          queryParameters: <String, dynamic>{'token': token},
          options: Options(
            responseType: ResponseType.stream,
            headers: const <String, dynamic>{'Accept': 'text/event-stream'},
            receiveTimeout: const Duration(minutes: 35),
          ),
          cancelToken: cancelToken,
        );

        final stream = response.data?.stream;
        if (stream != null) {
          await for (final String line in utf8.decoder
              .bind(stream)
              .transform(const LineSplitter())) {
            if (!_running || _disposed) {
              break;
            }
            if (line.startsWith('data:')) {
              final data = line.substring(5).trim();
              if (data == 'changed' || data == 'gps_changed') {
                if (!_controller.isClosed) {
                  _controller.add(data);
                }
              }
            } else if (line.startsWith('event:') &&
                line.substring(6).trim() == 'reconnect') {
              break;
            }
          }
        }
      } catch (_) {
        // Silent backoff retry when offline or idle.
      } finally {
        _cancelToken = null;
      }

      if (_running && !_disposed) {
        await Future<void>.delayed(const Duration(seconds: 8));
      }
    }
  }

  Future<void> _connectNotificationStreamLoop() async {
    while (_running && !_disposed) {
      final token = await _storage.readAccessToken();
      if (token == null || token.isEmpty) {
        await Future<void>.delayed(const Duration(seconds: 5));
        continue;
      }

      final cancelToken = CancelToken();
      _notifCancelToken = cancelToken;

      try {
        final response = await _dio.get<ResponseBody>(
          ApiConstants.notificationsStream,
          queryParameters: <String, dynamic>{'token': token},
          options: Options(
            responseType: ResponseType.stream,
            headers: const <String, dynamic>{'Accept': 'text/event-stream'},
            receiveTimeout: const Duration(minutes: 35),
          ),
          cancelToken: cancelToken,
        );

        final stream = response.data?.stream;
        if (stream != null) {
          await for (final String line in utf8.decoder
              .bind(stream)
              .transform(const LineSplitter())) {
            if (!_running || _disposed) {
              break;
            }
            if (line.startsWith('data:')) {
              final payload = line.substring(5).trim();
              if (payload.isEmpty || payload.startsWith(':')) continue;
              try {
                final decoded = jsonDecode(payload);
                if (decoded is Map<String, dynamic> &&
                    decoded['type'] == 'notification') {
                  if (!_controller.isClosed) {
                    _controller.add('notification');
                  }
                }
              } catch (_) {
                // Non-JSON ping frame.
              }
            } else if (line.startsWith('event:') &&
                line.substring(6).trim() == 'reconnect') {
              break;
            }
          }
        }
      } catch (_) {
        // Silent backoff retry when offline or idle.
      } finally {
        _notifCancelToken = null;
      }

      if (_running && !_disposed) {
        await Future<void>.delayed(const Duration(seconds: 25));
      }
    }
  }
}

final realtimeSyncServiceProvider = Provider<RealtimeSyncService>((Ref ref) {
  final service = RealtimeSyncService(
    ref.watch(dioClientProvider),
    ref.watch(secureStorageProvider),
  );
  ref.onDispose(service.dispose);
  return service;
});
