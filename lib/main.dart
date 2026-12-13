import 'dart:async' show unawaited;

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

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();

  final container = ProviderContainer(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
    ],
  );

  await container.read(pushNotificationServiceProvider).initialize();
  await container.read(sessionProvider.notifier).bootstrap();

  runApp(
    UncontrolledProviderScope(
      container: container,
      child: const TrashlyApp(),
    ),
  );
}

/// Root widget for the Trashly Android application.
class TrashlyApp extends ConsumerStatefulWidget {
  const TrashlyApp({super.key, this.routerOverride});

  final GoRouter? routerOverride;

  @override
  ConsumerState<TrashlyApp> createState() => _TrashlyAppState();
}

class _TrashlyAppState extends ConsumerState<TrashlyApp> {
  bool _launchNotificationsChecked = false;

  @override
  Widget build(BuildContext context) {
    final themeMode = ref.watch(themeModeProvider);
    final GoRouter router = widget.routerOverride ?? ref.watch(appRouterProvider);

    if (widget.routerOverride == null && !_launchNotificationsChecked) {
      _launchNotificationsChecked = true;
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
      WidgetsBinding.instance.addPostFrameCallback((_) {
        unawaited(pushService.handleInitialLaunchNotification());
      });
    }

    return MaterialApp.router(
      title: 'Trashly',
      debugShowCheckedModeBanner: false,
      theme: TrashlyTheme.light,
      darkTheme: TrashlyTheme.dark,
      themeMode: themeMode,
      routerConfig: router,
    );
  }
}
