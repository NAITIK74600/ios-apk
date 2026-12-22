import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../app/theme/app_colors.dart';
import '../../../shared/models/employee_user.dart';
import '../../../shared/widgets/edufyi_brand_mark.dart';
import '../../../shared/widgets/premium_buttons.dart';
import '../../../shared/widgets/stat_and_attendance_cards.dart';
import '../../authentication/presentation/auth_controller.dart';
import '../../notifications/presentation/notifications_controller.dart';
import '../../tracking/presentation/background_tracking_controller.dart';

enum PortalMode { ess, manager, hr, admin }

extension PortalModeMeta on PortalMode {
  String get label => switch (this) {
        PortalMode.ess => 'My ESS',
        PortalMode.manager => 'Team Hub',
        PortalMode.hr => 'HR Ops',
        PortalMode.admin => 'Admin',
      };

  String get fullTitle => switch (this) {
        PortalMode.ess => 'Employee Self-Service',
        PortalMode.manager => 'Manager & TL Team Hub',
        PortalMode.hr => 'HR Operations & Payroll',
        PortalMode.admin => 'Admin & RBAC Control',
      };

  IconData get icon => switch (this) {
        PortalMode.ess => Icons.person_outline_rounded,
        PortalMode.manager => Icons.groups_outlined,
        PortalMode.hr => Icons.badge_outlined,
        PortalMode.admin => Icons.admin_panel_settings_outlined,
      };

  String get homeRoute => switch (this) {
        PortalMode.ess => AppRoutes.dashboard,
        PortalMode.manager => AppRoutes.dashboard,
        PortalMode.hr => AppRoutes.hrPortal,
        PortalMode.admin => AppRoutes.adminPortal,
      };
}

/// Resolves the canonical single portal for the signed-in user's RBAC role,
/// mirroring the web `navigationResolver.js` / `HRLayout.jsx` 1:1 with zero manual switching.
PortalMode canonicalPortalForUser(EmployeeUser? user) {
  if (user == null) return PortalMode.ess;
  if (user.isAdmin) return PortalMode.admin;
  if (user.isHr) return PortalMode.hr;
  final hasTeamAccess = user.canViewTeamAttendance ||
      user.canApproveTeamLeave ||
      user.isManagerFlag ||
      user.hasDirectReports ||
      user.isLeadershipOrHrOrManager;
  if (hasTeamAccess) return PortalMode.manager;
  return PortalMode.ess;
}

final portalModeProvider = Provider<PortalMode>((Ref ref) {
  final user = ref.watch(authControllerProvider).user;
  return canonicalPortalForUser(user);
});

/// Official Stitch Frosted Topbar (`EduFyi HR` horizontal logo + Notifications + Avatar).
class StitchPortalAppBar extends ConsumerWidget implements PreferredSizeWidget {
  const StitchPortalAppBar({
    super.key,
    this.subtitle,
    this.actions,
  });

  final String? subtitle;
  final List<Widget>? actions;

  @override
  Size get preferredSize => const Size.fromHeight(64);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = EdufyiThemeTokens.of(context);
    final user = ref.watch(authControllerProvider).user;
    final activePortal = ref.watch(portalModeProvider);
    final notifAsync = user != null
        ? ref.watch(notificationsControllerProvider)
        : null;
    final int unread =
        user == null ? 0 : (notifAsync?.valueOrNull?.unreadCount ?? 0);
    final tracking = user != null
        ? ref.watch(backgroundTrackingControllerProvider)
        : null;

    return Container(
      decoration: BoxDecoration(
        color: tokens.isDark
            ? const Color(0xD9062124)
            : const Color(0xC7FBFAF7),
        border: Border(
          bottom: BorderSide(
            color:
                tokens.isDark ? tokens.subtleBorder : const Color(0x0D053336),
          ),
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          child: Row(
            children: <Widget>[
              GestureDetector(
                onTap: () => context.go(activePortal.homeRoute),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    EdufyiHorizontalLogo(
                      height: 28,
                      onDark: tokens.isDark,
                    ),
                    if (subtitle != null && subtitle!.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 1),
                        child: Text(
                          subtitle!,
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                            color: tokens.textMuted,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const Spacer(),
              if (actions != null) ...actions!,
              const SizedBox(width: 6),
              PremiumIconButton(
                tooltip: 'Notifications',
                icon: Icons.notifications_none_rounded,
                badgeCount: unread,
                onPressed: () => context.push(AppRoutes.notifications),
              ),
              const SizedBox(width: 6),
              GestureDetector(
                onTap: () => context.go(AppRoutes.profile),
                child: EdufyiAvatar(
                  initials: user?.initials ?? 'E',
                  avatarUrl: user?.avatarUrl,
                  radius: 17,
                  backgroundColor: AppColors.primaryDeep,
                  foregroundColor: Colors.white,
                  showOnlineIndicator: true,
                  isOnline: tracking?.isActive == true,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
