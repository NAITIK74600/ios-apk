import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/theme_controller.dart';
import '../../../core/config/app_config.dart';
import '../../../core/utils/validators.dart';
import '../../../shared/widgets/ambient_background.dart';
import '../../../shared/widgets/edufyi_button.dart';
import '../../../shared/widgets/edufyi_card.dart';
import '../../../shared/widgets/edufyi_motion.dart';
import '../../../shared/widgets/edufyi_status_badge.dart';
import '../../../shared/widgets/glass_app_bar.dart';
import '../../../shared/widgets/premium_buttons.dart';
import '../../../shared/widgets/premium_inputs_and_modals.dart';
import '../../attendance/presentation/location_readiness_sheet.dart';
import '../../authentication/presentation/auth_controller.dart';
import '../../location/domain/location_permission_state.dart';
import '../../location/presentation/location_controller.dart';
import '../../notifications/presentation/notifications_controller.dart';
import '../../tracking/presentation/background_tracking_controller.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  Future<void> _confirmLogout(BuildContext context, WidgetRef ref) async {
    final confirmed = await showPremiumAlertDialog(
      context: context,
      title: 'Sign Out',
      message:
          'Are you sure you want to sign out of ${AppConfig.appName} on this device?',
      confirmLabel: 'Sign Out',
      icon: Icons.logout_rounded,
      destructive: true,
    );

    if (confirmed) {
      await ref.read(authControllerProvider.notifier).logout();
    }
  }

  Future<void> _openChangePasswordDialog(
    BuildContext context,
    WidgetRef ref, {
    required bool mustChangePassword,
  }) async {
    final formKey = GlobalKey<FormState>();
    final currentCtrl = TextEditingController();
    final newCtrl = TextEditingController();
    final confirmCtrl = TextEditingController();
    String? submitError;
    bool isSaving = false;

    await showPremiumDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext dialogContext) {
        return StatefulBuilder(
          builder: (BuildContext ctx, StateSetter setModalState) {
            return PremiumDialog(
              title: 'Update Password',
              icon: Icons.lock_reset_rounded,
              content: SingleChildScrollView(
                child: Form(
                  key: formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      if (submitError != null) ...<Widget>[
                        Text(
                          submitError!,
                          style: const TextStyle(
                            color: AppColors.danger,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 10),
                      ],
                      if (!mustChangePassword) ...<Widget>[
                        PremiumInput(
                          controller: currentCtrl,
                          obscureText: true,
                          label: 'Current Password',
                          prefixIcon: Icons.lock_outline_rounded,
                          validator: Validators.validatePassword,
                        ),
                        const SizedBox(height: 12),
                      ],
                      PremiumInput(
                        controller: newCtrl,
                        obscureText: true,
                        label: 'New Password (min 8 chars)',
                        prefixIcon: Icons.vpn_key_outlined,
                        validator: Validators.validateNewPassword,
                      ),
                      const SizedBox(height: 12),
                      PremiumInput(
                        controller: confirmCtrl,
                        obscureText: true,
                        label: 'Confirm New Password',
                        prefixIcon: Icons.check_circle_outline_rounded,
                        validator: (String? value) {
                          if (value != newCtrl.text) {
                            return 'Passwords do not match.';
                          }
                          return null;
                        },
                      ),
                    ],
                  ),
                ),
              ),
              actions: <Widget>[
                TextButton(
                  onPressed: isSaving
                      ? null
                      : () => Navigator.of(dialogContext).pop(),
                  child: const Text('Cancel'),
                ),
                const SizedBox(width: 8),
                PrimaryButton(
                  label: isSaving ? 'Saving...' : 'Update',
                  fullWidth: false,
                  height: 40,
                  isLoading: isSaving,
                  onPressed: isSaving
                      ? null
                      : () async {
                          if (!(formKey.currentState?.validate() ?? false)) {
                            return;
                          }
                          setModalState(() {
                            isSaving = true;
                            submitError = null;
                          });
                          final error = await ref
                              .read(authControllerProvider.notifier)
                              .changePassword(
                                currentPassword: mustChangePassword
                                    ? null
                                    : currentCtrl.text,
                                newPassword: newCtrl.text.trim(),
                              );
                          if (!dialogContext.mounted) {
                            return;
                          }
                          if (error == null) {
                            Navigator.of(dialogContext).pop();
                            if (context.mounted) {
                              await showSuccessConfirmationOverlay(
                                context,
                                title: 'Password Updated',
                                subtitle:
                                    'Your account password has been updated securely.',
                              );
                            }
                          } else {
                            setModalState(() {
                              isSaving = false;
                              submitError = error;
                            });
                          }
                        },
                ),
              ],
            );
          },
        );
      },
    );

    currentCtrl.dispose();
    newCtrl.dispose();
    confirmCtrl.dispose();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authControllerProvider);
    final session = authState.session;
    final user = session?.user;
    final themeMode = ref.watch(themeModeProvider);
    final locationState = ref.watch(locationControllerProvider);
    final trackingState = ref.watch(backgroundTrackingControllerProvider);
    final notifState =
        ref.watch(notificationsControllerProvider).valueOrNull ??
            const NotificationsState();
    final tokens = EdufyiThemeTokens.of(context);

    final bool locationReady = locationState.isServiceEnabled &&
        locationState.canAcquireForegroundLocation;

    return EdufyiAmbientBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: const GlassAppBar(
          eyebrow: 'Account, theme and permissions',
          title: 'Settings',
        ),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 820),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    EdufyiCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            'Appearance',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Choose Light, Dark, or follow your device theme.',
                            style: Theme.of(context)
                                .textTheme
                                .bodySmall
                                ?.copyWith(color: tokens.textMuted),
                          ),
                          const SizedBox(height: 12),
                          SegmentedButton<ThemeMode>(
                            segments: const <ButtonSegment<ThemeMode>>[
                              ButtonSegment<ThemeMode>(
                                value: ThemeMode.system,
                                icon: Icon(
                                  Icons.brightness_auto_rounded,
                                  size: 16,
                                ),
                                label: Text('System'),
                              ),
                              ButtonSegment<ThemeMode>(
                                value: ThemeMode.light,
                                icon: Icon(Icons.light_mode_rounded, size: 16),
                                label: Text('Light'),
                              ),
                              ButtonSegment<ThemeMode>(
                                value: ThemeMode.dark,
                                icon: Icon(Icons.dark_mode_rounded, size: 16),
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
                    const SizedBox(height: 14),
                    EdufyiCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Row(
                            children: <Widget>[
                              Expanded(
                                child: Text(
                                  'Notifications & Chime Sound',
                                  style:
                                      Theme.of(context).textTheme.titleMedium,
                                ),
                              ),
                              EdufyiStatusBadge(
                                label: notifState.osNotificationsEnabled
                                    ? 'Allowed'
                                    : 'Off on Device',
                                tone: notifState.osNotificationsEnabled
                                    ? BadgeTone.success
                                    : BadgeTone.warning,
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Configure device notification banners, chimes, and vibration alerts.',
                            style: Theme.of(context)
                                .textTheme
                                .bodySmall
                                ?.copyWith(color: tokens.textMuted),
                          ),
                          if (!notifState.osNotificationsEnabled) ...<Widget>[
                            const SizedBox(height: 12),
                            EdufyiButton(
                              label: 'Allow Device Notifications',
                              icon: Icons.notifications_active_outlined,
                              variant: EdufyiButtonVariant.primary,
                              onPressed: () => ref
                                  .read(
                                    notificationsControllerProvider.notifier,
                                  )
                                  .enableOsNotifications(),
                            ),
                          ],
                          const SizedBox(height: 8),
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            title: const Text('Notification Sound Chime'),
                            value: !notifState.soundMuted,
                            activeThumbColor: tokens.accent,
                            onChanged: (_) => ref
                                .read(notificationsControllerProvider.notifier)
                                .toggleSoundMuted(),
                          ),
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            title: const Text('Alert Vibration & Haptics'),
                            value: notifState.vibrationEnabled,
                            activeThumbColor: tokens.accent,
                            onChanged: (_) => ref
                                .read(notificationsControllerProvider.notifier)
                                .toggleVibrationEnabled(),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    if (user != null) ...<Widget>[
                      EdufyiCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              'My Account',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            const SizedBox(height: 12),
                            _SettingDetailRow(
                              label: 'Employee Name',
                              value: user.displayName,
                            ),
                            _SettingDetailRow(
                              label: 'Employee ID',
                              value: user.employeeId,
                            ),
                            _SettingDetailRow(
                              label: 'Work Email',
                              value: user.email,
                            ),
                            _SettingDetailRow(
                              label: 'Role',
                              value: user.formattedRole,
                            ),
                            if (user.managerName != null &&
                                user.managerName!.isNotEmpty)
                              _SettingDetailRow(
                                label: 'Reporting Manager',
                                value: user.managerName!,
                              ),
                            _SettingDetailRow(
                              label: 'Campus',
                              value: user.campus,
                              showDivider: false,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                    ],
                    EdufyiCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Row(
                            children: <Widget>[
                              Expanded(
                                child: Text(
                                  'Location & Permissions',
                                  style:
                                      Theme.of(context).textTheme.titleMedium,
                                ),
                              ),
                              EdufyiStatusBadge(
                                label: locationReady ? 'Ready' : 'Action Needed',
                                tone: locationReady
                                    ? BadgeTone.success
                                    : BadgeTone.warning,
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          _SettingDetailRow(
                            label: 'Location Permission',
                            value: switch (locationState.permissionLevel) {
                              LocationPermissionLevel.alwaysGranted =>
                                'Always Allowed',
                              LocationPermissionLevel.foregroundOnly =>
                                'While Using App',
                              LocationPermissionLevel.permanentlyDenied =>
                                'Blocked in Settings',
                              LocationPermissionLevel.denied => 'Not Allowed',
                              LocationPermissionLevel.unknown => 'Checking',
                            },
                          ),
                          _SettingDetailRow(
                            label: 'Device GPS',
                            value: locationState.isServiceEnabled
                                ? 'On'
                                : 'Turned Off',
                          ),
                          _SettingDetailRow(
                            label: 'Battery Optimization',
                            value: trackingState
                                    .health.isIgnoringBatteryOptimizations
                                ? 'Unrestricted'
                                : 'Optimized (Restricts Shift Check)',
                            showDivider: false,
                          ),
                          const SizedBox(height: 14),
                          EdufyiButton(
                            label: 'Manage Location & Permissions',
                            icon: Icons.location_on_outlined,
                            variant: EdufyiButtonVariant.secondary,
                            onPressed: () =>
                                showLocationReadinessSheet(context),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    EdufyiCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            'Security & Session',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Update your account password or sign out cleanly from this device.',
                            style: Theme.of(context)
                                .textTheme
                                .bodySmall
                                ?.copyWith(color: tokens.textMuted),
                          ),
                          const SizedBox(height: 14),
                          EdufyiButton(
                            label: 'Change Password',
                            icon: Icons.lock_reset_rounded,
                            variant: EdufyiButtonVariant.secondary,
                            onPressed: user == null
                                ? null
                                : () => _openChangePasswordDialog(
                                      context,
                                      ref,
                                      mustChangePassword:
                                          user.mustChangePassword,
                                    ),
                          ),
                          const SizedBox(height: 10),
                          EdufyiButton(
                            label: 'Sign Out',
                            icon: Icons.logout_rounded,
                            variant: EdufyiButtonVariant.danger,
                            isLoading: authState.isSubmitting,
                            onPressed: () => _confirmLogout(context, ref),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    Center(
                      child: Text(
                        '${AppConfig.appName} · Version 2.0.0',
                        style: Theme.of(context)
                            .textTheme
                            .bodySmall
                            ?.copyWith(color: tokens.textMuted),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SettingDetailRow extends StatelessWidget {
  const _SettingDetailRow({
    required this.label,
    required this.value,
    this.showDivider = true,
  });

  final String label;
  final String value;
  final bool showDivider;

  @override
  Widget build(BuildContext context) {
    final tokens = EdufyiThemeTokens.of(context);
    return Column(
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                flex: 4,
                child: Text(
                  label,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: tokens.textMuted,
                      ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 6,
                child: Text(
                  value,
                  textAlign: TextAlign.right,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: tokens.textPrimary,
                      ),
                ),
              ),
            ],
          ),
        ),
        if (showDivider) Divider(color: tokens.subtleBorder),
      ],
    );
  }
}
