import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_colors.dart';
import '../../../core/utils/date_time_utils.dart';
import '../../../shared/widgets/edufyi_status_badge.dart';
import '../../../shared/widgets/glass_card.dart';
import '../../../shared/widgets/premium_buttons.dart';
import '../../../shared/widgets/premium_inputs_and_modals.dart';
import '../../location/domain/location_permission_state.dart';
import '../../location/presentation/location_controller.dart';
import '../../tracking/presentation/background_tracking_controller.dart';

Future<void> showLocationReadinessSheet(BuildContext context) {
  return showGlassBottomSheet<void>(
    context: context,
    builder: (BuildContext _) => const LocationReadinessSheet(),
  );
}

class LocationReadinessSheet extends ConsumerWidget {
  const LocationReadinessSheet({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = EdufyiThemeTokens.of(context);
    final snapshot = ref.watch(locationControllerProvider);
    final controller = ref.read(locationControllerProvider.notifier);
    final tracking = ref.watch(backgroundTrackingControllerProvider);
    final trackingController =
        ref.read(backgroundTrackingControllerProvider.notifier);

    final (String permLabel, BadgeTone permTone, IconData permIcon) =
        switch (snapshot.permissionLevel) {
      LocationPermissionLevel.alwaysGranted => (
          'Permission: Always Allowed',
          BadgeTone.success,
          Icons.verified_user_rounded,
        ),
      LocationPermissionLevel.foregroundOnly => (
          'Permission: While Using App',
          BadgeTone.info,
          Icons.my_location_rounded,
        ),
      LocationPermissionLevel.denied => (
          'Permission: Not Allowed',
          BadgeTone.warning,
          Icons.location_disabled_rounded,
        ),
      LocationPermissionLevel.permanentlyDenied => (
          'Permission: Blocked',
          BadgeTone.danger,
          Icons.gpp_bad_outlined,
        ),
      LocationPermissionLevel.unknown => (
          'Permission: Checking',
          BadgeTone.neutral,
          Icons.help_outline_rounded,
        ),
    };

    final (String serviceLabel, BadgeTone serviceTone, IconData serviceIcon) =
        switch (snapshot.serviceState) {
      LocationServiceState.enabled => (
          'Device GPS: Enabled',
          BadgeTone.success,
          Icons.gps_fixed_rounded,
        ),
      LocationServiceState.disabled => (
          'Device GPS: Turned Off',
          BadgeTone.danger,
          Icons.gps_off_rounded,
        ),
      LocationServiceState.unknown => (
          'Device GPS: Checking',
          BadgeTone.neutral,
          Icons.gps_not_fixed_rounded,
        ),
    };

    final bool isReady = snapshot.isServiceEnabled &&
        snapshot.canAcquireForegroundLocation;
    final bool needsGuidance = snapshot.serviceState ==
            LocationServiceState.disabled ||
        snapshot.permissionLevel == LocationPermissionLevel.denied ||
        snapshot.permissionLevel == LocationPermissionLevel.permanentlyDenied ||
        snapshot.permissionLevel == LocationPermissionLevel.foregroundOnly ||
        snapshot.activeIssue != null;

    final bool fetching = snapshot.fetchStatus == LocationFetchStatus.fetching;
    final verified = snapshot.lastVerifiedReading ?? snapshot.currentReading;
    final bool hasLocation = verified != null;

    return GlassBottomSheet(
      title: 'Location & Permissions',
      subtitle: 'Required to verify workplace presence during attendance check-in.',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          GlassCard(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: tokens.softAccent,
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: Icon(
                        Icons.location_on_rounded,
                        color: isReady ? AppColors.liveGreen : tokens.accent,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        isReady
                            ? 'Ready for Shift Check-In'
                            : 'Permission Setup Needed',
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                    ),
                    EdufyiStatusBadge(
                      label: isReady ? 'Ready' : 'Action Needed',
                      tone: isReady ? BadgeTone.success : BadgeTone.warning,
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    EdufyiStatusBadge(
                      label: permLabel,
                      tone: permTone,
                      icon: permIcon,
                    ),
                    EdufyiStatusBadge(
                      label: serviceLabel,
                      tone: serviceTone,
                      icon: serviceIcon,
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (needsGuidance) ...<Widget>[
            const SizedBox(height: 12),
            GlassCard(
              padding: const EdgeInsets.all(14),
              borderColor: AppColors.warning.withValues(alpha: 0.45),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    snapshot.activeIssue?.title ?? 'Complete Attendance Setup',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    snapshot.activeIssue?.message ??
                        'Allow "All the time" location access so your shift attendance stays verified automatically while checked in.',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: tokens.textSecondary,
                        ),
                  ),
                  const SizedBox(height: 12),
                  if (snapshot.permissionLevel == LocationPermissionLevel.denied ||
                      snapshot.permissionLevel == LocationPermissionLevel.unknown)
                    PrimaryButton(
                      label: 'Allow Location Access',
                      icon: Icons.my_location_rounded,
                      height: 42,
                      onPressed: controller.requestForegroundPermission,
                    ),
                  if (snapshot.permissionLevel ==
                      LocationPermissionLevel.foregroundOnly)
                    SecondaryButton(
                      label: 'Enable Always Allow',
                      icon: Icons.security_rounded,
                      height: 42,
                      onPressed: controller.requestBackgroundPermission,
                    ),
                  if (snapshot.permissionLevel ==
                      LocationPermissionLevel.permanentlyDenied)
                    PrimaryButton(
                      label: 'Open App Permissions',
                      icon: Icons.settings_applications_rounded,
                      height: 42,
                      onPressed: controller.openAppSettings,
                    ),
                  if (snapshot.serviceState == LocationServiceState.disabled) ...<Widget>[
                    const SizedBox(height: 8),
                    PrimaryButton(
                      label: 'Turn On Device GPS',
                      icon: Icons.gps_fixed_rounded,
                      height: 42,
                      onPressed: controller.openLocationSettings,
                    ),
                  ],
                ],
              ),
            ),
          ],
          if (tracking.health.needsBatteryOptimizationAttention) ...<Widget>[
            const SizedBox(height: 12),
            GlassCard(
              padding: const EdgeInsets.all(14),
              borderColor: AppColors.warning.withValues(alpha: 0.45),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'Battery Optimization',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Set Battery usage for Edufyi HR ONE to "Unrestricted" so active shift attendance stays reliable.',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: tokens.textSecondary,
                        ),
                  ),
                  const SizedBox(height: 10),
                  SecondaryButton(
                    label: 'Open Battery Settings',
                    icon: Icons.battery_charging_full_rounded,
                    height: 42,
                    onPressed: trackingController.openBatteryOptimizationSettings,
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),
          GlassCard(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        'Verify Workplace Location',
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                    ),
                    if (hasLocation)
                      EdufyiStatusBadge(
                        label: verified.isMocked ? 'Unverified' : 'Verified',
                        tone: verified.isMocked
                            ? BadgeTone.danger
                            : BadgeTone.success,
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  hasLocation
                      ? 'Office Location Verified (${DateTimeUtils.formatTimeFromIsoOrDisplay(verified.timestamp)})'
                      : 'Confirm your device can acquire an accurate office location check.',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: tokens.textSecondary,
                      ),
                ),
                const SizedBox(height: 12),
                PrimaryButton(
                  label: fetching ? 'Verifying Location...' : 'Verify Current Location',
                  icon: Icons.gps_fixed_rounded,
                  isLoading: fetching,
                  height: 44,
                  onPressed: controller.fetchCurrentLocation,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
