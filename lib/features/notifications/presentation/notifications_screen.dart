import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../app/theme/app_colors.dart';
import '../../../core/utils/date_time_utils.dart';
import '../../../shared/widgets/ambient_background.dart';
import '../../../shared/widgets/glass_app_bar.dart';
import '../../../shared/widgets/premium_feedback_and_tiles.dart';
import '../../../shared/widgets/premium_inputs_and_modals.dart';
import '../domain/notification_models.dart';
import 'notifications_controller.dart';

class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  static const List<(String, String)> _categories = <(String, String)>[
    ('all', 'All'),
    ('attendance', 'Attendance'),
    ('leave', 'Leave'),
    ('task', 'Tasks'),
    ('work_report', 'Reports'),
    ('payroll', 'Payroll'),
    ('announcement', 'Announcements'),
    ('calendar', 'Calendar'),
    ('gps', 'Location'),
  ];

  void _navigateToTarget(BuildContext context, AppNotificationItem item) {
    final cat = item.category.toLowerCase();
    if (cat.contains('attendance') || cat.contains('gps')) {
      context.go(AppRoutes.attendance);
    } else if (cat.contains('leave')) {
      context.go(AppRoutes.leave);
    } else if (cat.contains('work_report') || cat.contains('report')) {
      context.push(AppRoutes.workReportEditor);
    } else if (cat.contains('task')) {
      context.go(AppRoutes.work);
    } else if (cat.contains('payroll') || cat.contains('payslip')) {
      context.push(AppRoutes.payroll);
    } else if (cat.contains('announcement') || cat.contains('notice')) {
      context.push(AppRoutes.announcements);
    } else if (cat.contains('calendar') || cat.contains('holiday')) {
      context.go(AppRoutes.calendar);
    }
  }

  void _openPreferencesSheet(
    BuildContext context,
    WidgetRef ref,
    NotificationsState state,
  ) {
    showGlassBottomSheet<void>(
      context: context,
      builder: (BuildContext ctx) {
        var prefs = state.preferences;
        var muted = state.soundMuted;
        var vibe = state.vibrationEnabled;
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setModalState) {
            final tokens = EdufyiThemeTokens.of(context);
            Widget toggleTile(
              String label,
              bool value,
              NotificationPreferences Function(bool v) updater,
            ) {
              return SwitchListTile(
                title: Text(label),
                value: value,
                activeThumbColor: tokens.accent,
                onChanged: (bool v) async {
                  setModalState(() {
                    prefs = updater(v);
                  });
                  await ref
                      .read(notificationsControllerProvider.notifier)
                      .updatePreferences(prefs);
                },
              );
            }

            return GlassBottomSheet(
              title: 'Notification Sound & Alerts',
              subtitle:
                  'Customize chime audio, haptic alerts, and HR categories.',
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  SwitchListTile(
                    title: const Text('Play Notification Chime Sound'),
                    subtitle: const Text(
                      'Audible harmonic alert for incoming leaves, tasks & notices',
                    ),
                    secondary: Icon(
                      muted
                          ? Icons.volume_off_rounded
                          : Icons.volume_up_rounded,
                      color: muted ? tokens.textMuted : tokens.accent,
                    ),
                    value: !muted,
                    activeThumbColor: tokens.accent,
                    onChanged: (_) async {
                      setModalState(() => muted = !muted);
                      await ref
                          .read(notificationsControllerProvider.notifier)
                          .toggleSoundMuted();
                    },
                  ),
                  SwitchListTile(
                    title: const Text('Vibration & Haptic Feedback'),
                    secondary: Icon(Icons.vibration_rounded, color: tokens.accent),
                    value: vibe,
                    activeThumbColor: tokens.accent,
                    onChanged: (_) async {
                      setModalState(() => vibe = !vibe);
                      await ref
                          .read(notificationsControllerProvider.notifier)
                          .toggleVibrationEnabled();
                    },
                  ),
                  const Divider(height: 16),
                  toggleTile(
                    'Attendance alerts',
                    prefs.attendance,
                    (bool v) => prefs.copyWith(attendance: v),
                  ),
                  toggleTile(
                    'Leave updates',
                    prefs.leave,
                    (bool v) => prefs.copyWith(leave: v),
                  ),
                  toggleTile(
                    'Tasks & Work',
                    prefs.tasks,
                    (bool v) => prefs.copyWith(tasks: v),
                  ),
                  toggleTile(
                    'Announcements',
                    prefs.announcements,
                    (bool v) => prefs.copyWith(announcements: v),
                  ),
                  toggleTile(
                    'Payroll & Payslips',
                    prefs.payroll,
                    (bool v) => prefs.copyWith(payroll: v),
                  ),
                  toggleTile(
                    'Attendance Verification',
                    prefs.gps,
                    (bool v) => prefs.copyWith(gps: v),
                  ),
                  toggleTile(
                    'HR Operations',
                    prefs.hr,
                    (bool v) => prefs.copyWith(hr: v),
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
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = EdufyiThemeTokens.of(context);
    final asyncState = ref.watch(notificationsControllerProvider);
    final data = asyncState.valueOrNull;

    return EdufyiAmbientBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: GlassAppBar(
          eyebrow: 'Live chimes, preferences & deep links',
          title: 'Notifications',
          actions: <Widget>[
            if (data != null)
              IconButton(
                tooltip: data.soundMuted
                    ? 'Unmute notification chimes'
                    : 'Mute notification chimes',
                onPressed: () => ref
                    .read(notificationsControllerProvider.notifier)
                    .toggleSoundMuted(),
                icon: Icon(
                  data.soundMuted
                      ? Icons.volume_off_rounded
                      : Icons.volume_up_rounded,
                  color: data.soundMuted ? tokens.textMuted : tokens.accent,
                ),
              ),
            if (data != null && data.unreadCount > 0)
              IconButton(
                tooltip: 'Mark all read',
                onPressed: () => ref
                    .read(notificationsControllerProvider.notifier)
                    .markAllAsRead(),
                icon: Icon(Icons.done_all_rounded, color: tokens.accent),
              ),
            if (data != null)
              IconButton(
                tooltip: 'Sound & alert settings',
                onPressed: () => _openPreferencesSheet(context, ref, data),
                icon: Icon(Icons.tune_rounded, color: tokens.textPrimary),
              ),
            if (data != null && data.items.isNotEmpty)
              IconButton(
                tooltip: 'Clear all notifications',
                onPressed: () => ref
                    .read(notificationsControllerProvider.notifier)
                    .clearAll(),
                icon: Icon(Icons.delete_sweep_outlined, color: tokens.textMuted),
              ),
          ],
        ),
        body: asyncState.when(
          loading: () => const LoadingShimmer(itemCount: 5),
          error: (Object e, StackTrace _) => ErrorState(
            message: e.toString(),
            onRetry: () =>
                ref.read(notificationsControllerProvider.notifier).refresh(),
          ),
          data: (NotificationsState state) {
            return Column(
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
                  child: Column(
                    children: <Widget>[
                      SizedBox(
                        height: 36,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: _categories.length,
                          separatorBuilder: (_, __) => const SizedBox(width: 8),
                          itemBuilder: (BuildContext context, int i) {
                            final (key, label) = _categories[i];
                            final selected = state.selectedCategory == key;
                            return ChoiceChip(
                              label: Text(label),
                              selected: selected,
                              selectedColor: tokens.softAccent,
                              onSelected: (_) => ref
                                  .read(notificationsControllerProvider.notifier)
                                  .setFilter(category: key),
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: <Widget>[
                          Text(
                            '${state.unreadCount} unread',
                            style: Theme.of(context)
                                .textTheme
                                .bodySmall
                                ?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: tokens.textMuted,
                                ),
                          ),
                          const SizedBox(width: 10),
                          Text(
                            state.soundMuted ? 'Sound muted' : 'Sound on',
                            style: Theme.of(context)
                                .textTheme
                                .labelSmall
                                ?.copyWith(
                                  color: state.soundMuted
                                      ? tokens.textMuted
                                      : tokens.accent,
                                  fontWeight: FontWeight.w700,
                                ),
                          ),
                          const Spacer(),
                          FilterChip(
                            label: const Text('Unread only'),
                            selected: state.unreadOnly,
                            selectedColor: tokens.softAccent,
                            onSelected: (bool v) => ref
                                .read(notificationsControllerProvider.notifier)
                                .setFilter(unreadOnly: v),
                          ),
                        ],
                      ),
                      if (!state.osNotificationsEnabled) ...<Widget>[
                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.warning.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: AppColors.warning.withValues(alpha: 0.45),
                            ),
                          ),
                          child: Row(
                            children: <Widget>[
                              const Icon(
                                Icons.notifications_off_outlined,
                                color: AppColors.warning,
                                size: 20,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  'Device notifications are disabled. Enable alerts for real-time banners and sounds.',
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodySmall
                                      ?.copyWith(fontWeight: FontWeight.w600),
                                ),
                              ),
                              const SizedBox(width: 8),
                              FilledButton(
                                style: FilledButton.styleFrom(
                                  backgroundColor: tokens.accent,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 8,
                                  ),
                                ),
                                onPressed: () => ref
                                    .read(
                                      notificationsControllerProvider.notifier,
                                    )
                                    .enableOsNotifications(),
                                child: const Text('Enable'),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                Expanded(
                  child: state.items.isEmpty
                      ? EmptyState(
                          icon: Icons.notifications_none_rounded,
                          title: 'No notifications',
                          message: state.unreadOnly
                              ? 'You are all caught up with unread notifications.'
                              : 'Updates on attendance, leave, tasks, and payroll appear here.',
                          actionLabel: 'Refresh',
                          onAction: () => ref
                              .read(notificationsControllerProvider.notifier)
                              .refresh(),
                        )
                      : RefreshIndicator(
                          color: tokens.accent,
                          onRefresh: () => ref
                              .read(notificationsControllerProvider.notifier)
                              .refresh(),
                          child: ListView.separated(
                            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                            itemCount: state.items.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(height: 10),
                            itemBuilder: (BuildContext context, int index) {
                              final item = state.items[index];
                              return Dismissible(
                                key: ValueKey<String>(item.id),
                                direction: DismissDirection.endToStart,
                                background: Container(
                                  alignment: Alignment.centerRight,
                                  padding: const EdgeInsets.only(right: 20),
                                  decoration: BoxDecoration(
                                    color: AppColors.danger
                                        .withValues(alpha: 0.16),
                                    borderRadius: BorderRadius.circular(18),
                                  ),
                                  child: const Icon(
                                    Icons.delete_outline_rounded,
                                    color: AppColors.danger,
                                  ),
                                ),
                                onDismissed: (_) => ref
                                    .read(
                                      notificationsControllerProvider.notifier,
                                    )
                                    .deleteItem(item.id),
                                child: NotificationTile(
                                  title: item.title,
                                  message: item.message,
                                  category:
                                      item.category.replaceAll('_', ' '),
                                  timestampLabel:
                                      DateTimeUtils.formatRelativeTimestamp(
                                    item.createdAt,
                                  ),
                                  read: item.read,
                                  isUrgent: item.priority == 'urgent' ||
                                      item.priority == 'high',
                                  onTap: () {
                                    if (!item.read) {
                                      ref
                                          .read(
                                            notificationsControllerProvider
                                                .notifier,
                                          )
                                          .markAsRead(item.id);
                                    }
                                    _navigateToTarget(context, item);
                                  },
                                ),
                              );
                            },
                          ),
                        ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
