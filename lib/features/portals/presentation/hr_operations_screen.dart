import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../app/router.dart';
import '../../../app/theme/app_colors.dart';
import '../../../core/errors/app_exception.dart';
import '../../../shared/widgets/ambient_background.dart';
import '../../../shared/widgets/edufyi_status_badge.dart';
import '../../../shared/widgets/glass_card.dart';
import '../../../shared/widgets/grouped_surface.dart';
import '../../../shared/widgets/premium_buttons.dart';
import '../../../shared/widgets/premium_feedback_and_tiles.dart';
import '../../../shared/widgets/premium_inputs_and_modals.dart';
import '../../../shared/widgets/section_header.dart';
import '../../../shared/widgets/stat_and_attendance_cards.dart';
import '../../leave/domain/leave_models.dart';
import '../../leave/presentation/leave_controller.dart';
import '../data/portal_repository.dart';
import '../domain/portal_mode.dart';
import '../domain/portal_models.dart';
import 'portal_controllers.dart';

class HrOperationsScreen extends ConsumerStatefulWidget {
  const HrOperationsScreen({super.key});

  @override
  ConsumerState<HrOperationsScreen> createState() => _HrOperationsScreenState();
}

class _HrOperationsScreenState extends ConsumerState<HrOperationsScreen> {
  String? _busyId;

  Future<void> _decideOnboarding(
    OnboardingQueueEmployee emp, {
    required bool approve,
  }) async {
    String? reason;
    if (!approve) {
      final ctrl = TextEditingController();
      final ok = await showDialog<bool>(
        context: context,
        builder: (BuildContext ctx) => AlertDialog(
          title: Text('Request Revision · ${emp.name}'),
          content: TextField(
            controller: ctrl,
            maxLines: 2,
            decoration: const InputDecoration(
              hintText: 'List documents or details to re-upload',
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Send Revision Request'),
            ),
          ],
        ),
      );
      if (ok != true) return;
      reason = ctrl.text.trim();
    }

    setState(() => _busyId = emp.id);
    try {
      await ref.read(portalRepositoryProvider).decideOnboarding(
            employeeId: emp.employeeId.isNotEmpty ? emp.employeeId : emp.id,
            approve: approve,
            reason: reason,
          );
      await ref.read(hrOperationsControllerProvider.notifier).refresh();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              approve
                  ? 'Verified & approved dossier for ${emp.name}.'
                  : 'Revision requested for ${emp.name}.',
            ),
          ),
        );
      }
    } on AppException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(backgroundColor: AppColors.danger, content: Text(e.message)),
        );
      }
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  Future<void> _decideHrLeave(
    LeaveRequestItem item, {
    required bool approve,
  }) async {
    setState(() => _busyId = item.id);
    try {
      await ref.read(portalRepositoryProvider).decideHrLeave(
            id: item.id,
            approve: approve,
          );
      await Future.wait<void>(<Future<void>>[
        ref.read(hrOperationsControllerProvider.notifier).refresh(),
        ref.read(leaveControllerProvider.notifier).refresh(),
      ]);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(approve ? 'Leave approved.' : 'Leave declined.'),
          ),
        );
      }
    } on AppException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(backgroundColor: AppColors.danger, content: Text(e.message)),
        );
      }
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  Future<void> _openExpensesSheet(HrOperationsSnapshot snap) async {
    await showGlassBottomSheet<void>(
      context: context,
      builder: (BuildContext ctx) => GlassBottomSheet(
        title: 'Employee Expense Claims',
        subtitle: '${snap.expenses.length} claims loaded from Workspace',
        child: snap.expenses.isEmpty
            ? const Padding(
                padding: EdgeInsets.symmetric(vertical: 20),
                child: Text('No pending expense claims.'),
              )
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: snap.expenses.take(10).map((WorkspaceExpenseItem ex) {
                  final isPending = ex.status.toLowerCase() == 'pending';
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: GlassCard(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Row(
                            children: <Widget>[
                              Expanded(
                                child: Text(
                                  '${ex.employeeName} · ₹${ex.amount}',
                                  style: Theme.of(context).textTheme.titleSmall,
                                ),
                              ),
                              EdufyiStatusBadge(
                                label: ex.status,
                                tone: ex.status == 'approved'
                                    ? BadgeTone.success
                                    : isPending
                                        ? BadgeTone.warning
                                        : BadgeTone.danger,
                              ),
                            ],
                          ),
                          const SizedBox(height: 3),
                          Text(
                            '${ex.category} · ${ex.merchant} · ${ex.date}',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          if (isPending) ...<Widget>[
                            const SizedBox(height: 8),
                            Row(
                              children: <Widget>[
                                Expanded(
                                  child: PremiumButton(
                                    label: 'Reject',
                                    variant: PremiumButtonVariant.secondary,
                                    height: 34,
                                    onPressed: () async {
                                      await ref
                                          .read(portalRepositoryProvider)
                                          .reviewExpense(
                                            id: ex.id,
                                            status: 'rejected',
                                          );
                                      await ref
                                          .read(
                                              hrOperationsControllerProvider
                                                  .notifier)
                                          .refresh();
                                      if (ctx.mounted) Navigator.of(ctx).pop();
                                    },
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: GradientButton(
                                    label: 'Approve',
                                    height: 34,
                                    onPressed: () async {
                                      await ref
                                          .read(portalRepositoryProvider)
                                          .reviewExpense(
                                            id: ex.id,
                                            status: 'approved',
                                          );
                                      await ref
                                          .read(
                                              hrOperationsControllerProvider
                                                  .notifier)
                                          .refresh();
                                      if (ctx.mounted) Navigator.of(ctx).pop();
                                    },
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),
      ),
    );
  }

  Future<void> _openBroadcastNoticeSheet() async {
    final titleCtrl = TextEditingController();
    final bodyCtrl = TextEditingController();
    var busy = false;
    await showGlassBottomSheet<void>(
      context: context,
      builder: (BuildContext ctx) => StatefulBuilder(
        builder: (BuildContext context, StateSetter setSheetState) =>
            GlassBottomSheet(
          title: 'Publish Company Notice',
          subtitle: 'Broadcast immediately to all employees.',
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              PremiumInput(
                controller: titleCtrl,
                label: 'Announcement Title',
                hint: 'Holiday Schedule or Compliance Update',
              ),
              const SizedBox(height: 12),
              PremiumInput(
                controller: bodyCtrl,
                label: 'Message Body',
                maxLines: 4,
              ),
              const SizedBox(height: 16),
              GradientButton(
                label: 'Publish Announcement',
                isLoading: busy,
                onPressed: () async {
                  if (titleCtrl.text.trim().isEmpty ||
                      bodyCtrl.text.trim().isEmpty) {
                    return;
                  }
                  setSheetState(() => busy = true);
                  try {
                    await ref
                        .read(portalRepositoryProvider)
                        .publishAnnouncement(
                          title: titleCtrl.text.trim(),
                          content: bodyCtrl.text.trim(),
                        );
                    if (ctx.mounted) {
                      Navigator.of(ctx).pop();
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Announcement broadcast live.'),
                        ),
                      );
                    }
                  } on AppException catch (e) {
                    setSheetState(() => busy = false);
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          backgroundColor: AppColors.danger,
                          content: Text(e.message),
                        ),
                      );
                    }
                  }
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openRecruitmentSheet(HrOperationsSnapshot snap) async {
    await showGlassBottomSheet<void>(
      context: context,
      builder: (BuildContext ctx) => GlassBottomSheet(
        title: 'Active Requisitions',
        subtitle: '${snap.requisitions.length} open hiring pipelines',
        child: snap.requisitions.isEmpty
            ? const Padding(
                padding: EdgeInsets.symmetric(vertical: 20),
                child: Text('No active requisitions open.'),
              )
            : GroupedSurface(
                children: snap.requisitions
                    .map(
                      (WorkspaceRequisitionItem r) => GroupedListRow(
                        title: r.title,
                        subtitle:
                            '${r.department} · ${r.location} · ${r.openings} opening(s)',
                        trailing: EdufyiStatusBadge(
                          label: r.status,
                          tone: BadgeTone.info,
                        ),
                      ),
                    )
                    .toList(),
              ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = EdufyiThemeTokens.of(context);
    final asyncHr = ref.watch(hrOperationsControllerProvider);

    return EdufyiAmbientBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: const StitchPortalAppBar(subtitle: 'HR Operations & Payroll'),
        body: asyncHr.when(
          loading: () => const LoadingShimmer(itemCount: 4),
          error: (Object e, StackTrace _) => ErrorState(
            message: e.toString(),
            onRetry: () =>
                ref.read(hrOperationsControllerProvider.notifier).refresh(),
          ),
          data: (HrOperationsSnapshot snap) {
            final netStr = NumberFormat('#,##,##0').format(snap.payrollTotalNet);

            return RefreshIndicator(
              color: tokens.accent,
              onRefresh: () =>
                  ref.read(hrOperationsControllerProvider.notifier).refresh(),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 114),
                children: <Widget>[
                  // Stitch #9 Payroll & Workforce Hero Card
                  StaggeredEntrance(
                    index: 0,
                    child: Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        gradient: AppColors.clockHeroGradient,
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(
                          color: AppColors.electricCyan.withValues(alpha: 0.25),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Row(
                            children: <Widget>[
                              Text(
                                'PAYROLL CYCLE · ${snap.payrollMonthLabel.toUpperCase()}',
                                style: const TextStyle(
                                  color: Color(0xCC9FE8F5),
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.7,
                                ),
                              ),
                              const Spacer(),
                              EdufyiStatusBadge(
                                label: '${snap.payrollRecordsCount} Slips',
                                tone: BadgeTone.success,
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Text(
                            '₹$netStr',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 28,
                              fontWeight: FontWeight.w800,
                              fontFeatures: <FontFeature>[
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${snap.presentToday} Present · ${snap.onLeaveToday} On Leave · ${snap.totalEmployees} Workforce',
                            style: const TextStyle(
                              color: Color(0xB8E2F4F7),
                              fontSize: 12.5,
                            ),
                          ),
                          const SizedBox(height: 14),
                          Row(
                            children: <Widget>[
                              Expanded(
                                child: PremiumButton(
                                  label: 'Payslips & Payroll',
                                  icon: Icons.receipt_long_rounded,
                                  height: 40,
                                  variant: PremiumButtonVariant.glass,
                                  onPressed: () =>
                                      context.push(AppRoutes.payroll),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: PremiumButton(
                                  label: 'Workforce Directory',
                                  icon: Icons.people_outline_rounded,
                                  height: 40,
                                  variant: PremiumButtonVariant.glass,
                                  onPressed: () =>
                                      context.go(AppRoutes.directory),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: DashboardStatCard(
                          title: 'Onboarding',
                          value: '${snap.onboardingQueue.length}',
                          subtitle: 'Awaiting HR check',
                          icon: Icons.verified_user_outlined,
                          accentColor: AppColors.warning,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: DashboardStatCard(
                          title: 'Leave Queue',
                          value: '${snap.pendingHrLeaves.length}',
                          subtitle: 'Pending review',
                          icon: Icons.event_note_outlined,
                          accentColor: tokens.accent,
                          onTap: () => context.go(AppRoutes.leave),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  SectionHeader(
                    title: 'People & Onboarding Verification',
                    actionLabel: '${snap.onboardingQueue.length} Pending',
                  ),
                  if (snap.onboardingQueue.isEmpty)
                    const GlassCard(
                      child: Text('No pending employee onboarding dossiers.'),
                    )
                  else
                    for (final OnboardingQueueEmployee emp
                        in snap.onboardingQueue.take(6))
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: GlassCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Row(
                                children: <Widget>[
                                  Expanded(
                                    child: Text(
                                      '${emp.name} (${emp.employeeId})',
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleSmall,
                                    ),
                                  ),
                                  const EdufyiStatusBadge(
                                    label: 'Awaiting HR',
                                    tone: BadgeTone.warning,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${emp.designation} · ${emp.department} · ${emp.documentsCount} Docs Uploaded',
                                style: Theme.of(context)
                                    .textTheme
                                    .bodySmall
                                    ?.copyWith(color: tokens.textMuted),
                              ),
                              const SizedBox(height: 12),
                              Row(
                                children: <Widget>[
                                  Expanded(
                                    child: PremiumButton(
                                      label: 'Request Revision',
                                      variant: PremiumButtonVariant.secondary,
                                      height: 36,
                                      isLoading: _busyId == emp.id,
                                      onPressed: () => _decideOnboarding(
                                        emp,
                                        approve: false,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: GradientButton(
                                      label: 'Approve & Verify',
                                      height: 36,
                                      isLoading: _busyId == emp.id,
                                      onPressed: () => _decideOnboarding(
                                        emp,
                                        approve: true,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                  if (snap.pendingHrLeaves.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 12),
                    const SectionHeader(title: 'HR Leave Approvals'),
                    for (final LeaveRequestItem l
                        in snap.pendingHrLeaves.take(5))
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: GlassCard(
                          child: Row(
                            children: <Widget>[
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Text(
                                      '${l.employeeName ?? 'Employee'} (${l.units}d)',
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleSmall,
                                    ),
                                    Text(
                                      '${l.leaveType.toUpperCase()} · ${l.startDate} · ${l.reason}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall
                                          ?.copyWith(color: tokens.textMuted),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                onPressed: _busyId == l.id
                                    ? null
                                    : () => _decideHrLeave(l, approve: false),
                                icon: const Icon(
                                  Icons.close_rounded,
                                  color: AppColors.danger,
                                ),
                              ),
                              IconButton(
                                onPressed: _busyId == l.id
                                    ? null
                                    : () => _decideHrLeave(l, approve: true),
                                icon: const Icon(
                                  Icons.check_circle_rounded,
                                  color: AppColors.success,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                  const SizedBox(height: 16),
                  const SectionHeader(title: 'HR Controls'),
                  GridView.count(
                    crossAxisCount: 2,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    mainAxisSpacing: 10,
                    crossAxisSpacing: 10,
                    childAspectRatio: 1.55,
                    children: <Widget>[
                      DashboardStatCard(
                        title: 'Recruitment',
                        value: '${snap.requisitions.length}',
                        subtitle: 'Open positions',
                        icon: Icons.work_outline_rounded,
                        onTap: () => _openRecruitmentSheet(snap),
                      ),
                      DashboardStatCard(
                        title: 'Policies',
                        value: 'Docs',
                        subtitle: 'Compliance & handbooks',
                        icon: Icons.policy_outlined,
                        onTap: () => context.push(AppRoutes.documents),
                      ),
                      DashboardStatCard(
                        title: 'Expenses',
                        value: '${snap.expenses.where((e) => e.status == 'pending').length}',
                        subtitle: 'Pending claims',
                        icon: Icons.account_balance_wallet_outlined,
                        onTap: () => _openExpensesSheet(snap),
                      ),
                      DashboardStatCard(
                        title: 'Broadcast Notice',
                        value: 'Post',
                        subtitle: 'Send announcement',
                        icon: Icons.campaign_outlined,
                        onTap: _openBroadcastNoticeSheet,
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
