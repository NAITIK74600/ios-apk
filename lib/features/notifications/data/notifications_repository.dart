import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/api_constants.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/network/api_response.dart';
import '../../../core/network/dio_client.dart';
import '../domain/notification_models.dart';

class NotificationsRepository {
  const NotificationsRepository(this._dio);

  final Dio _dio;

  Future<NotificationFeedResult> listNotifications({
    String? category,
    bool unreadOnly = false,
    int limit = 50,
  }) async {
    try {
      final response = await _dio.get<dynamic>(
        ApiConstants.notifications,
        queryParameters: <String, dynamic>{
          if (category != null && category.isNotEmpty && category != 'all')
            'category': category,
          if (unreadOnly) 'unreadOnly': 'true',
          'limit': limit,
        },
      );
      final rawList = ApiResponseParser.extractDataList(response.data);
      final items = rawList.map(AppNotificationItem.fromJson).toList();
      final meta = response.data is Map<String, dynamic>
          ? (response.data['meta'] as Map<String, dynamic>? ?? const <String, dynamic>{})
          : const <String, dynamic>{};
      final unreadCount = meta['unreadCount'] is num
          ? (meta['unreadCount'] as num).toInt()
          : items.where((AppNotificationItem n) => !n.read).length;
      final total = meta['total'] is num ? (meta['total'] as num).toInt() : items.length;
      return NotificationFeedResult(
        items: items,
        unreadCount: unreadCount,
        total: total,
      );
    } on DioException catch (e) {
      throw AppException.fromDioException(e);
    }
  }

  Future<void> markAsRead(String id) async {
    try {
      await _dio.patch<dynamic>(ApiConstants.notificationRead(id));
    } on DioException catch (e) {
      throw AppException.fromDioException(e);
    }
  }

  Future<void> markAllAsRead() async {
    try {
      await _dio.patch<dynamic>(ApiConstants.notificationsReadAll);
    } on DioException catch (e) {
      throw AppException.fromDioException(e);
    }
  }

  Future<void> deleteNotification(String id) async {
    try {
      await _dio.delete<dynamic>(ApiConstants.notificationDelete(id));
    } on DioException catch (e) {
      throw AppException.fromDioException(e);
    }
  }

  Future<void> clearAll() async {
    try {
      await _dio.delete<dynamic>(ApiConstants.notificationsClearAll);
    } on DioException catch (_) {
      // Fallback for un-upgraded server where workspace/notifications/clear-all handles clear.
      try {
        await _dio.delete<dynamic>('/workspace/notifications/clear-all');
      } on DioException catch (e2) {
        throw AppException.fromDioException(e2);
      }
    }
  }

  Future<NotificationPreferences> getPreferences() async {
    try {
      final response = await _dio.get<dynamic>(ApiConstants.notificationsPreferences);
      final map = ApiResponseParser.extractDataMap(response.data);
      return NotificationPreferences.fromJson(map);
    } on DioException catch (e) {
      throw AppException.fromDioException(e);
    }
  }

  Future<NotificationPreferences> updatePreferences(
    NotificationPreferences prefs,
  ) async {
    try {
      final response = await _dio.patch<dynamic>(
        ApiConstants.notificationsPreferences,
        data: prefs.toJson(),
      );
      final map = ApiResponseParser.extractDataMap(response.data);
      return NotificationPreferences.fromJson(map);
    } on DioException catch (e) {
      throw AppException.fromDioException(e);
    }
  }
}

final notificationsRepositoryProvider = Provider<NotificationsRepository>((Ref ref) {
  return NotificationsRepository(ref.watch(dioClientProvider));
});
