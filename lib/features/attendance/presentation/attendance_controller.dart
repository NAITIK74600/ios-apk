import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/services/platform_bridge_service.dart';
import '../../../core/services/sse_event_service.dart';
import '../../../shared/models/attendance_summary.dart';
import '../../authentication/presentation/auth_controller.dart';
import '../../location/presentation/location_controller.dart';
import '../../tracking/presentation/background_tracking_controller.dart';
import '../data/attendance_repository.dart';
import '../domain/attendance_models.dart';

class AttendanceController extends AsyncNotifier<AttendancePageSnapshot> {
  StreamSubscription<String>? _sseSub;

  AttendanceRepository get _repo => ref.read(attendanceRepositoryProvider);

  String _currentMonthKey() {
    final now = DateTime.now();
    return '${now.year}-${now.month.toString().padLeft(2, '0')}';
  }

  @override
  Future<AttendancePageSnapshot> build() async {
    _sseSub?.cancel();
    _sseSub = ref.read(realtimeSyncServiceProvider).events.listen((_) {
      unawaited(refresh());
    });
    ref.onDispose(() {
      _sseSub?.cancel();
    });
    return _loadSnapshot(month: _currentMonthKey(), refreshVerify: true);
  }

  Future<AttendancePageSnapshot> _loadSnapshot({
    required String month,
    bool refreshVerify = true,
  }) async {
    final user = ref.read(authControllerProvider).user;
    final canTeam = user?.canViewTeamAttendance == true;

    final locState = ref.read(locationControllerProvider);
    final reading = locState.currentReading ?? locState.lastVerifiedReading;
    final wifi = await ref.read(platformBridgeProvider).getWifiInfo();

    final todayFuture = _repo.getToday();
    final cfgFuture = _repo.getConfig().catchError(
          (_) => (
            locations: const <OfficeGeofenceLocation>[],
            clientIp: null,
          ),
        );
    final historyFuture =
        _repo.getSelfHistory(month: month).catchError((_) => const <AttendanceSummary>[]);
    final shiftsFuture =
        _repo.getShifts().catchError((_) => const <ShiftDefinition>[]);
    final geoFuture = _repo.getGeofenceDashboardStatus();
    final regFuture = _repo.listRegularisations(scope: 'self');

    final today = await todayFuture;
    final cfg = await cfgFuture;
    final history = await historyFuture;
    final shifts = await shiftsFuture;
    final geoSummary = await geoFuture;
    final reg = await regFuture;

    AttendanceVerificationResult? verification;
    if (refreshVerify) {
      try {
        verification = await _repo.verify(
          latitude: reading?.latitude,
          longitude: reading?.longitude,
          accuracy: reading?.accuracyMeters,
          wifiSsid: wifi.ssid,
          bssid: wifi.bssid,
        );
      } catch (_) {}
    }

    var teamSummary = const <TeamAttendanceEmployeeSummary>[];
    var teamRegs = const <AttendanceRegularisationItem>[];
    var workforceGps = const <WorkforceGpsMember>[];
    if (canTeam) {
      final teamResults = await Future.wait<dynamic>(<Future<dynamic>>[
        _repo.getTeamMonthlySummary(month),
        _repo.listRegularisations(scope: 'team'),
        _repo.getWorkforceGpsOverview(),
      ]);
      teamSummary = teamResults[0] as List<TeamAttendanceEmployeeSummary>;
      final tr = teamResults[1]
          as ({List<AttendanceRegularisationItem> items, bool supported});
      teamRegs = tr.items;
      workforceGps = teamResults[2] as List<WorkforceGpsMember>;
    }

    return AttendancePageSnapshot(
      today: today,
      verification: verification,
      geofenceSummary: geoSummary,
      locations: cfg.locations,
      history: history,
      shifts: shifts,
      regularisations: reg.items,
      teamRegularisations: teamRegs,
      teamSummary: teamSummary,
      workforceGps: workforceGps,
      clientIp: verification?.clientIp ?? cfg.clientIp,
      wifiSsid: wifi.ssid,
      wifiBssid: wifi.bssid,
      selectedMonth: month,
      isRegularisationSupported: reg.supported,
    );
  }

  Future<void> refresh({String? month}) async {
    final cur = state.valueOrNull;
    final targetMonth = month ?? cur?.selectedMonth ?? _currentMonthKey();
    try {
      final fresh = await _loadSnapshot(month: targetMonth);
      state = AsyncData<AttendancePageSnapshot>(fresh);
    } catch (e, st) {
      if (!state.hasValue) {
        state = AsyncError<AttendancePageSnapshot>(e, st);
      }
    }
  }

  Future<AttendanceVerificationResult> verifyCurrentEnvironment() async {
    await ref.read(locationControllerProvider.notifier).fetchCurrentLocation();
    final locState = ref.read(locationControllerProvider);
    final reading = locState.currentReading ?? locState.lastVerifiedReading;
    final wifi = await ref.read(platformBridgeProvider).getWifiInfo();

    final verification = await _repo.verify(
      latitude: reading?.latitude,
      longitude: reading?.longitude,
      accuracy: reading?.accuracyMeters,
      wifiSsid: wifi.ssid,
      bssid: wifi.bssid,
    );
    final cur = state.valueOrNull ?? const AttendancePageSnapshot();
    state = AsyncData<AttendancePageSnapshot>(
      cur.copyWith(
        verification: verification,
        wifiSsid: wifi.ssid,
        wifiBssid: wifi.bssid,
        clientIp: verification.clientIp ?? cur.clientIp,
      ),
    );
    return verification;
  }

  Future<AttendanceSummary> punchIn() async {
    await ref.read(locationControllerProvider.notifier).fetchCurrentLocation();
    final locState = ref.read(locationControllerProvider);
    final reading = locState.currentReading ?? locState.lastVerifiedReading;
    final wifi = await ref.read(platformBridgeProvider).getWifiInfo();

    final record = await _repo.checkIn(
      latitude: reading?.latitude,
      longitude: reading?.longitude,
      accuracy: reading?.accuracyMeters,
      wifiSsid: wifi.ssid,
      bssid: wifi.bssid,
    );

    final cur = state.valueOrNull ?? const AttendancePageSnapshot();
    state = AsyncData<AttendancePageSnapshot>(cur.copyWith(today: record));

    // Automatically authorize and start Android foreground location service if device is bound & permitted.
    unawaited(
      ref
          .read(backgroundTrackingControllerProvider.notifier)
          .startAuthorizedTracking(),
    );
    unawaited(refresh());
    return record;
  }

  Future<AttendanceSummary> startBreak({String type = 'lunch'}) async {
    final record = await _repo.startBreak(type: type);
    final cur = state.valueOrNull ?? const AttendancePageSnapshot();
    state = AsyncData<AttendancePageSnapshot>(cur.copyWith(today: record));
    return record;
  }

  Future<AttendanceSummary> endBreak() async {
    final record = await _repo.endBreak();
    final cur = state.valueOrNull ?? const AttendancePageSnapshot();
    state = AsyncData<AttendancePageSnapshot>(cur.copyWith(today: record));
    return record;
  }

  Future<AttendanceSummary> punchOut() async {
    final record = await _repo.checkOut();
    final cur = state.valueOrNull ?? const AttendancePageSnapshot();
    state = AsyncData<AttendancePageSnapshot>(cur.copyWith(today: record));

    await ref
        .read(backgroundTrackingControllerProvider.notifier)
        .handlePunchOutStop(
          'Employee punched out from mobile app (${record.checkOut ?? 'completed'}).',
        );
    unawaited(refresh());
    return record;
  }

  Future<void> submitRegularisation({
    required String date,
    required String requestType,
    String? requestedCheckIn,
    String? requestedCheckOut,
    required String reason,
  }) async {
    await _repo.submitRegularisation(
      date: date,
      requestType: requestType,
      requestedCheckIn: requestedCheckIn,
      requestedCheckOut: requestedCheckOut,
      reason: reason,
    );
    await refresh();
  }

  Future<void> reviewRegularisation({
    required String id,
    required String decision,
    String? comment,
  }) async {
    await _repo.reviewRegularisation(
      id: id,
      decision: decision,
      comment: comment,
    );
    await refresh();
  }
}

final attendanceControllerProvider =
    AsyncNotifierProvider<AttendanceController, AttendancePageSnapshot>(
  AttendanceController.new,
);
