import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/api_constants.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/network/api_response.dart';
import '../../../core/network/dio_client.dart';
import '../domain/calendar_models.dart';

class CalendarRepository {
  const CalendarRepository(this._dio);

  final Dio _dio;

  Future<CalendarPageSnapshot> loadMonth(int year, int month) async {
    try {
      final results = await Future.wait<dynamic>(<Future<dynamic>>[
        _dio.get<dynamic>(
          ApiConstants.calendarEvents,
          queryParameters: <String, dynamic>{'year': year, 'month': month},
        ),
        _dio.get<dynamic>(
          ApiConstants.calendarHolidays,
          queryParameters: <String, dynamic>{'year': year, 'limit': 100},
        ),
        _dio
            .get<dynamic>(ApiConstants.calendarWidgets)
            .catchError((_) => Response<dynamic>(requestOptions: RequestOptions())),
        _dio
            .get<dynamic>(ApiConstants.compoffBalance)
            .catchError((_) => Response<dynamic>(requestOptions: RequestOptions())),
        _dio
            .get<dynamic>(ApiConstants.compoffApplications)
            .catchError((_) => Response<dynamic>(requestOptions: RequestOptions())),
      ]);

      final events = ApiResponseParser.extractDataList(
              (results[0] as Response<dynamic>).data)
          .map(CalendarEventItem.fromJson)
          .toList()
        ..sort((CalendarEventItem a, CalendarEventItem b) =>
            a.date.compareTo(b.date));

      final holidays = ApiResponseParser.extractDataList(
              (results[1] as Response<dynamic>).data)
          .map(HolidayItem.fromJson)
          .toList()
        ..sort((HolidayItem a, HolidayItem b) => a.date.compareTo(b.date));

      var birthdays = const <CelebrationPerson>[];
      var anniversaries = const <CelebrationPerson>[];
      final wRes = results[2] as Response<dynamic>;
      if (wRes.data is Map<String, dynamic>) {
        final wData = ApiResponseParser.extractDataMap(wRes.data);
        final rawB =
            wData['birthdaysThisMonth'] as List<dynamic>? ?? const <dynamic>[];
        final rawA = wData['anniversariesThisMonth'] as List<dynamic>? ??
            const <dynamic>[];
        birthdays = rawB
            .whereType<Map<String, dynamic>>()
            .map((Map<String, dynamic> e) =>
                CelebrationPerson.fromJson(e, 'Birthday'))
            .toList();
        anniversaries = rawA
            .whereType<Map<String, dynamic>>()
            .map((Map<String, dynamic> e) =>
                CelebrationPerson.fromJson(e, 'Work Anniversary'))
            .toList();
      }

      var balance = const CompOffBalance();
      final bRes = results[3] as Response<dynamic>;
      if (bRes.data is Map<String, dynamic>) {
        balance =
            CompOffBalance.fromJson(ApiResponseParser.extractDataMap(bRes.data));
      }

      var apps = const <CompOffApplicationItem>[];
      final aRes = results[4] as Response<dynamic>;
      if (aRes.data is Map<String, dynamic>) {
        apps = ApiResponseParser.extractDataList(aRes.data)
            .map(CompOffApplicationItem.fromJson)
            .toList();
      }

      return CalendarPageSnapshot(
        year: year,
        month: month,
        events: events,
        holidays: holidays,
        birthdays: birthdays,
        anniversaries: anniversaries,
        compOffBalance: balance,
        compOffApps: apps,
      );
    } on DioException catch (e) {
      throw AppException.fromDioException(e);
    }
  }

  Future<void> respondToEvent({
    required String eventId,
    required String status,
  }) async {
    try {
      await _dio.post<dynamic>(
        ApiConstants.calendarEventRespond(eventId),
        data: <String, dynamic>{'status': status},
      );
    } on DioException catch (e) {
      throw AppException.fromDioException(e);
    }
  }

  Future<void> applyCompOff({
    required String compOffDate,
    required String duration,
    required String reason,
  }) async {
    try {
      await _dio.post<dynamic>(
        ApiConstants.compoffApply,
        data: <String, dynamic>{
          'compOffDate': compOffDate,
          'duration': duration,
          'reason': reason,
        },
      );
    } on DioException catch (e) {
      throw AppException.fromDioException(e);
    }
  }

  Future<void> cancelCompOff(String id) async {
    try {
      await _dio.post<dynamic>(
        ApiConstants.compoffCancel(id),
        data: const <String, dynamic>{'reason': 'Cancelled by employee'},
      );
    } on DioException catch (e) {
      throw AppException.fromDioException(e);
    }
  }

  Future<void> createEvent({
    required String title,
    required String date,
    String? startTime,
    String? category,
    String? description,
  }) async {
    try {
      await _dio.post<dynamic>(
        ApiConstants.calendarEvents,
        data: <String, dynamic>{
          'title': title,
          'date': date,
          if (startTime != null && startTime.isNotEmpty) 'startTime': startTime,
          if (category != null && category.isNotEmpty) 'category': category,
          if (description != null && description.isNotEmpty)
            'description': description,
        },
      );
    } on DioException catch (e) {
      throw AppException.fromDioException(e);
    }
  }

  Future<void> reviewCompOff({
    required String id,
    required String action,
  }) async {
    try {
      await _dio.patch<dynamic>(
        ApiConstants.compoffReview(id),
        data: <String, dynamic>{'action': action},
      );
    } on DioException catch (e) {
      throw AppException.fromDioException(e);
    }
  }
}

final calendarRepositoryProvider = Provider<CalendarRepository>((Ref ref) {
  return CalendarRepository(ref.watch(dioClientProvider));
});
