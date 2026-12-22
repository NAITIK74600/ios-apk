import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/announcements/presentation/announcements_screen.dart';
import '../features/attendance/presentation/attendance_screen.dart';
import '../features/authentication/domain/auth_state.dart';
import '../features/authentication/presentation/auth_controller.dart';
import '../features/authentication/presentation/login_screen.dart';
import '../features/authentication/presentation/splash_screen.dart';
import '../features/calendar/presentation/calendar_screen.dart';
import '../features/directory/presentation/directory_screen.dart';
import '../features/documents/presentation/documents_screen.dart';
import '../features/helpdesk/presentation/helpdesk_screen.dart';
import '../features/home/presentation/home_screen.dart';
import '../features/leave/presentation/leave_screen.dart';
import '../features/notifications/presentation/notifications_screen.dart';
import '../features/payroll/presentation/payroll_screen.dart';
import '../features/portals/domain/portal_mode.dart';
import '../features/portals/presentation/admin_rbac_portal_screen.dart';
import '../features/portals/presentation/hr_operations_screen.dart';
import '../features/portals/presentation/manager_team_hub_screen.dart';
import '../features/profile/presentation/profile_screen.dart';
import '../features/settings/presentation/settings_screen.dart';
import '../features/work/domain/work_models.dart';
import '../features/work/presentation/task_detail_screen.dart';
import '../features/work/presentation/task_management_screen.dart';
import '../features/work/presentation/work_analytics_screen.dart';
import '../features/work/presentation/work_hub_screen.dart';
import '../features/work/presentation/work_report_editor_screen.dart';
import '../shared/widgets/app_shell_scaffold.dart';
import '../shared/widgets/edufyi_motion.dart';
import '../shared/widgets/error_state_view.dart';

class AppRoutes {
  const AppRoutes._();

  static const String splash = '/splash';
  static const String login = '/login';
  static const String dashboard = '/dashboard';
  static const String attendance = '/attendance';
  static const String work = '/work';
  static const String calendar = '/calendar';
  static const String profile = '/profile';
  static const String leave = '/leave';
  static const String directory = '/directory';

  static const String managerPortal = '/portal/manager';
  static const String hrPortal = '/portal/hr';
  static const String adminPortal = '/portal/admin';

  static const String payroll = '/payroll';
  static const String documents = '/documents';
  static const String helpdesk = '/helpdesk';
  static const String notifications = '/notifications';
  static const String announcements = '/announcements';
  static const String workReportEditor = '/work-reports/editor';
  static const String workAnalytics = '/work/analytics';
  static const String taskManagement = '/work/management';
  static String taskDetail(String id) => '/tasks/$id';

  static const String settings = '/settings';
}

final GlobalKey<NavigatorState> _rootNavigatorKey =
    GlobalKey<NavigatorState>(debugLabel: 'root');

final appRouterProvider = Provider<GoRouter>((Ref ref) {
  final refreshListenable = ref.watch(routerRefreshListenableProvider);

  return GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: AppRoutes.splash,
    refreshListenable: refreshListenable,
    redirect: (BuildContext context, GoRouterState state) {
      final authState = ref.read(authControllerProvider);
      final splashDone = ref.read(splashIntroCompleteProvider);
      final location = state.matchedLocation;

      if (authState.status == AuthStatus.initializing || !splashDone) {
        return location == AppRoutes.splash ? null : AppRoutes.splash;
      }

      switch (authState.status) {
        case AuthStatus.initializing:
          return location == AppRoutes.splash ? null : AppRoutes.splash;
        case AuthStatus.unauthenticated:
          return location == AppRoutes.login ? null : AppRoutes.login;
        case AuthStatus.authenticated:
          if (location == AppRoutes.splash ||
              location == AppRoutes.login ||
              location == '/') {
            return canonicalPortalForUser(authState.user).homeRoute;
          }
          return null;
      }
    },
    routes: <RouteBase>[
      GoRoute(
        path: AppRoutes.splash,
        name: 'splash',
        pageBuilder: (BuildContext context, GoRouterState state) =>
            EdufyiMotion.buildSplashScreenPage<void>(
          state: state,
          child: const SplashScreen(),
        ),
      ),
      GoRoute(
        path: AppRoutes.login,
        name: 'login',
        pageBuilder: (BuildContext context, GoRouterState state) =>
            EdufyiMotion.buildSplashExitTransitionPage<void>(
          state: state,
          child: const LoginScreen(),
        ),
      ),
      GoRoute(
        path: AppRoutes.payroll,
        parentNavigatorKey: _rootNavigatorKey,
        pageBuilder: (BuildContext context, GoRouterState state) =>
            EdufyiMotion.buildSlideFadePage<void>(
          state: state,
          child: const PayrollScreen(),
        ),
      ),
      GoRoute(
        path: AppRoutes.documents,
        parentNavigatorKey: _rootNavigatorKey,
        pageBuilder: (BuildContext context, GoRouterState state) =>
            EdufyiMotion.buildSlideFadePage<void>(
          state: state,
          child: const DocumentsScreen(),
        ),
      ),
      GoRoute(
        path: AppRoutes.helpdesk,
        parentNavigatorKey: _rootNavigatorKey,
        pageBuilder: (BuildContext context, GoRouterState state) =>
            EdufyiMotion.buildSlideFadePage<void>(
          state: state,
          child: const HelpDeskScreen(),
        ),
      ),
      GoRoute(
        path: AppRoutes.notifications,
        parentNavigatorKey: _rootNavigatorKey,
        pageBuilder: (BuildContext context, GoRouterState state) =>
            EdufyiMotion.buildSlideFadePage<void>(
          state: state,
          child: const NotificationsScreen(),
        ),
      ),
      GoRoute(
        path: AppRoutes.announcements,
        parentNavigatorKey: _rootNavigatorKey,
        pageBuilder: (BuildContext context, GoRouterState state) =>
            EdufyiMotion.buildSlideFadePage<void>(
          state: state,
          child: const AnnouncementsScreen(),
        ),
      ),
      GoRoute(
        path: AppRoutes.workReportEditor,
        parentNavigatorKey: _rootNavigatorKey,
        pageBuilder: (BuildContext context, GoRouterState state) {
          final existing = state.extra is DailyWorkReportItem
              ? state.extra as DailyWorkReportItem
              : null;
          return EdufyiMotion.buildSlideFadePage<void>(
            state: state,
            child: WorkReportEditorScreen(existing: existing),
          );
        },
      ),
      GoRoute(
        path: AppRoutes.workAnalytics,
        parentNavigatorKey: _rootNavigatorKey,
        pageBuilder: (BuildContext context, GoRouterState state) =>
            EdufyiMotion.buildSlideFadePage<void>(
          state: state,
          child: const WorkAnalyticsScreen(),
        ),
      ),
      GoRoute(
        path: AppRoutes.taskManagement,
        parentNavigatorKey: _rootNavigatorKey,
        pageBuilder: (BuildContext context, GoRouterState state) =>
            EdufyiMotion.buildSlideFadePage<void>(
          state: state,
          child: const TaskManagementScreen(),
        ),
      ),
      GoRoute(
        path: '/tasks/:id',
        parentNavigatorKey: _rootNavigatorKey,
        pageBuilder: (BuildContext context, GoRouterState state) =>
            EdufyiMotion.buildSlideFadePage<void>(
          state: state,
          child: TaskDetailScreen(taskId: state.pathParameters['id'] ?? ''),
        ),
      ),
      GoRoute(
        path: AppRoutes.settings,
        parentNavigatorKey: _rootNavigatorKey,
        pageBuilder: (BuildContext context, GoRouterState state) =>
            EdufyiMotion.buildSlideFadePage<void>(
          state: state,
          child: const SettingsScreen(),
        ),
      ),
      // 10 StatefulShellBranches aligned with AppShellScaffold role-adaptive Liquid Bubble Dock:
      // 0: Home, 1: Shift, 2: Work, 3: Calendar, 4: Profile, 5: Leave,
      // 6: Manager Team Hub, 7: HR Ops, 8: Admin RBAC, 9: Org Directory
      StatefulShellRoute.indexedStack(
        pageBuilder: (
          BuildContext context,
          GoRouterState state,
          StatefulNavigationShell navigationShell,
        ) =>
            EdufyiMotion.buildSplashExitTransitionPage<void>(
          state: state,
          child: AppShellScaffold(navigationShell: navigationShell),
        ),
        branches: <StatefulShellBranch>[
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: AppRoutes.dashboard,
                name: 'home',
                builder: (BuildContext context, GoRouterState state) =>
                    const HomeScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: AppRoutes.attendance,
                name: 'attendance',
                builder: (BuildContext context, GoRouterState state) =>
                    const AttendanceScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: AppRoutes.work,
                name: 'work',
                builder: (BuildContext context, GoRouterState state) =>
                    const WorkHubScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: AppRoutes.calendar,
                name: 'calendar',
                builder: (BuildContext context, GoRouterState state) =>
                    const CalendarScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: AppRoutes.profile,
                name: 'profile',
                builder: (BuildContext context, GoRouterState state) =>
                    const ProfileScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: AppRoutes.leave,
                name: 'leave',
                builder: (BuildContext context, GoRouterState state) =>
                    const LeaveScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: AppRoutes.managerPortal,
                name: 'managerPortal',
                builder: (BuildContext context, GoRouterState state) =>
                    const ManagerTeamHubScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: AppRoutes.hrPortal,
                name: 'hrPortal',
                builder: (BuildContext context, GoRouterState state) =>
                    const HrOperationsScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: AppRoutes.adminPortal,
                name: 'adminPortal',
                builder: (BuildContext context, GoRouterState state) =>
                    const AdminRbacPortalScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: AppRoutes.directory,
                name: 'directory',
                builder: (BuildContext context, GoRouterState state) =>
                    const DirectoryScreen(),
              ),
            ],
          ),
        ],
      ),
    ],
    errorBuilder: (BuildContext context, GoRouterState state) {
      return Scaffold(
        body: ErrorStateView(
          title: 'Page Not Found',
          message:
              'Unable to open "${state.uri}". Return to your HR workspace.',
          retryLabel: 'Go Home',
          onRetry: () => context.go(AppRoutes.dashboard),
        ),
      );
    },
  );
});
