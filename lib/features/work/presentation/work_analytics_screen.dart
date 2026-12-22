import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../app/theme/app_colors.dart';
import '../../../shared/widgets/ambient_background.dart';
import '../../../shared/widgets/edufyi_charts.dart';
import '../../../shared/widgets/edufyi_status_badge.dart';
import '../../../shared/widgets/glass_app_bar.dart';
import '../../../shared/widgets/glass_card.dart';
import '../../../shared/widgets/grouped_surface.dart';
import '../../../shared/widgets/premium_buttons.dart';
import '../../../shared/widgets/premium_feedback_and_tiles.dart';
import '../../../shared/widgets/section_header.dart';
import '../domain/work_models.dart';
import 'work_controller.dart';

class WorkAnalyticsScreen extends ConsumerWidget {
  const WorkAnalyticsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = EdufyiThemeTokens.of(context);
    final asyncAnalytics = ref.watch(workAnalyticsProvider);

    return EdufyiAmbientBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: GlassAppBar(
          title: 'Analytics & Ranks',
          eyebrow: 'Department velocity & leaderboard',
          actions: <Widget>[
            IconButton(
              tooltip: 'Task Management',
              onPressed: () => context.push(AppRoutes.taskManagement),
              icon: Icon(Icons.assignment_turned_in_outlined,
                  color: tokens.accent),
            ),
          ],
        ),
        body: asyncAnalytics.when(
          loading: () => const LoadingShimmer(itemCount: 4),
          error: (Object e, StackTrace _) => ErrorState(
            message: e.toString(),
            onRetry: () => ref.invalidate(workAnalyticsProvider),
          ),
          data: (WorkAnalyticsSnapshot snap) {
            final bars = snap.departments.map((DepartmentProductivityRow d) {
              return ChartBarDatum(
                label: d.department.length > 6
                    ? d.department.substring(0, 6)
                    : d.department,
                value: d.completionRate.toDouble(),
                valueLabel: '${d.completionRate}%',
                highlighted: d.completionRate >= 70,
                color: d.completionRate >= 70 ? tokens.accent : AppColors.secondary,
              );
            }).toList();

            return RefreshIndicator(
              color: tokens.accent,
              onRefresh: () async => ref.invalidate(workAnalyticsProvider),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 48),
                children: <Widget>[
                  Container(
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
                            const Text(
                              'ORG TARGET VELOCITY',
                              style: TextStyle(
                                color: Color(0xCC9FE8F5),
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.8,
                              ),
                            ),
                            const Spacer(),
                            EdufyiStatusBadge(
                              label: '${snap.onTimeCompletionRate}% On-Time',
                              tone: BadgeTone.success,
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text(
                          '${snap.completed} / ${snap.totalTasks} Deliverables Completed',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${snap.inProgress} In Progress · ${snap.underReview} Under Review · ${snap.overdue} Overdue',
                          style: const TextStyle(
                            color: Color(0xB8E2F4F7),
                            fontSize: 12.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  if (bars.isNotEmpty) ...<Widget>[
                    GlassCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          const SectionHeader(title: 'Department Completion'),
                          AnimatedBarChart(
                            bars: bars,
                            maxValue: 100,
                            height: 140,
                            unitSuffix: '%',
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],
                  SectionHeader(
                    title: 'Workforce Leaderboard',
                    actionLabel: '+ Assign Task',
                    onAction: () => context.push(AppRoutes.taskManagement),
                  ),
                  if (snap.leaderboard.isEmpty)
                    const GlassCard(
                      child: Text('No contributor activity recorded yet.'),
                    )
                  else
                    GroupedSurface(
                      children: List<Widget>.generate(
                        snap.leaderboard.take(15).length,
                        (int idx) {
                          final row = snap.leaderboard[idx];
                          return GroupedListRow(
                            title: '#${idx + 1} ${row.name}',
                            subtitle:
                                '${row.department} · ${row.completed}/${row.total} completed (${row.overdue} overdue)',
                            leading: CircleAvatar(
                              radius: 16,
                              backgroundColor: idx < 3
                                  ? tokens.softAccent
                                  : tokens.surfaceSunken,
                              child: Text(
                                '${idx + 1}',
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 12,
                                  color: idx < 3
                                      ? tokens.accent
                                      : tokens.textMuted,
                                ),
                              ),
                            ),
                            trailing: EdufyiStatusBadge(
                              label: '${row.completionRate}%',
                              tone: row.completionRate >= 70
                                  ? BadgeTone.success
                                  : BadgeTone.info,
                            ),
                          );
                        },
                      ),
                    ),
                  const SizedBox(height: 16),
                  GradientButton(
                    label: 'Manage & Assign Tasks',
                    icon: Icons.assignment_ind_rounded,
                    onPressed: () => context.push(AppRoutes.taskManagement),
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
