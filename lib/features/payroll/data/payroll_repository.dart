import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/api_constants.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/network/api_response.dart';
import '../../../core/network/dio_client.dart';
import '../domain/payroll_models.dart';

class PayrollRepository {
  const PayrollRepository(this._dio);

  final Dio _dio;

  Future<PayrollPageSnapshot> loadPayroll() async {
    try {
      final results = await Future.wait<Response<dynamic>>(<Future<Response<dynamic>>>[
        _dio.get<dynamic>(ApiConstants.payrollSettings),
        _dio.get<dynamic>(ApiConstants.payroll),
      ]);
      final settingsMap = ApiResponseParser.extractDataMap(results[0].data);
      final rawList = ApiResponseParser.extractDataList(results[1].data);

      // Hide draft/unfinalized payslips from employee ESS view.
      final finalized = rawList
          .map(PayslipRecord.fromJson)
          .where((PayslipRecord r) => r.status != 'draft')
          .toList()
        ..sort((PayslipRecord a, PayslipRecord b) => b.month.compareTo(a.month));

      return PayrollPageSnapshot(
        settings: PayrollCompanySettings.fromJson(settingsMap),
        payslips: finalized,
      );
    } on DioException catch (e) {
      throw AppException.fromDioException(e);
    }
  }

  Future<String> fetchPayslipHtml(String id) async {
    try {
      final response = await _dio.get<String>(
        ApiConstants.payrollHtml(id),
        options: Options(responseType: ResponseType.plain),
      );
      return response.data ?? '';
    } on DioException catch (e) {
      throw AppException.fromDioException(e);
    }
  }

  String formatInr(num amount, {String symbol = '₹'}) {
    final fmt = NumberFormat.currency(
      locale: 'en_IN',
      symbol: '$symbol ',
      decimalDigits: 0,
    );
    return fmt.format(amount);
  }
}

final payrollRepositoryProvider = Provider<PayrollRepository>((Ref ref) {
  return PayrollRepository(ref.watch(dioClientProvider));
});

final payrollSnapshotProvider = FutureProvider<PayrollPageSnapshot>((Ref ref) {
  return ref.read(payrollRepositoryProvider).loadPayroll();
});
