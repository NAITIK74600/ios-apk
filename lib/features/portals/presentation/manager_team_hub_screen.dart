import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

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
import '../../attendance/domain/attendance_models.dart';
import '../../leave/domain/leave_models.dart';
import '../../leave/presentation/leave_controller.dart';
import '../data/portal_repository.dart';
import '../domain/portal_mode.dart';
import '../domain/portal_models.dart';
import 'portal_controllers.dart';

class ManagerTeamHubScreen extends ConsumerStatefulWidget {
  const ManagerTeamHubScreen({super.key});

  @override
  ConsumerState<ManagerTeamHubScreen> createState() =>
      _ManagerTeamHubScreenState();
}

class _ManagerTeamHubScreenState extends ConsumerState<ManagerTeamHubScreen> {
  String? _busyItemId;

  Future<void> _decideLeave(LeaveRequestItem item, {required bool approve}) async {
    String? reason;
    if (!approve) {
      reason = await _askReasonDialog(
        title: 'Decline Leave Request',
        hint: 'Add a short note for ${item.employeeName ?? 'the employee'}',
      );
      if (reason == null) return;
    }
    setState(() => _busyItemId = item.id);
    try {
      await ref.read(portalRepositoryProvider).decideTeamLeave(
            id: item.id,
            approve: approve,
            reason: reason,
          );
      await Future.wait<void>(<Future<void>>[
        ref.read(managerTeamControllerProvider.notifier).refresh(),
        ref.read(leaveControllerProvider.notifier).refresh(),
      ]);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              approve
                  ? 'Approved leave for ${item.employeeName ?? 'employee'}.'
                  : 'Declined leave for ${item.employeeName ?? 'employee'}.',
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
      if (mounted) setState(() => _busyItemId = null);
    }
  }

  Future<void> _decideRegularisation(
    AttendanceRegularisationItem reg, {
    required bool approve,
  }) async {
    String? reason;
    if (!approve) {
      reason = await _askReasonDialog(
        title: 'Reject Regularisation',
        hint: 'Explain why punch correction was declined',
      );
      if (reason == null) return;
    }
    setState(() => _busyItemId = reg.id);
    try {
      await ref.read(portalRepositoryProvider).reviewRegularisation(
            id: reg.id,
            approve: approve,
            comment: reason,
          );
      await ref.read(managerTeamControllerProvider.notifier).refresh();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              approve
                  ? 'Regularisation approved.'
                  : 'Regularisation rejected.',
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
      if (mounted) setState(() => _busyItemId = null);
    }
  }

  Future<void> _editTeamReport(TeamDailyReportSubmission rep) async {
    final summaryCtrl = TextEditingController(text: rep.summary);
    final challengesCtrl = TextEditingController(text: rep.challenges ?? '');
    var saving = false;

    await showGlassBottomSheet<void>(
      context: context,
      builder: (BuildContext ctx) => StatefulBuilder(
        builder: (BuildContext context, StateSetter setSheetState) =>
            GlassBottomSheet(
          title: 'Review Report · ${rep.employeeName}',
          subtitle: '${rep.reportDate} · ${rep.department}',
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              PremiumInput(
                controller: summaryCtrl,
                label: 'Work Summary',
                maxLines: 4,
              ),
              const SizedBox(height: 12),
              PremiumInput(
                controller: challengesCtrl,
                label: 'Manager Notes / Challenges',
                maxLines: 2,
              ),
              const SizedBox(height: 16),
              GradientButton(
                label: 'Save Manager Update',
                isLoading: saving,
                onPressed: () async {
                  setSheetState(() => saving = true);
                  try {
                    await ref.read(portalRepositoryProvider).editTeamWorkReport(
                          id: rep.id,
                          summary: summaryCtrl.text.trim(),
                          challenges: challengesCtrl.text.trim(),
                        );
                    await ref
                        .read(managerTeamControllerProvider.notifier)
                        .refresh();
                    if (ctx.mounted) Navigator.of(ctx).pop();
                  } on AppException catch (e) {
                    setSheetState(() => saving = false);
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

  Future<String?> _askReasonDialog({
    required String title,
    required String hint,
  }) async {
    final ctrl = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: ctrl,
          maxLines: 2,
          decoration: InputDecoration(hintText: hint),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Confirm'),
          ),
        ],
      ),
    );
    if (confirmed != true) return null;
    final text = ctrl.text.trim();
    return text.isEmpty ? 'Reviewed by Manager' : text;
  }

  @override
  Widget build(BuildContext context) {
    final tokens = EdufyiThemeTokens.of(context);
    final asyncTeam = ref.watch(managerTeamControllerProvider);

    return EdufyiAmbientBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: const StitchPortalAppBar(subtitle: 'Manager & TL Team Hub'),
        body: asyncTeam.when(
          loading: () => const LoadingShimmer(itemCount: 4),
          error: (Object e, StackTrace _) => ErrorState(
            message: e.toString(),
            onRetry: () =>
                ref.read(managerTeamControllerProvider.notifier).refresh(),
          ),
          data: (ManagerTeamSnapshot snap) {
            final attendanceRatio = snap.teamMembersCount > 0
                ? (snap.checkedInCount / snap.teamMembersCount).clamp(0.0, 1.0)
                : 0.0;

            return RefreshIndicator(
              color: tokens.accent,
              onRefresh: () =>
                  ref.read(managerTeamControllerProvider.notifier).refresh(),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 114),
                children: <Widget>[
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
                        boxShadow: const <BoxShadow>[
                          BoxShadow(
                            color: Color(0x36053336),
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
                                'LIVE TEAM ATTENDANCE',
                                style: TextStyle(
                                  color: Color(0xCC9FE8F5),
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.8,
                                ),
                              ),
                              const Spacer(),
                              EdufyiStatusBadge(
                                label: '${snap.totalPendingApprovals} Pending',
                                tone: snap.totalPendingApprovals > 0
                                    ? BadgeTone.warning
                                    : BadgeTone.success,
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Text(
                            '${snap.checkedInCount} / ${snap.teamMembersCount} Checked In',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 26,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.5,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${snap.onLeaveCount} on approved leave · ${snap.teamReports.length} daily reports submitted',
                            style: const TextStyle(
                              color: Color(0xB8E2F4F7),
                              fontSize: 12.5,
                            ),
                          ),
                          const SizedBox(height: 12),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(999),
                            child: LinearProgressIndicator(
                              value: attendanceRatio,
                              minHeight: 7,
                              backgroundColor: const Color(0x28FFFFFF),
                              valueColor: const AlwaysStoppedAnimation<Color>(
                                AppColors.liveGreen,
                              ),
                            ),
                          ),
                          const SizedBox(height: 14),
                          Row(
                            children: <Widget>[
                              Expanded(
                                child: PremiumButton(
                                  label: 'Assign Task',
                                  icon: Icons.assignment_add,
                                  height: 38,
                                  variant: PremiumButtonVariant.glass,
                                  onPressed: () =>
                                      context.push(AppRoutes.taskManagement),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: PremiumButton(
                                  label: 'Analytics',
                                  icon: Icons.leaderboard_rounded,
                                  height: 38,
                                  variant: PremiumButtonVariant.glass,
                                  onPressed: () =>
                                      context.push(AppRoutes.workAnalytics),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  SectionHeader(
                    title: 'Team Approvals Queue',
                    actionLabel: 'Full Leave Desk',
                    onAction: () => context.go(AppRoutes.leave),
                  ),
                  if (snap.pendingLeaves.isEmpty &&
                      snap.pendingRegularisations.isEmpty)
                    GlassCard(
                      child: Row(
                        children: <Widget>[
                          const Icon(
                            Icons.verified_rounded,
                            color: AppColors.success,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'All team leaves and attendance regularisations are up to date.',
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(color: tokens.textMuted),
                            ),
                          ),
                        ],
                      ),
                    )
                  else ...<Widget>[
                    for (final LeaveRequestItem item in snap.pendingLeaves)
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
                                      '${item.employeeName ?? 'Team Member'} (${item.employeeCode ?? ''})',
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleSmall,
                                    ),
                                  ),
                                  EdufyiStatusBadge(
                                    label: item.leaveType.toUpperCase(),
                                    tone: BadgeTone.warning,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${item.startDate} to ${item.endDate} · ${item.units}d · ${item.reason}',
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
                                      label: 'Decline',
                                      variant: PremiumButtonVariant.secondary,
                                      height: 38,
                                      isLoading: _busyItemId == item.id,
                                      onPressed: () =>
                                          _decideLeave(item, approve: false),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: GradientButton(
                                      label: 'Approve',
                                      height: 38,
                                      isLoading: _busyItemId == item.id,
                                      onPressed: () =>
                                          _decideLeave(item, approve: true),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    for (final AttendanceRegularisationItem reg
                        in snap.pendingRegularisations)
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
                                      'Regularisation · ${reg.date}',
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleSmall,
                                    ),
                                  ),
                                  EdufyiStatusBadge(
                                    label: reg.requestType.replaceAll('_', ' '),
                                    tone: BadgeTone.info,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${reg.employeeName} · ${reg.reason}',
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
                                      label: 'Reject',
                                      variant: PremiumButtonVariant.secondary,
                                      height: 38,
                                      isLoading: _busyItemId == reg.id,
                                      onPressed: () => _decideRegularisation(
                                        reg,
                                        approve: false,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: GradientButton(
                                      label: 'Approve',
                                      height: 38,
                                      isLoading: _busyItemId == reg.id,
                                      onPressed: () => _decideRegularisation(
                                        reg,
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
                  ],
                  const SizedBox(height: 16),
                  const SectionHeader(title: 'Team Work Reports (DPR)'),
                  if (snap.teamReports.isEmpty)
                    const GlassCard(
                      child: Text('No daily work reports submitted yet today.'),
                    )
                  else
                    GroupedSurface(
                      children: snap.teamReports
                          .take(8)
                          .map(
                            (TeamDailyReportSubmission rep) => GroupedListRow(
                              title:
                                  '${rep.employeeName} · ${rep.reportNumber ?? rep.reportDate}',
                              subtitle: rep.summary.isNotEmpty
                                  ? rep.summary
                                  : 'Submitted daily log',
                              trailing: const Icon(Icons.edit_outlined, size: 18),
                              onTap: () => _editTeamReport(rep),
                            ),
                          )
                          .toList(),
                    ),
                  const SizedBox(height: 16),
                  SectionHeader(
                    title: 'Live Team Roster',
                    actionLabel: 'Org Directory',
                    onAction: () => context.go(AppRoutes.directory),
                  ),
                  if (snap.roster.isEmpty)
                    const GlassCard(
                      child: Text('Team roster will populate as members check in.'),
                    )
                  else
                    GroupedSurface(
                      children: snap.roster
                          .take(10)
                          .map(
                            (TeamAttendanceMemberRow m) => GroupedListRow(
                              title: '${m.name} (${m.employeeId})',
                              subtitle:
                                  '${m.department} · In ${m.checkIn ?? '—'}${m.locationLabel != null ? ' · ${m.locationLabel}' : ''}',
                              trailing: EdufyiStatusBadge(
                                label: m.isCheckedIn ? 'Active' : m.status,
                                tone: m.isCheckedIn
                                    ? BadgeTone.success
                                    : BadgeTone.neutral,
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
}
