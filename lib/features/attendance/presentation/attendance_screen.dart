import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_colors.dart';
import '../../../core/errors/app_exception.dart';
import '../../../shared/models/attendance_summary.dart';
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
import '../../location/domain/location_permission_state.dart';
import '../../location/presentation/location_controller.dart';
import '../../portals/domain/portal_mode.dart';
import '../../tracking/domain/background_tracking_state.dart';
import '../../tracking/presentation/background_tracking_controller.dart';
import '../domain/attendance_models.dart';
import 'attendance_controller.dart';
import 'location_readiness_sheet.dart';

class AttendanceScreen extends ConsumerStatefulWidget {
  const AttendanceScreen({super.key});

  @override
  ConsumerState<AttendanceScreen> createState() => _AttendanceScreenState();
}

class _AttendanceScreenState extends ConsumerState<AttendanceScreen> {
  bool _actionBusy = false;
  DateTime? _selectedCalendarDay;

  Future<void> _runAction(
    Future<void> Function() task,
    String successMsg, {
    String? celebrationTitle,
  }) async {
    setState(() => _actionBusy = true);
    try {
      await task();
      if (mounted) {
        if (celebrationTitle != null) {
          await showSuccessConfirmationOverlay(
            context,
            title: celebrationTitle,
            subtitle: successMsg,
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(successMsg)),
          );
        }
      }
    } on AppException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.danger,
            content: Text(e.message),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.danger,
            content: Text(e.toString()),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _actionBusy = false);
      }
    }
  }

  Future<void> _openRegularisationDialog() async {
    final dateCtrl = TextEditingController(
      text: DateTime.now().toIso8601String().substring(0, 10),
    );
    final checkInCtrl = TextEditingController(text: '09:30');
    final checkOutCtrl = TextEditingController(text: '18:30');
    final reasonCtrl = TextEditingController();
    var reqType = 'missed_checkout';

    await showGlassBottomSheet<void>(
      context: context,
      builder: (BuildContext ctx) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setSheetState) {
            return GlassBottomSheet(
              title: 'Request Regularisation',
              subtitle: 'Submit a punch correction request to HR / your manager.',
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  PremiumDropdown<String>(
                    value: reqType,
                    label: 'Request Type',
                    prefixIcon: Icons.assignment_outlined,
                    items: const <DropdownMenuItem<String>>[
                      DropdownMenuItem(
                        value: 'missed_checkout',
                        child: Text('Missed Check-Out'),
                      ),
                      DropdownMenuItem(
                        value: 'missed_checkin',
                        child: Text('Missed Check-In'),
                      ),
                      DropdownMenuItem(
                        value: 'missed_both',
                        child: Text('Missed Full Day Punch'),
                      ),
                      DropdownMenuItem(
                        value: 'time_correction',
                        child: Text('Time Correction'),
                      ),
                    ],
                    onChanged: (String? val) {
                      if (val != null) setSheetState(() => reqType = val);
                    },
                  ),
                  const SizedBox(height: 12),
                  PremiumDatePicker(
                    controller: dateCtrl,
                    label: 'Date (YYYY-MM-DD)',
                    firstDate: DateTime.now().subtract(const Duration(days: 60)),
                    lastDate: DateTime.now(),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: PremiumInput(
                          controller: checkInCtrl,
                          label: 'Check-In (HH:MM)',
                          prefixIcon: Icons.login_rounded,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: PremiumInput(
                          controller: checkOutCtrl,
                          label: 'Check-Out (HH:MM)',
                          prefixIcon: Icons.logout_rounded,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  PremiumInput(
                    controller: reasonCtrl,
                    maxLines: 3,
                    label: 'Reason',
                    hint: 'Explain missed punch or correction details',
                  ),
                  const SizedBox(height: 18),
                  GradientButton(
                    label: 'Submit Regularisation',
                    icon: Icons.send_rounded,
                    onPressed: () async {
                      if (reasonCtrl.text.trim().length < 5) {
                        return;
                      }
                      Navigator.of(context).pop();
                      await _runAction(
                        () => ref
                            .read(attendanceControllerProvider.notifier)
                            .submitRegularisation(
                              date: dateCtrl.text.trim(),
                              requestType: reqType,
                              requestedCheckIn: checkInCtrl.text.trim(),
                              requestedCheckOut: checkOutCtrl.text.trim(),
                              reason: reasonCtrl.text.trim(),
                            ),
                        'Regularisation request submitted.',
                      );
                    },
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  double _parseWorkedHours(String raw) {
    final hm = RegExp(r'(\d+)\s*h\s*(\d+)?\s*m?').firstMatch(raw.toLowerCase());
    if (hm != null) {
      final h = int.tryParse(hm.group(1) ?? '0') ?? 0;
      final m = int.tryParse(hm.group(2) ?? '0') ?? 0;
      return h + (m / 60.0);
    }
    final colon = RegExp(r'^(\d+):(\d+)$').firstMatch(raw.trim());
    if (colon != null) {
      final h = int.tryParse(colon.group(1) ?? '0') ?? 0;
      final m = int.tryParse(colon.group(2) ?? '0') ?? 0;
      return h + (m / 60.0);
    }
    return double.tryParse(raw.replaceAll(RegExp(r'[^0-9.]'), '')) ?? 0.0;
  }

  @override
  Widget build(BuildContext context) {
    final tokens = EdufyiThemeTokens.of(context);
    final user = ref.watch(authControllerProvider).user;
    final canTeam = user?.canViewTeamAttendance == true;
    final asyncAtt = ref.watch(attendanceControllerProvider);
    final trackingState = ref.watch(backgroundTrackingControllerProvider);
    final locationState = ref.watch(locationControllerProvider);

    return EdufyiAmbientBackground(
      child: DefaultTabController(
        length: canTeam ? 4 : 3,
        child: Scaffold(
          backgroundColor: Colors.transparent,
          appBar: PreferredSize(
            preferredSize: const Size.fromHeight(108),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                StitchPortalAppBar(
                  subtitle: 'Shift & Attendance',
                  actions: <Widget>[
                    const SizedBox(width: 4),
                    PremiumIconButton(
                      tooltip: 'Verify location & Wi-Fi',
                      icon: Icons.my_location_rounded,
                      color: tokens.accent,
                      onPressed: _actionBusy
                          ? null
                          : () => _runAction(
                                () => ref
                                    .read(attendanceControllerProvider.notifier)
                                    .verifyCurrentEnvironment(),
                                'Verification status refreshed.',
                              ),
                    ),
                  ],
                ),
                Container(
                  color: tokens.isDark
                      ? const Color(0xD9062124)
                      : const Color(0xC7FBFAF7),
                  child: TabBar(
                    isScrollable: canTeam,
                    tabAlignment:
                        canTeam ? TabAlignment.start : TabAlignment.fill,
                    labelColor: tokens.accent,
                    unselectedLabelColor: tokens.textMuted,
                    indicatorColor: tokens.accent,
                    indicatorWeight: 2.5,
                    dividerColor: tokens.subtleBorder,
                    tabs: <Tab>[
                      const Tab(text: 'Today'),
                      const Tab(text: 'History'),
                      const Tab(text: 'Shifts'),
                      if (canTeam) const Tab(text: 'Team'),
                    ],
                  ),
                ),
              ],
            ),
          ),
          body: asyncAtt.when(
            loading: () => const LoadingShimmer(itemCount: 4),
            error: (Object e, StackTrace _) => ErrorState(
              message: e.toString(),
              onRetry: () =>
                  ref.read(attendanceControllerProvider.notifier).refresh(),
            ),
            data: (AttendancePageSnapshot snap) {
              return TabBarView(
                children: <Widget>[
                  _buildTodayTab(
                    context,
                    snap,
                    trackingState,
                    locationState,
                  ),
                  _buildHistoryTab(context, snap),
                  _buildShiftsTab(context, snap),
                  if (canTeam) _buildTeamTab(context, snap),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildTodayTab(
    BuildContext context,
    AttendancePageSnapshot snap,
    BackgroundTrackingSnapshot trackingState,
    LocationEngineSnapshot locationState,
  ) {
    final tokens = EdufyiThemeTokens.of(context);
    final today = snap.today;
    final hasCheckedIn = today?.hasCheckedIn == true;
    final hasCheckedOut = today?.hasCheckedOut == true;
    final isOnBreak = today?.isOnBreak == true;
    final v = snap.verification;
    final geo = snap.geofenceSummary;
    final workedHours =
        today != null ? _parseWorkedHours(today.totalHours) : 0.0;
    final targetHours = snap.shifts.isNotEmpty
        ? snap.shifts.first.requiredCampusHours.toDouble().clamp(1.0, 24.0)
        : 8.0;
    final shiftProgress = (workedHours / targetHours).clamp(0.0, 1.0);
    final bool locReady = locationState.isServiceEnabled &&
        locationState.canAcquireForegroundLocation;

    final weeklyLogs = snap.history.take(7).toList().reversed.toList();
    double weeklyTotalHours = workedHours;
    final weekBars = <ChartBarDatum>[];
    for (final h in weeklyLogs) {
      final hrs = _parseWorkedHours(h.totalHours);
      weeklyTotalHours += hrs;
      final label = h.date.length >= 10 ? h.date.substring(8, 10) : h.date;
      weekBars.add(
        ChartBarDatum(
          label: label,
          value: hrs,
          valueLabel: '${hrs.toStringAsFixed(1)}h',
          highlighted: h.date == today?.date,
          color: hrs >= targetHours ? AppColors.primaryDeep : tokens.accent,
        ),
      );
    }

    final verifySummary = v == null
        ? 'Checking'
        : v.isGpsVerified
            ? 'GPS Verified'
            : v.isIpVerified
                ? 'Office IP'
                : v.isSsidKnown || v.isBssidVerified
                    ? 'Wi-Fi'
                    : 'Unverified';

    return RefreshIndicator(
      color: tokens.accent,
      onRefresh: () => ref.read(attendanceControllerProvider.notifier).refresh(),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 112),
        children: <Widget>[
          StaggeredEntrance(
            index: 0,
            child: AttendanceCard(
              isClockedIn: hasCheckedIn && !hasCheckedOut,
              isCompleted: hasCheckedOut,
              statusLabel: isOnBreak
                  ? 'On Break'
                  : hasCheckedOut
                      ? 'Checked Out'
                      : hasCheckedIn
                          ? 'On Duty'
                          : 'Standby',
              shiftLabel: today?.shift ?? 'General Shift',
              checkInTimeText: today?.checkIn ?? '—',
              checkOutTimeText: today?.checkOut ?? '—',
              workedDurationText: today?.totalHours ?? '0h 0m',
              verificationLabel: verifySummary,
              isSubmitting: _actionBusy,
              canCheckIn: !hasCheckedIn,
              canCheckOut: hasCheckedIn && !hasCheckedOut,
              onCheckIn: () => _runAction(
                () => ref.read(attendanceControllerProvider.notifier).punchIn(),
                'Shift clock started cleanly and workplace verification is active.',
                celebrationTitle: 'Checked In Successfully',
              ),
              onCheckOut: () async {
                final confirmed = await showPremiumAlertDialog(
                  context: context,
                  title: 'Check Out of Shift',
                  message:
                      'Are you ready to end your shift and log your check-out time?',
                  confirmLabel: 'Check Out',
                  icon: Icons.logout_rounded,
                  destructive: true,
                );
                if (!confirmed || !context.mounted) return;
                await _runAction(
                  () => ref.read(attendanceControllerProvider.notifier).punchOut(),
                  'Your daily attendance and shift duration have been saved.',
                  celebrationTitle: 'Checked Out Cleanly',
                );
              },
            ),
          ),
          if (hasCheckedIn) ...<Widget>[
            const SizedBox(height: 12),
            StaggeredEntrance(
              index: 1,
              child: GlassCard(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Text(
                          'Daily Shift Progress',
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                        const Spacer(),
                        Text(
                          '${workedHours.toStringAsFixed(1)}h / ${targetHours.toStringAsFixed(0)}h',
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                color: tokens.accent,
                                fontWeight: FontWeight.w700,
                              ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    AnimatedProgressIndicator(
                      value: shiftProgress,
                      height: 8,
                      color: shiftProgress >= 1.0
                          ? AppColors.liveGreen
                          : AppColors.accentCyan,
                    ),
                  ],
                ),
              ),
            ),
          ],
          if (weekBars.isNotEmpty) ...<Widget>[
            const SizedBox(height: 12),
            StaggeredEntrance(
              index: 2,
              child: GlassCard(
                padding: const EdgeInsets.all(15),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Text(
                          'Weekly Attendance Pace',
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                        const Spacer(),
                        EdufyiStatusBadge(
                          label: '${weeklyTotalHours.toStringAsFixed(1)}h logged',
                          tone: BadgeTone.success,
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    AnimatedBarChart(
                      bars: weekBars,
                      height: 108,
                      unitSuffix: 'h',
                    ),
                  ],
                ),
              ),
            ),
          ],
          if (hasCheckedIn && !hasCheckedOut) ...<Widget>[
            const SizedBox(height: 12),
            StaggeredEntrance(
              index: 1,
              child: PremiumButton(
                label: isOnBreak ? 'End Break & Resume Duty' : 'Take Shift Break',
                variant: PremiumButtonVariant.secondary,
                icon: isOnBreak
                    ? Icons.play_circle_outline_rounded
                    : Icons.free_breakfast_rounded,
                isLoading: _actionBusy,
                onPressed: () => _runAction(
                  () => isOnBreak
                      ? ref.read(attendanceControllerProvider.notifier).endBreak()
                      : ref
                          .read(attendanceControllerProvider.notifier)
                          .startBreak(),
                  isOnBreak ? 'Break ended.' : 'Break started.',
                ),
              ),
            ),
          ],
          const SizedBox(height: 18),
          const SectionHeader(title: 'Presence verification'),
          GlassCard(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                IntrinsicHeight(
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: _CompactPresenceCell(
                          label: 'GPS',
                          passed: v?.isGpsVerified == true,
                          value: v?.distanceMeters != null
                              ? '${v!.distanceMeters!.round()}m'
                              : 'Waiting',
                        ),
                      ),
                      VerticalDivider(
                        width: 14,
                        thickness: 1,
                        color: tokens.subtleBorder,
                      ),
                      Expanded(
                        child: _CompactPresenceCell(
                          label: 'Office IP',
                          passed: v?.isIpVerified == true,
                          value: v?.matchedNetworkLabel ??
                              (snap.clientIp ?? 'Unknown'),
                        ),
                      ),
                      VerticalDivider(
                        width: 14,
                        thickness: 1,
                        color: tokens.subtleBorder,
                      ),
                      Expanded(
                        child: _CompactPresenceCell(
                          label: 'Wi-Fi',
                          passed: v?.isSsidKnown == true ||
                              v?.isBssidVerified == true,
                          value: snap.wifiSsid ?? 'Cellular',
                        ),
                      ),
                    ],
                  ),
                ),
                if (v != null &&
                    !v.isEligible &&
                    v.message.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: tokens.isDark
                          ? const Color(0x2CF0A13E)
                          : AppColors.warningSoft,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: AppColors.warning.withValues(alpha: 0.4),
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        const Icon(
                          Icons.info_outline_rounded,
                          size: 16,
                          color: AppColors.accentGold,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            v.message,
                            style: TextStyle(
                              fontSize: 12,
                              color: tokens.isDark
                                  ? const Color(0xFFFDE68A)
                                  : AppColors.warningText,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 20),
          const SectionHeader(title: 'Location & Permissions'),
          StaggeredEntrance(
            index: 3,
            child: GlassCard(
              onTap: () => showLocationReadinessSheet(context),
              borderColor: !locReady
                  ? AppColors.warning.withValues(alpha: 0.45)
                  : trackingState.isActive
                      ? AppColors.liveGreen.withValues(alpha: 0.45)
                      : null,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: trackingState.isActive
                              ? const Color(0x2610B981)
                              : !locReady
                                  ? AppColors.warningSoft
                                  : tokens.surfaceSunken,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          trackingState.isActive
                              ? Icons.verified_user_rounded
                              : !locReady
                                  ? Icons.location_off_rounded
                                  : Icons.location_on_outlined,
                          color: trackingState.isActive
                              ? AppColors.liveGreen
                              : !locReady
                                  ? AppColors.accentGold
                                  : tokens.textMuted,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              trackingState.isActive
                                  ? 'Shift Location Active'
                                  : locReady
                                      ? 'Location Permissions Ready'
                                      : 'Permission Setup Needed',
                              style: Theme.of(context).textTheme.titleSmall,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              geo != null
                                  ? 'Campus status: ${geo.geofenceStatus} · Tap to manage permissions'
                                  : 'Tap to verify workplace GPS & battery settings',
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(color: tokens.textMuted),
                            ),
                          ],
                        ),
                      ),
                      AnimatedStatusBadge(
                        label: trackingState.isActive
                            ? 'Active'
                            : locReady
                                ? 'Ready'
                                : 'Setup',
                        tone: trackingState.isActive || locReady
                            ? BadgeTone.success
                            : BadgeTone.warning,
                        showPulseDot: trackingState.isActive,
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: <Widget>[
                      EdufyiStatusBadge(
                        label: switch (locationState.permissionLevel) {
                          LocationPermissionLevel.alwaysGranted =>
                            'Always Allowed',
                          LocationPermissionLevel.foregroundOnly =>
                            'While Using App',
                          LocationPermissionLevel.permanentlyDenied =>
                            'Blocked',
                          LocationPermissionLevel.denied => 'Not Allowed',
                          LocationPermissionLevel.unknown => 'Checking',
                        },
                        tone: locationState.permissionLevel ==
                                LocationPermissionLevel.alwaysGranted
                            ? BadgeTone.success
                            : locationState.canAcquireForegroundLocation
                                ? BadgeTone.info
                                : BadgeTone.warning,
                      ),
                      EdufyiStatusBadge(
                        label: locationState.isServiceEnabled
                            ? 'GPS On'
                            : 'GPS Off',
                        tone: locationState.isServiceEnabled
                            ? BadgeTone.success
                            : BadgeTone.danger,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHistoryTab(BuildContext context, AttendancePageSnapshot snap) {
    final tokens = EdufyiThemeTokens.of(context);
    final recentBars = snap.history
        .take(7)
        .toList()
        .reversed
        .map((AttendanceSummary item) {
      final parsed = _parseWorkedHours(item.totalHours);
      final dayShort = item.date.length >= 10
          ? item.date.substring(8, 10)
          : item.date;
      return ChartBarDatum(
        label: dayShort,
        value: parsed,
        valueLabel: '${parsed.toStringAsFixed(1)}h',
        highlighted: item.status.toLowerCase() == 'present',
        color: item.status.toLowerCase() == 'absent' ||
                item.status.toLowerCase() == 'lop'
            ? AppColors.danger
            : item.status.toLowerCase() == 'half_day' ||
                    item.status.toLowerCase() == 'late'
                ? AppColors.accentGold
                : tokens.accent,
      );
    }).toList();

    final mapByDate = <String, AttendanceSummary>{
      for (final AttendanceSummary item in snap.history) item.date: item,
    };

    final parts = snap.selectedMonth.split('-');
    final year = parts.isNotEmpty ? (int.tryParse(parts[0]) ?? DateTime.now().year) : DateTime.now().year;
    final month = parts.length > 1 ? (int.tryParse(parts[1]) ?? DateTime.now().month) : DateTime.now().month;
    final firstDay = DateTime(year, month, 1);
    final daysInMonth = DateUtils.getDaysInMonth(year, month);
    final leadingBlanks = (firstDay.weekday - DateTime.monday) % 7;

    final selectedKey = _selectedCalendarDay != null
        ? '${_selectedCalendarDay!.year}-${_selectedCalendarDay!.month.toString().padLeft(2, '0')}-${_selectedCalendarDay!.day.toString().padLeft(2, '0')}'
        : null;
    final selectedEntry = selectedKey != null ? mapByDate[selectedKey] : null;

    return Column(
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  'Month: ${snap.selectedMonth}',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ),
              if (snap.isRegularisationSupported)
                PremiumButton(
                  label: 'Regularise',
                  icon: Icons.edit_calendar_outlined,
                  variant: PremiumButtonVariant.secondary,
                  fullWidth: false,
                  height: 36,
                  onPressed: _openRegularisationDialog,
                ),
            ],
          ),
        ),
        Expanded(
          child: snap.history.isEmpty && snap.regularisations.isEmpty
              ? const EmptyState(
                  icon: Icons.event_note_outlined,
                  title: 'No attendance history',
                  message: 'Your attendance punches for this month appear here.',
                )
              : ListView(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 112),
                  children: <Widget>[
                    if (snap.history.isNotEmpty) ...<Widget>[
                      GlassCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            const SectionHeader(title: 'Monthly Attendance Grid'),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: const <String>[
                                'M',
                                'T',
                                'W',
                                'T',
                                'F',
                                'S',
                                'S',
                              ]
                                  .map(
                                    (String d) => Expanded(
                                      child: Center(
                                        child: Text(
                                          d,
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                            color: AppColors.muted,
                                          ),
                                        ),
                                      ),
                                    ),
                                  )
                                  .toList(),
                            ),
                            const SizedBox(height: 8),
                            GridView.builder(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              itemCount: leadingBlanks + daysInMonth,
                              gridDelegate:
                                  const SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 7,
                                mainAxisSpacing: 6,
                                crossAxisSpacing: 6,
                                childAspectRatio: 1,
                              ),
                              itemBuilder: (BuildContext context, int idx) {
                                if (idx < leadingBlanks) {
                                  return const SizedBox.shrink();
                                }
                                final day = idx - leadingBlanks + 1;
                                final dateKey =
                                    '$year-${month.toString().padLeft(2, '0')}-${day.toString().padLeft(2, '0')}';
                                final entry = mapByDate[dateKey];
                                final isSelected = selectedKey == dateKey;
                                Color? dotColor;
                                if (entry != null) {
                                  final st = entry.status.toLowerCase();
                                  dotColor = st == 'present'
                                      ? AppColors.liveGreen
                                      : st == 'absent' || st == 'lop'
                                          ? AppColors.danger
                                          : st == 'half_day' || st == 'late'
                                              ? AppColors.accentGold
                                              : AppColors.info;
                                }

                                return GestureDetector(
                                  onTap: () => setState(() {
                                    final d = DateTime(year, month, day);
                                    _selectedCalendarDay =
                                        isSelected ? null : d;
                                  }),
                                  child: Container(
                                    decoration: BoxDecoration(
                                      color: isSelected
                                          ? tokens.accent.withValues(alpha: 0.2)
                                          : tokens.surfaceSunken,
                                      borderRadius: BorderRadius.circular(10),
                                      border: isSelected
                                          ? Border.all(
                                              color: tokens.accent,
                                              width: 1.5,
                                            )
                                          : null,
                                    ),
                                    child: Column(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: <Widget>[
                                        Text(
                                          '$day',
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: entry != null
                                                ? FontWeight.w700
                                                : FontWeight.w500,
                                            color: tokens.textPrimary,
                                          ),
                                        ),
                                        const SizedBox(height: 3),
                                        Container(
                                          width: 6,
                                          height: 6,
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            color:
                                                dotColor ?? Colors.transparent,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                            if (selectedEntry != null) ...<Widget>[
                              const SizedBox(height: 12),
                              Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: tokens.softAccent,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Row(
                                  children: <Widget>[
                                    Expanded(
                                      child: Text(
                                        '${selectedEntry.date}: In ${selectedEntry.checkIn ?? '--'} · Out ${selectedEntry.checkOut ?? '--'} · ${selectedEntry.totalHours}',
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodySmall
                                            ?.copyWith(
                                              color: tokens.textPrimary,
                                              fontWeight: FontWeight.w600,
                                            ),
                                      ),
                                    ),
                                      EdufyiStatusBadge(
                                        label: _formatAttendanceStatusLabel(
                                          selectedEntry.status,
                                        ),
                                        tone: _statusTone(selectedEntry.status),
                                      ),
                                  ],
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      if (recentBars.isNotEmpty) ...<Widget>[
                        GlassCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              const SectionHeader(
                                title: 'Recent Working Hours',
                              ),
                              AnimatedBarChart(
                                bars: recentBars,
                                height: 126,
                                unitSuffix: 'h',
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                      ],
                    ],
                    if (snap.regularisations.isNotEmpty) ...<Widget>[
                      const SectionHeader(title: 'Regularisation requests'),
                      GroupedSurface(
                        children: snap.regularisations
                            .map(
                              (AttendanceRegularisationItem r) => GroupedListRow(
                                title:
                                    '${r.date} · ${r.requestType.replaceAll('_', ' ')}',
                                subtitle: r.reason,
                                trailing: EdufyiStatusBadge(
                                  label: r.status,
                                  tone: r.status == 'approved'
                                      ? BadgeTone.success
                                      : r.status == 'rejected'
                                          ? BadgeTone.danger
                                          : BadgeTone.warning,
                                ),
                              ),
                            )
                            .toList(),
                      ),
                      const SizedBox(height: 18),
                    ],
                    const SectionHeader(title: 'Daily attendance log'),
                    GroupedSurface(
                      children: snap.history
                          .map(
                            (AttendanceSummary item) => GroupedListRow(
                              title: item.date,
                              subtitle:
                                  'In ${item.checkIn ?? '--'} · Out ${item.checkOut ?? '--'} · ${item.totalHours}',
                              leading: Icon(
                                Icons.schedule_rounded,
                                size: 18,
                                color: tokens.accent,
                              ),
                              trailing: EdufyiStatusBadge(
                                label: _formatAttendanceStatusLabel(item.status),
                                tone: _statusTone(item.status),
                              ),
                            ),
                          )
                          .toList(),
                    ),
                  ],
                ),
        ),
      ],
    );
  }

  String _formatAttendanceStatusLabel(String raw) {
    switch (raw.trim().toLowerCase()) {
      case 'weekly_off':
        return 'Weekly Off';
      case 'comp_off':
        return 'Comp Off (Paid)';
      case 'on-leave':
        return 'On Leave';
      case 'half-day':
      case 'half_day':
        return 'Half Day';
      case 'early-logout':
      case 'early_logout':
        return 'Early Logout';
      case 'lop':
        return 'LOP';
      default:
        return raw;
    }
  }

  BadgeTone _statusTone(String raw) {
    switch (raw.trim().toLowerCase()) {
      case 'present':
        return BadgeTone.success;
      case 'absent':
      case 'lop':
        return BadgeTone.danger;
      case 'late':
      case 'half-day':
      case 'half_day':
      case 'early-logout':
      case 'early_logout':
        return BadgeTone.warning;
      case 'weekly_off':
        return BadgeTone.neutral;
      default:
        return BadgeTone.info;
    }
  }

  Widget _buildShiftsTab(BuildContext context, AttendancePageSnapshot snap) {
    final tokens = EdufyiThemeTokens.of(context);
    if (snap.shifts.isEmpty) {
      return const EmptyState(
        icon: Icons.schedule_rounded,
        title: 'No shift configuration',
        message: 'Company shift timings are not configured yet.',
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 112),
      itemCount: snap.shifts.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (BuildContext context, int i) {
        final s = snap.shifts[i];
        return GlassCard(
          child: Row(
            children: <Widget>[
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: tokens.softAccent,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(Icons.timelapse_rounded, color: tokens.accent),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(s.name, style: Theme.of(context).textTheme.titleSmall),
                    const SizedBox(height: 4),
                    Text(
                      '${s.startTime} – ${s.endTime} · Grace ${s.gracePeriodMinutes}m · Min Campus ${s.requiredCampusHours}h',
                      style: Theme.of(context)
                          .textTheme
                          .bodySmall
                          ?.copyWith(color: tokens.textMuted),
                    ),
                  ],
                ),
              ),
              if (s.isDefault)
                const EdufyiStatusBadge(label: 'Default', tone: BadgeTone.info),
            ],
          ),
        );
      },
    );
  }

  Widget _buildTeamTab(BuildContext context, AttendancePageSnapshot snap) {
    final tokens = EdufyiThemeTokens.of(context);
    final pendingRegs = snap.teamRegularisations
        .where((AttendanceRegularisationItem r) => r.status == 'pending')
        .toList();
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 112),
      children: <Widget>[
        if (pendingRegs.isNotEmpty) ...<Widget>[
          const SectionHeader(title: 'Pending Regularisation Approvals'),
          ...pendingRegs.map(
            (AttendanceRegularisationItem r) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: GlassCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      '${r.employeeName} (${r.employeeId}) · ${r.date}',
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      r.reason,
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
                            height: 40,
                            onPressed: () => _runAction(
                              () => ref
                                  .read(attendanceControllerProvider.notifier)
                                  .reviewRegularisation(
                                    id: r.id,
                                    decision: 'rejected',
                                  ),
                              'Regularisation rejected.',
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: GradientButton(
                            label: 'Approve',
                            height: 40,
                            onPressed: () => _runAction(
                              () => ref
                                  .read(attendanceControllerProvider.notifier)
                                  .reviewRegularisation(
                                    id: r.id,
                                    decision: 'approved',
                                  ),
                              'Regularisation approved.',
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
        ],
        if (snap.workforceGps.isNotEmpty) ...<Widget>[
          const SectionHeader(title: 'Team GPS Status Today'),
          ...snap.workforceGps.take(15).map(
                (WorkforceGpsMember m) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: GlassCard(
                    child: Row(
                      children: <Widget>[
                        ProfileAvatar(
                          initials: m.employeeName.isNotEmpty
                              ? m.employeeName[0].toUpperCase()
                              : 'E',
                          radius: 18,
                          showOnlineIndicator: true,
                          isOnline:
                              m.geofenceStatus.toLowerCase() == 'inside',
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                '${m.employeeName} (${m.employeeId})',
                                style: Theme.of(context).textTheme.titleSmall,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${m.department} · Outside: ${m.outsideMinutes}m (${m.outsideTripsCount} trips)',
                                style: Theme.of(context)
                                    .textTheme
                                    .bodySmall
                                    ?.copyWith(color: tokens.textMuted),
                              ),
                            ],
                          ),
                        ),
                        EdufyiStatusBadge(
                          label: m.geofenceStatus,
                          tone: m.geofenceStatus.toLowerCase() == 'inside'
                              ? BadgeTone.success
                              : BadgeTone.warning,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          const SizedBox(height: 12),
        ],
        const SectionHeader(title: 'Monthly Team Attendance'),
        if (snap.teamSummary.isEmpty)
          const EmptyState(
            icon: Icons.groups_outlined,
            title: 'No team summary',
            message: 'No team attendance records for this month.',
          )
        else
          ...snap.teamSummary.map(
            (TeamAttendanceEmployeeSummary t) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: GlassCard(
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            '${t.employeeName} (${t.employeeId})',
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Present: ${t.presentDays} · Late: ${t.lateLoginsCount} · Payable: ${t.payableDays}',
                            style: Theme.of(context)
                                .textTheme
                                .bodySmall
                                ?.copyWith(color: tokens.textMuted),
                          ),
                        ],
                      ),
                    ),
                    EdufyiStatusBadge(
                      label: 'LOP ${t.totalLopDays}',
                      tone: t.totalLopDays > 0
                          ? BadgeTone.warning
                          : BadgeTone.success,
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _CompactPresenceCell extends StatelessWidget {
  const _CompactPresenceCell({
    required this.label,
    required this.passed,
    required this.value,
  });

  final String label;
  final bool passed;
  final String value;

  @override
  Widget build(BuildContext context) {
    final tokens = EdufyiThemeTokens.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Row(
          children: <Widget>[
            Icon(
              passed ? Icons.check_circle_rounded : Icons.schedule_rounded,
              size: 14,
              color: passed ? AppColors.liveGreen : AppColors.accentGold,
            ),
            const SizedBox(width: 4),
            Text(
              label,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: tokens.textMuted,
                    fontSize: 11.5,
                  ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w600,
                fontSize: 12.5,
                color: tokens.textPrimary,
              ),
        ),
      ],
    );
  }
}
