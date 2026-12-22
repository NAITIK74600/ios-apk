import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../app/router.dart';
import '../../../app/theme/app_colors.dart';
import '../../../core/errors/app_exception.dart';
import '../../../shared/widgets/ambient_background.dart';
import '../../../shared/widgets/edufyi_status_badge.dart';
import '../../../shared/widgets/glass_app_bar.dart';
import '../../../shared/widgets/glass_card.dart';
import '../../../shared/widgets/grouped_surface.dart';
import '../../../shared/widgets/premium_buttons.dart';
import '../../../shared/widgets/premium_feedback_and_tiles.dart';
import '../../../shared/widgets/premium_inputs_and_modals.dart';
import '../../../shared/widgets/section_header.dart';
import '../data/work_repository.dart';
import '../domain/work_models.dart';
import 'work_controller.dart';

class TaskManagementScreen extends ConsumerStatefulWidget {
  const TaskManagementScreen({super.key});

  @override
  ConsumerState<TaskManagementScreen> createState() =>
      _TaskManagementScreenState();
}

class _TaskManagementScreenState extends ConsumerState<TaskManagementScreen> {
  String _statusFilter = 'all';
  String _deptFilter = 'All';
  String? _busyTaskId;

  static const List<String> _quarters = <String>[
    'Q1 (Jan-Mar)',
    'Q2 (Apr-Jun)',
    'Q3 (Jul-Sep)',
    'Q4 (Oct-Dec)',
  ];

  Future<void> _openCreateTaskSheet(TaskHierarchyContextData ctxData) async {
    final titleCtrl = TextEditingController();
    final quarterlyTargetCtrl = TextEditingController();
    final monthlyTargetCtrl = TextEditingController();
    final dueDateCtrl = TextEditingController(
      text: DateFormat('yyyy-MM-dd')
          .format(DateTime.now().add(const Duration(days: 7))),
    );
    final descCtrl = TextEditingController();

    final depts = ctxData.availableDepartments.isEmpty
        ? <String>['Sales', 'IT', 'HR', 'Marketing', 'Operations']
        : ctxData.availableDepartments;
    var selectedDept = depts.first;
    var selectedQuarter = _quarters.first;
    String? selectedManagerId;
    String? selectedAssigneeId =
        ctxData.employees.isNotEmpty ? ctxData.employees.first.employeeId : null;
    String? selectedTeamId;
    var submitting = false;

    await showGlassBottomSheet<void>(
      context: context,
      builder: (BuildContext ctx) => StatefulBuilder(
        builder: (BuildContext context, StateSetter setSheetState) {
          final deptManagers = ctxData.managers
              .where((HierarchyAssigneeOption m) =>
                  selectedDept.isEmpty ||
                  m.department.toLowerCase() == selectedDept.toLowerCase())
              .toList();
          final managerChoices =
              deptManagers.isNotEmpty ? deptManagers : ctxData.managers;
          if (managerChoices.isNotEmpty &&
              (selectedManagerId == null ||
                  !managerChoices
                      .any((m) => m.employeeId == selectedManagerId))) {
            selectedManagerId = managerChoices.first.employeeId;
          }

          final deptEmployees = ctxData.employees
              .where((HierarchyAssigneeOption e) =>
                  selectedDept.isEmpty ||
                  e.department.toLowerCase() == selectedDept.toLowerCase())
              .toList();
          final empChoices =
              deptEmployees.isNotEmpty ? deptEmployees : ctxData.employees;
          if (empChoices.isNotEmpty &&
              (selectedAssigneeId == null ||
                  !empChoices.any((e) => e.employeeId == selectedAssigneeId))) {
            selectedAssigneeId = empChoices.first.employeeId;
          }

          return GlassBottomSheet(
            title: 'Assign Sprint Task',
            subtitle: 'Scoped strictly by your reporting hierarchy.',
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                PremiumInput(
                  controller: titleCtrl,
                  label: 'Task Title',
                  hint: 'Q4 Pipeline Review or Module Release',
                ),
                const SizedBox(height: 12),
                PremiumDropdown<String>(
                  value: selectedDept,
                  label: 'Department',
                  items: depts
                      .map(
                        (String d) =>
                            DropdownMenuItem<String>(value: d, child: Text(d)),
                      )
                      .toList(),
                  onChanged: (String? v) {
                    if (v == null) return;
                    setSheetState(() {
                      selectedDept = v;
                      selectedManagerId = null;
                      selectedAssigneeId = null;
                    });
                  },
                ),
                if (managerChoices.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 12),
                  PremiumDropdown<String>(
                    value: selectedManagerId ?? managerChoices.first.employeeId,
                    label: 'Manager Name',
                    items: managerChoices
                        .map(
                          (HierarchyAssigneeOption m) =>
                              DropdownMenuItem<String>(
                            value: m.employeeId,
                            child: Text('${m.name} (${m.employeeId})'),
                          ),
                        )
                        .toList(),
                    onChanged: (String? v) =>
                        setSheetState(() => selectedManagerId = v),
                  ),
                ],
                const SizedBox(height: 12),
                PremiumDropdown<String>(
                  value: selectedQuarter,
                  label: 'Quarter',
                  items: _quarters
                      .map(
                        (String q) =>
                            DropdownMenuItem<String>(value: q, child: Text(q)),
                      )
                      .toList(),
                  onChanged: (String? v) {
                    if (v != null) setSheetState(() => selectedQuarter = v);
                  },
                ),
                const SizedBox(height: 12),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: PremiumInput(
                        controller: quarterlyTargetCtrl,
                        label: 'Quarterly Target',
                        hint: 'e.g. 50 Closures',
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: PremiumInput(
                        controller: monthlyTargetCtrl,
                        label: 'Monthly Target',
                        hint: 'e.g. 18 Closures',
                      ),
                    ),
                  ],
                ),
                if (empChoices.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 12),
                  PremiumDropdown<String>(
                    value: selectedAssigneeId ?? empChoices.first.employeeId,
                    label: 'Assign To Member',
                    items: empChoices
                        .map(
                          (HierarchyAssigneeOption e) =>
                              DropdownMenuItem<String>(
                            value: e.employeeId,
                            child: Text('${e.name} (${e.employeeId})'),
                          ),
                        )
                        .toList(),
                    onChanged: (String? v) =>
                        setSheetState(() => selectedAssigneeId = v),
                  ),
                ],
                if (ctxData.teams.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 12),
                  PremiumDropdown<String>(
                    value: selectedTeamId ?? '',
                    label: 'Or Assign to Team (Optional)',
                    items: <DropdownMenuItem<String>>[
                      const DropdownMenuItem<String>(
                        value: '',
                        child: Text('Individual Assignee Above'),
                      ),
                      ...ctxData.teams.map(
                        (HierarchyTeamOption t) => DropdownMenuItem<String>(
                          value: t.id,
                          child: Text('${t.name} (${t.department})'),
                        ),
                      ),
                    ],
                    onChanged: (String? v) =>
                        setSheetState(() => selectedTeamId = v),
                  ),
                ],
                const SizedBox(height: 12),
                PremiumDatePicker(
                  controller: dueDateCtrl,
                  label: 'Due Date (YYYY-MM-DD)',
                  firstDate: DateTime.now(),
                  lastDate: DateTime.now().add(const Duration(days: 365)),
                ),
                const SizedBox(height: 12),
                PremiumInput(
                  controller: descCtrl,
                  label: 'Notes / Deliverable Expectations',
                  maxLines: 2,
                ),
                const SizedBox(height: 16),
                GradientButton(
                  label: 'Create & Assign Task',
                  isLoading: submitting,
                  onPressed: () async {
                    if (titleCtrl.text.trim().isEmpty) return;
                    setSheetState(() => submitting = true);
                    final mgr = managerChoices.where(
                      (HierarchyAssigneeOption m) =>
                          m.employeeId == selectedManagerId,
                    );
                    try {
                      await ref.read(workRepositoryProvider).createTask(
                            title: titleCtrl.text.trim(),
                            department: selectedDept,
                            dueDate: dueDateCtrl.text.trim(),
                            managerId: selectedManagerId,
                            managerName: mgr.isNotEmpty ? mgr.first.name : null,
                            quarter: selectedQuarter,
                            quarterlyTarget: quarterlyTargetCtrl.text.trim(),
                            monthlyTarget: monthlyTargetCtrl.text.trim(),
                            assigneeId: (selectedTeamId ?? '').isEmpty
                                ? selectedAssigneeId
                                : null,
                            assignToTeamId: (selectedTeamId ?? '').isNotEmpty
                                ? selectedTeamId
                                : null,
                            description: descCtrl.text.trim(),
                          );
                      await ref.read(workControllerProvider.notifier).refresh();
                      ref.invalidate(workAnalyticsProvider);
                      if (ctx.mounted) {
                        Navigator.of(ctx).pop();
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Task assigned cleanly.'),
                          ),
                        );
                      }
                    } on AppException catch (e) {
                      setSheetState(() => submitting = false);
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
      ),
    );
  }

  Future<void> _reviewTask(WorkTaskItem task, {required bool approve}) async {
    setState(() => _busyTaskId = task.id);
    try {
      if (approve) {
        await ref.read(workRepositoryProvider).approveTask(task.id);
      } else {
        await ref.read(workRepositoryProvider).requestTaskRevision(
              task.id,
              comment: 'Revision requested from Task Management',
            );
      }
      await ref.read(workControllerProvider.notifier).refresh();
      ref.invalidate(workAnalyticsProvider);
    } on AppException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(backgroundColor: AppColors.danger, content: Text(e.message)),
        );
      }
    } finally {
      if (mounted) setState(() => _busyTaskId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = EdufyiThemeTokens.of(context);
    final workAsync = ref.watch(workControllerProvider);
    final ctxAsync = ref.watch(taskHierarchyContextProvider);
    final ctxData = ctxAsync.valueOrNull ?? const TaskHierarchyContextData();

    return EdufyiAmbientBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: GlassAppBar(
          title: 'Task Management',
          eyebrow: 'Sprint deliverables & delegation',
          actions: <Widget>[
            IconButton(
              tooltip: 'Analytics',
              onPressed: () => context.push(AppRoutes.workAnalytics),
              icon: Icon(Icons.bar_chart_rounded, color: tokens.accent),
            ),
          ],
        ),
        floatingActionButton: ctxData.canAssignTasks
            ? FloatingActionButton.extended(
                onPressed: () => _openCreateTaskSheet(ctxData),
                backgroundColor: AppColors.primaryDeep,
                foregroundColor: Colors.white,
                icon: const Icon(Icons.add_rounded),
                label: const Text('Assign Task'),
              )
            : null,
        body: workAsync.when(
          loading: () => const LoadingShimmer(itemCount: 4),
          error: (Object e, StackTrace _) => ErrorState(
            message: e.toString(),
            onRetry: () => ref.read(workControllerProvider.notifier).refresh(),
          ),
          data: (WorkHubSnapshot snap) {
            final all = <WorkTaskItem>[
              ...snap.teamTasks,
              ...snap.myTasks.where(
                (WorkTaskItem m) =>
                    !snap.teamTasks.any((WorkTaskItem t) => t.id == m.id),
              ),
            ];
            final inProg =
                all.where((t) => t.status == 'in_progress').length;
            final review =
                all.where((t) => t.status == 'under_review').length;
            final done = all.where((t) => t.status == 'completed').length;
            final onTrackPct =
                all.isNotEmpty ? ((done / all.length) * 100).round() : 0;

            final depts = <String>{
              'All',
              ...all.map((t) => t.department).where((d) => d.isNotEmpty),
            }.toList();

            final filtered = all.where((WorkTaskItem t) {
              if (_deptFilter != 'All' && t.department != _deptFilter) {
                return false;
              }
              return switch (_statusFilter) {
                'in_progress' => t.status == 'in_progress',
                'under_review' => t.status == 'under_review',
                'completed' => t.status == 'completed',
                _ => true,
              };
            }).toList();

            return RefreshIndicator(
              color: tokens.accent,
              onRefresh: () =>
                  ref.read(workControllerProvider.notifier).refresh(),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
                children: <Widget>[
                  KpiMetricStrip(
                    items: <KpiMetricItem>[
                      KpiMetricItem(label: 'Total', value: '${all.length}'),
                      KpiMetricItem(
                        label: 'On Track',
                        value: '$onTrackPct%',
                        valueColor: AppColors.success,
                      ),
                      KpiMetricItem(label: 'Active', value: '$inProg'),
                      KpiMetricItem(
                        label: 'Review',
                        value: '$review',
                        valueColor: AppColors.info,
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 36,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      children: <Widget>[
                        for (final (String k, String l) in const <(String, String)>[
                          ('all', 'All'),
                          ('in_progress', 'In Progress'),
                          ('under_review', 'Under Review'),
                          ('completed', 'Completed'),
                        ]) ...<Widget>[
                          ChoiceChip(
                            label: Text(l),
                            selected: _statusFilter == k,
                            selectedColor: tokens.softAccent,
                            onSelected: (_) =>
                                setState(() => _statusFilter = k),
                          ),
                          const SizedBox(width: 8),
                        ],
                      ],
                    ),
                  ),
                  if (depts.length > 2) ...<Widget>[
                    const SizedBox(height: 8),
                    SizedBox(
                      height: 34,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        children: depts
                            .map(
                              (String d) => Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: FilterChip(
                                  label: Text(d),
                                  selected: _deptFilter == d,
                                  onSelected: (_) =>
                                      setState(() => _deptFilter = d),
                                ),
                              ),
                            )
                            .toList(),
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  const SectionHeader(title: 'Sprint Deliverables'),
                  if (filtered.isEmpty)
                    const GlassCard(
                      child: Text('No tasks match your active filter.'),
                    )
                  else
                    for (final WorkTaskItem t in filtered)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: GlassCard(
                          onTap: () => context.push(AppRoutes.taskDetail(t.id)),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Row(
                                children: <Widget>[
                                  Expanded(
                                    child: Text(
                                      t.title,
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleSmall,
                                    ),
                                  ),
                                  EdufyiStatusBadge(
                                    label: t.status.replaceAll('_', ' '),
                                    tone: t.status == 'completed'
                                        ? BadgeTone.success
                                        : t.status == 'under_review'
                                            ? BadgeTone.info
                                            : BadgeTone.warning,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${t.assigneeName ?? 'Team'} · ${t.department} · Due ${t.dueDate}',
                                style: Theme.of(context)
                                    .textTheme
                                    .bodySmall
                                    ?.copyWith(color: tokens.textMuted),
                              ),
                              if (snap.canManageWork &&
                                  t.status == 'under_review') ...<Widget>[
                                const SizedBox(height: 10),
                                Row(
                                  children: <Widget>[
                                    Expanded(
                                      child: PremiumButton(
                                        label: 'Revision',
                                        variant: PremiumButtonVariant.secondary,
                                        height: 36,
                                        isLoading: _busyTaskId == t.id,
                                        onPressed: () =>
                                            _reviewTask(t, approve: false),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: GradientButton(
                                        label: 'Approve',
                                        height: 36,
                                        isLoading: _busyTaskId == t.id,
                                        onPressed: () =>
                                            _reviewTask(t, approve: true),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ],
                          ),
                        ),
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
