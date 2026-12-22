import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../app/theme/app_colors.dart';
import '../../../shared/widgets/ambient_background.dart';
import '../../../shared/widgets/edufyi_charts.dart';
import '../../../shared/widgets/edufyi_status_badge.dart';
import '../../../shared/widgets/glass_card.dart';
import '../../../shared/widgets/grouped_surface.dart';
import '../../../shared/widgets/premium_buttons.dart';
import '../../../shared/widgets/premium_feedback_and_tiles.dart';
import '../../../shared/widgets/section_header.dart';
import '../../portals/domain/portal_mode.dart';
import '../domain/work_models.dart';
import 'work_controller.dart';

class WorkHubScreen extends ConsumerStatefulWidget {
  const WorkHubScreen({super.key});

  @override
  ConsumerState<WorkHubScreen> createState() => _WorkHubScreenState();
}

class _WorkHubScreenState extends ConsumerState<WorkHubScreen> {
  String _statusFilter = 'all';

  @override
  Widget build(BuildContext context) {
    final tokens = EdufyiThemeTokens.of(context);
    final asyncWork = ref.watch(workControllerProvider);

    return EdufyiAmbientBackground(
      child: DefaultTabController(
        length: 2,
        child: Scaffold(
          backgroundColor: Colors.transparent,
          appBar: PreferredSize(
            preferredSize: const Size.fromHeight(108),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                StitchPortalAppBar(
                  subtitle: 'Tasks & Work',
                  actions: <Widget>[
                    const SizedBox(width: 4),
                    IconButton(
                      tooltip: 'Work Analytics',
                      onPressed: () => context.push(AppRoutes.workAnalytics),
                      icon: Icon(Icons.bar_chart_rounded, color: tokens.accent),
                    ),
                    IconButton(
                      tooltip: 'Log Daily Report',
                      onPressed: () => context.push(AppRoutes.workReportEditor),
                      icon: Icon(Icons.edit_note_rounded, color: tokens.accent),
                    ),
                  ],
                ),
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
                      Tab(text: 'Tasks'),
                      Tab(text: 'Daily Reports'),
                    ],
                  ),
                ),
              ],
            ),
          ),
          body: asyncWork.when(
            loading: () => const LoadingShimmer(itemCount: 4),
            error: (Object e, StackTrace _) => ErrorState(
              message: e.toString(),
              onRetry: () => ref.read(workControllerProvider.notifier).refresh(),
            ),
            data: (WorkHubSnapshot snap) {
              return TabBarView(
                children: <Widget>[
                  _buildTasksTab(context, snap),
                  _buildReportsTab(context, snap),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  bool _matchesFilter(WorkTaskItem t) {
    return switch (_statusFilter) {
      'active' =>
        t.status != 'completed' && t.status != 'under_review',
      'review' => t.status == 'under_review',
      'done' => t.status == 'completed',
      _ => true,
    };
  }

  Widget _buildTasksTab(BuildContext context, WorkHubSnapshot snap) {
    final tokens = EdufyiThemeTokens.of(context);
    if (snap.myTasks.isEmpty && snap.teamTasks.isEmpty) {
      return EmptyState(
        icon: Icons.task_alt_rounded,
        title: 'No assigned tasks',
        message: 'Assigned tasks and team deliverables appear here.',
        actionLabel: 'Refresh',
        onAction: () => ref.read(workControllerProvider.notifier).refresh(),
      );
    }

    final totalOpen = snap.myTasks
        .where((WorkTaskItem t) => t.status != 'completed')
        .length;
    final inReview = snap.myTasks
        .where((WorkTaskItem t) => t.status == 'under_review')
        .length;
    final completed = snap.myTasks
        .where((WorkTaskItem t) => t.status == 'completed')
        .length;

    final filteredMine = snap.myTasks.where(_matchesFilter).toList();
    final filteredTeam = snap.teamTasks.where(_matchesFilter).toList();
    final totalAll = snap.myTasks.length;
    final velocityPct = totalAll > 0 ? (completed / totalAll).clamp(0.0, 1.0) : 0.0;

    return RefreshIndicator(
      color: tokens.accent,
      onRefresh: () => ref.read(workControllerProvider.notifier).refresh(),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 114),
        children: <Widget>[
          GlassCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Text(
                      'Sprint Velocity',
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    const Spacer(),
                    EdufyiStatusBadge(
                      label: '${(velocityPct * 100).round()}% Complete',
                      tone: BadgeTone.success,
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                AnimatedProgressIndicator(value: velocityPct, height: 8),
                const SizedBox(height: 12),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: PremiumButton(
                        label: 'Log DPR',
                        icon: Icons.edit_note_rounded,
                        variant: PremiumButtonVariant.secondary,
                        height: 38,
                        onPressed: () =>
                            context.push(AppRoutes.workReportEditor),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: PremiumButton(
                        label: snap.canManageWork ? 'Assign Tasks' : 'Analytics',
                        icon: snap.canManageWork
                            ? Icons.assignment_ind_outlined
                            : Icons.bar_chart_rounded,
                        height: 38,
                        onPressed: () => context.push(
                          snap.canManageWork
                              ? AppRoutes.taskManagement
                              : AppRoutes.workAnalytics,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          KpiMetricStrip(
            items: <KpiMetricItem>[
              KpiMetricItem(label: 'Open', value: '$totalOpen'),
              KpiMetricItem(
                label: 'In review',
                value: '$inReview',
                valueColor: AppColors.info,
              ),
              KpiMetricItem(
                label: 'Completed',
                value: '$completed',
                valueColor: AppColors.success,
              ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 36,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: <Widget>[
                for (final (String key, String label) in const <(String, String)>[
                  ('all', 'All'),
                  ('active', 'Active'),
                  ('review', 'Under review'),
                  ('done', 'Completed'),
                ]) ...<Widget>[
                  ChoiceChip(
                    label: Text(label),
                    selected: _statusFilter == key,
                    selectedColor: tokens.softAccent,
                    onSelected: (_) => setState(() => _statusFilter = key),
                  ),
                  const SizedBox(width: 8),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          SectionHeader(title: 'My tasks (${filteredMine.length})'),
          if (filteredMine.isEmpty)
            const GlassCard(child: Text('No tasks in this view.'))
          else
            GroupedSurface(
              children: filteredMine
                  .map(
                    (WorkTaskItem t) => _TaskGroupRow(
                      task: t,
                      onTap: () => context.push(AppRoutes.taskDetail(t.id)),
                    ),
                  )
                  .toList(),
            ),
          if (snap.canManageWork && filteredTeam.isNotEmpty) ...<Widget>[
            const SizedBox(height: 18),
            SectionHeader(title: 'Team tasks (${filteredTeam.length})'),
            GroupedSurface(
              children: filteredTeam
                  .map(
                    (WorkTaskItem t) => _TaskGroupRow(
                      task: t,
                      onTap: () => context.push(AppRoutes.taskDetail(t.id)),
                    ),
                  )
                  .toList(),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildReportsTab(BuildContext context, WorkHubSnapshot snap) {
    final tokens = EdufyiThemeTokens.of(context);
    final coverageRatio = (snap.weeklyCoverageRate / 100.0).clamp(0.0, 1.0);

    return RefreshIndicator(
      color: tokens.accent,
      onRefresh: () => ref.read(workControllerProvider.notifier).refresh(),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 112),
        children: <Widget>[
          GlassCard(
            onTap: () => context.push(AppRoutes.workReportEditor),
            child: Row(
              children: <Widget>[
                AnimatedRingChart(
                  progress: coverageRatio,
                  centerValue: '${snap.weeklyCoverageRate.round()}%',
                  centerLabel: 'Weekly',
                  size: 74,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'Weekly reporting coverage',
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${snap.weeklySubmittedCount} report(s) submitted this week · Tap to log today',
                        style: Theme.of(context)
                            .textTheme
                            .bodySmall
                            ?.copyWith(color: tokens.textMuted),
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.chevron_right_rounded,
                  color: tokens.textMuted,
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          SectionHeader(
            title: 'My daily reports',
            actionLabel: '+ Log today',
            onAction: () => context.push(AppRoutes.workReportEditor),
          ),
          if (snap.myReports.isEmpty)
            EmptyState(
              icon: Icons.assignment_outlined,
              title: 'No daily work reports yet',
              message: 'Log daily department metrics and key deliverables.',
              actionLabel: 'Create today report',
              onAction: () => context.push(AppRoutes.workReportEditor),
            )
          else
            GroupedSurface(
              children: snap.myReports
                  .map(
                    (DailyWorkReportItem r) => GroupedListRow(
                      title: '${r.reportDate} · ${r.department}',
                      subtitle: r.summary.isNotEmpty
                          ? r.summary
                          : 'Draft report',
                      trailing: EdufyiStatusBadge(
                        label: r.status,
                        tone: r.status == 'Submitted' || r.status == 'Approved'
                            ? BadgeTone.success
                            : BadgeTone.warning,
                      ),
                      onTap: () => context.push(
                        AppRoutes.workReportEditor,
                        extra: r,
                      ),
                    ),
                  )
                  .toList(),
            ),
        ],
      ),
    );
  }
}

class _TaskGroupRow extends StatelessWidget {
  const _TaskGroupRow({required this.task, required this.onTap});

  final WorkTaskItem task;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = EdufyiThemeTokens.of(context);
    final priorityColor = switch (task.priority) {
      'Critical' || 'High' => AppColors.danger,
      'Medium' => AppColors.accentGold,
      _ => tokens.textMuted,
    };
    final statusTone = switch (task.status) {
      'completed' => BadgeTone.success,
      'under_review' => BadgeTone.info,
      'revision_required' => BadgeTone.danger,
      _ => BadgeTone.neutral,
    };
    final ratio = (task.progress.toDouble() / 100.0).clamp(0.0, 1.0);

    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: priorityColor,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      task.title,
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                  ),
                  const SizedBox(width: 8),
                  EdufyiStatusBadge(
                    label: task.status.replaceAll('_', ' '),
                    tone: statusTone,
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Padding(
                padding: const EdgeInsets.only(left: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      '${task.taskCode} · Due ${task.dueDate} · ${task.priority}',
                      style: Theme.of(context)
                          .textTheme
                          .bodySmall
                          ?.copyWith(color: tokens.textMuted),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: AnimatedProgressIndicator(
                            value: ratio,
                            height: 5,
                            color: task.status == 'completed'
                                ? AppColors.liveGreen
                                : tokens.accent,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Text(
                          '${task.progress.round()}%',
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                fontWeight: FontWeight.w600,
                                fontFeatures: const <FontFeature>[
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
