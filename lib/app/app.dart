import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/config/app_config.dart';
import '../core/services/sse_event_service.dart';
import '../features/authentication/domain/auth_state.dart';
import '../features/authentication/presentation/auth_controller.dart';
import '../features/location/presentation/location_controller.dart';
import '../features/notifications/presentation/notifications_controller.dart';
import '../features/sync/presentation/sync_controller.dart';
import '../features/tracking/presentation/background_tracking_controller.dart';
import 'router.dart';
import 'theme/app_theme.dart';
import 'theme/theme_controller.dart';

class EdufyiHrOneApp extends ConsumerStatefulWidget {
  const EdufyiHrOneApp({super.key});

  @override
  ConsumerState<EdufyiHrOneApp> createState() => _EdufyiHrOneAppState();
}

class _EdufyiHrOneAppState extends ConsumerState<EdufyiHrOneApp>
    with WidgetsBindingObserver {
  Timer? _foregroundNotifTimer;
  bool _servicesStarted = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    _foregroundNotifTimer?.cancel();
    _foregroundNotifTimer = null;
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _syncNotificationServices({required bool authenticated}) {
    final sse = ref.read(realtimeSyncServiceProvider);
    if (authenticated) {
      if (!_servicesStarted) {
        _servicesStarted = true;
        sse.start();
      }
      _foregroundNotifTimer ??= Timer.periodic(
        const Duration(seconds: 45),
        (_) {
          if (!mounted || !ref.read(authControllerProvider).isAuthenticated) {
            return;
          }
          unawaited(
            ref
                .read(notificationsControllerProvider.notifier)
                .refresh(fromLivePush: true),
          );
        },
      );
      unawaited(
        ref
            .read(notificationsControllerProvider.notifier)
            .ensureOsPermissionAndSync(),
      );
    } else {
      _servicesStarted = false;
      sse.stop();
      _foregroundNotifTimer?.cancel();
      _foregroundNotifTimer = null;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      ref.read(authControllerProvider.notifier).verifySessionOnResume();
      ref.read(locationControllerProvider.notifier).refreshEnvironmentStatus();
      ref
          .read(backgroundTrackingControllerProvider.notifier)
          .reconcileWithBackendAndDevice();
      ref.read(syncControllerProvider.notifier).refreshQueueState();
      if (ref.read(authControllerProvider).isAuthenticated) {
        final notifNotifier =
            ref.read(notificationsControllerProvider.notifier);
        unawaited(notifNotifier.recheckOsPermission());
        unawaited(notifNotifier.refresh(fromLivePush: true));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(appRouterProvider);
    final themeMode = ref.watch(themeModeProvider);

    ref.listen<AuthState>(
      authControllerProvider,
      (AuthState? prev, AuthState next) {
        if (prev?.isAuthenticated != next.isAuthenticated) {
          _syncNotificationServices(authenticated: next.isAuthenticated);
        }
      },
    );

    if (ref.read(authControllerProvider).isAuthenticated && !_servicesStarted) {
      Future<void>.microtask(() {
        if (mounted && ref.read(authControllerProvider).isAuthenticated) {
          _syncNotificationServices(authenticated: true);
        }
      });
    }

    return MaterialApp.router(
      title: AppConfig.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: themeMode,
      routerConfig: router,
    );
  }
}
