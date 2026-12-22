import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:edufyi_hr_gps_companion/app/theme/app_theme.dart';
import 'package:edufyi_hr_gps_companion/features/authentication/domain/auth_state.dart';
import 'package:edufyi_hr_gps_companion/features/authentication/presentation/auth_controller.dart';
import 'package:edufyi_hr_gps_companion/features/device/domain/device_info_entity.dart';
import 'package:edufyi_hr_gps_companion/features/home/domain/home_snapshot.dart';
import 'package:edufyi_hr_gps_companion/features/home/presentation/home_controller.dart';
import 'package:edufyi_hr_gps_companion/features/notifications/domain/notification_models.dart';
import 'package:edufyi_hr_gps_companion/features/notifications/presentation/notifications_controller.dart';
import 'package:edufyi_hr_gps_companion/features/notifications/presentation/notifications_screen.dart';
import 'package:edufyi_hr_gps_companion/features/portals/domain/portal_mode.dart';
import 'package:edufyi_hr_gps_companion/shared/models/employee_user.dart';
import 'package:edufyi_hr_gps_companion/shared/widgets/glass_navigation_bar.dart';
import 'package:edufyi_hr_gps_companion/shared/widgets/stat_and_attendance_cards.dart';

class _FakeAuthController extends AuthController {
  _FakeAuthController(this._user);

  final EmployeeUser? _user;

  @override
  AuthState build() => const AuthState.initializing();

  @override
  Future<void> bootstrapSession() async {
    if (_user == null) {
      state = const AuthState.unauthenticated();
    }
  }
}

class _FakeHomeController extends HomeController {
  @override
  Future<HomeSnapshot> build() async => const HomeSnapshot(
        todayStr: '2026-12-22',
        unreadNotificationsCount: 99,
      );
}

class _StubNotificationsController extends NotificationsController {
  _StubNotificationsController(this._initial);

  final NotificationsState _initial;

  @override
  Future<NotificationsState> build() async => _initial;

  @override
  Future<void> toggleSoundMuted() async {
    final cur = state.valueOrNull ?? _initial;
    state = AsyncData<NotificationsState>(
      cur.copyWith(soundMuted: !cur.soundMuted),
    );
  }

  @override
  Future<bool> enableOsNotifications() async {
    final cur = state.valueOrNull ?? _initial;
    state = AsyncData<NotificationsState>(
      cur.copyWith(osNotificationsEnabled: true),
    );
    return true;
  }
}

void main() {
  testWidgets(
      'GlassNavigationBar renders iPhone water-drop dock destinations, badge and animates tab changes',
      (WidgetTester tester) async {
    int selected = 0;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: StatefulBuilder(
          builder: (BuildContext ctx, StateSetter setState) => Scaffold(
            body: const SizedBox.expand(),
            bottomNavigationBar: GlassNavigationBar(
              selectedIndex: selected,
              onDestinationSelected: (int idx) {
                setState(() => selected = idx);
              },
              destinations: const <GlassNavDestination>[
                GlassNavDestination(
                  label: 'Home',
                  icon: Icons.home_outlined,
                  selectedIcon: Icons.home_rounded,
                ),
                GlassNavDestination(
                  label: 'Shift',
                  icon: Icons.fingerprint_outlined,
                  selectedIcon: Icons.fingerprint_rounded,
                ),
                GlassNavDestination(
                  label: 'Leave',
                  icon: Icons.event_available_outlined,
                  selectedIcon: Icons.event_available_rounded,
                  badgeCount: 3,
                ),
                GlassNavDestination(
                  label: 'Tasks',
                  icon: Icons.task_alt_outlined,
                  selectedIcon: Icons.task_alt_rounded,
                ),
                GlassNavDestination(
                  label: 'Profile',
                  icon: Icons.person_outline_rounded,
                  selectedIcon: Icons.person_rounded,
                ),
              ],
            ),
          ),
        ),
      ),
    );

    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Shift'), findsOneWidget);
    expect(find.text('Leave'), findsOneWidget);
    expect(find.text('3'), findsOneWidget);

    await tester.tap(find.text('Leave'));
    await tester.pumpAndSettle();
    expect(selected, 2);

    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    expect(selected, 4);
  });

  testWidgets(
      'SlideToPunchControl blocks accidental single tap punch-out and completes after 1600ms hold',
      (WidgetTester tester) async {
    int punchOutCalls = 0;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(24),
            child: SlideToPunchControl(
              isClockedIn: true,
              isSubmitting: false,
              onPunchIn: () {},
              onPunchOut: () => punchOutCalls += 1,
            ),
          ),
        ),
      ),
    );

    expect(find.text('Hold 1.6s to Punch Out safely'), findsOneWidget);

    // Quick accidental tap must NOT punch out
    await tester.tap(find.text('Hold 1.6s to Punch Out safely'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(punchOutCalls, 0);

    // Press and hold past 1600ms triggers check-out
    final center = tester.getCenter(find.text('Hold 1.6s to Punch Out safely'));
    final gesture = await tester.startGesture(center);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1700));
    await gesture.up();
    await tester.pump(const Duration(milliseconds: 100));
    expect(punchOutCalls, 1);
  });

  testWidgets(
      'NotificationsScreen displays unread count, sound toggle, and categories cleanly',
      (WidgetTester tester) async {
    const initial = NotificationsState(
      unreadCount: 1,
      soundMuted: false,
      vibrationEnabled: true,
      items: <AppNotificationItem>[
        AppNotificationItem(
          id: 'n-1',
          title: 'Leave Approved',
          message: 'Your casual leave was approved by Tarun Goswami.',
          category: 'leave',
          priority: 'high',
          read: false,
        ),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          notificationsControllerProvider.overrideWith(
            () => _StubNotificationsController(initial),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const NotificationsScreen(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('1 unread'), findsOneWidget);
    expect(find.text('Sound on'), findsOneWidget);
    expect(find.text('Leave Approved'), findsOneWidget);
    expect(find.byIcon(Icons.volume_up_rounded), findsOneWidget);

    await tester.tap(find.byIcon(Icons.volume_up_rounded));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Sound muted'), findsOneWidget);
    expect(find.byIcon(Icons.volume_off_rounded), findsOneWidget);
  });

  test('sanitizeNotificationFeed strips noisy telemetry, duplicates and sticky dismissed items', () {
    final now = DateTime.now();
    final raw = <AppNotificationItem>[
      AppNotificationItem(
        id: 'telemetry-1',
        title: 'GPS Restored',
        message: 'Location active inside campus.',
        category: 'gps',
        priority: 'normal',
        read: false,
        eventType: 'GPS_RESTORED',
        createdAt: now,
      ),
      AppNotificationItem(
        id: 'test-push-1',
        title: 'Edufyi HR Push Test',
        message: 'Real-time device push notifications are working perfectly.',
        category: 'system',
        priority: 'high',
        read: false,
        eventType: 'TEST_PUSH',
        createdAt: now,
      ),
      AppNotificationItem(
        id: 'cutoff-1',
        title: 'Auto Punch-Out Completed',
        message: 'Closed at cutoff.',
        category: 'attendance',
        priority: 'urgent',
        read: false,
        eventType: 'AUTO_PUNCH_OUT_COMPLETED',
        reasonCode: 'SYSTEM_DAILY_CUTOFF',
        createdAt: now,
      ),
      AppNotificationItem(
        id: 'generic-1',
        title: 'Notification',
        message: 'Placeholder message',
        category: 'system',
        priority: 'normal',
        read: false,
        createdAt: now,
      ),
      AppNotificationItem(
        id: 'dismissed-1',
        title: 'Old Dismissed',
        message: 'Already deleted by user.',
        category: 'leave',
        priority: 'normal',
        read: false,
        createdAt: now,
      ),
      AppNotificationItem(
        id: 'dup-1',
        title: 'Leave Approved',
        message: 'Casual leave approved.',
        category: 'leave',
        priority: 'high',
        read: false,
        eventType: 'LEAVE_APPROVED',
        createdAt: now,
      ),
      AppNotificationItem(
        id: 'dup-2',
        title: 'Leave Approved',
        message: 'Casual leave approved.',
        category: 'leave',
        priority: 'high',
        read: false,
        eventType: 'LEAVE_APPROVED',
        createdAt: now,
      ),
    ];

    final clean = sanitizeNotificationFeed(
      rawItems: raw,
      dismissedIds: const <String>{'dismissed-1'},
      stickyReadIds: const <String>{'dup-1'},
    );

    expect(clean.length, 1);
    expect(clean.first.id, 'dup-1');
    expect(clean.first.read, isTrue);
  });

  test('canonicalPortalForUser matches website single-portal RBAC resolution', () {
    const admin = EmployeeUser(
      id: '1',
      employeeId: 'EDU-ADM-001',
      name: 'Admin',
      displayName: 'Admin',
      email: 'admin@edufyitech.in',
      role: 'admin',
      department: 'Leadership',
      designation: 'Administrator',
      campus: 'HQ',
      status: 'active',
      mustChangePassword: false,
      permissions: <String>['*'],
    );
    const hr = EmployeeUser(
      id: '2',
      employeeId: 'EDU-HR-001',
      name: 'HR',
      displayName: 'HR',
      email: 'hr@edufyitech.in',
      role: 'hr',
      department: 'HR',
      designation: 'HR Manager',
      campus: 'HQ',
      status: 'active',
      mustChangePassword: false,
      permissions: <String>['hr.dashboard.read'],
    );
    const manager = EmployeeUser(
      id: '3',
      employeeId: 'ETS21169',
      name: 'Manager',
      displayName: 'Manager',
      email: 'mgr@edufyitech.in',
      role: 'manager',
      department: 'Sales',
      designation: 'Sales Manager',
      campus: 'HQ',
      status: 'active',
      mustChangePassword: false,
      permissions: <String>['leave.team.approve'],
      isManagerFlag: true,
    );
    const employee = EmployeeUser(
      id: '4',
      employeeId: 'ETS113828',
      name: 'Naitik',
      displayName: 'Naitik',
      email: 'naitik@edufyitech.in',
      role: 'intern',
      department: 'IT',
      designation: 'SDE Intern',
      campus: 'HQ',
      status: 'active',
      mustChangePassword: false,
      permissions: <String>[],
    );

    expect(canonicalPortalForUser(admin), PortalMode.admin);
    expect(canonicalPortalForUser(hr), PortalMode.hr);
    expect(canonicalPortalForUser(manager), PortalMode.manager);
    expect(canonicalPortalForUser(employee), PortalMode.ess);
  });

  testWidgets('StitchPortalAppBar renders bell badge without role-switcher dropdown', (
    WidgetTester tester,
  ) async {
    const cleanNotifs = NotificationsState(unreadCount: 2);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authControllerProvider.overrideWith(() => _FakeAuthController(null)),
          notificationsControllerProvider.overrideWith(
            () => _StubNotificationsController(cleanNotifs),
          ),
          homeControllerProvider.overrideWith(_FakeHomeController.new),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const Scaffold(
            appBar: StitchPortalAppBar(subtitle: 'Team Hub'),
            body: SizedBox.shrink(),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.byType(PopupMenuButton<PortalMode>), findsNothing);
    expect(find.byIcon(Icons.notifications_none_rounded), findsOneWidget);
  });

  test('DeviceInfoEntity formats iOS OS version and default name properly', () {
    final iosEmpty = DeviceInfoEntity(
      companionDeviceId: 'dev-ios-1',
      platform: 'iOS',
      manufacturer: '',
      brand: '',
      model: '',
      device: 'iPhone',
      hardware: 'iPhone16,2',
      osVersion: '18.2',
      sdkInt: null,
      packageName: 'com.edufyi.hrGpsCompanion',
      appVersion: '2.0.0',
      buildNumber: '2',
      isPhysicalDevice: true,
      loadedAt: DateTime(2026, 12, 22),
    );

    expect(iosEmpty.osVersionLabel, 'iOS 18.2');
    expect(iosEmpty.androidVersionLabel, 'iOS 18.2');
    expect(iosEmpty.displayDeviceName, 'Apple iPhone');

    final iosFull = DeviceInfoEntity(
      companionDeviceId: 'dev-ios-2',
      platform: 'iOS',
      manufacturer: 'Apple',
      brand: 'Apple',
      model: 'iPhone16,2',
      device: 'iPhone',
      hardware: 'iPhone16,2',
      osVersion: '18.2',
      sdkInt: null,
      packageName: 'com.edufyi.hrGpsCompanion',
      appVersion: '2.0.0',
      buildNumber: '2',
      isPhysicalDevice: true,
      loadedAt: DateTime(2026, 12, 22),
    );

    expect(iosFull.displayDeviceName, 'Apple iPhone16,2');
  });

  testWidgets(
      'NotificationsScreen displays OS notification permission banner when disabled and enables cleanly',
      (WidgetTester tester) async {
    const disabledState = NotificationsState(
      unreadCount: 0,
      osNotificationsEnabled: false,
      items: <AppNotificationItem>[],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          notificationsControllerProvider.overrideWith(
            () => _StubNotificationsController(disabledState),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const NotificationsScreen(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Enable'), findsOneWidget);
    await tester.tap(find.text('Enable'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Enable'), findsNothing);
  });
}
