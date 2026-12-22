import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_colors.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/services/platform_bridge_service.dart';
import '../../../shared/widgets/ambient_background.dart';
import '../../../shared/widgets/edufyi_charts.dart';
import '../../../shared/widgets/edufyi_motion.dart';
import '../../../shared/widgets/edufyi_status_badge.dart';
import '../../../shared/widgets/glass_app_bar.dart';
import '../../../shared/widgets/glass_card.dart';
import '../../../shared/widgets/grouped_surface.dart';
import '../../../shared/widgets/premium_buttons.dart';
import '../../../shared/widgets/premium_feedback_and_tiles.dart';
import '../../../shared/widgets/premium_inputs_and_modals.dart';
import '../../../shared/widgets/section_header.dart';
import '../../authentication/presentation/auth_controller.dart';
import '../data/calendar_repository.dart';
import '../domain/calendar_models.dart';

class CalendarController extends AsyncNotifier<CalendarPageSnapshot> {
  @override
  Future<CalendarPageSnapshot> build() {
    final now = DateTime.now();
    return ref.read(calendarRepositoryProvider).loadMonth(now.year, now.month);
  }

  Future<void> loadMonth(int year, int month) async {
    state = const AsyncLoading<CalendarPageSnapshot>();
    state = await AsyncValue.guard(
      () => ref.read(calendarRepositoryProvider).loadMonth(year, month),
    );
  }

  Future<void> refresh() async {
    final cur = state.valueOrNull;
    final now = DateTime.now();
    final y = cur?.year ?? now.year;
    final m = cur?.month ?? now.month;
    final fresh = await ref.read(calendarRepositoryProvider).loadMonth(y, m);
    state = AsyncData<CalendarPageSnapshot>(fresh);
  }
}

final calendarControllerProvider =
    AsyncNotifierProvider<CalendarController, CalendarPageSnapshot>(
  CalendarController.new,
);

class CalendarScreen extends ConsumerStatefulWidget {
  const CalendarScreen({super.key});

  @override
  ConsumerState<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends ConsumerState<CalendarScreen> {
  static const List<String> _monthNames = <String>[
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  int? _selectedDay;

  void _shiftMonth(CalendarPageSnapshot cur, int delta) {
    var m = cur.month + delta;
    var y = cur.year;
    if (m < 1) {
      m = 12;
      y -= 1;
    } else if (m > 12) {
      m = 1;
      y += 1;
    }
    setState(() => _selectedDay = null);
    ref.read(calendarControllerProvider.notifier).loadMonth(y, m);
  }

  Future<void> _openCreateEventSheet() async {
    final titleCtrl = TextEditingController();
    final dateCtrl = TextEditingController(
      text: DateTime.now().toIso8601String().substring(0, 10),
    );
    final timeCtrl = TextEditingController(text: '10:30');
    final descCtrl = TextEditingController();
    var busy = false;

    await showGlassBottomSheet<void>(
      context: context,
      builder: (BuildContext ctx) => StatefulBuilder(
        builder: (BuildContext context, StateSetter setSheetState) =>
            GlassBottomSheet(
          title: 'Schedule Calendar Event',
          subtitle: 'Add a team sync, milestone, or workspace reminder.',
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              PremiumInput(
                controller: titleCtrl,
                label: 'Event Title',
                hint: 'Sprint Sync or Department Townhall',
              ),
              const SizedBox(height: 12),
              Row(
                children: <Widget>[
                  Expanded(
                    child: PremiumDatePicker(
                      controller: dateCtrl,
                      label: 'Date (YYYY-MM-DD)',
                      firstDate: DateTime(2024),
                      lastDate: DateTime(2030),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: PremiumInput(
                      controller: timeCtrl,
                      label: 'Start Time',
                      hint: '10:30',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              PremiumInput(
                controller: descCtrl,
                label: 'Notes (Optional)',
                maxLines: 2,
              ),
              const SizedBox(height: 16),
              GradientButton(
                label: 'Create Event',
                isLoading: busy,
                onPressed: () async {
                  if (titleCtrl.text.trim().isEmpty) return;
                  setSheetState(() => busy = true);
                  try {
                    await ref.read(calendarRepositoryProvider).createEvent(
                          title: titleCtrl.text.trim(),
                          date: dateCtrl.text.trim(),
                          startTime: timeCtrl.text.trim(),
                          category: 'Meeting',
                          description: descCtrl.text.trim(),
                        );
                    await ref
                        .read(calendarControllerProvider.notifier)
                        .refresh();
                    if (ctx.mounted) {
                      Navigator.of(ctx).pop();
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Calendar event added.')),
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

  Future<void> _openApplyCompOff() async {
    final dateCtrl = TextEditingController(
      text: DateTime.now().toIso8601String().substring(0, 10),
    );
    final reasonCtrl = TextEditingController();
    var duration = 'full_day';
    var busy = false;

    await showGlassBottomSheet<void>(
      context: context,
      builder: (BuildContext ctx) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setSheetState) {
            return GlassBottomSheet(
              title: 'Apply Comp-Off Leave',
              subtitle: 'Redeem compensatory off earned on holidays or week-offs.',
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  PremiumDatePicker(
                    controller: dateCtrl,
                    label: 'Comp-Off Date',
                    firstDate: DateTime.now(),
                    lastDate: DateTime.now().add(const Duration(days: 180)),
                  ),
                  const SizedBox(height: 12),
                  SegmentedButton<String>(
                    segments: const <ButtonSegment<String>>[
                      ButtonSegment(
                        value: 'full_day',
                        label: Text('Full Day (1.0)'),
                      ),
                      ButtonSegment(
                        value: 'half_day',
                        label: Text('Half Day (0.5)'),
                      ),
                    ],
                    selected: <String>{duration},
                    onSelectionChanged: (Set<String> s) {
                      setSheetState(() => duration = s.first);
                    },
                  ),
                  const SizedBox(height: 12),
                  PremiumInput(
                    controller: reasonCtrl,
                    maxLines: 2,
                    label: 'Reason',
                  ),
                  const SizedBox(height: 16),
                  GradientButton(
                    label: 'Apply Comp-Off',
                    isLoading: busy,
                    onPressed: () async {
                      setSheetState(() => busy = true);
                      try {
                        await ref.read(calendarRepositoryProvider).applyCompOff(
                              compOffDate: dateCtrl.text.trim(),
                              duration: duration,
                              reason: reasonCtrl.text.trim(),
                            );
                        await ref
                            .read(calendarControllerProvider.notifier)
                            .refresh();
                        if (context.mounted) {
                          Navigator.of(context).pop();
                          await showSuccessConfirmationOverlay(
                            context,
                            title: 'Comp-Off Requested',
                            subtitle:
                                'Your compensatory off application has been submitted.',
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
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = EdufyiThemeTokens.of(context);
    final user = ref.watch(authControllerProvider).user;
    final canApprove = user?.canApproveTeamLeave == true;
    final asyncCal = ref.watch(calendarControllerProvider);

    return EdufyiAmbientBackground(
      child: DefaultTabController(
        length: 3,
        child: Scaffold(
          backgroundColor: Colors.transparent,
          appBar: GlassAppBar(
            eyebrow: 'Schedule, holidays and comp-off',
            title: 'Calendar & Meet',
            actions: <Widget>[
              IconButton(
                tooltip: 'New event',
                onPressed: _openCreateEventSheet,
                icon: Icon(Icons.add_circle_outline_rounded, color: tokens.accent),
              ),
            ],
            bottom: TabBar(
              labelColor: tokens.accent,
              unselectedLabelColor: tokens.textMuted,
              indicatorColor: tokens.accent,
              indicatorWeight: 2.5,
              dividerColor: tokens.subtleBorder,
              tabs: const <Tab>[
                Tab(text: 'Events'),
                Tab(text: 'Holidays'),
                Tab(text: 'Comp-Off'),
              ],
            ),
          ),
          body: asyncCal.when(
            loading: () => const LoadingShimmer(itemCount: 4),
            error: (Object e, StackTrace _) => ErrorState(
              message: e.toString(),
              onRetry: () =>
                  ref.read(calendarControllerProvider.notifier).refresh(),
            ),
            data: (CalendarPageSnapshot snap) {
              return TabBarView(
                children: <Widget>[
                  _buildEventsTab(context, snap),
                  _buildHolidaysTab(context, snap),
                  _buildCompOffTab(context, snap, canApprove),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildEventsTab(BuildContext context, CalendarPageSnapshot snap) {
    final tokens = EdufyiThemeTokens.of(context);
    final monthLabel = '${_monthNames[snap.month - 1]} ${snap.year}';
    final daysInMonth = DateUtils.getDaysInMonth(snap.year, snap.month);
    final firstDay = DateTime(snap.year, snap.month, 1);
    final leadingBlanks = (firstDay.weekday - DateTime.monday) % 7;

    final markedDates = <String>{
      for (final CalendarEventItem ev in snap.events) ev.date,
      for (final HolidayItem h in snap.holidays) h.date,
    };

    final selectedPrefix = _selectedDay != null
        ? '${snap.year}-${snap.month.toString().padLeft(2, '0')}-${_selectedDay!.toString().padLeft(2, '0')}'
        : null;

    final displayedEvents = selectedPrefix == null
        ? snap.events
        : snap.events
            .where((CalendarEventItem ev) => ev.date == selectedPrefix)
            .toList();

    final featuredMeet = snap.events.cast<CalendarEventItem?>().firstWhere(
          (CalendarEventItem? e) =>
              e != null &&
              ((e.meetUrl ?? '').isNotEmpty ||
                  e.type.toLowerCase().contains('meet') ||
                  e.category.toLowerCase().contains('meet')),
          orElse: () => null,
        );

    return RefreshIndicator(
      color: tokens.accent,
      onRefresh: () => ref.read(calendarControllerProvider.notifier).refresh(),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 112),
        children: <Widget>[
          if (featuredMeet != null) ...<Widget>[
            StaggeredEntrance(
              index: 0,
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  gradient: AppColors.clockHeroGradient,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(
                    color: AppColors.electricCyan.withValues(alpha: 0.25),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        const EdufyiStatusBadge(
                          label: 'Up Next',
                          tone: BadgeTone.success,
                          showPulseDot: true,
                        ),
                        const Spacer(),
                        Text(
                          '${featuredMeet.date}${featuredMeet.startTime != null ? ' · ${featuredMeet.startTime}' : ''}',
                          style: const TextStyle(
                            color: Color(0xCC9FE8F5),
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      featuredMeet.title,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    if ((featuredMeet.meetUrl ?? '').isNotEmpty) ...<Widget>[
                      const SizedBox(height: 12),
                      PremiumButton(
                        label: 'Join Meet',
                        icon: Icons.videocam_rounded,
                        height: 38,
                        variant: PremiumButtonVariant.glass,
                        onPressed: () => ref
                            .read(platformBridgeProvider)
                            .openExternalUrl(featuredMeet.meetUrl!),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
          ],
          StaggeredEntrance(
            index: 1,
            child: GlassCard(
              padding: const EdgeInsets.all(14),
              child: Column(
                children: <Widget>[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      IconButton(
                        onPressed: () => _shiftMonth(snap, -1),
                        icon: Icon(Icons.chevron_left_rounded, color: tokens.accent),
                      ),
                      Text(
                        monthLabel,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      IconButton(
                        onPressed: () => _shiftMonth(snap, 1),
                        icon: Icon(
                          Icons.chevron_right_rounded,
                          color: tokens.accent,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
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
                      if (idx < leadingBlanks) return const SizedBox.shrink();
                      final day = idx - leadingBlanks + 1;
                      final key =
                          '${snap.year}-${snap.month.toString().padLeft(2, '0')}-${day.toString().padLeft(2, '0')}';
                      final hasEvent = markedDates.contains(key);
                      final isSelected = _selectedDay == day;
                      final now = DateTime.now();
                      final isToday = now.year == snap.year &&
                          now.month == snap.month &&
                          now.day == day;

                      return GestureDetector(
                        onTap: () => setState(() {
                          _selectedDay = isSelected ? null : day;
                        }),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 160),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? tokens.accent
                                : isToday
                                    ? tokens.softAccent
                                    : tokens.surfaceSunken,
                            borderRadius: BorderRadius.circular(10),
                            border: isToday && !isSelected
                                ? Border.all(color: tokens.accent, width: 1.2)
                                : null,
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: <Widget>[
                              Text(
                                '$day',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: isSelected || isToday
                                      ? FontWeight.w800
                                      : FontWeight.w500,
                                  color: isSelected
                                      ? Colors.white
                                      : tokens.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Container(
                                width: 5,
                                height: 5,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: hasEvent
                                      ? (isSelected
                                          ? Colors.white
                                          : AppColors.accentCyan)
                                      : Colors.transparent,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                  if (_selectedDay != null) ...<Widget>[
                    const SizedBox(height: 10),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        onPressed: () => setState(() => _selectedDay = null),
                        icon: const Icon(Icons.clear_rounded, size: 15),
                        label: Text('Showing $selectedPrefix · Show full month'),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          if (snap.birthdays.isNotEmpty ||
              snap.anniversaries.isNotEmpty) ...<Widget>[
            const SizedBox(height: 16),
            const SectionHeader(title: 'Celebrations this month'),
            GroupedSurface(
              children: <Widget>[
                ...snap.birthdays.take(4).map(
                      (CelebrationPerson p) => GroupedListRow(
                        title: p.name,
                        subtitle: 'Birthday',
                        leading: Icon(
                          Icons.cake_outlined,
                          size: 19,
                          color: tokens.accent,
                        ),
                        trailing: Text(
                          p.date,
                          style: Theme.of(context)
                              .textTheme
                              .bodySmall
                              ?.copyWith(color: tokens.textMuted),
                        ),
                      ),
                    ),
                ...snap.anniversaries.take(4).map(
                      (CelebrationPerson p) => GroupedListRow(
                        title: p.name,
                        subtitle: 'Work anniversary',
                        leading: const Icon(
                          Icons.workspace_premium_outlined,
                          size: 19,
                          color: AppColors.accentGold,
                        ),
                        trailing: Text(
                          p.date,
                          style: Theme.of(context)
                              .textTheme
                              .bodySmall
                              ?.copyWith(color: tokens.textMuted),
                        ),
                      ),
                    ),
              ],
            ),
          ],
          const SizedBox(height: 18),
          SectionHeader(title: 'Schedule (${displayedEvents.length})'),
          if (displayedEvents.isEmpty)
            const EmptyState(
              icon: Icons.event_outlined,
              title: 'No calendar items',
              message: 'No scheduled events or leaves for the selected period.',
            )
          else
            GroupedSurface(
              children: displayedEvents
                  .map(
                    (CalendarEventItem ev) => GroupedListRow(
                      title: ev.title,
                      subtitle:
                          '${ev.date}${ev.startTime != null ? ' · ${ev.startTime}' : ''}${ev.locationName != null ? ' · ${ev.locationName}' : ''}',
                      trailing: ev.meetUrl != null && ev.meetUrl!.isNotEmpty
                          ? TextButton.icon(
                              onPressed: () => ref
                                  .read(platformBridgeProvider)
                                  .openExternalUrl(ev.meetUrl!),
                              icon: const Icon(Icons.videocam_outlined, size: 16),
                              label: const Text('Join'),
                            )
                          : EdufyiStatusBadge(
                              label: ev.type.replaceAll('_', ' '),
                              tone: ev.type == 'holiday'
                                  ? BadgeTone.success
                                  : ev.type == 'meeting'
                                      ? BadgeTone.info
                                      : BadgeTone.neutral,
                            ),
                    ),
                  )
                  .toList(),
            ),
        ],
      ),
    );
  }

  Widget _buildHolidaysTab(BuildContext context, CalendarPageSnapshot snap) {
    final tokens = EdufyiThemeTokens.of(context);
    if (snap.holidays.isEmpty) {
      return const EmptyState(
        icon: Icons.celebration_outlined,
        title: 'No holidays listed',
        message: 'Company holiday schedule will appear here.',
      );
    }
    return RefreshIndicator(
      color: tokens.accent,
      onRefresh: () => ref.read(calendarControllerProvider.notifier).refresh(),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 112),
        children: <Widget>[
          GroupedSurface(
            children: snap.holidays
                .map(
                  (HolidayItem h) => GroupedListRow(
                    title: h.name,
                    subtitle: '${h.date} · ${h.category}',
                    leading: Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: tokens.softAccent,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        Icons.celebration_outlined,
                        size: 18,
                        color: tokens.accent,
                      ),
                    ),
                    trailing: EdufyiStatusBadge(
                      label: h.isPaid ? 'Paid' : 'Optional',
                      tone: BadgeTone.success,
                    ),
                  ),
                )
                .toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildCompOffTab(
    BuildContext context,
    CalendarPageSnapshot snap,
    bool canApprove,
  ) {
    final tokens = EdufyiThemeTokens.of(context);
    final bal = snap.compOffBalance;
    final compProgress = bal.totalEarned > 0
        ? (bal.availableBalance / bal.totalEarned).clamp(0.0, 1.0)
        : 0.0;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 112),
      children: <Widget>[
        GlassCard(
          child: Row(
            children: <Widget>[
              AnimatedRingChart(
                progress: compProgress,
                centerValue: '${bal.availableBalance}d',
                centerLabel: 'Comp-Off',
                size: 84,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'Available Comp-Off',
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Earned: ${bal.totalEarned} · Used: ${bal.totalUsed}',
                      style: Theme.of(context)
                          .textTheme
                          .bodySmall
                          ?.copyWith(color: tokens.textMuted),
                    ),
                    const SizedBox(height: 10),
                    GradientButton(
                      label: 'Apply Comp-Off',
                      height: 38,
                      onPressed: _openApplyCompOff,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        const SectionHeader(title: 'Comp-Off Applications'),
        if (snap.compOffApps.isEmpty)
          const EmptyState(
            icon: Icons.work_history_outlined,
            title: 'No Comp-Off applications',
            message: 'Work on holidays or weekly offs earns Comp-Off credits.',
          )
        else
          ...snap.compOffApps.map(
            (CompOffApplicationItem app) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: GlassCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            '${app.compOffDate} · ${app.units} day(s)',
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                        ),
                        EdufyiStatusBadge(
                          label: app.status,
                          tone: app.status == 'approved'
                              ? BadgeTone.success
                              : app.status == 'pending'
                                  ? BadgeTone.warning
                                  : BadgeTone.danger,
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      app.reason,
                      style: Theme.of(context)
                          .textTheme
                          .bodySmall
                          ?.copyWith(color: tokens.textMuted),
                    ),
                    if (app.status == 'pending') ...<Widget>[
                      const SizedBox(height: 8),
                      Row(
                        children: <Widget>[
                          TextButton(
                            onPressed: () async {
                              await ref
                                  .read(calendarRepositoryProvider)
                                  .cancelCompOff(app.id);
                              await ref
                                  .read(calendarControllerProvider.notifier)
                                  .refresh();
                            },
                            child: const Text('Cancel'),
                          ),
                          if (canApprove) ...<Widget>[
                            const Spacer(),
                            GradientButton(
                              label: 'Approve',
                              fullWidth: false,
                              height: 36,
                              onPressed: () async {
                                await ref
                                    .read(calendarRepositoryProvider)
                                    .reviewCompOff(id: app.id, action: 'approve');
                                await ref
                                    .read(calendarControllerProvider.notifier)
                                    .refresh();
                              },
                            ),
                          ],
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}
