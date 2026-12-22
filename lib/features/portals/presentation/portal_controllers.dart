import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/services/sse_event_service.dart';
import '../data/portal_repository.dart';
import '../domain/portal_models.dart';

class ManagerTeamController extends AsyncNotifier<ManagerTeamSnapshot> {
  StreamSubscription<String>? _sseSub;

  @override
  Future<ManagerTeamSnapshot> build() async {
    _sseSub?.cancel();
    _sseSub = ref.read(realtimeSyncServiceProvider).events.listen((_) {
      unawaited(refresh());
    });
    ref.onDispose(() => _sseSub?.cancel());
    return ref.read(portalRepositoryProvider).fetchManagerTeamSnapshot();
  }

  Future<void> refresh() async {
    try {
      final next =
          await ref.read(portalRepositoryProvider).fetchManagerTeamSnapshot();
      state = AsyncData<ManagerTeamSnapshot>(next);
    } catch (e, st) {
      if (!state.hasValue) state = AsyncError<ManagerTeamSnapshot>(e, st);
    }
  }
}

final managerTeamControllerProvider =
    AsyncNotifierProvider<ManagerTeamController, ManagerTeamSnapshot>(
  ManagerTeamController.new,
);

class HrOperationsController extends AsyncNotifier<HrOperationsSnapshot> {
  StreamSubscription<String>? _sseSub;

  @override
  Future<HrOperationsSnapshot> build() async {
    _sseSub?.cancel();
    _sseSub = ref.read(realtimeSyncServiceProvider).events.listen((_) {
      unawaited(refresh());
    });
    ref.onDispose(() => _sseSub?.cancel());
    return ref.read(portalRepositoryProvider).fetchHrOperationsSnapshot();
  }

  Future<void> refresh() async {
    try {
      final next =
          await ref.read(portalRepositoryProvider).fetchHrOperationsSnapshot();
      state = AsyncData<HrOperationsSnapshot>(next);
    } catch (e, st) {
      if (!state.hasValue) state = AsyncError<HrOperationsSnapshot>(e, st);
    }
  }
}

final hrOperationsControllerProvider =
    AsyncNotifierProvider<HrOperationsController, HrOperationsSnapshot>(
  HrOperationsController.new,
);

class AdminRbacController extends AsyncNotifier<AdminRbacSnapshot> {
  StreamSubscription<String>? _sseSub;

  @override
  Future<AdminRbacSnapshot> build() async {
    _sseSub?.cancel();
    _sseSub = ref.read(realtimeSyncServiceProvider).events.listen((_) {
      unawaited(refresh());
    });
    ref.onDispose(() => _sseSub?.cancel());
    return ref.read(portalRepositoryProvider).fetchAdminRbacSnapshot();
  }

  Future<void> refresh() async {
    try {
      final next =
          await ref.read(portalRepositoryProvider).fetchAdminRbacSnapshot();
      state = AsyncData<AdminRbacSnapshot>(next);
    } catch (e, st) {
      if (!state.hasValue) state = AsyncError<AdminRbacSnapshot>(e, st);
    }
  }
}

final adminRbacControllerProvider =
    AsyncNotifierProvider<AdminRbacController, AdminRbacSnapshot>(
  AdminRbacController.new,
);
