import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme/app_colors.dart';
import '../../features/leave/presentation/leave_controller.dart';
import '../../features/notifications/presentation/notifications_controller.dart';
import '../../features/portals/domain/portal_mode.dart';
import 'ambient_background.dart';
import 'glass_navigation_bar.dart';

class _PortalDockSlot {
  const _PortalDockSlot({
    required this.branchIndex,
    required this.destination,
  });

  final int branchIndex;
  final GlassNavDestination destination;
}

class AppShellScaffold extends ConsumerWidget {
  const AppShellScaffold({
    super.key,
    required this.navigationShell,
  });

  final StatefulNavigationShell navigationShell;

  // Shell Branch Map (StatefulShellRoute in router.dart):
  // 0: /dashboard (HomeScreen)
  // 1: /attendance (AttendanceScreen)
  // 2: /work (WorkHubScreen)
  // 3: /calendar (CalendarScreen)
  // 4: /profile (ProfileScreen)
  // 5: /leave (LeaveScreen)
  // 6: /portal/manager (ManagerTeamHubScreen)
  // 7: /portal/hr (HrOperationsScreen)
  // 8: /portal/admin (AdminRbacPortalScreen)
  // 9: /directory (DirectoryScreen)

  List<_PortalDockSlot> _slotsForMode(
    PortalMode mode, {
    int pendingApprovals = 0,
  }) {
    return switch (mode) {
      PortalMode.ess => <_PortalDockSlot>[
          const _PortalDockSlot(
            branchIndex: 0,
            destination: GlassNavDestination(
              label: 'Home',
              icon: Icons.home_outlined,
              selectedIcon: Icons.home_rounded,
            ),
          ),
          const _PortalDockSlot(
            branchIndex: 1,
            destination: GlassNavDestination(
              label: 'Shift',
              icon: Icons.fingerprint_outlined,
              selectedIcon: Icons.fingerprint_rounded,
            ),
          ),
          _PortalDockSlot(
            branchIndex: 5,
            destination: GlassNavDestination(
              label: 'Leave',
              icon: Icons.event_available_outlined,
              selectedIcon: Icons.event_available_rounded,
              badgeCount: pendingApprovals,
            ),
          ),
          const _PortalDockSlot(
            branchIndex: 2,
            destination: GlassNavDestination(
              label: 'Tasks',
              icon: Icons.task_alt_outlined,
              selectedIcon: Icons.task_alt_rounded,
            ),
          ),
          const _PortalDockSlot(
            branchIndex: 4,
            destination: GlassNavDestination(
              label: 'Profile',
              icon: Icons.person_outline_rounded,
              selectedIcon: Icons.person_rounded,
            ),
          ),
        ],
      PortalMode.manager => <_PortalDockSlot>[
          const _PortalDockSlot(
            branchIndex: 0,
            destination: GlassNavDestination(
              label: 'Home',
              icon: Icons.home_outlined,
              selectedIcon: Icons.home_rounded,
            ),
          ),
          const _PortalDockSlot(
            branchIndex: 1,
            destination: GlassNavDestination(
              label: 'Shift',
              icon: Icons.fingerprint_outlined,
              selectedIcon: Icons.fingerprint_rounded,
            ),
          ),
          _PortalDockSlot(
            branchIndex: 5,
            destination: GlassNavDestination(
              label: 'Leave',
              icon: Icons.event_available_outlined,
              selectedIcon: Icons.event_available_rounded,
              badgeCount: pendingApprovals,
            ),
          ),
          const _PortalDockSlot(
            branchIndex: 6,
            destination: GlassNavDestination(
              label: 'Team',
              icon: Icons.groups_outlined,
              selectedIcon: Icons.groups_rounded,
            ),
          ),
          const _PortalDockSlot(
            branchIndex: 4,
            destination: GlassNavDestination(
              label: 'Profile',
              icon: Icons.person_outline_rounded,
              selectedIcon: Icons.person_rounded,
            ),
          ),
        ],
      PortalMode.hr => <_PortalDockSlot>[
          const _PortalDockSlot(
            branchIndex: 7,
            destination: GlassNavDestination(
              label: 'Overview',
              icon: Icons.analytics_outlined,
              selectedIcon: Icons.analytics_rounded,
            ),
          ),
          const _PortalDockSlot(
            branchIndex: 9,
            destination: GlassNavDestination(
              label: 'People',
              icon: Icons.badge_outlined,
              selectedIcon: Icons.badge_rounded,
            ),
          ),
          const _PortalDockSlot(
            branchIndex: 1,
            destination: GlassNavDestination(
              label: 'Shift',
              icon: Icons.fingerprint_outlined,
              selectedIcon: Icons.fingerprint_rounded,
            ),
          ),
          _PortalDockSlot(
            branchIndex: 5,
            destination: GlassNavDestination(
              label: 'Leave',
              icon: Icons.event_available_outlined,
              selectedIcon: Icons.event_available_rounded,
              badgeCount: pendingApprovals,
            ),
          ),
          const _PortalDockSlot(
            branchIndex: 4,
            destination: GlassNavDestination(
              label: 'Profile',
              icon: Icons.person_outline_rounded,
              selectedIcon: Icons.person_rounded,
            ),
          ),
        ],
      PortalMode.admin => const <_PortalDockSlot>[
          _PortalDockSlot(
            branchIndex: 8,
            destination: GlassNavDestination(
              label: 'Overview',
              icon: Icons.admin_panel_settings_outlined,
              selectedIcon: Icons.admin_panel_settings_rounded,
            ),
          ),
          _PortalDockSlot(
            branchIndex: 7,
            destination: GlassNavDestination(
              label: 'Users',
              icon: Icons.manage_accounts_outlined,
              selectedIcon: Icons.manage_accounts_rounded,
            ),
          ),
          _PortalDockSlot(
            branchIndex: 6,
            destination: GlassNavDestination(
              label: 'Team',
              icon: Icons.groups_outlined,
              selectedIcon: Icons.groups_rounded,
            ),
          ),
          _PortalDockSlot(
            branchIndex: 9,
            destination: GlassNavDestination(
              label: 'Org',
              icon: Icons.account_tree_outlined,
              selectedIcon: Icons.account_tree_rounded,
            ),
          ),
          _PortalDockSlot(
            branchIndex: 4,
            destination: GlassNavDestination(
              label: 'Profile',
              icon: Icons.person_outline_rounded,
              selectedIcon: Icons.person_rounded,
            ),
          ),
        ],
    };
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = EdufyiThemeTokens.of(context);
    final mode = ref.watch(portalModeProvider);
    // Keep live notifications & chime alerts warm across all tabs
    ref.watch(notificationsControllerProvider);
    final leaveSnap = ref.watch(leaveControllerProvider).valueOrNull;
    final pendingApprovals = (leaveSnap?.teamRequests
                .where((r) => r.isPending)
                .length ??
            0) +
        (leaveSnap?.hrRequests.where((r) => r.isPending).length ?? 0);

    final slots = _slotsForMode(mode, pendingApprovals: pendingApprovals);
    final currentBranch = navigationShell.currentIndex;
    final activeSlotIndex = slots.indexWhere(
      (_PortalDockSlot s) => s.branchIndex == currentBranch,
    );
    final selectedSlot = activeSlotIndex >= 0 ? activeSlotIndex : 0;

    void onSlotTap(int slotIdx) {
      final branchIndex = slots[slotIdx].branchIndex;
      navigationShell.goBranch(
        branchIndex,
        initialLocation: branchIndex == navigationShell.currentIndex,
      );
    }

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final isWide = constraints.maxWidth >= 720;
        if (isWide) {
          return EdufyiAmbientBackground(
            child: Scaffold(
              backgroundColor: Colors.transparent,
              body: Row(
                children: <Widget>[
                  NavigationRail(
                    selectedIndex: selectedSlot,
                    onDestinationSelected: onSlotTap,
                    backgroundColor: tokens.isDark
                        ? AppColors.darkSurface
                        : AppColors.primaryDeep,
                    indicatorColor: tokens.isDark
                        ? const Color(0x332DD4BF)
                        : const Color(0xFF0A4D52),
                    labelType: NavigationRailLabelType.all,
                    unselectedLabelTextStyle: const TextStyle(
                      color: Color(0xFF9FB5B5),
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                    ),
                    selectedLabelTextStyle: const TextStyle(
                      color: Colors.white,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                    ),
                    destinations: slots
                        .map(
                          (_PortalDockSlot s) => NavigationRailDestination(
                            icon: Icon(
                              s.destination.icon,
                              color: const Color(0xFF9FB5B5),
                            ),
                            selectedIcon: Icon(
                              s.destination.selectedIcon,
                              color: Colors.white,
                            ),
                            label: Text(s.destination.label),
                          ),
                        )
                        .toList(),
                  ),
                  const VerticalDivider(width: 1),
                  Expanded(child: navigationShell),
                ],
              ),
            ),
          );
        }

        return EdufyiAmbientBackground(
          child: Scaffold(
            backgroundColor: Colors.transparent,
            extendBody: true,
            body: navigationShell,
            bottomNavigationBar: GlassNavigationBar(
              selectedIndex: selectedSlot,
              onDestinationSelected: onSlotTap,
              destinations: slots.map((_PortalDockSlot s) => s.destination).toList(),
            ),
          ),
        );
      },
    );
  }
}
