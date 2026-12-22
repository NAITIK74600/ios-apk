import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:edufyi_hr_gps_companion/features/attendance/domain/attendance_models.dart';
import 'package:edufyi_hr_gps_companion/features/directory/data/hierarchy_repository.dart';
import 'package:edufyi_hr_gps_companion/features/directory/presentation/directory_screen.dart';
import 'package:edufyi_hr_gps_companion/features/home/domain/home_snapshot.dart';
import 'package:edufyi_hr_gps_companion/features/leave/domain/leave_models.dart';
import 'package:edufyi_hr_gps_companion/features/payroll/domain/payroll_models.dart';
import 'package:edufyi_hr_gps_companion/features/work/domain/work_models.dart';
import 'package:edufyi_hr_gps_companion/shared/models/employee_user.dart';

void main() {
  test('EmployeeUser RBAC helpers resolve ESS vs Manager permissions', () {
    const essUser = EmployeeUser(
      id: '1',
      employeeId: 'ETS1001',
      name: 'Arun',
      displayName: 'Arun',
      email: 'arun@edufyitech.in',
      role: 'employee',
      department: 'Sales',
      designation: 'Associate',
      campus: 'Ignite Campus',
      status: 'active',
      mustChangePassword: false,
      permissions: <String>['dashboard.read', 'leave.self.read'],
    );
    expect(essUser.canApproveTeamLeave, isFalse);
    expect(essUser.canViewTeamAttendance, isFalse);

    const managerUser = EmployeeUser(
      id: '2',
      employeeId: 'ETS1002',
      name: 'Priya',
      displayName: 'Priya',
      email: 'priya@edufyitech.in',
      role: 'manager',
      department: 'Sales',
      designation: 'Sales Manager',
      campus: 'Ignite Campus',
      status: 'active',
      mustChangePassword: false,
      permissions: <String>['leave.team.approve', 'attendance.team.read'],
    );
    expect(managerUser.canApproveTeamLeave, isTrue);
    expect(managerUser.canViewTeamAttendance, isTrue);
  });

  test('HomeSnapshot parses mobile dashboard payload accurately', () {
    final snap = HomeSnapshot.fromDashboardJson(<String, dynamic>{
      'todayStr': '2026-12-05',
      'unreadNotificationsCount': 4,
      'openTasksCount': 3,
      'pendingLeavesCount': 1,
      'leaveBalances': <Map<String, dynamic>>[
        <String, dynamic>{'leaveType': 'casual', 'allowance': 12, 'used': 2, 'reserved': 1},
        <String, dynamic>{'leaveType': 'sick', 'allowance': 12, 'used': 1, 'reserved': 0},
      ],
      'upcomingHolidays': <Map<String, dynamic>>[
        <String, dynamic>{'name': 'Christmas', 'date': '2026-12-25'},
      ],
    });

    expect(snap.totalAvailableLeave, equals(20));
    expect(snap.unreadNotificationsCount, equals(4));
    expect(snap.openTasksCount, equals(3));
    expect(snap.upcomingHolidays.first.name, equals('Christmas'));
  });

  test('PayslipRecord and AttendanceVerificationResult parse JSON safely', () {
    final payslip = PayslipRecord.fromJson(<String, dynamic>{
      '_id': 'pay-1',
      'employeeId': 'ETS1001',
      'employeeName': 'Arun',
      'department': 'Sales',
      'designation': 'Associate',
      'month': '2026-11',
      'status': 'processed',
      'workingDays': 30,
      'paidDays': 29,
      'lopDays': 1,
      'grossEarnings': 50000,
      'totalDeductions': 2000,
      'netPay': 48000,
    });
    expect(payslip.netPay, equals(48000));
    expect(payslip.lopDays, equals(1));

    final verification = AttendanceVerificationResult.fromJson(<String, dynamic>{
      'isEligible': true,
      'isGpsVerified': true,
      'isIpVerified': true,
      'distanceMeters': 18.4,
      'maxAllowedRadius': 50,
      'nearestLocation': 'Ignite Campus',
    });
    expect(verification.isEligible, isTrue);
    expect(verification.nearestLocation, equals('Ignite Campus'));

    final task = WorkTaskItem.fromJson(<String, dynamic>{
      '_id': 't1',
      'taskCode': 'TSK-101',
      'title': 'Finish mobile audit',
      'priority': 'High',
      'status': 'in_progress',
      'progress': 75,
      'dueDate': '2026-12-06',
    });
    expect(task.taskCode, equals('TSK-101'));
    expect(task.progress, equals(75));

    final leave = LeaveRequestItem.fromJson(<String, dynamic>{
      '_id': 'lv-1',
      'leaveType': 'casual',
      'startDate': '2026-12-10',
      'endDate': '2026-12-10',
      'units': 1,
      'reason': 'Family event',
      'status': 'pending_manager',
    });
    expect(leave.isPending, isTrue);
    expect(leave.canCancel, isTrue);

    final orgRoot = OrgTreeNode.fromJson(<String, dynamic>{
      'id': 'emp-1',
      'employeeId': 'EDU-001',
      'name': 'Arjun Mehta',
      'department': 'Executive Leadership',
      'designation': 'Managing Director',
      'role': 'managing_director',
      'status': 'active',
      'directReportCount': 1,
      'totalTeamCount': 2,
      'children': <Map<String, dynamic>>[
        <String, dynamic>{
          'id': 'emp-2',
          'employeeId': 'EDU-002',
          'name': 'Priya Nair',
          'department': 'Technology',
          'designation': 'Engineering Manager',
          'role': 'manager',
          'status': 'active',
          'directReportCount': 1,
          'totalTeamCount': 1,
          'children': <Map<String, dynamic>>[
            <String, dynamic>{
              'id': 'emp-3',
              'employeeId': 'EDU-003',
              'name': 'Rohan Das',
              'department': 'Technology',
              'designation': 'Software Engineer',
              'role': 'employee',
              'status': 'active',
            },
          ],
        },
      ],
    });
    expect(orgRoot.children.length, equals(1));
    expect(orgRoot.children.first.children.first.name, equals('Rohan Das'));
    expect(orgRoot.totalTeamCount, equals(2));
  });

  testWidgets('DirectoryScreen renders Org Chart, Tree Outline, and Teams views',
      (WidgetTester tester) async {
    const childNode = OrgTreeNode(
      id: 'emp-2',
      employeeId: 'EDU-002',
      name: 'Priya Nair',
      department: 'Technology',
      designation: 'Engineering Manager',
      role: 'manager',
      email: 'priya@edufyitech.in',
      status: 'active',
      managerId: 'emp-1',
      managerName: 'Arjun Mehta',
      directReportCount: 0,
      totalTeamCount: 0,
    );
    const rootNode = OrgTreeNode(
      id: 'emp-1',
      employeeId: 'EDU-001',
      name: 'Arjun Mehta',
      department: 'Executive Leadership',
      designation: 'Managing Director',
      role: 'managing_director',
      email: 'arjun@edufyitech.in',
      status: 'active',
      directReportCount: 1,
      totalTeamCount: 1,
      children: <OrgTreeNode>[childNode],
    );
    const snap = OrgHierarchySnapshot(
      roots: <OrgTreeNode>[rootNode],
      allNodes: <OrgTreeNode>[rootNode, childNode],
      departmentStats: <OrgDepartmentStat>[
        OrgDepartmentStat(
          name: 'Executive Leadership',
          employeeCount: 1,
          activeCount: 1,
        ),
        OrgDepartmentStat(
          name: 'Technology',
          employeeCount: 1,
          activeCount: 1,
        ),
      ],
      totalEmployees: 2,
      activeEmployees: 2,
      totalDepartments: 2,
      scoped: false,
      chain: <OrgTreeNode>[rootNode, childNode],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          hierarchySnapshotProvider.overrideWith((_) async => snap),
        ],
        child: const MaterialApp(
          home: DirectoryScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Organization Hierarchy'), findsOneWidget);
    expect(find.text('Arjun Mehta'), findsOneWidget);
    expect(find.text('Priya Nair'), findsOneWidget);

    await tester.tap(find.text('Tree'));
    await tester.pumpAndSettle();
    expect(find.text('1 team'), findsOneWidget);

    await tester.tap(find.text('Teams'));
    await tester.pumpAndSettle();
    expect(find.text('Technology'), findsWidgets);
  });
}
