import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../app/router.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/theme_controller.dart';
import '../../../core/constants/api_constants.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/network/api_response.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/services/platform_bridge_service.dart';
import '../../../shared/widgets/ambient_background.dart';
import '../../../shared/widgets/edufyi_status_badge.dart';
import '../../../shared/widgets/glass_card.dart';
import '../../../shared/widgets/grouped_surface.dart';
import '../../../shared/widgets/premium_buttons.dart';
import '../../../shared/widgets/premium_inputs_and_modals.dart';
import '../../../shared/widgets/section_header.dart';
import '../../../shared/widgets/stat_and_attendance_cards.dart';
import '../../authentication/presentation/auth_controller.dart';
import '../../payroll/data/payroll_repository.dart';
import '../../payroll/domain/payroll_models.dart';
import '../../portals/data/portal_repository.dart';
import '../../portals/domain/portal_mode.dart';
import '../../portals/domain/portal_models.dart';

class EmployeePersonalDetails {
  const EmployeePersonalDetails({
    this.phone,
    this.dob,
    this.emergencyName,
    this.emergencyRelation,
    this.emergencyPhone,
    this.bankName,
    this.accountNumber,
    this.ifscCode,
    this.panNumber,
    this.uanNumber,
  });

  final String? phone;
  final String? dob;
  final String? emergencyName;
  final String? emergencyRelation;
  final String? emergencyPhone;
  final String? bankName;
  final String? accountNumber;
  final String? ifscCode;
  final String? panNumber;
  final String? uanNumber;

  factory EmployeePersonalDetails.fromMaps(
    Map<String, dynamic> emp,
    Map<String, dynamic> onboarding,
  ) {
    final ec = onboarding['emergencyContact'] as Map<String, dynamic>? ??
        emp['emergencyContact'] as Map<String, dynamic>? ??
        const <String, dynamic>{};
    final bank = onboarding['bankDetails'] as Map<String, dynamic>? ??
        emp['bankDetails'] as Map<String, dynamic>? ??
        const <String, dynamic>{};
    final idMap = onboarding['identity'] as Map<String, dynamic>? ??
        emp['identity'] as Map<String, dynamic>? ??
        const <String, dynamic>{};

    return EmployeePersonalDetails(
      phone: (emp['phone'] ?? onboarding['phone'])?.toString(),
      dob: (emp['dob'] ?? idMap['dob'])?.toString(),
      emergencyName: ec['name']?.toString(),
      emergencyRelation: ec['relationship']?.toString(),
      emergencyPhone: ec['phone']?.toString(),
      bankName: bank['bankName']?.toString(),
      accountNumber: bank['accountNumber']?.toString(),
      ifscCode: bank['ifscCode']?.toString(),
      panNumber: (idMap['panNumber'] ?? bank['panTaxId'])?.toString(),
      uanNumber: (idMap['uanNumber'] ?? bank['uanNumber'])?.toString(),
    );
  }
}

final employeePersonalDetailsProvider =
    FutureProvider<EmployeePersonalDetails>((Ref ref) async {
  final user = ref.watch(authControllerProvider).user;
  if (user == null) return const EmployeePersonalDetails();
  final dio = ref.watch(dioClientProvider);
  Map<String, dynamic> empMap = <String, dynamic>{};
  Map<String, dynamic> onboardingMap = <String, dynamic>{};
  try {
    final res = await Future.wait<Response<dynamic>>(<Future<Response<dynamic>>>[
      dio.get<dynamic>(
        ApiConstants.employeeById(
          user.id.isNotEmpty ? user.id : user.employeeId,
        ),
      ),
      dio.get<dynamic>(ApiConstants.employeeMeOnboarding),
    ]);
    empMap = ApiResponseParser.extractDataMap(res[0].data);
    onboardingMap = ApiResponseParser.extractDataMap(res[1].data);
  } catch (_) {}
  return EmployeePersonalDetails.fromMaps(empMap, onboardingMap);
});

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  bool _updatingPhoto = false;
  int _dossierTab = 0; // 0 = Work, 1 = Personal & Bank
  bool _biometricLinked = false;

  @override
  void initState() {
    super.initState();
    Future<void>.microtask(_loadBiometricState);
  }

  Future<void> _loadBiometricState() async {
    final linked = await ref
        .read(authControllerProvider.notifier)
        .isBiometricPasskeyLinked();
    if (mounted) {
      setState(() => _biometricLinked = linked);
    }
  }

  Future<void> _openExpensesSheet() async {
    final expenses =
        await ref.read(portalRepositoryProvider).fetchMyExpenses();
    if (!mounted) return;
    final categoryCtrl = TextEditingController(text: 'Travel');
    final amountCtrl = TextEditingController();
    final merchantCtrl = TextEditingController();
    var busy = false;

    await showGlassBottomSheet<void>(
      context: context,
      builder: (BuildContext ctx) => StatefulBuilder(
        builder: (BuildContext context, StateSetter setSheetState) =>
            GlassBottomSheet(
          title: 'Expenses & Reimbursements',
          subtitle: '${expenses.length} recorded claim(s)',
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              if (expenses.isNotEmpty) ...<Widget>[
                GroupedSurface(
                  children: expenses
                      .take(4)
                      .map(
                        (WorkspaceExpenseItem e) => GroupedListRow(
                          title: '${e.category} · ₹${e.amount}',
                          subtitle: '${e.merchant} · ${e.date}',
                          trailing: EdufyiStatusBadge(
                            label: e.status,
                            tone: e.status == 'approved'
                                ? BadgeTone.success
                                : e.status == 'rejected'
                                    ? BadgeTone.danger
                                    : BadgeTone.warning,
                          ),
                        ),
                      )
                      .toList(),
                ),
                const SizedBox(height: 14),
              ],
              Row(
                children: <Widget>[
                  Expanded(
                    child: PremiumInput(
                      controller: categoryCtrl,
                      label: 'Category',
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: PremiumInput(
                      controller: amountCtrl,
                      keyboardType: TextInputType.number,
                      label: 'Amount (₹)',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              PremiumInput(
                controller: merchantCtrl,
                label: 'Merchant / Description',
              ),
              const SizedBox(height: 14),
              GradientButton(
                label: 'Submit Expense Claim',
                isLoading: busy,
                onPressed: () async {
                  final amt = num.tryParse(amountCtrl.text.trim()) ?? 0;
                  if (amt <= 0 || merchantCtrl.text.trim().isEmpty) return;
                  setSheetState(() => busy = true);
                  try {
                    await ref.read(portalRepositoryProvider).submitExpense(
                          category: categoryCtrl.text.trim(),
                          amount: amt,
                          merchant: merchantCtrl.text.trim(),
                          date: DateFormat('yyyy-MM-dd').format(DateTime.now()),
                        );
                    if (ctx.mounted) {
                      Navigator.of(ctx).pop();
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Expense claim submitted.')),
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

  Future<void> _openTrainingSheet() async {
    final courses = await ref.read(portalRepositoryProvider).fetchCourses();
    if (!mounted) return;
    await showGlassBottomSheet<void>(
      context: context,
      builder: (BuildContext ctx) => GlassBottomSheet(
        title: 'Training & Learning Modules',
        subtitle: '${courses.length} active compliance & skill courses',
        child: courses.isEmpty
            ? const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Text('No training modules assigned right now.'),
              )
            : GroupedSurface(
                children: courses
                    .map(
                      (WorkspaceCourseItem c) => GroupedListRow(
                        title: c.title,
                        subtitle: '${c.category} · ${c.duration}',
                        trailing: const EdufyiStatusBadge(
                          label: 'Open',
                          tone: BadgeTone.info,
                        ),
                      ),
                    )
                    .toList(),
              ),
      ),
    );
  }

  Future<void> _promptAndLinkBiometric() async {
    final passCtrl = TextEditingController();
    var obscure = true;
    var submitting = false;
    String? errorMsg;

    await showGlassBottomSheet<void>(
      context: context,
      builder: (BuildContext ctx) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setSheetState) {
            return GlassBottomSheet(
              title: 'Link Fingerprint Passkey',
              subtitle:
                  'Verify your HR ONE password once, then scan your fingerprint for 1-tap sign-in.',
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  if (errorMsg != null) ...<Widget>[
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppColors.dangerSoft,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        errorMsg!,
                        style: const TextStyle(
                          color: AppColors.danger,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                  PremiumInput(
                    controller: passCtrl,
                    obscureText: obscure,
                    label: 'Confirm Account Password',
                    prefixIcon: Icons.lock_outline_rounded,
                    suffixIcon: IconButton(
                      onPressed: () =>
                          setSheetState(() => obscure = !obscure),
                      icon: Icon(
                        obscure
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  PremiumButton(
                    label: submitting
                        ? 'Verifying...'
                        : 'Verify Password & Scan Fingerprint',
                    icon: Icons.fingerprint_rounded,
                    isLoading: submitting,
                    onPressed: submitting
                        ? null
                        : () async {
                            setSheetState(() {
                              submitting = true;
                              errorMsg = null;
                            });
                            final err = await ref
                                .read(authControllerProvider.notifier)
                                .linkBiometricPasskey(
                                  password: passCtrl.text,
                                );
                            if (err == null) {
                              if (ctx.mounted) Navigator.of(ctx).pop();
                              if (mounted) {
                                setState(() => _biometricLinked = true);
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                      'Fingerprint passkey linked securely.',
                                    ),
                                  ),
                                );
                              }
                            } else {
                              setSheetState(() {
                                submitting = false;
                                errorMsg = err;
                              });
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
    passCtrl.dispose();
  }

  Future<void> _confirmSignOut() async {
    final ok = await showPremiumAlertDialog(
      context: context,
      title: 'Sign Out',
      message: 'Sign out of Edufyi HR ONE on this device?',
      confirmLabel: 'Sign Out',
      icon: Icons.logout_rounded,
      destructive: true,
    );
    if (ok == true && mounted) {
      await ref.read(authControllerProvider.notifier).logout();
    }
  }

  Future<void> _updateAvatar() async {
    final picked = await ref.read(platformBridgeProvider).pickFile(
          imagesOnly: true,
          maxBytes: 360 * 1024,
          compressMaxDim: 384,
        );
    if (picked == null) return;

    setState(() => _updatingPhoto = true);
    try {
      await ref.read(dioClientProvider).patch<dynamic>(
        ApiConstants.employeeMeAvatar,
        data: <String, dynamic>{'avatarUrl': picked.dataUrl},
      );
      await ref.read(authControllerProvider.notifier).refreshUserProfile();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Profile photo updated.')),
        );
      }
    } on AppException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(backgroundColor: AppColors.danger, content: Text(e.message)),
        );
      }
    } finally {
      if (mounted) setState(() => _updatingPhoto = false);
    }
  }

  Future<void> _editPersonalSheet(EmployeePersonalDetails details) async {
    final phoneCtrl = TextEditingController(text: details.phone ?? '');
    final dobCtrl = TextEditingController(
      text:
          (details.dob ?? '').length >= 10 ? details.dob!.substring(0, 10) : '',
    );
    final ecNameCtrl = TextEditingController(text: details.emergencyName ?? '');
    final ecRelCtrl =
        TextEditingController(text: details.emergencyRelation ?? '');
    final ecPhoneCtrl =
        TextEditingController(text: details.emergencyPhone ?? '');
    var saving = false;

    await showGlassBottomSheet<void>(
      context: context,
      builder: (BuildContext ctx) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setSheetState) {
            return GlassBottomSheet(
              title: 'Update Contact & Personal Info',
              subtitle: 'Changes sync directly with your employee HR dossier.',
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  PremiumInput(
                    controller: phoneCtrl,
                    keyboardType: TextInputType.phone,
                    label: 'Phone Number',
                    prefixIcon: Icons.phone_outlined,
                  ),
                  const SizedBox(height: 12),
                  PremiumDatePicker(
                    controller: dobCtrl,
                    label: 'Date of Birth (YYYY-MM-DD)',
                    initialDate: DateTime(1998, 1, 1),
                    firstDate: DateTime(1950),
                    lastDate: DateTime.now(),
                  ),
                  const SizedBox(height: 12),
                  PremiumInput(
                    controller: ecNameCtrl,
                    label: 'Emergency Contact Name',
                    prefixIcon: Icons.emergency_outlined,
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: PremiumInput(
                          controller: ecRelCtrl,
                          label: 'Relation',
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: PremiumInput(
                          controller: ecPhoneCtrl,
                          keyboardType: TextInputType.phone,
                          label: 'Phone',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  GradientButton(
                    label: 'Save Changes',
                    isLoading: saving,
                    onPressed: () async {
                      setSheetState(() => saving = true);
                      try {
                        final dio = ref.read(dioClientProvider);
                        await dio.patch<dynamic>(
                          ApiConstants.employeeMeOnboarding,
                          data: <String, dynamic>{
                            'phone': phoneCtrl.text.trim(),
                            'emergencyContact': <String, dynamic>{
                              'name': ecNameCtrl.text.trim(),
                              'relationship': ecRelCtrl.text.trim(),
                              'phone': ecPhoneCtrl.text.trim(),
                            },
                          },
                        );
                        if (dobCtrl.text.trim().isNotEmpty) {
                          await dio.patch<dynamic>(
                            ApiConstants.employeeMeDob,
                            data: <String, dynamic>{'dob': dobCtrl.text.trim()},
                          );
                        }
                        await ref
                            .read(authControllerProvider.notifier)
                            .refreshUserProfile();
                        ref.invalidate(employeePersonalDetailsProvider);
                        if (context.mounted) {
                          Navigator.of(context).pop();
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Profile updated.')),
                          );
                        }
                      } on AppException catch (e) {
                        setSheetState(() => saving = false);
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
    final detailsAsync = ref.watch(employeePersonalDetailsProvider);
    final details = detailsAsync.valueOrNull ?? const EmployeePersonalDetails();
    final themeMode = ref.watch(themeModeProvider);
    final payrollAsync = ref.watch(payrollSnapshotProvider);
    final payslips = payrollAsync.valueOrNull?.payslips ?? const <PayslipRecord>[];
    final latestPay = payslips.isNotEmpty ? payslips.first : null;

    return EdufyiAmbientBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: StitchPortalAppBar(
          subtitle: 'Profile & Pay',
          actions: <Widget>[
            IconButton(
              tooltip: 'Settings',
              onPressed: () => context.push(AppRoutes.settings),
              icon: Icon(Icons.settings_outlined, color: tokens.accent),
            ),
          ],
        ),
        body: RefreshIndicator(
          color: tokens.accent,
          onRefresh: () async {
            await ref.read(authControllerProvider.notifier).refreshUserProfile();
            ref.invalidate(employeePersonalDetailsProvider);
          },
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 112),
            children: <Widget>[
              StaggeredEntrance(
                index: 0,
                child: Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    gradient: AppColors.clockHeroGradient,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(
                      color: AppColors.accentCyan.withValues(alpha: 0.28),
                    ),
                    boxShadow: const <BoxShadow>[
                      BoxShadow(
                        color: Color(0x36062B32),
                        blurRadius: 24,
                        offset: Offset(0, 10),
                      ),
                    ],
                  ),
                  child: Row(
                    children: <Widget>[
                      Stack(
                        children: <Widget>[
                          ProfileAvatar(
                            initials: user?.initials ?? 'E',
                            avatarUrl: user?.avatarUrl,
                            radius: 34,
                            heroTag: 'profile-hero-avatar',
                          ),
                          Positioned(
                            right: -2,
                            bottom: -2,
                            child: InkWell(
                              onTap: _updatingPhoto ? null : _updateAvatar,
                              child: Container(
                                width: 28,
                                height: 28,
                                decoration: BoxDecoration(
                                  color: AppColors.electricCyan,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: const Color(0xFF062B32),
                                    width: 2,
                                  ),
                                ),
                                child: _updatingPhoto
                                    ? const Padding(
                                        padding: EdgeInsets.all(5),
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: Color(0xFF062B32),
                                        ),
                                      )
                                    : const Icon(
                                        Icons.camera_alt_rounded,
                                        size: 13,
                                        color: Color(0xFF062B32),
                                      ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              user?.displayName ?? 'Employee',
                              style: Theme.of(context)
                                  .textTheme
                                  .titleLarge
                                  ?.copyWith(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w800,
                                  ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              '${user?.designation ?? ''} · ${user?.department ?? ''}',
                              style: const TextStyle(
                                color: Color(0xCC9FE8F5),
                                fontSize: 13,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: <Widget>[
                                EdufyiStatusBadge(
                                  label: user?.employeeId ?? '-',
                                  tone: BadgeTone.info,
                                ),
                                EdufyiStatusBadge(
                                  label: user?.formattedRole ?? 'Employee',
                                  tone: BadgeTone.success,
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
              const SizedBox(height: 16),
              // Stitch #7 Net Pay & Quick Payroll Banner
              GlassCard(
                onTap: () => context.push(AppRoutes.payroll),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                child: Row(
                  children: <Widget>[
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: tokens.softAccent,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        Icons.payments_outlined,
                        color: tokens.accent,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            latestPay != null
                                ? 'Net Pay (${latestPay.month}) · ₹${NumberFormat('#,##,##0').format(latestPay.netPay)}'
                                : 'Payroll & Payslips',
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                          Text(
                            'Tap to view payslips & tax summary',
                            style: Theme.of(context)
                                .textTheme
                                .bodySmall
                                ?.copyWith(color: tokens.textMuted),
                          ),
                        ],
                      ),
                    ),
                    const EdufyiStatusBadge(
                      label: 'Payslip',
                      tone: BadgeTone.success,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              StaggeredEntrance(
                index: 1,
                child: GlassCard(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  child: Row(
                    children: <Widget>[
                      Icon(Icons.palette_outlined, color: tokens.accent),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Theme Appearance',
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                      ),
                      SegmentedButton<ThemeMode>(
                        showSelectedIcon: false,
                        style: SegmentedButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                        ),
                        segments: const <ButtonSegment<ThemeMode>>[
                          ButtonSegment(
                            value: ThemeMode.system,
                            label: Text('Auto'),
                          ),
                          ButtonSegment(
                            value: ThemeMode.light,
                            label: Text('Light'),
                          ),
                          ButtonSegment(
                            value: ThemeMode.dark,
                            label: Text('Dark'),
                          ),
                        ],
                        selected: <ThemeMode>{themeMode},
                        onSelectionChanged: (Set<ThemeMode> sel) {
                          if (sel.isNotEmpty) {
                            ref
                                .read(themeModeProvider.notifier)
                                .setThemeMode(sel.first);
                          }
                        },
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 18),
              SectionHeader(
                title: 'Employee dossier',
                actionLabel: 'Edit info',
                onAction: () => _editPersonalSheet(details),
              ),
              SegmentedButton<int>(
                showSelectedIcon: false,
                segments: const <ButtonSegment<int>>[
                  ButtonSegment<int>(
                    value: 0,
                    icon: Icon(Icons.work_outline_rounded, size: 16),
                    label: Text('Work & Org'),
                  ),
                  ButtonSegment<int>(
                    value: 1,
                    icon: Icon(Icons.account_balance_outlined, size: 16),
                    label: Text('Personal & Bank'),
                  ),
                ],
                selected: <int>{_dossierTab},
                onSelectionChanged: (Set<int> s) {
                  if (s.isNotEmpty) setState(() => _dossierTab = s.first);
                },
              ),
              const SizedBox(height: 10),
              GlassCard(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                child: _dossierTab == 0
                    ? Column(
                        children: <Widget>[
                          _InfoRow('Employee ID', user?.employeeId ?? '-'),
                          _InfoRow('Department', user?.department ?? '-'),
                          _InfoRow('Designation', user?.designation ?? '-'),
                          _InfoRow('Campus', user?.campus ?? '-'),
                          _InfoRow(
                            'Reporting manager',
                            user?.managerName ?? user?.reportingManager ?? '-',
                          ),
                        ],
                      )
                    : Column(
                        children: <Widget>[
                          _InfoRow('Email', user?.email ?? '-'),
                          _InfoRow('Phone', details.phone ?? user?.phone ?? '-'),
                          _InfoRow(
                            'Bank',
                            details.bankName != null
                                ? '${details.bankName} · ${details.accountNumber ?? ''}'
                                : '-',
                          ),
                          _InfoRow(
                            'Emergency contact',
                            details.emergencyName != null &&
                                    details.emergencyName!.isNotEmpty
                                ? '${details.emergencyName} (${details.emergencyPhone ?? ''})'
                                : '-',
                          ),
                        ],
                      ),
              ),
              const SizedBox(height: 20),
              const SectionHeader(title: 'ESS Workspace'),
              GridView.count(
                crossAxisCount: 3,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                childAspectRatio: 1.05,
                children: <Widget>[
                  _ModuleGridTile(
                    icon: Icons.edit_note_rounded,
                    label: 'Work Reports',
                    onTap: () => context.push(AppRoutes.workReportEditor),
                  ),
                  _ModuleGridTile(
                    icon: Icons.receipt_long_outlined,
                    label: 'Expenses',
                    onTap: _openExpensesSheet,
                  ),
                  _ModuleGridTile(
                    icon: Icons.school_outlined,
                    label: 'Training',
                    onTap: _openTrainingSheet,
                  ),
                  _ModuleGridTile(
                    icon: Icons.support_agent_outlined,
                    label: 'Help Desk',
                    onTap: () => context.push(AppRoutes.helpdesk),
                  ),
                  _ModuleGridTile(
                    icon: Icons.account_tree_outlined,
                    label: 'Org Chart',
                    onTap: () => context.go(AppRoutes.directory),
                  ),
                  _ModuleGridTile(
                    icon: Icons.event_available_outlined,
                    label: 'Leave',
                    onTap: () => context.go(AppRoutes.leave),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              const SectionHeader(title: 'Documents & Security'),
              GroupedSurface(
                children: <Widget>[
                  GroupedListRow(
                    title: 'Documents & Policies',
                    subtitle: 'ID proofs, offer letters, NDAs & policy PDFs',
                    leading: Icon(
                      Icons.folder_outlined,
                      size: 20,
                      color: tokens.accent,
                    ),
                    onTap: () => context.push(AppRoutes.documents),
                  ),
                  GroupedListRow(
                    title: 'Payslips & Bank Tax',
                    subtitle: 'Monthly salary slips and tax deductions',
                    leading: Icon(
                      Icons.account_balance_outlined,
                      size: 20,
                      color: tokens.accent,
                    ),
                    onTap: () => context.push(AppRoutes.payroll),
                  ),
                  GroupedListRow(
                    title: 'Biometric Passkey',
                    subtitle: _biometricLinked
                        ? 'Fingerprint sign-in linked · Toggle off to unlink'
                        : 'Link your device fingerprint for 1-tap instant login',
                    leading: Icon(
                      Icons.fingerprint_rounded,
                      size: 20,
                      color: tokens.accent,
                    ),
                    trailing: Switch.adaptive(
                      value: _biometricLinked,
                      activeTrackColor: tokens.accent,
                      onChanged: (bool val) async {
                        if (!val) {
                          await ref
                              .read(authControllerProvider.notifier)
                              .disableBiometricPasskey();
                          if (mounted) {
                            setState(() => _biometricLinked = false);
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Biometric passkey unlinked.'),
                              ),
                            );
                          }
                        } else {
                          await _promptAndLinkBiometric();
                        }
                      },
                    ),
                  ),
                  GroupedListRow(
                    title: 'Account & App Settings',
                    subtitle: 'Location permissions, password & notifications',
                    leading: Icon(
                      Icons.settings_outlined,
                      size: 20,
                      color: tokens.accent,
                    ),
                    onTap: () => context.push(AppRoutes.settings),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              PremiumButton(
                label: 'Sign Out',
                icon: Icons.logout_rounded,
                variant: PremiumButtonVariant.danger,
                onPressed: _confirmSignOut,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final tokens = EdufyiThemeTokens.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SizedBox(
            width: 132,
            child: Text(
              label,
              style: Theme.of(context)
                  .textTheme
                  .bodySmall
                  ?.copyWith(color: tokens.textMuted),
            ),
          ),
          Expanded(
            child: Text(
              value.isEmpty ? '-' : value,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w500,
                    color: tokens.textPrimary,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ModuleGridTile extends StatelessWidget {
  const _ModuleGridTile({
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
      borderRadius: 14,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: tokens.softAccent,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 19, color: tokens.accent),
          ),
          const SizedBox(height: 8),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: tokens.textPrimary,
                  fontWeight: FontWeight.w500,
                ),
          ),
        ],
      ),
    );
  }
}
