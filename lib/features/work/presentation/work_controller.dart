import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/services/sse_event_service.dart';
import '../../authentication/presentation/auth_controller.dart';
import '../data/work_repository.dart';
import '../domain/work_models.dart';

class WorkController extends AsyncNotifier<WorkHubSnapshot> {
  StreamSubscription<String>? _sseSub;

  @override
  Future<WorkHubSnapshot> build() async {
    _sseSub?.cancel();
    _sseSub = ref.read(realtimeSyncServiceProvider).events.listen((_) {
      unawaited(refresh());
    });
    ref.onDispose(() {
      _sseSub?.cancel();
    });

    final user = ref.watch(authControllerProvider).user;
    return ref
        .read(workRepositoryProvider)
        .loadHub(includeTeam: user?.isLeadershipOrHrOrManager == true);
  }

  Future<void> refresh() async {
    final user = ref.read(authControllerProvider).user;
    try {
      final snap = await ref
          .read(workRepositoryProvider)
          .loadHub(includeTeam: user?.isLeadershipOrHrOrManager == true);
      state = AsyncData<WorkHubSnapshot>(snap);
    } catch (e, st) {
      if (!state.hasValue) {
        state = AsyncError<WorkHubSnapshot>(e, st);
      }
    }
  }
}

final workControllerProvider =
    AsyncNotifierProvider<WorkController, WorkHubSnapshot>(WorkController.new);

final taskDetailProvider =
    FutureProvider.family<WorkTaskDetail, String>((Ref ref, String id) {
  return ref.read(workRepositoryProvider).getTaskDetail(id);
});

final workAnalyticsProvider =
    FutureProvider<WorkAnalyticsSnapshot>((Ref ref) async {
  return ref.read(workRepositoryProvider).getAnalytics();
});

final taskHierarchyContextProvider =
    FutureProvider<TaskHierarchyContextData>((Ref ref) async {
  return ref.read(workRepositoryProvider).getHierarchyContext();
});
