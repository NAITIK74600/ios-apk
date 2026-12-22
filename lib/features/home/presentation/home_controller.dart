import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/services/sse_event_service.dart';
import '../../authentication/presentation/auth_controller.dart';
import '../data/home_repository.dart';
import '../domain/home_snapshot.dart';

class HomeController extends AsyncNotifier<HomeSnapshot> {
  StreamSubscription<String>? _sseSub;

  @override
  Future<HomeSnapshot> build() async {
    _sseSub?.cancel();
    _sseSub = ref.read(realtimeSyncServiceProvider).events.listen((_) {
      unawaited(refresh());
    });
    ref.onDispose(() {
      _sseSub?.cancel();
    });

    final user = ref.watch(authControllerProvider).user;
    return ref
        .read(homeRepositoryProvider)
        .fetchHomeSnapshot(canApproveTeam: user?.canApproveTeamLeave == true);
  }

  Future<void> refresh() async {
    final user = ref.read(authControllerProvider).user;
    try {
      final snap = await ref
          .read(homeRepositoryProvider)
          .fetchHomeSnapshot(canApproveTeam: user?.canApproveTeamLeave == true);
      state = AsyncData<HomeSnapshot>(snap);
    } catch (e, st) {
      if (!state.hasValue) {
        state = AsyncError<HomeSnapshot>(e, st);
      }
    }
  }
}

final homeControllerProvider =
    AsyncNotifierProvider<HomeController, HomeSnapshot>(HomeController.new);
