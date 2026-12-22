class ApiConstants {
  const ApiConstants._();

  // Authentication & Access
  static const String login = '/auth/login';
  static const String me = '/auth/me';
  static const String logout = '/auth/logout';
  static const String changePassword = '/auth/change-password';
  static const String requestPasswordReset = '/auth/request-password-reset';
  static const String resetPassword = '/auth/reset-password';
  static const String mobileAuthRefresh = '/mobile/auth/refresh';
  static const String health = '/health';
  static const String eventsSse = '/events';

  // Mobile Isolated Endpoints
  static const String mobileDashboard = '/mobile/dashboard';
  static const String mobileDocumentsCatalog = '/mobile/documents/catalog';
  static const String mobilePushRegister = '/mobile/push/register';
  static const String mobilePushUnregister = '/mobile/push/unregister';
  static const String mobileRegularisations = '/mobile/attendance/regularisations';
  static String mobileRegularisationReview(String id) =>
      '/mobile/attendance/regularisations/$id/review';

  // Employees, Organization Masters & Hierarchy
  static const String employees = '/employees';
  static const String employeeMeOnboarding = '/employees/me/onboarding';
  static const String employeeMeRequestRevision =
      '/employees/me/request-revision';
  static const String employeeMeAvatar = '/employees/me/avatar';
  static const String employeeMeDob = '/employees/me/dob';
  static String employeeById(String id) => '/employees/$id';
  static String employeeDocUpload(String id, String docKey) =>
      '/employees/$id/documents/$docKey/upload';
  static String employeeDocApprove(String id, String docKey) =>
      '/employees/$id/documents/$docKey/approve';
  static String employeeDocReject(String id, String docKey) =>
      '/employees/$id/documents/$docKey/reject';
  static String employeeOnboardingApprove(String id) =>
      '/employees/$id/onboarding/approve';
  static String employeeOnboardingReject(String id) =>
      '/employees/$id/onboarding/reject';
  static const String hierarchyDirectory = '/hierarchy/directory';
  static const String hierarchy = '/hierarchy';
  static String hierarchyChain(String id) => '/hierarchy/chain/$id';
  static const String orgMasters = '/org/masters';
  static const String orgRoles = '/org/roles';
  static const String orgPermissionsMatrix = '/org/permissions/matrix';
  static String orgRolePermissions(String roleKey) =>
      '/org/roles/$roleKey/permissions';
  static const String auditLogs = '/audit-logs';

  // Attendance
  static const String attendance = '/attendance';
  static const String attendanceSummary = '/attendance/summary';
  static const String attendanceToday = '/attendance/today';
  static const String attendanceSelf = '/attendance/self';
  static const String attendanceConfig = '/attendance/config';
  static const String attendanceVerify = '/attendance/verify';
  static const String attendanceCheckIn = '/attendance/check-in';
  static const String attendanceCheckOut = '/attendance/check-out';
  static const String attendanceBreakStart = '/attendance/break/start';
  static const String attendanceBreakEnd = '/attendance/break/end';
  static const String attendancePresence = '/attendance/presence';
  static const String attendanceShifts = '/attendance/shifts';
  static const String attendanceMonthlySummary = '/attendance/monthly-summary';

  // GPS Companion Integration
  static const String gpsDeviceRegister = '/gps/devices/register';
  static const String gpsDeviceSession = '/gps/devices/session';
  static const String gpsDevices = '/gps/devices';
  static const String gpsDeviceLogout = '/gps/devices/logout';
  static String gpsDeviceRevoke(String deviceId) =>
      '/gps/devices/$deviceId/revoke';
  static const String gpsTrackingAuthorization = '/gps/tracking/authorization';
  static const String gpsSessionStart = '/gps/sessions/start';
  static const String gpsSessionStatus = '/gps/sessions/status';
  static const String gpsSessionStop = '/gps/sessions/stop';
  static const String gpsEventsBatch = '/gps/events/batch';
  static const String gpsEvents = '/gps/events';
  static const String gpsDashboardStatus = '/gps/dashboard/status';
  static const String gpsAdminOverview = '/gps/admin/overview';

  // Leave Management
  static const String leaveSelf = '/leave/self';
  static const String leaveBalances = '/leave/balances';
  static const String leaveEvaluate = '/leave/evaluate';
  static const String leaveRequests = '/leave/requests';
  static String leaveRequestById(String id) => '/leave/requests/$id';
  static String leaveRequestComments(String id) =>
      '/leave/requests/$id/comments';
  static String leaveRequestCancel(String id) => '/leave/requests/$id/cancel';
  static String leaveRequestAmend(String id) => '/leave/requests/$id/amend';
  static const String leaveTeam = '/leave/team';
  static const String leaveTeamCalendar = '/leave/team/calendar';
  static String leaveTeamApprove(String id) => '/leave/team/$id/approve';
  static String leaveTeamReject(String id) => '/leave/team/$id/reject';
  static const String leaveHrRequests = '/leave/hr/requests';
  static String leaveHrApprove(String id) => '/leave/hr/$id/approve';
  static String leaveHrReject(String id) => '/leave/hr/$id/reject';
  static String leaveAdminApprove(String id) => '/leave/admin/$id/approve';
  static String leaveAdminReject(String id) => '/leave/admin/$id/reject';

  // Payroll
  static const String payroll = '/payroll';
  static const String payrollSettings = '/payroll/settings';
  static String payrollById(String id) => '/payroll/$id';
  static String payrollHtml(String id) => '/payroll/$id/html';

  // Work Reports
  static const String workReportsMyDaily = '/work-reports/daily/me';
  static const String workReportsDraft = '/work-reports/daily/draft';
  static const String workReportsSubmit = '/work-reports/daily/submit';
  static const String workReportsWeekly = '/work-reports/weekly/summary';
  static const String workReportsMonthly = '/work-reports/monthly/summary';
  static const String workReportsTargets = '/work-reports/targets';
  static const String workReportsDepartment = '/work-reports/department';
  static const String workReportsTeamSubmissions =
      '/work-reports/manager/team-submissions';
  static const String workReportsOrgDashboard =
      '/work-reports/organization/dashboard';
  static String workReportById(String id) => '/work-reports/daily/$id';

  // Tasks & Work Management
  static const String tasks = '/tasks';
  static const String tasksMyTasks = '/tasks/my-tasks';
  static const String tasksDepartment = '/tasks/department';
  static const String tasksAnalytics = '/tasks/analytics';
  static const String tasksHierarchyContext = '/tasks/hierarchy-context';
  static const String tasksTargets = '/tasks/targets';
  static const String tasksKpis = '/tasks/kpis';
  static String taskById(String id) => '/tasks/$id';
  static String taskAccept(String id) => '/tasks/$id/accept';
  static String taskStatus(String id) => '/tasks/$id/status';
  static String taskProgress(String id) => '/tasks/$id/progress';
  static String taskSubtask(String id, String subId) =>
      '/tasks/$id/subtasks/$subId';
  static String taskComments(String id) => '/tasks/$id/comments';
  static String taskAttachments(String id) => '/tasks/$id/attachments';
  static String taskSubmitReview(String id) => '/tasks/$id/submit-review';
  static String taskApprove(String id) => '/tasks/$id/approve';
  static String taskRevision(String id) => '/tasks/$id/revision';
  static String taskExtensions(String id) => '/tasks/$id/extensions';
  static String taskExtensionDecision(String id, String extId) =>
      '/tasks/$id/extensions/$extId/decision';

  // Calendar, Holidays, Meetings & Comp-Off
  static const String calendarEvents = '/calendar/events';
  static const String calendarHolidays = '/calendar/holidays';
  static const String calendarWidgets = '/calendar/widgets';
  static const String calendarUpcoming = '/calendar/upcoming';
  static const String calendarWorkingDays = '/calendar/working-days';
  static const String calendarPreferences = '/calendar/preferences';
  static const String calendarMeetings = '/calendar/meetings';
  static const String calendarMeetingsDashboard =
      '/calendar/meetings/dashboard';
  static String calendarEventById(String id) => '/calendar/events/$id';
  static String calendarEventRespond(String id) => '/calendar/events/$id/respond';
  static const String compoffBalance = '/calendar/compoff/balance';
  static const String compoffLedger = '/calendar/compoff/ledger';
  static const String compoffCheckEligibility =
      '/calendar/compoff/check-eligibility';
  static const String compoffApply = '/calendar/compoff/apply';
  static const String compoffApplications = '/calendar/compoff/applications';
  static String compoffCancel(String id) =>
      '/calendar/compoff/applications/$id/cancel';
  static String compoffReview(String id) =>
      '/calendar/compoff/applications/$id/review';

  // Notifications & Workspace
  static const String notifications = '/notifications';
  static const String notificationsStream = '/notifications/stream';
  static String notificationRead(String id) => '/notifications/$id/read';
  static const String notificationsReadAll = '/notifications/read-all';
  static const String notificationsClearAll = '/notifications/clear-all';
  static String notificationDelete(String id) => '/notifications/$id';
  static const String notificationsPreferences = '/notifications/preferences';
  static const String workspaceAnnouncements = '/workspace/announcements';
  static String workspaceAnnouncementById(String id) =>
      '/workspace/announcements/$id';
  static const String workspaceDocuments = '/workspace/documents';
  static const String workspaceTickets = '/workspace/tickets';
  static String workspaceTicketById(String id) => '/workspace/tickets/$id';
  static const String workspaceExpenses = '/workspace/expenses';
  static String workspaceExpenseById(String id) => '/workspace/expenses/$id';
  static const String workspaceCourses = '/workspace/courses';
  static const String workspaceEnrollments = '/workspace/enrollments';
  static const String workspaceRequisitions = '/workspace/requisitions';
  static const String workspaceDepartments = '/workspace/departments';
  static const String workspaceTeams = '/workspace/teams';
}
