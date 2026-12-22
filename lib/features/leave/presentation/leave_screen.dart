import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_colors.dart';
import '../../../core/errors/app_exception.dart';
import '../../../shared/widgets/ambient_background.dart';
import '../../../shared/widgets/edufyi_charts.dart';
import '../../../shared/widgets/edufyi_motion.dart';
import '../../../shared/widgets/edufyi_status_badge.dart';
import '../../../shared/widgets/glass_card.dart';
import '../../../shared/widgets/grouped_surface.dart';
import '../../../shared/widgets/premium_buttons.dart';
import '../../../shared/widgets/premium_feedback_and_tiles.dart';
import '../../../shared/widgets/premium_inputs_and_modals.dart';
import '../../../shared/widgets/section_header.dart';
import '../../../shared/widgets/stat_and_attendance_cards.dart';
import '../../authentication/presentation/auth_controller.dart';
import '../../portals/domain/portal_mode.dart';
import '../domain/leave_models.dart';
import 'leave_controller.dart';

class LeaveScreen extends ConsumerStatefulWidget {
  const LeaveScreen({super.key});

  @override
  ConsumerState<LeaveScreen> createState() => _LeaveScreenState();
}

class _LeaveScreenState extends ConsumerState<LeaveScreen> {
  Future<void> _openApplySheet() async {
    final startCtrl = TextEditingController(
      text: DateTime.now().toIso8601String().substring(0, 10),
    );
    final endCtrl = TextEditingController(
      text: DateTime.now().toIso8601String().substring(0, 10),
    );
    final reasonCtrl = TextEditingController();
    var leaveType = 'casual';
    var isHalfDay = false;
    var halfDayPeriod = 'first_half';
    var busy = false;
    LeaveEvaluationResult? preview;
    String? formError;

    await showGlassBottomSheet<void>(
      context: context,
      builder: (BuildContext ctx) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setSheet) {
            final tokens = EdufyiThemeTokens.of(context);

            Future<void> runPreview() async {
              setSheet(() {
                busy = true;
                formError = null;
              });
              try {
                final eval =
                    await ref.read(leaveControllerProvider.notifier).evaluate(
                          leaveType: leaveType,
                          startDate: startCtrl.text.trim(),
                          endDate: isHalfDay
                              ? startCtrl.text.trim()
                              : endCtrl.text.trim(),
                          isHalfDay: isHalfDay,
                          halfDayPeriod: halfDayPeriod,
                        );
                setSheet(() {
                  busy = false;
                  preview = eval;
                });
              } on AppException catch (e) {
                setSheet(() {
                  busy = false;
                  formError = e.message;
                });
              } catch (e) {
                setSheet(() {
                  busy = false;
                  formError = e.toString();
                });
              }
            }

            return GlassBottomSheet(
              title: 'Apply for Leave',
              subtitle: 'Check policy balance before submitting to HR.',
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  PremiumDropdown<String>(
                    value: leaveType,
                    label: 'Leave Type',
                    prefixIcon: Icons.event_available_outlined,
                    items: const <DropdownMenuItem<String>>[
                      DropdownMenuItem(value: 'casual', child: Text('Casual Leave')),
                      DropdownMenuItem(value: 'sick', child: Text('Sick Leave')),
                      DropdownMenuItem(value: 'earned', child: Text('Earned Leave')),
                      DropdownMenuItem(value: 'lop', child: Text('Loss of Pay (LOP)')),
                    ],
                    onChanged: (String? v) {
                      if (v != null) {
                        setSheet(() {
                          leaveType = v;
                          preview = null;
                        });
                      }
                    },
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: PremiumDatePicker(
                          controller: startCtrl,
                          label: 'From Date',
                          firstDate: DateTime.now()
                              .subtract(const Duration(days: 30)),
                          lastDate:
                              DateTime.now().add(const Duration(days: 365)),
                          onPicked: (DateTime p) {
                            final s = p.toIso8601String().substring(0, 10);
                            setSheet(() {
                              if (isHalfDay || endCtrl.text.compareTo(s) < 0) {
                                endCtrl.text = s;
                              }
                              preview = null;
                            });
                          },
                        ),
                      ),
                      if (!isHalfDay) ...<Widget>[
                        const SizedBox(width: 12),
                        Expanded(
                          child: PremiumDatePicker(
                            controller: endCtrl,
                            label: 'To Date',
                            firstDate: DateTime.now()
                                .subtract(const Duration(days: 30)),
                            lastDate:
                                DateTime.now().add(const Duration(days: 365)),
                            onPicked: (_) {
                              setSheet(() => preview = null);
                            },
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 8),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Half-Day Leave'),
                    value: isHalfDay,
                    activeThumbColor: tokens.accent,
                    onChanged: (bool val) {
                      setSheet(() {
                        isHalfDay = val;
                        if (val) endCtrl.text = startCtrl.text;
                        preview = null;
                      });
                    },
                  ),
                  if (isHalfDay) ...<Widget>[
                    SegmentedButton<String>(
                      segments: const <ButtonSegment<String>>[
                        ButtonSegment(
                          value: 'first_half',
                          label: Text('First Half'),
                        ),
                        ButtonSegment(
                          value: 'second_half',
                          label: Text('Second Half'),
                        ),
                      ],
                      selected: <String>{halfDayPeriod},
                      onSelectionChanged: (Set<String> s) {
                        setSheet(() => halfDayPeriod = s.first);
                      },
                    ),
                    const SizedBox(height: 12),
                  ],
                  PremiumInput(
                    controller: reasonCtrl,
                    maxLines: 3,
                    label: 'Reason',
                    hint: 'Provide reason for leave',
                  ),
                  const SizedBox(height: 12),
                  if (preview != null) ...<Widget>[
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: preview!.unpaidUnits > 0
                            ? (tokens.isDark
                                ? const Color(0x2CF0A13E)
                                : AppColors.warningSoft)
                            : tokens.softAccent,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: preview!.unpaidUnits > 0
                              ? AppColors.warning.withValues(alpha: 0.45)
                              : tokens.glassBorder,
                        ),
                      ),
                      child: Text(
                        'Units: ${preview!.totalUnits} · Paid: ${preview!.paidUnits} · Unpaid/LOP: ${preview!.unpaidUnits}\nWorkflow: ${preview!.requiredWorkflow}\n${preview!.summaryText}',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                          color: tokens.textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (formError != null) ...<Widget>[
                    Text(
                      formError!,
                      style: const TextStyle(
                        color: AppColors.danger,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: PremiumButton(
                          label: 'Check Balance',
                          variant: PremiumButtonVariant.secondary,
                          height: 44,
                          onPressed: busy ? null : runPreview,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: GradientButton(
                          label: 'Submit',
                          height: 44,
                          isLoading: busy,
                          onPressed: () async {
                            if (reasonCtrl.text.trim().isEmpty) {
                              setSheet(() => formError = 'Reason is required.');
                              return;
                            }
                            setSheet(() {
                              busy = true;
                              formError = null;
                            });
                            try {
                              await ref
                                  .read(leaveControllerProvider.notifier)
                                  .apply(
                                    leaveType: leaveType,
                                    startDate: startCtrl.text.trim(),
                                    endDate: isHalfDay
                                        ? startCtrl.text.trim()
                                        : endCtrl.text.trim(),
                                    isHalfDay: isHalfDay,
                                    halfDayPeriod: halfDayPeriod,
                                    reason: reasonCtrl.text.trim(),
                                  );
                              if (context.mounted) {
                                Navigator.of(context).pop();
                                await showSuccessConfirmationOverlay(
                                  context,
                                  title: 'Leave Request Submitted',
                                  subtitle:
                                      'Your request has been sent to HR / your manager for review.',
                                );
                              }
                            } on AppException catch (e) {
                              setSheet(() {
                                busy = false;
                                formError = e.message;
                              });
                            } catch (e) {
                              setSheet(() {
                                busy = false;
                                formError = e.toString();
                              });
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _decide(
    LeaveRequestItem item, {
    required bool approve,
  }) async {
    String? reason;
    if (!approve) {
      final ctrl = TextEditingController();
      final confirmed = await showPremiumDialog<bool>(
        context: context,
        builder: (BuildContext ctx) => PremiumDialog(
          title: 'Reject Leave Request',
          content: PremiumInput(
            controller: ctrl,
            label: 'Rejection Reason',
            hint: 'Enter reason for rejection',
            maxLines: 2,
          ),
          actions: <Widget>[
            PremiumButton(
              label: 'Cancel',
              variant: PremiumButtonVariant.ghost,
              fullWidth: false,
              height: 40,
              onPressed: () => Navigator.of(ctx).pop(false),
            ),
            PremiumButton(
              label: 'Reject',
              variant: PremiumButtonVariant.danger,
              fullWidth: false,
              height: 40,
              onPressed: () {
                if (ctrl.text.trim().isNotEmpty) {
                  Navigator.of(ctx).pop(true);
                }
              },
            ),
          ],
        ),
      );
      if (confirmed != true) return;
      reason = ctrl.text.trim();
    }

    try {
      await ref
          .read(leaveControllerProvider.notifier)
          .decide(req: item, approve: approve, reason: reason);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(approve ? 'Leave approved.' : 'Leave rejected.'),
          ),
        );
      }
    } on AppException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(backgroundColor: AppColors.danger, content: Text(e.message)),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = EdufyiThemeTokens.of(context);
    final user = ref.watch(authControllerProvider).user;
    final canApprove =
        user?.canApproveTeamLeave == true || user?.canViewHrLeaves == true;
    final asyncLeave = ref.watch(leaveControllerProvider);

    return EdufyiAmbientBackground(
      child: DefaultTabController(
        length: canApprove ? 2 : 1,
        child: Scaffold(
          backgroundColor: Colors.transparent,
          appBar: PreferredSize(
            preferredSize: Size.fromHeight(canApprove ? 108 : 64),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                const StitchPortalAppBar(subtitle: 'Leave & Time Off'),
                if (canApprove)
                  Container(
                    color: tokens.isDark
                        ? const Color(0xD9062124)
                        : const Color(0xC7FBFAF7),
                    child: TabBar(
                      labelColor: tokens.accent,
                      unselectedLabelColor: tokens.textMuted,
                      indicatorColor: tokens.accent,
                      indicatorWeight: 2.5,
                      dividerColor: tokens.subtleBorder,
                      tabs: const <Tab>[
                        Tab(text: 'My Leaves'),
                        Tab(text: 'Team & HR Approvals'),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          body: asyncLeave.when(
            loading: () => const LoadingShimmer(itemCount: 4),
            error: (Object e, StackTrace _) => ErrorState(
              message: e.toString(),
              onRetry: () => ref.read(leaveControllerProvider.notifier).refresh(),
            ),
            data: (LeavePageSnapshot snap) {
              final myView = _buildMyLeavesView(context, snap);
              if (!canApprove) return myView;
              final approvals = <LeaveRequestItem>[
                ...snap.teamRequests,
                ...snap.hrRequests.where(
                  (LeaveRequestItem h) => !snap.teamRequests
                      .any((LeaveRequestItem t) => t.id == h.id),
                ),
              ];
              return TabBarView(
                children: <Widget>[
                  myView,
                  _buildApprovalsView(context, approvals),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildMyLeavesView(BuildContext context, LeavePageSnapshot snap) {
    final tokens = EdufyiThemeTokens.of(context);
    num totalAllowance = 0;
    num totalAvailable = 0;
    num totalUsed = 0;
    for (final b in snap.balances) {
      if (b.leaveType != 'lop') {
        totalAllowance += b.allowance;
        totalAvailable += b.available;
        totalUsed += b.used;
      }
    }
    final remainingRatio = totalAllowance > 0
        ? (totalAvailable / totalAllowance).clamp(0.0, 1.0)
        : 0.0;

    return RefreshIndicator(
      color: tokens.accent,
      onRefresh: () => ref.read(leaveControllerProvider.notifier).refresh(),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
        children: <Widget>[
          if (snap.balances.isNotEmpty) ...<Widget>[
            StaggeredEntrance(
              index: 0,
              child: GlassCard(
                child: Row(
                  children: <Widget>[
                    AnimatedRingChart(
                      progress: remainingRatio,
                      centerValue: '${totalAvailable.toStringAsFixed(totalAvailable == totalAvailable.roundToDouble() ? 0 : 1)}d',
                      centerLabel: 'Available',
                      size: 88,
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            'Annual Leave Summary',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Total quota: $totalAllowance d · Used: $totalUsed d',
                            style: Theme.of(context)
                                .textTheme
                                .bodySmall
                                ?.copyWith(color: tokens.textMuted),
                          ),
                          const SizedBox(height: 10),
                          AnimatedProgressIndicator(value: remainingRatio),
                          const SizedBox(height: 12),
                          GradientButton(
                            label: 'Apply for Leave',
                            icon: Icons.add_rounded,
                            height: 40,
                            onPressed: _openApplySheet,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
          ],
          if (snap.balances.isEmpty) ...<Widget>[
            GradientButton(
              label: 'Apply for Leave',
              icon: Icons.add_rounded,
              onPressed: _openApplySheet,
            ),
            const SizedBox(height: 16),
          ],
          const SectionHeader(title: 'Leave Balances'),
          if (snap.balances.isEmpty)
            const GlassCard(
              child: Text('No leave balances initialized yet.'),
            )
          else
            SizedBox(
              height: 132,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: snap.balances.length,
                separatorBuilder: (_, __) => const SizedBox(width: 10),
                itemBuilder: (BuildContext context, int i) {
                  final b = snap.balances[i];
                  final prog = b.allowance > 0
                      ? (b.available / b.allowance).clamp(0.0, 1.0)
                      : 0.0;
                  return SizedBox(
                    width: 164,
                    child: StatCard(
                      label: b.displayName,
                      value: '${b.available} avail',
                      subtitle: 'Used ${b.used} · Total ${b.allowance}',
                      tone: i % 3 == 0
                          ? StatCardTone.teal
                          : i % 3 == 1
                              ? StatCardTone.cyan
                              : StatCardTone.gold,
                      progress: b.allowance > 0 ? prog : null,
                    ),
                  );
                },
              ),
            ),
          const SizedBox(height: 18),
          const SectionHeader(title: 'Leave requests'),
          if (snap.myRequests.isEmpty)
            EmptyState(
              icon: Icons.event_available_outlined,
              title: 'No leave requests yet',
              message: 'Tap Apply Leave to submit a time-off request.',
              actionLabel: 'Apply Leave',
              onAction: _openApplySheet,
            )
          else
            GroupedSurface(
              children: snap.myRequests
                  .map(
                    (LeaveRequestItem item) => GroupedListRow(
                      title:
                          '${item.leaveType.toUpperCase()} · ${item.startDate} to ${item.endDate}',
                      subtitle:
                          '${item.reason} · ${item.units}d (Paid ${item.paidUnits}, LOP ${item.normalLopUnits + item.doubleLopUnits})'
                          '${item.decisionStamp != null ? '\nApproved by ${item.decisionStamp}' : ''}',
                      trailing: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: <Widget>[
                          EdufyiStatusBadge(
                            label: item.status.replaceAll('_', ' '),
                            tone: item.isApproved
                                ? BadgeTone.success
                                : item.isPending
                                    ? BadgeTone.warning
                                    : BadgeTone.danger,
                          ),
                          if (item.canCancel)
                            GestureDetector(
                              onTap: () => ref
                                  .read(leaveControllerProvider.notifier)
                                  .cancel(item.id),
                              child: Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: Text(
                                  'Cancel',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    color: tokens.accent,
                                  ),
                                ),
                              ),
                            )
                          else if (item.canDelete)
                            GestureDetector(
                              onTap: () => ref
                                  .read(leaveControllerProvider.notifier)
                                  .delete(item.id),
                              child: const Padding(
                                padding: EdgeInsets.only(top: 6),
                                child: Text(
                                  'Delete',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.danger,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  )
                  .toList(),
            ),
        ],
      ),
    );
  }

  Widget _buildApprovalsView(
    BuildContext context,
    List<LeaveRequestItem> approvals,
  ) {
    final tokens = EdufyiThemeTokens.of(context);
    final pending =
        approvals.where((LeaveRequestItem e) => e.isPending).toList();
    if (pending.isEmpty) {
      return const EmptyState(
        icon: Icons.verified_outlined,
        title: 'No pending approvals',
        message: 'Team and HR leave requests awaiting your action appear here.',
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
      itemCount: pending.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (BuildContext context, int i) {
        final item = pending[i];
        return GlassCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      '${item.employeeName ?? 'Employee'} (${item.employeeCode ?? ''})',
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                  ),
                  EdufyiStatusBadge(
                    label: item.status.replaceAll('_', ' '),
                    tone: BadgeTone.warning,
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                '${item.leaveType.toUpperCase()} · ${item.startDate} to ${item.endDate} (${item.units}d)',
                style: Theme.of(context)
                    .textTheme
                    .bodySmall
                    ?.copyWith(color: tokens.textMuted),
              ),
              const SizedBox(height: 6),
              Text(item.reason, style: Theme.of(context).textTheme.bodyMedium),
              const SizedBox(height: 12),
              Row(
                children: <Widget>[
                  Expanded(
                    child: PremiumButton(
                      label: 'Reject',
                      variant: PremiumButtonVariant.secondary,
                      height: 40,
                      onPressed: () => _decide(item, approve: false),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: GradientButton(
                      label: 'Approve',
                      height: 40,
                      onPressed: () => _decide(item, approve: true),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}
