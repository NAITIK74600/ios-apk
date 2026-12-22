class PayrollLineItem {
  const PayrollLineItem({required this.name, required this.amount});

  final String name;
  final num amount;

  factory PayrollLineItem.fromJson(Map<String, dynamic> json) {
    final amt = json['amount'] ?? json['total'] ?? json['currentMonth'] ?? 0;
    return PayrollLineItem(
      name: (json['name'] ?? 'Item').toString(),
      amount: amt is num ? amt : num.tryParse(amt.toString()) ?? 0,
    );
  }
}

class PayrollCompanySettings {
  const PayrollCompanySettings({
    this.companyName = 'Elythra Edufyi Tech Solutions Pvt. Ltd.',
    this.address = 'Ignite Campus',
    this.currencySymbol = '₹',
  });

  final String companyName;
  final String address;
  final String currencySymbol;

  factory PayrollCompanySettings.fromJson(Map<String, dynamic> json) {
    final parts = <String>[
      (json['address'] ?? '').toString().trim(),
      (json['city'] ?? '').toString().trim(),
      (json['state'] ?? '').toString().trim(),
    ].where((String e) => e.isNotEmpty).toList();
    return PayrollCompanySettings(
      companyName:
          (json['companyLegalName'] ?? json['companyName'] ?? 'Edufyi Tech')
              .toString(),
      address: parts.isNotEmpty ? parts.join(', ') : 'Ignite Campus',
      currencySymbol: (json['currencySymbol'] ?? '₹').toString(),
    );
  }
}

class PayslipRecord {
  const PayslipRecord({
    required this.id,
    required this.employeeId,
    required this.employeeName,
    required this.department,
    required this.designation,
    required this.month,
    required this.status,
    required this.workingDays,
    required this.paidDays,
    required this.lopDays,
    required this.grossEarnings,
    required this.totalDeductions,
    required this.netPay,
    this.netPayInWords,
    this.bankName,
    this.accountNumber,
    this.ifscCode,
    this.earnings = const <PayrollLineItem>[],
    this.deductions = const <PayrollLineItem>[],
  });

  final String id;
  final String employeeId;
  final String employeeName;
  final String department;
  final String designation;
  final String month;
  final String status;
  final num workingDays;
  final num paidDays;
  final num lopDays;
  final num grossEarnings;
  final num totalDeductions;
  final num netPay;
  final String? netPayInWords;
  final String? bankName;
  final String? accountNumber;
  final String? ifscCode;
  final List<PayrollLineItem> earnings;
  final List<PayrollLineItem> deductions;

  factory PayslipRecord.fromJson(Map<String, dynamic> json) {
    final formatted = json['formattedPayslip'] as Map<String, dynamic>? ??
        const <String, dynamic>{};

    List<PayrollLineItem> parseItems(dynamic rawList, dynamic fallbackMap) {
      if (rawList is List<dynamic> && rawList.isNotEmpty) {
        return rawList
            .whereType<Map<String, dynamic>>()
            .map(PayrollLineItem.fromJson)
            .toList();
      }
      if (fallbackMap is Map<String, dynamic>) {
        final out = <PayrollLineItem>[];
        fallbackMap.forEach((String k, dynamic v) {
          if (v is num && v > 0) {
            out.add(PayrollLineItem(
              name: k
                  .replaceAllMapped(
                    RegExp(r'([A-Z])'),
                    (Match m) => ' ${m.group(0)}',
                  )
                  .trim()
                  .toUpperCase(),
              amount: v,
            ));
          }
        });
        return out;
      }
      return const <PayrollLineItem>[];
    }

    return PayslipRecord(
      id: (json['id'] ?? json['_id'] ?? '').toString(),
      employeeId: (json['employeeId'] ?? '').toString(),
      employeeName: (json['employeeName'] ?? 'Employee').toString(),
      department: (json['department'] ?? '').toString(),
      designation: (json['designation'] ?? '').toString(),
      month: (json['month'] ?? '').toString(),
      status: (json['status'] ?? 'processed').toString().toLowerCase(),
      workingDays: json['workingDays'] is num
          ? json['workingDays'] as num
          : (json['standardDays'] is num ? json['standardDays'] as num : 30),
      paidDays: json['paidDays'] is num
          ? json['paidDays'] as num
          : (json['payableDays'] is num ? json['payableDays'] as num : 30),
      lopDays: json['lopDays'] is num ? json['lopDays'] as num : 0,
      grossEarnings:
          json['grossEarnings'] is num ? json['grossEarnings'] as num : 0,
      totalDeductions:
          json['totalDeductions'] is num ? json['totalDeductions'] as num : 0,
      netPay: json['netPay'] is num ? json['netPay'] as num : 0,
      netPayInWords: json['netPayInWords']?.toString(),
      bankName: json['bankName']?.toString(),
      accountNumber: json['accountNumber']?.toString(),
      ifscCode: json['ifscCode']?.toString(),
      earnings: parseItems(
        json['earningsList'] ?? formatted['earningsList'],
        json['earnings'],
      ),
      deductions: parseItems(
        json['deductionsList'] ?? formatted['deductionsList'],
        json['deductions'],
      ),
    );
  }
}

class PayrollPageSnapshot {
  const PayrollPageSnapshot({
    this.settings = const PayrollCompanySettings(),
    this.payslips = const <PayslipRecord>[],
  });

  final PayrollCompanySettings settings;
  final List<PayslipRecord> payslips;
}
