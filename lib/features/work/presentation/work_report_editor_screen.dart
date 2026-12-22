import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_colors.dart';
import '../../../core/errors/app_exception.dart';
import '../../../shared/widgets/ambient_background.dart';
import '../../../shared/widgets/glass_app_bar.dart';
import '../../../shared/widgets/glass_card.dart';
import '../../../shared/widgets/premium_buttons.dart';
import '../../../shared/widgets/premium_inputs_and_modals.dart';
import '../../authentication/presentation/auth_controller.dart';
import '../../home/presentation/home_controller.dart';
import '../data/work_repository.dart';
import '../domain/work_models.dart';
import 'work_controller.dart';

class WorkReportEditorScreen extends ConsumerStatefulWidget {
  const WorkReportEditorScreen({super.key, this.existing});

  final DailyWorkReportItem? existing;

  @override
  ConsumerState<WorkReportEditorScreen> createState() =>
      _WorkReportEditorScreenState();
}

class _WorkReportEditorScreenState
    extends ConsumerState<WorkReportEditorScreen> {
  late final TextEditingController _dateCtrl;
  late String _department;
  late final TextEditingController _summaryCtrl;
  late final TextEditingController _challengesCtrl;
  late final TextEditingController _remarksCtrl;
  final Map<String, TextEditingController> _metricCtrls =
      <String, TextEditingController>{};
  bool _busy = false;

  static const List<String> _departments = <String>[
    'Sales',
    'Operations',
    'Marketing',
    'HR',
    'General',
  ];

  static const Map<String, List<(String, String)>> _deptFields =
      <String, List<(String, String)>>{
    'Sales': <(String, String)>[
      ('leadsAssigned', 'Leads Assigned'),
      ('dialCalls', 'Dial Calls'),
      ('connectedCalls', 'Connected Calls'),
      ('conversions', 'Conversions'),
      ('projectedRevenue', 'Projected Revenue (INR)'),
      ('creditedRevenue', 'Credited Revenue (INR)'),
    ],
    'Operations': <(String, String)>[
      ('paymentsCollected', 'Payments Collected'),
      ('creditedRevenue', 'Credited Revenue (INR)'),
      ('totalPending', 'Total Pending Cases'),
      ('totalPendingAmount', 'Total Pending Amount (INR)'),
    ],
    'Marketing': <(String, String)>[
      ('whatsappLeads', 'WhatsApp Leads'),
      ('emailLeads', 'Email Leads'),
      ('campusAmbassadorsHired', 'Campus Ambassadors Hired'),
      ('dialCalls', 'Dial Calls'),
      ('connectedCalls', 'Connected Calls'),
      ('totalLeads', 'Total Leads'),
      ('paymentsCollected', 'Payments Collected'),
    ],
    'HR': <(String, String)>[
      ('tposConnected', 'TPOs Connected'),
      ('candidatesInterviewed', 'Candidates Interviewed'),
      ('candidatesOnboarded', 'Candidates Onboarded'),
      ('studentsHired', 'Students Hired'),
      ('studentsHiredExpectedMondayOnboarding', 'Expected Monday Onboarding'),
    ],
    'General': <(String, String)>[
      ('tasksCompleted', 'Tasks Completed'),
      ('hoursWorked', 'Hours Worked'),
    ],
  };

  @override
  void initState() {
    super.initState();
    final userDept =
        ref.read(authControllerProvider).user?.department ?? 'General';
    final normalized = _departments.firstWhere(
      (String d) => userDept.toLowerCase().contains(d.toLowerCase()),
      orElse: () => 'General',
    );
    final ex = widget.existing;
    _department = ex != null && _departments.contains(ex.department)
        ? ex.department
        : normalized;
    _dateCtrl = TextEditingController(
      text: ex?.reportDate ?? DateTime.now().toIso8601String().substring(0, 10),
    );
    _summaryCtrl = TextEditingController(text: ex?.summary ?? '');
    _challengesCtrl = TextEditingController(text: ex?.challenges ?? '');
    _remarksCtrl = TextEditingController(text: ex?.remarks ?? '');

    for (final entries in _deptFields.values) {
      for (final (key, _) in entries) {
        final initVal = ex?.metrics[key];
        _metricCtrls[key] = TextEditingController(
          text: initVal != null ? initVal.toString() : '0',
        );
      }
    }
  }

  @override
  void dispose() {
    _dateCtrl.dispose();
    _summaryCtrl.dispose();
    _challengesCtrl.dispose();
    _remarksCtrl.dispose();
    for (final c in _metricCtrls.values) {
      c.dispose();
    }
    super.dispose();
  }

  Map<String, dynamic> _collectMetrics() {
    final fields = _deptFields[_department] ?? const <(String, String)>[];
    final map = <String, dynamic>{};
    for (final (key, _) in fields) {
      final raw = _metricCtrls[key]?.text.trim() ?? '0';
      map[key] = num.tryParse(raw) ?? 0;
    }
    return map;
  }

  Future<void> _save({required bool submit}) async {
    if (submit && _summaryCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a brief daily summary.')),
      );
      return;
    }

    setState(() => _busy = true);
    try {
      await ref.read(workRepositoryProvider).saveOrSubmitWorkReport(
            submit: submit,
            reportDate: _dateCtrl.text.trim(),
            department: _department,
            metrics: _collectMetrics(),
            summary: _summaryCtrl.text.trim(),
            challenges: _challengesCtrl.text.trim(),
            remarks: _remarksCtrl.text.trim(),
          );
      await ref.read(workControllerProvider.notifier).refresh();
      await ref.read(homeControllerProvider.notifier).refresh();
      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              submit ? 'Daily work report submitted.' : 'Draft saved.',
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
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final fields = _deptFields[_department] ?? const <(String, String)>[];

    return EdufyiAmbientBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: const GlassAppBar(
          eyebrow: 'Department metrics and logs',
          title: 'Daily Work Report',
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
          children: <Widget>[
            GlassCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  PremiumInput(
                    controller: _dateCtrl,
                    readOnly: true,
                    label: 'Report Date',
                    prefixIcon: Icons.calendar_today_outlined,
                  ),
                  const SizedBox(height: 12),
                  PremiumDropdown<String>(
                    value: _department,
                    label: 'Department',
                    prefixIcon: Icons.apartment_outlined,
                    items: _departments
                        .map((String d) =>
                            DropdownMenuItem(value: d, child: Text(d)))
                        .toList(),
                    onChanged: (String? v) {
                      if (v != null) setState(() => _department = v);
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            GlassCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Text(
                    '$_department Metrics',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  const SizedBox(height: 12),
                  ...fields.map(
                    ((String, String) f) => Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: PremiumInput(
                        controller: _metricCtrls[f.$1]!,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        label: f.$2,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            GlassCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  PremiumInput(
                    controller: _summaryCtrl,
                    maxLines: 3,
                    label: 'Daily Summary',
                    hint: 'Key deliverables completed today',
                  ),
                  const SizedBox(height: 12),
                  PremiumInput(
                    controller: _challengesCtrl,
                    maxLines: 2,
                    label: 'Challenges / Blockers (Optional)',
                  ),
                  const SizedBox(height: 12),
                  PremiumInput(
                    controller: _remarksCtrl,
                    maxLines: 2,
                    label: 'Remarks (Optional)',
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            Row(
              children: <Widget>[
                Expanded(
                  child: PremiumButton(
                    label: 'Save Draft',
                    variant: PremiumButtonVariant.secondary,
                    onPressed: _busy ? null : () => _save(submit: false),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: GradientButton(
                    label: 'Submit Report',
                    icon: Icons.send_rounded,
                    isLoading: _busy,
                    onPressed: () => _save(submit: true),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
