import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../app/router.dart';
import '../../../app/theme/app_colors.dart';
import '../../../core/errors/app_exception.dart';
import '../../../shared/widgets/ambient_background.dart';
import '../../../shared/widgets/edufyi_motion.dart';
import '../../../shared/widgets/edufyi_status_badge.dart';
import '../../../shared/widgets/glass_card.dart';
import '../../../shared/widgets/grouped_surface.dart';
import '../../../shared/widgets/premium_feedback_and_tiles.dart';
import '../../../shared/widgets/section_header.dart';
import '../../../shared/widgets/stat_and_attendance_cards.dart';
import '../../attendance/presentation/attendance_controller.dart';
import '../../attendance/presentation/location_readiness_sheet.dart';
import '../../authentication/presentation/auth_controller.dart';
import '../../leave/domain/leave_models.dart';
import '../../leave/presentation/leave_controller.dart';
import '../../location/presentation/location_controller.dart';
import '../../payroll/data/payroll_repository.dart';
import '../../payroll/domain/payroll_models.dart';
import '../../portals/domain/portal_mode.dart';
import '../../tracking/presentation/background_tracking_controller.dart';
import '../../work/domain/work_models.dart';
import '../domain/home_snapshot.dart';
import 'home_controller.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  bool _punchBusy = false;

  Future<void> _handlePunch({required bool punchIn}) async {
    if (_punchBusy) return;
    setState(() => _punchBusy = true);
    try {
      if (punchIn) {
        await ref.read(attendanceControllerProvider.notifier).punchIn();
      } else {
        await ref.read(attendanceControllerProvider.notifier).punchOut();
      }
      await ref.read(homeControllerProvider.notifier).refresh();
      if (mounted) {
        showSuccessConfirmationOverlay(
          context,
          title: punchIn ? 'Shift Started' : 'Shift Completed',
          subtitle: punchIn
              ? 'Workplace location verified and active shift timer started.'
              : 'Your shift check-out and daily hours are saved.',
        );
      }
    } on AppException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(backgroundColor: AppColors.danger, content: Text(e.message)),
        );
      }
    } finally {
      if (mounted) setState(() => _punchBusy = false);
    }
  }

  Future<void> _quickApproveLeave(
    LeaveRequestItem req, {
    required bool approve,
  }) async {
    try {
      await ref
          .read(leaveControllerProvider.notifier)
          .decide(req: req, approve: approve);
      await ref.read(homeControllerProvider.notifier).refresh();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              approve
                  ? 'Leave approved for ${req.employeeName ?? 'employee'}.'
                  : 'Leave declined for ${req.employeeName ?? 'employee'}.',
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
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = EdufyiThemeTokens.of(context);
    final authState = ref.watch(authControllerProvider);
    final user = authState.user;
    final asyncHome = ref.watch(homeControllerProvider);
    final payrollAsync = ref.watch(payrollSnapshotProvider);
    final tracking = ref.watch(backgroundTrackingControllerProvider);
    final locState = ref.watch(locationControllerProvider);

    final firstName = (user?.displayName ?? 'Employee').split(' ').first;
    final todayStr = DateFormat('EEE, d MMM').format(DateTime.now());
    final payslips = payrollAsync.valueOrNull?.payslips ?? const <PayslipRecord>[];
    final latestPay = payslips.isNotEmpty ? payslips.first : null;

    return EdufyiAmbientBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: StitchPortalAppBar(
          subtitle: user?.campus.isNotEmpty == true ? user!.campus : 'Edufyi Workspace',
        ),
        body: asyncHome.when(
          loading: () => const LoadingShimmer(itemCount: 4),
          error: (Object e, StackTrace _) => ErrorState(
            message: e.toString(),
            onRetry: () => ref.read(homeControllerProvider.notifier).refresh(),
          ),
          data: (HomeSnapshot snap) {
            final att = snap.todayAttendance;
            final checkedIn = att?.hasCheckedIn == true;
            final checkedOut = att?.hasCheckedOut == true;
            final onBreak = att?.isOnBreak == true;

            num casualAvail = 0;
            num casualTotal = 0;
            num sickAvail = 0;
            num sickTotal = 0;
            for (final b in snap.leaveBalances) {
              final t = b.leaveType.toLowerCase();
              if (t == 'casual') {
                casualAvail = b.available;
                casualTotal = b.allowance;
              } else if (t == 'sick') {
                sickAvail = b.available;
                sickTotal = b.allowance;
              }
            }

            final verificationChip = att == null
                ? 'GPS Ready'
                : att.gpsVerified
                    ? 'GPS Verified'
                    : att.wifiVerified
                        ? 'Wi-Fi Verified'
                        : att.ipVerified
                            ? 'Office IP'
                            : 'Office';

            return RefreshIndicator(
              color: tokens.accent,
              onRefresh: () =>
                  ref.read(homeControllerProvider.notifier).refresh(),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 114),
                children: <Widget>[
                  if (user?.mustChangePassword == true) ...<Widget>[
                    GlassCard(
                      backgroundColor: tokens.isDark
                          ? const Color(0x33F0A13E)
                          : AppColors.warningSoft,
                      borderColor: AppColors.warning.withValues(alpha: 0.55),
                      onTap: () => context.push(AppRoutes.settings),
                      child: Row(
                        children: <Widget>[
                          const Icon(
                            Icons.lock_reset_rounded,
                            color: AppColors.accentGold,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Temporary password active. Update it in Settings.',
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(
                                    color: tokens.isDark
                                        ? const Color(0xFFFDE68A)
                                        : AppColors.warningText,
                                    fontWeight: FontWeight.w600,
                                  ),
                            ),
                          ),
                          Icon(Icons.chevron_right_rounded,
                              color: tokens.textMuted),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  // Stitch #3 Greeting Header
                  StaggeredEntrance(
                    index: 0,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: <Widget>[
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  'Hi, $firstName',
                                  style: Theme.of(context)
                                      .textTheme
                                      .headlineMedium
                                      ?.copyWith(
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: -0.4,
                                      ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${user?.designation ?? 'Team Member'} · ${user?.department ?? 'General'}',
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodySmall
                                      ?.copyWith(color: tokens.textMuted),
                                ),
                              ],
                            ),
                          ),
                          Text(
                            todayStr,
                            style:
                                Theme.of(context).textTheme.bodySmall?.copyWith(
                                      color: tokens.accent,
                                      fontWeight: FontWeight.w700,
                                    ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  // Live Shift Hero Card with Slide-to-Punch & Hold-to-Punch-Out
                  StaggeredEntrance(
                    index: 1,
                    child: AttendanceCard(
                      isClockedIn: checkedIn && !checkedOut,
                      isCompleted: checkedOut,
                      statusLabel: checkedOut
                          ? 'Completed'
                          : onBreak
                              ? 'On Break'
                              : checkedIn
                                  ? 'On Duty'
                                  : 'Standby',
                      shiftLabel: att?.shift ?? 'General Shift',
                      checkInTimeText: att?.checkIn ?? '—',
                      checkOutTimeText: att?.checkOut ?? '—',
                      workedDurationText: att?.totalHours ?? '0h 0m',
                      verificationLabel: verificationChip,
                      isSubmitting: _punchBusy,
                      canCheckIn: !checkedIn,
                      canCheckOut: checkedIn && !checkedOut,
                      onCheckIn: () => _handlePunch(punchIn: true),
                      onCheckOut: () => _handlePunch(punchIn: false),
                      secondaryActionLabel: 'View Shift & Attendance Log',
                      onSecondaryAction: () => context.go(AppRoutes.attendance),
                    ),
                  ),
                  const SizedBox(height: 12),
                  // GPS Readiness strip if permission/service needs user attention
                  if (!locState.canAcquireForegroundLocation ||
                      !locState.isServiceEnabled) ...<Widget>[
                    GlassCard(
                      onTap: () => showLocationReadinessSheet(context),
                      borderColor: AppColors.warning.withValues(alpha: 0.45),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      child: Row(
                        children: <Widget>[
                          Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              color: AppColors.warningSoft,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(
                              Icons.gps_not_fixed_rounded,
                              size: 18,
                              color: AppColors.warningText,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  'Enable Location for Campus Punch-In',
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleSmall
                                      ?.copyWith(fontSize: 13),
                                ),
                                Text(
                                  tracking.isActive
                                      ? 'Tracking active'
                                      : 'Tap to verify GPS & battery permissions',
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodySmall
                                      ?.copyWith(color: tokens.textMuted),
                                ),
                              ],
                            ),
                          ),
                          const Icon(Icons.chevron_right_rounded),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  // Priority Team Approvals surfaced directly on Dashboard (User Request #67)
                  if (user?.canApproveTeamLeave == true &&
                      snap.teamPendingLeaves.isNotEmpty) ...<Widget>[
                    SectionHeader(
                      title: 'Pending Team Approvals',
                      actionLabel: 'Open Team Hub',
                      onAction: () => context.go(AppRoutes.managerPortal),
                    ),
                    GlassCard(
                      borderColor: AppColors.warning.withValues(alpha: 0.42),
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        children: snap.teamPendingLeaves
                            .take(2)
                            .map(
                              (LeaveRequestItem item) => Padding(
                                padding: const EdgeInsets.only(bottom: 10),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.center,
                                  children: <Widget>[
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: <Widget>[
                                          Text(
                                            item.employeeName ?? 'Team Member',
                                            style: Theme.of(context)
                                                .textTheme
                                                .titleSmall,
                                          ),
                                          Text(
                                            '${item.leaveType.toUpperCase()} · ${item.startDate} (${item.units}d)',
                                            style: Theme.of(context)
                                                .textTheme
                                                .bodySmall
                                                ?.copyWith(
                                                  color: tokens.textMuted,
                                                ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    IconButton(
                                      tooltip: 'Decline',
                                      onPressed: () => _quickApproveLeave(
                                        item,
                                        approve: false,
                                      ),
                                      icon: const Icon(
                                        Icons.close_rounded,
                                        color: AppColors.danger,
                                      ),
                                    ),
                                    IconButton(
                                      tooltip: 'Approve',
                                      onPressed: () => _quickApproveLeave(
                                        item,
                                        approve: true,
                                      ),
                                      icon: const Icon(
                                        Icons.check_circle_rounded,
                                        color: AppColors.success,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            )
                            .toList(),
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],
                  // Stitch #3 Casual / Sick Leave + Payslip Bento Row
                  StaggeredEntrance(
                    index: 2,
                    child: Column(
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            Expanded(
                              child: DashboardStatCard(
                                title: 'Casual Leave',
                                value: '${casualAvail.toStringAsFixed(casualAvail == casualAvail.roundToDouble() ? 0 : 1)} d',
                                subtitle: 'Quota: $casualTotal d',
                                icon: Icons.beach_access_rounded,
                                accentColor: tokens.accent,
                                onTap: () => context.go(AppRoutes.leave),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: DashboardStatCard(
                                title: 'Sick Leave',
                                value: '${sickAvail.toStringAsFixed(sickAvail == sickAvail.roundToDouble() ? 0 : 1)} d',
                                subtitle: 'Quota: $sickTotal d',
                                icon: Icons.healing_rounded,
                                accentColor: AppColors.secondary,
                                onTap: () => context.go(AppRoutes.leave),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        GlassCard(
                          onTap: () => context.push(AppRoutes.payroll),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 14,
                          ),
                          child: Row(
                            children: <Widget>[
                              Container(
                                width: 42,
                                height: 42,
                                decoration: BoxDecoration(
                                  color: tokens.softAccent,
                                  borderRadius: BorderRadius.circular(13),
                                ),
                                child: Icon(
                                  Icons.payments_outlined,
                                  color: tokens.accent,
                                  size: 20,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Text(
                                      latestPay != null
                                          ? 'Latest Payslip · ${latestPay.month}'
                                          : 'Payroll & Payslips',
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleSmall,
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      latestPay != null
                                          ? 'Net Pay: ₹${NumberFormat('#,##,##0').format(latestPay.netPay)} · Tap to download PDF'
                                          : 'View monthly salary breakdown and tax slips',
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall
                                          ?.copyWith(color: tokens.textMuted),
                                    ),
                                  ],
                                ),
                              ),
                              EdufyiStatusBadge(
                                label: latestPay?.status ?? 'Payslip',
                                tone: BadgeTone.success,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  // Quick Actions Strip (Stitch ESS shortcuts)
                  const SectionHeader(title: 'Quick Workspace Actions'),
                  StaggeredEntrance(
                    index: 3,
                    child: SizedBox(
                      height: 86,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        children: <Widget>[
                          _QuickActionPill(
                            icon: Icons.edit_note_rounded,
                            label: 'Log DPR',
                            onTap: () =>
                                context.push(AppRoutes.workReportEditor),
                          ),
                          const SizedBox(width: 10),
                          _QuickActionPill(
                            icon: Icons.event_available_rounded,
                            label: 'Apply Leave',
                            onTap: () => context.go(AppRoutes.leave),
                          ),
                          const SizedBox(width: 10),
                          _QuickActionPill(
                            icon: Icons.calendar_month_rounded,
                            label: 'Calendar',
                            onTap: () => context.go(AppRoutes.calendar),
                          ),
                          const SizedBox(width: 10),
                          _QuickActionPill(
                            icon: Icons.account_tree_rounded,
                            label: 'Org Chart',
                            onTap: () => context.go(AppRoutes.directory),
                          ),
                          const SizedBox(width: 10),
                          _QuickActionPill(
                            icon: Icons.bar_chart_rounded,
                            label: 'Analytics',
                            onTap: () =>
                                context.push(AppRoutes.workAnalytics),
                          ),
                          const SizedBox(width: 10),
                          _QuickActionPill(
                            icon: Icons.support_agent_rounded,
                            label: 'Help Desk',
                            onTap: () => context.push(AppRoutes.helpdesk),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  // Today's Focus Tasks
                  SectionHeader(
                    title: "Today's Focus",
                    actionLabel: 'All Tasks (${snap.openTasksCount})',
                    onAction: () => context.go(AppRoutes.work),
                  ),
                  if (snap.focusTasks.isEmpty)
                    GlassCard(
                      child: Row(
                        children: <Widget>[
                          Icon(
                            Icons.task_alt_rounded,
                            color: tokens.accent,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'No urgent tasks open. Tap Tasks to review weekly goals.',
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(color: tokens.textMuted),
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    GroupedSurface(
                      children: snap.focusTasks
                          .take(3)
                          .map(
                            (WorkTaskItem t) => GroupedListRow(
                              title: t.title,
                              subtitle:
                                  'Due ${t.dueDate} · ${t.priority} · ${t.progress}%',
                              leading: CircleAvatar(
                                radius: 16,
                                backgroundColor: tokens.softAccent,
                                child: Icon(
                                  Icons.check_circle_outline_rounded,
                                  size: 16,
                                  color: tokens.accent,
                                ),
                              ),
                              onTap: () => context.push(
                                AppRoutes.taskDetail(t.id),
                              ),
                            ),
                          )
                          .toList(),
                    ),
                  const SizedBox(height: 16),
                  // Upcoming Holidays & Company Notices
                  SectionHeader(
                    title: 'Upcoming Holidays',
                    actionLabel: 'Full Calendar',
                    onAction: () => context.go(AppRoutes.calendar),
                  ),
                  if (snap.upcomingHolidays.isEmpty)
                    const GlassCard(
                      child: Text('No upcoming holidays this month.'),
                    )
                  else
                    GroupedSurface(
                      children: snap.upcomingHolidays
                          .take(2)
                          .map(
                            (HomeHolidayMini h) => GroupedListRow(
                              title: h.name,
                              subtitle: '${h.date} · ${h.category}',
                              trailing: EdufyiStatusBadge(
                                label: h.isPaid ? 'Paid Off' : 'Holiday',
                                tone: BadgeTone.success,
                              ),
                            ),
                          )
                          .toList(),
                    ),
                  if (snap.recentAnnouncements.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 16),
                    SectionHeader(
                      title: 'Latest Notices',
                      actionLabel: 'View all',
                      onAction: () => context.push(AppRoutes.announcements),
                    ),
                    GroupedSurface(
                      children: snap.recentAnnouncements
                          .take(2)
                          .map(
                            (dynamic a) => GroupedListRow(
                              title: a.title.toString(),
                              subtitle: a.content.toString(),
                              trailing: const Icon(Icons.chevron_right_rounded),
                              onTap: () =>
                                  context.push(AppRoutes.announcements),
                            ),
                          )
                          .toList(),
                    ),
                  ],
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _QuickActionPill extends StatelessWidget {
  const _QuickActionPill({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = EdufyiThemeTokens.of(context);
    return GlassCard(
      onTap: onTap,
      borderRadius: 18,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          Icon(icon, size: 22, color: tokens.accent),
          const SizedBox(height: 6),
          Text(
            label,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: tokens.textPrimary,
                  fontWeight: FontWeight.w700,
                ),
          ),
        ],
      ),
    );
  }
}
