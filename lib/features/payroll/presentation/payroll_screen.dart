import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_colors.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/services/platform_bridge_service.dart';
import '../../../shared/widgets/ambient_background.dart';
import '../../../shared/widgets/edufyi_status_badge.dart';
import '../../../shared/widgets/glass_app_bar.dart';
import '../../../shared/widgets/grouped_surface.dart';
import '../../../shared/widgets/premium_buttons.dart';
import '../../../shared/widgets/premium_feedback_and_tiles.dart';
import '../../../shared/widgets/section_header.dart';
import '../data/payroll_repository.dart';
import '../domain/payroll_models.dart';

class PayrollScreen extends ConsumerWidget {
  const PayrollScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = EdufyiThemeTokens.of(context);
    final asyncPayroll = ref.watch(payrollSnapshotProvider);
    final repo = ref.read(payrollRepositoryProvider);

    return EdufyiAmbientBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: const GlassAppBar(
          eyebrow: 'Salary statements and deductions',
          title: 'Payroll & Payslips',
        ),
        body: asyncPayroll.when(
          loading: () => const LoadingShimmer(itemCount: 4),
          error: (Object e, StackTrace _) => ErrorState(
            message: e.toString(),
            onRetry: () => ref.invalidate(payrollSnapshotProvider),
          ),
          data: (PayrollPageSnapshot snap) {
            if (snap.payslips.isEmpty) {
              return EmptyState(
                icon: Icons.payments_outlined,
                title: 'No finalized payslips yet',
                message:
                    'Released monthly payslips appear here once processed by HR.',
                actionLabel: 'Refresh',
                onAction: () => ref.invalidate(payrollSnapshotProvider),
              );
            }

            final latest = snap.payslips.first;
            final sym = snap.settings.currencySymbol;
            final takeHomeRatio = latest.grossEarnings > 0
                ? (latest.netPay / latest.grossEarnings).clamp(0.0, 1.0)
                : 0.0;

            return RefreshIndicator(
              color: tokens.accent,
              onRefresh: () async => ref.invalidate(payrollSnapshotProvider),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
                children: <Widget>[
                  StaggeredEntrance(
                    index: 0,
                    child: Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        gradient: AppColors.clockHeroGradient,
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(
                          color: AppColors.accentCyan.withValues(alpha: 0.28),
                        ),
                        boxShadow: const <BoxShadow>[
                          BoxShadow(
                            color: Color(0x38062B32),
                            blurRadius: 24,
                            offset: Offset(0, 12),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Row(
                            children: <Widget>[
                              const Text(
                                'LATEST RELEASED NET PAY',
                                style: TextStyle(
                                  color: Color(0xCC9FE8F5),
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 1.0,
                                ),
                              ),
                              const Spacer(),
                              EdufyiStatusBadge(
                                label: latest.month,
                                tone: BadgeTone.info,
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          AnimatedNumberCounter(
                            value: latest.netPay,
                            prefix: '$sym ',
                            style: Theme.of(context)
                                .textTheme
                                .headlineLarge
                                ?.copyWith(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.6,
                                ),
                          ),
                          const SizedBox(height: 10),
                          AnimatedProgressIndicator(
                            value: takeHomeRatio,
                            color: AppColors.liveGreen,
                            trackColor: const Color(0x28FFFFFF),
                            height: 6,
                          ),
                          const SizedBox(height: 10),
                          Text(
                            'Gross: ${repo.formatInr(latest.grossEarnings, symbol: sym)}  ·  Deductions: ${repo.formatInr(latest.totalDeductions, symbol: sym)}',
                            style: const TextStyle(
                              color: Color(0xFFD2F5F4),
                              fontSize: 12.5,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  const SectionHeader(title: 'Monthly statements'),
                  GroupedSurface(
                    children: snap.payslips
                        .map(
                          (PayslipRecord item) => GroupedListRow(
                            title: item.month,
                            subtitle:
                                'Paid ${item.paidDays}/${item.workingDays} days · LOP ${item.lopDays}',
                            leading: Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                color: tokens.softAccent,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Icon(
                                Icons.receipt_long_rounded,
                                size: 19,
                                color: tokens.accent,
                              ),
                            ),
                            trailing: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: <Widget>[
                                Text(
                                  repo.formatInr(item.netPay, symbol: sym),
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleSmall
                                      ?.copyWith(
                                        color: tokens.accent,
                                        fontWeight: FontWeight.w600,
                                        fontFeatures: const <FontFeature>[
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                ),
                                const SizedBox(height: 3),
                                EdufyiStatusBadge(
                                  label: item.status,
                                  tone: BadgeTone.success,
                                ),
                              ],
                            ),
                            onTap: () => _openDetailSheet(
                              context,
                              ref,
                              item,
                              snap.settings,
                            ),
                          ),
                        )
                        .toList(),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  void _openDetailSheet(
    BuildContext context,
    WidgetRef ref,
    PayslipRecord record,
    PayrollCompanySettings settings,
  ) {
    final repo = ref.read(payrollRepositoryProvider);
    final sym = settings.currencySymbol;
    var printingBusy = false;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (BuildContext ctx) {
        final tokens = EdufyiThemeTokens.of(ctx);
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setSheetState) {
            return Container(
              decoration: BoxDecoration(
                color: tokens.isDark ? AppColors.darkSurface : AppColors.surface,
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(24)),
                border: Border.all(color: tokens.glassBorder),
              ),
              child: DraggableScrollableSheet(
                expand: false,
                initialChildSize: 0.85,
                maxChildSize: 0.95,
                builder: (BuildContext context, ScrollController scroll) {
                  return ListView(
                    controller: scroll,
                    padding: const EdgeInsets.all(20),
                    children: <Widget>[
                      Center(
                        child: Container(
                          width: 40,
                          height: 4,
                          margin: const EdgeInsets.only(bottom: 14),
                          decoration: BoxDecoration(
                            color: tokens.subtleBorder,
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                      ),
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  'Payslip · ${record.month}',
                                  style: Theme.of(context).textTheme.titleLarge,
                                ),
                                Text(
                                  settings.companyName,
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodySmall
                                      ?.copyWith(color: tokens.textMuted),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            onPressed: () => Navigator.of(context).pop(),
                            icon: const Icon(Icons.close_rounded),
                          ),
                        ],
                      ),
                      Divider(height: 24, color: tokens.subtleBorder),
                      _KvLine(
                        'Employee',
                        '${record.employeeName} (${record.employeeId})',
                      ),
                      _KvLine(
                        'Designation',
                        '${record.designation} · ${record.department}',
                      ),
                      _KvLine(
                        'Payable Days',
                        '${record.paidDays} / ${record.workingDays} (LOP ${record.lopDays})',
                      ),
                      if (record.bankName != null)
                        _KvLine(
                          'Bank',
                          '${record.bankName} · ${record.accountNumber ?? ''}',
                        ),
                      Divider(height: 24, color: tokens.subtleBorder),
                      Text('Earnings', style: Theme.of(context).textTheme.titleSmall),
                      const SizedBox(height: 6),
                      ...record.earnings.map(
                        (PayrollLineItem e) => _KvLine(
                          e.name,
                          repo.formatInr(e.amount, symbol: sym),
                        ),
                      ),
                      _KvLine(
                        'Gross Earnings',
                        repo.formatInr(record.grossEarnings, symbol: sym),
                        bold: true,
                      ),
                      Divider(height: 24, color: tokens.subtleBorder),
                      Text(
                        'Deductions',
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      const SizedBox(height: 6),
                      if (record.deductions.isEmpty)
                        const _KvLine('Total Deductions', '₹ 0')
                      else
                        ...record.deductions.map(
                          (PayrollLineItem d) => _KvLine(
                            d.name,
                            repo.formatInr(d.amount, symbol: sym),
                          ),
                        ),
                      _KvLine(
                        'Total Deductions',
                        repo.formatInr(record.totalDeductions, symbol: sym),
                        bold: true,
                      ),
                      Divider(height: 24, color: tokens.subtleBorder),
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: tokens.softAccent,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: tokens.glassBorder),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            _KvLine(
                              'Net Pay',
                              repo.formatInr(record.netPay, symbol: sym),
                              bold: true,
                            ),
                            if (record.netPayInWords != null &&
                                record.netPayInWords!.isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: Text(
                                  record.netPayInWords!,
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodySmall
                                      ?.copyWith(color: tokens.textSecondary),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),
                      GradientButton(
                        label: 'Download / Share A4 PDF',
                        icon: Icons.picture_as_pdf_outlined,
                        isLoading: printingBusy,
                        onPressed: () async {
                          setSheetState(() => printingBusy = true);
                          try {
                            final bridge = ref.read(platformBridgeProvider);
                            final filePath =
                                await bridge.exportStructuredPayslipPdf(
                              <String, dynamic>{
                                'companyName': settings.companyName,
                                'companyAddress': settings.address,
                                'employeeName': record.employeeName,
                                'employeeId': record.employeeId,
                                'department': record.department,
                                'designation': record.designation,
                                'month': record.month,
                                'paidDays': '${record.paidDays}',
                                'workingDays': '${record.workingDays}',
                                'lopDays': '${record.lopDays}',
                                'bankName': record.bankName ?? '-',
                                'accountNumber': record.accountNumber ?? '-',
                                'grossEarningsFormatted': repo.formatInr(
                                  record.grossEarnings,
                                  symbol: 'INR',
                                ),
                                'totalDeductionsFormatted': repo.formatInr(
                                  record.totalDeductions,
                                  symbol: 'INR',
                                ),
                                'netPayFormatted': repo.formatInr(
                                  record.netPay,
                                  symbol: 'INR',
                                ),
                                'netPayInWords': record.netPayInWords ?? '',
                                'earningsList': record.earnings
                                    .map((PayrollLineItem e) => <String, dynamic>{
                                          'name': e.name,
                                          'amount': repo.formatInr(
                                            e.amount,
                                            symbol: 'INR',
                                          ),
                                        })
                                    .toList(),
                                'deductionsList': record.deductions
                                    .map((PayrollLineItem d) => <String, dynamic>{
                                          'name': d.name,
                                          'amount': repo.formatInr(
                                            d.amount,
                                            symbol: 'INR',
                                          ),
                                        })
                                    .toList(),
                              },
                            );
                            if (filePath != null) {
                              await bridge.shareFile(
                                filePath: filePath,
                                title: 'Payslip ${record.month}',
                              );
                            }
                          } catch (e) {
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text(e.toString())),
                              );
                            }
                          } finally {
                            if (context.mounted) {
                              setSheetState(() => printingBusy = false);
                            }
                          }
                        },
                      ),
                      const SizedBox(height: 10),
                      PremiumButton(
                        label: 'Print Official Letterhead View',
                        icon: Icons.print_outlined,
                        variant: PremiumButtonVariant.secondary,
                        onPressed: printingBusy
                            ? null
                            : () async {
                                setSheetState(() => printingBusy = true);
                                try {
                                  final html =
                                      await repo.fetchPayslipHtml(record.id);
                                  await ref
                                      .read(platformBridgeProvider)
                                      .printOrSavePayslipHtml(
                                        htmlContent: html,
                                        jobName:
                                            'Payslip_${record.employeeId}_${record.month}',
                                      );
                                } on AppException catch (e) {
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(content: Text(e.message)),
                                    );
                                  }
                                } finally {
                                  if (context.mounted) {
                                    setSheetState(() => printingBusy = false);
                                  }
                                }
                              },
                      ),
                    ],
                  );
                },
              ),
            );
          },
        );
      },
    );
  }
}

class _KvLine extends StatelessWidget {
  const _KvLine(this.label, this.value, {this.bold = false});

  final String label;
  final String value;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    final tokens = EdufyiThemeTokens.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              label,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: bold ? tokens.textPrimary : tokens.textMuted,
                    fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
                  ),
            ),
          ),
          Text(
            value,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: tokens.textPrimary,
                  fontWeight: bold ? FontWeight.w700 : FontWeight.w600,
                  fontFeatures: const <FontFeature>[
                    FontFeature.tabularFigures(),
                  ],
                ),
          ),
        ],
      ),
    );
  }
}
