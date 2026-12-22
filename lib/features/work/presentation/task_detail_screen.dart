import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_colors.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/services/platform_bridge_service.dart';
import '../../../core/utils/date_time_utils.dart';
import '../../../shared/widgets/ambient_background.dart';
import '../../../shared/widgets/edufyi_charts.dart';
import '../../../shared/widgets/edufyi_status_badge.dart';
import '../../../shared/widgets/glass_app_bar.dart';
import '../../../shared/widgets/glass_card.dart';
import '../../../shared/widgets/premium_buttons.dart';
import '../../../shared/widgets/premium_feedback_and_tiles.dart';
import '../../../shared/widgets/premium_inputs_and_modals.dart';
import '../../../shared/widgets/section_header.dart';
import '../../../shared/widgets/stat_and_attendance_cards.dart';
import '../data/work_repository.dart';
import '../domain/work_models.dart';
import 'work_controller.dart';

class TaskDetailScreen extends ConsumerStatefulWidget {
  const TaskDetailScreen({super.key, required this.taskId});

  final String taskId;

  @override
  ConsumerState<TaskDetailScreen> createState() => _TaskDetailScreenState();
}

class _TaskDetailScreenState extends ConsumerState<TaskDetailScreen> {
  final TextEditingController _commentCtrl = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _commentCtrl.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() task, String okMsg) async {
    setState(() => _busy = true);
    try {
      await task();
      ref.invalidate(taskDetailProvider(widget.taskId));
      await ref.read(workControllerProvider.notifier).refresh();
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(okMsg)));
      }
    } on AppException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(backgroundColor: AppColors.danger, content: Text(e.message)),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openProgressModal(WorkTaskItem t) async {
    var progress = t.progress.toDouble().clamp(0.0, 100.0);
    final summaryCtrl = TextEditingController();
    final hoursCtrl = TextEditingController(text: '1.0');

    await showGlassBottomSheet<void>(
      context: context,
      builder: (BuildContext ctx) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setSheetState) {
            final tokens = EdufyiThemeTokens.of(context);
            return GlassBottomSheet(
              title: 'Log Work Progress (${progress.round()}%)',
              subtitle: 'Update deliverable progress and hours logged.',
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Slider(
                    value: progress,
                    min: 0,
                    max: 100,
                    divisions: 20,
                    activeColor: tokens.accent,
                    label: '${progress.round()}%',
                    onChanged: (double v) => setSheetState(() => progress = v),
                  ),
                  PremiumInput(
                    controller: hoursCtrl,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    label: 'Hours Spent',
                    prefixIcon: Icons.timer_outlined,
                  ),
                  const SizedBox(height: 12),
                  PremiumInput(
                    controller: summaryCtrl,
                    maxLines: 3,
                    label: 'Work Description',
                    hint: 'What did you complete?',
                  ),
                  const SizedBox(height: 18),
                  GradientButton(
                    label: 'Save Progress',
                    onPressed: () {
                      Navigator.of(context).pop();
                      _run(
                        () => ref.read(workRepositoryProvider).logTaskProgress(
                              id: t.id,
                              progress: progress.round(),
                              workDescription: summaryCtrl.text.trim(),
                              hoursSpent: double.tryParse(hoursCtrl.text.trim()),
                            ),
                        'Progress logged.',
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

  Future<void> _attachFile(WorkTaskItem t) async {
    final picked = await ref.read(platformBridgeProvider).pickFile(
          imagesOnly: false,
          maxBytes: 4 * 1024 * 1024,
        );
    if (picked == null) return;
    await _run(
      () => ref.read(workRepositoryProvider).uploadTaskAttachment(t.id, picked),
      'Attachment ${picked.fileName} uploaded.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = EdufyiThemeTokens.of(context);
    final asyncDetail = ref.watch(taskDetailProvider(widget.taskId));

    return EdufyiAmbientBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: const GlassAppBar(
          eyebrow: 'TASK EXECUTION',
          title: 'Task Details',
        ),
        body: asyncDetail.when(
          loading: () => const LoadingShimmer(itemCount: 4),
          error: (Object e, StackTrace _) => ErrorState(
            message: e.toString(),
            onRetry: () => ref.invalidate(taskDetailProvider(widget.taskId)),
          ),
          data: (WorkTaskDetail detail) {
            final t = detail.task;
            final ratio = (t.progress.toDouble() / 100.0).clamp(0.0, 1.0);
            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
              children: <Widget>[
                GlassCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 6,
                                  children: <Widget>[
                                    EdufyiStatusBadge(
                                      label: t.taskCode,
                                      tone: BadgeTone.neutral,
                                    ),
                                    EdufyiStatusBadge(
                                      label: t.status.replaceAll('_', ' '),
                                      tone: t.status == 'completed'
                                          ? BadgeTone.success
                                          : BadgeTone.info,
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  t.title,
                                  style: Theme.of(context).textTheme.titleLarge,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          AnimatedRingChart(
                            progress: ratio,
                            centerValue: '${t.progress.round()}%',
                            centerLabel: 'Done',
                            size: 72,
                            strokeWidth: 7,
                          ),
                        ],
                      ),
                      if (t.description.isNotEmpty) ...<Widget>[
                        const SizedBox(height: 10),
                        Text(
                          t.description,
                          style: Theme.of(context)
                              .textTheme
                              .bodyMedium
                              ?.copyWith(color: tokens.textSecondary),
                        ),
                      ],
                      const SizedBox(height: 12),
                      Text(
                        'Due: ${t.dueDate} · Dept: ${t.department}',
                        style: Theme.of(context)
                            .textTheme
                            .bodySmall
                            ?.copyWith(color: tokens.textMuted),
                      ),
                      const SizedBox(height: 14),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: <Widget>[
                          if (!t.accepted && detail.isAssignee)
                            GradientButton(
                              label: 'Accept Task',
                              fullWidth: false,
                              height: 38,
                              onPressed: _busy
                                  ? null
                                  : () => _run(
                                        () => ref
                                            .read(workRepositoryProvider)
                                            .acceptTask(t.id),
                                        'Task accepted.',
                                      ),
                            ),
                          PremiumButton(
                            label: 'Log Progress',
                            icon: Icons.trending_up_rounded,
                            variant: PremiumButtonVariant.secondary,
                            fullWidth: false,
                            height: 38,
                            onPressed:
                                _busy ? null : () => _openProgressModal(t),
                          ),
                          PremiumButton(
                            label: 'Attach File',
                            icon: Icons.attach_file_rounded,
                            variant: PremiumButtonVariant.secondary,
                            fullWidth: false,
                            height: 38,
                            onPressed: _busy ? null : () => _attachFile(t),
                          ),
                          if (t.status != 'completed' &&
                              t.status != 'under_review')
                            GradientButton(
                              label: t.reviewRequired
                                  ? 'Submit Review'
                                  : 'Complete',
                              fullWidth: false,
                              height: 38,
                              onPressed: _busy
                                  ? null
                                  : () => _run(
                                        () => t.reviewRequired
                                            ? ref
                                                .read(workRepositoryProvider)
                                                .submitTaskForReview(t.id)
                                            : ref
                                                .read(workRepositoryProvider)
                                                .updateTaskStatus(
                                                  t.id,
                                                  'completed',
                                                ),
                                        t.reviewRequired
                                            ? 'Submitted for manager review.'
                                            : 'Task marked complete.',
                                      ),
                            ),
                          if (detail.canApprove && t.status == 'under_review')
                            GradientButton(
                              label: 'Approve',
                              fullWidth: false,
                              height: 38,
                              onPressed: _busy
                                  ? null
                                  : () => _run(
                                        () => ref
                                            .read(workRepositoryProvider)
                                            .approveTask(t.id),
                                        'Task approved.',
                                      ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                if (t.subtasks.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 16),
                  const SectionHeader(title: 'Subtasks'),
                  GlassCard(
                    padding: EdgeInsets.zero,
                    child: Column(
                      children: t.subtasks.map((WorkTaskSubtask s) {
                        return CheckboxListTile(
                          title: Text(s.title),
                          value: s.completed,
                          activeColor: tokens.accent,
                          onChanged: _busy
                              ? null
                              : (bool? v) {
                                  if (v == null) return;
                                  _run(
                                    () => ref
                                        .read(workRepositoryProvider)
                                        .toggleSubtask(t.id, s.id, v),
                                    'Subtask updated.',
                                  );
                                },
                        );
                      }).toList(),
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                const SectionHeader(title: 'Comments'),
                GlassCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: PremiumInput(
                              controller: _commentCtrl,
                              label: 'Add comment',
                              hint: 'Share an update or question',
                            ),
                          ),
                          const SizedBox(width: 8),
                          IconButton.filled(
                            style: IconButton.styleFrom(
                              backgroundColor: AppColors.primary,
                              foregroundColor: Colors.white,
                            ),
                            onPressed: _busy
                                ? null
                                : () {
                                    final txt = _commentCtrl.text.trim();
                                    if (txt.isEmpty) return;
                                    _commentCtrl.clear();
                                    _run(
                                      () => ref
                                          .read(workRepositoryProvider)
                                          .addTaskComment(t.id, txt),
                                      'Comment posted.',
                                    );
                                  },
                            icon: const Icon(Icons.send_rounded),
                          ),
                        ],
                      ),
                      if (detail.comments.isNotEmpty) ...<Widget>[
                        Divider(height: 24, color: tokens.subtleBorder),
                        ...detail.comments.map(
                          (WorkTaskComment c) => Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                ProfileAvatar(
                                  initials: c.authorName.isNotEmpty
                                      ? c.authorName[0].toUpperCase()
                                      : 'E',
                                  radius: 15,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: <Widget>[
                                      Text(
                                        '${c.authorName} · ${DateTimeUtils.formatRelativeTimestamp(c.createdAt)}',
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodySmall
                                            ?.copyWith(
                                              fontWeight: FontWeight.w700,
                                              color: tokens.textMuted,
                                            ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(c.body),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ],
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
