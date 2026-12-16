import 'dart:async' show unawaited;
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/notifications/push_notification_service.dart';
import 'core/router/app_router.dart';
import 'core/router/app_routes.dart';
import 'core/session/session_provider.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/theme_provider.dart';
import 'core/widgets/trashly_splash_screen.dart';
import 'features/feed/presentation/providers/feed_provider.dart';

bool get _isFlutterTest =>
    !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarDividerColor: Colors.transparent,
    ),
  );
  final prefs = await SharedPreferences.getInstance();

  final container = ProviderContainer(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
    ],
  );

  runApp(
    UncontrolledProviderScope(
      container: container,
      child: const TrashlyApp(enableStartupSplash: true),
    ),
  );
}

/// Root widget for the Trashly Android application.
class TrashlyApp extends ConsumerStatefulWidget {
  const TrashlyApp({
    super.key,
    this.routerOverride,
    this.enableStartupSplash = false,
    this.minSplashDuration = const Duration(milliseconds: 1100),
    this.forceSplashAnimationInTest = false,
  });

  final GoRouter? routerOverride;

  /// When true, renders [TrashlySplashOverlay] immediately on launch while
  /// synchronizing push initialization, session bootstrap, and initial feed
  /// prefetch in the background.
  final bool enableStartupSplash;

  /// Minimum time the splash entrance beat plays before exiting once backend
  /// bootstrap completes. Ignored when reduced motion is enabled.
  final Duration minSplashDuration;

  @visibleForTesting
  final bool forceSplashAnimationInTest;

  @override
  ConsumerState<TrashlyApp> createState() => _TrashlyAppState();
}

class _TrashlyAppState extends ConsumerState<TrashlyApp> {
  bool _launchNotificationsChecked = false;
  bool _startupSyncStarted = false;
  late bool _showSplash;
  bool _isSplashExiting = false;

  @override
  void initState() {
    super.initState();
    _showSplash = widget.enableStartupSplash;
    if (_showSplash) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        unawaited(_runSyncedStartup());
      });
    }
  }

  Future<void> _runSyncedStartup() async {
    if (_startupSyncStarted) return;
    _startupSyncStarted = true;

    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final skipMinBeat =
        reduceMotion || (_isFlutterTest && !widget.forceSplashAnimationInTest);
    final minBeatFuture = skipMinBeat
        ? Future<void>.value()
        : Future<void>.delayed(widget.minSplashDuration);

    final backendFuture = _bootstrapBackend();
    await Future.wait<void>(<Future<void>>[minBeatFuture, backendFuture]);
    if (!mounted) return;

    final status = ref.read(sessionProvider).status;
    if (status == SessionStatus.authenticated) {
      // Begin loading the feed immediately so it hydrates or transitions into
      // the Skeleton Home in sync with the splash exit.
      unawaited(ref.read(feedProvider.notifier).ensureLoaded());
    } else if (status == SessionStatus.onboarding &&
        widget.routerOverride == null) {
      ref.read(appRouterProvider).go(AppRoutes.onboardingIdentity);
    }

    setState(() {
      _isSplashExiting = true;
    });
  }

  Future<void> _bootstrapBackend() async {
    final pushService = ref.read(pushNotificationServiceProvider);
    if (widget.routerOverride == null && !_isFlutterTest) {
      unawaited(
        pushService.initialize().then((_) {
          if (!_launchNotificationsChecked) {
            _launchNotificationsChecked = true;
            unawaited(pushService.handleInitialLaunchNotification());
          }
        }).catchError((_) {}),
      );
    }

    try {
      await ref.read(sessionProvider.notifier).bootstrap();
    } catch (_) {
      // SessionNotifier.bootstrap handles auth fallbacks internally.
    }
  }

  void _wireNotificationNavigation(GoRouter router) {
    if (widget.routerOverride != null) return;
    final pushService = ref.read(pushNotificationServiceProvider);
    pushService.onNavigateRoute = (route) {
      if (!route.startsWith('/')) return;
      const tabRoots = <String>{
        AppRoutes.feed,
        AppRoutes.confessions,
        AppRoutes.campus,
        AppRoutes.messages,
      };
      if (tabRoots.contains(route)) {
        router.go(route);
      } else {
        unawaited(router.push(route));
      }
    };
    if (!widget.enableStartupSplash && !_launchNotificationsChecked) {
      _launchNotificationsChecked = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        unawaited(pushService.handleInitialLaunchNotification());
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final themeMode = ref.watch(themeModeProvider);
    final GoRouter router = widget.routerOverride ?? ref.watch(appRouterProvider);
    _wireNotificationNavigation(router);

    return MaterialApp.router(
      title: 'Trashly',
      debugShowCheckedModeBanner: false,
      theme: TrashlyTheme.light,
      darkTheme: TrashlyTheme.dark,
      themeMode: themeMode,
      routerConfig: router,
      builder: (context, child) {
        final isDark = Theme.of(context).brightness == Brightness.dark;
        final appChild = AnnotatedRegion<SystemUiOverlayStyle>(
          value: (isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark)
              .copyWith(
            statusBarColor: Colors.transparent,
            systemNavigationBarColor: Colors.transparent,
            systemNavigationBarDividerColor: Colors.transparent,
          ),
          child: child ?? const SizedBox.shrink(),
        );
        if (!_showSplash) return appChild;

        final reduceMotion = MediaQuery.disableAnimationsOf(context);
        return Stack(
          fit: StackFit.expand,
          children: <Widget>[
            AnimatedOpacity(
              opacity: _isSplashExiting ? 1.0 : 0.0,
              duration: reduceMotion
                  ? const Duration(milliseconds: 180)
                  : const Duration(milliseconds: 450),
              curve: const Cubic(0.22, 1.0, 0.36, 1.0),
              child: AnimatedScale(
                scale: (_isSplashExiting || reduceMotion) ? 1.0 : 0.96,
                duration: reduceMotion
                    ? Duration.zero
                    : const Duration(milliseconds: 520),
                curve: const Cubic(0.22, 1.0, 0.36, 1.0),
                child: appChild,
              ),
            ),
            Positioned.fill(
              child: TrashlySplashOverlay(
                isExiting: _isSplashExiting,
                forceAnimateInTest: widget.forceSplashAnimationInTest,
                onExited: () {
                  if (!mounted) return;
                  setState(() {
                    _showSplash = false;
                  });
                },
              ),
            ),
          ],
        );
      },
    );
  }
}
