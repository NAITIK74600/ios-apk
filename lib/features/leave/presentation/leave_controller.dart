import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/services/sse_event_service.dart';
import '../../authentication/presentation/auth_controller.dart';
import '../data/leave_repository.dart';
import '../domain/leave_models.dart';

class LeaveController extends AsyncNotifier<LeavePageSnapshot> {
  StreamSubscription<String>? _sseSub;

  LeaveRepository get _repo => ref.read(leaveRepositoryProvider);

  @override
  Future<LeavePageSnapshot> build() async {
    _sseSub?.cancel();
    _sseSub = ref.read(realtimeSyncServiceProvider).events.listen((_) {
      unawaited(refresh());
    });
    ref.onDispose(() {
      _sseSub?.cancel();
    });
    return _fetch();
  }

  Future<LeavePageSnapshot> _fetch() async {
    final user = ref.read(authControllerProvider).user;
    final canTeam = user?.canApproveTeamLeave == true;
    final canHr = user?.canViewHrLeaves == true;

    final balancesFuture = _repo.getMyBalances();
    final selfFuture = _repo.getMyRequests();
    final teamFuture = canTeam
        ? _repo.getTeamRequests()
        : Future<List<LeaveRequestItem>>.value(const <LeaveRequestItem>[]);
    final hrFuture = canHr
        ? _repo.getHrRequests()
        : Future<List<LeaveRequestItem>>.value(const <LeaveRequestItem>[]);

    final results = await Future.wait<dynamic>(<Future<dynamic>>[
      balancesFuture,
      selfFuture,
      teamFuture,
      hrFuture,
    ]);

    return LeavePageSnapshot(
      balances: results[0] as List<LeaveBalanceItem>,
      myRequests: results[1] as List<LeaveRequestItem>,
      teamRequests: results[2] as List<LeaveRequestItem>,
      hrRequests: results[3] as List<LeaveRequestItem>,
    );
  }

  Future<void> refresh() async {
    try {
      final snap = await _fetch();
      state = AsyncData<LeavePageSnapshot>(snap);
    } catch (e, st) {
      if (!state.hasValue) {
        state = AsyncError<LeavePageSnapshot>(e, st);
      }
    }
  }

  Future<LeaveEvaluationResult> evaluate({
    required String leaveType,
    required String startDate,
    String? endDate,
    bool isHalfDay = false,
    String? halfDayPeriod,
  }) {
    return _repo.evaluateLeave(
      leaveType: leaveType,
      startDate: startDate,
      endDate: endDate,
      isHalfDay: isHalfDay,
      halfDayPeriod: halfDayPeriod,
    );
  }

  Future<void> apply({
    required String leaveType,
    required String startDate,
    String? endDate,
    bool isHalfDay = false,
    String? halfDayPeriod,
    required String reason,
  }) async {
    await _repo.submitLeave(
      leaveType: leaveType,
      startDate: startDate,
      endDate: endDate,
      isHalfDay: isHalfDay,
      halfDayPeriod: halfDayPeriod,
      reason: reason,
    );
    await refresh();
  }

  Future<void> cancel(String id) async {
    await _repo.cancelRequest(id);
    await refresh();
  }

  Future<void> delete(String id) async {
    await _repo.deleteRequest(id);
    await refresh();
  }

  Future<void> comment(String id, String body, {String scope = 'self'}) async {
    await _repo.addComment(id: id, body: body, scope: scope);
    await refresh();
  }

  Future<void> decide({
    required LeaveRequestItem req,
    required bool approve,
    String? reason,
  }) async {
    final user = ref.read(authControllerProvider).user;
    await _repo.decideLeave(
      id: req.id,
      status: req.status,
      approve: approve,
      isHrUser: user?.canViewHrLeaves == true,
      isAdminUser: user?.isWildcardAdmin == true,
      reason: reason,
    );
    await refresh();
  }
}

final leaveControllerProvider =
    AsyncNotifierProvider<LeaveController, LeavePageSnapshot>(
  LeaveController.new,
);
