import 'dart:async';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:trashly/core/demo/demo_backend_adapter.dart';
import 'package:trashly/core/network/api_client.dart';
import 'package:trashly/core/network/realtime_service.dart';
import 'package:trashly/core/session/session_provider.dart';
import 'package:trashly/core/storage/token_storage.dart';
import 'package:trashly/core/theme/app_colors.dart';
import 'package:trashly/core/theme/app_theme.dart';
import 'package:trashly/core/theme/theme_provider.dart';
import 'package:trashly/core/widgets/trashly_skeleton.dart';
import 'package:trashly/core/widgets/trashly_splash_screen.dart';
import 'package:trashly/features/audio/presentation/providers/audio_provider.dart';
import 'package:trashly/features/auth/presentation/providers/auth_provider.dart';
import 'package:trashly/features/auth/presentation/screens/identity_setup_screen.dart';
import 'package:trashly/features/auth/presentation/screens/sign_in_screen.dart';
import 'package:trashly/features/feed/presentation/screens/campus_feed_screen.dart';
import 'package:trashly/features/feed/presentation/widgets/feed_post_card.dart';
import 'package:trashly/main.dart';

import '../../helpers/fake_api_client.dart';

class _DelayedBackendAdapter extends DemoBackendAdapter {
  _DelayedBackendAdapter({
    super.authenticated,
    super.onboarded,
    this.authMeGate,
    this.feedGate,
  });

  final Completer<void>? authMeGate;
  final Completer<void>? feedGate;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final path = options.uri.path;
    if (path.endsWith('/auth/me') && authMeGate != null) {
      await authMeGate!.future;
    }
    if (path.endsWith('/feed') && feedGate != null) {
      await feedGate!.future;
    }
    return super.fetch(options, requestStream, cancelFuture);
  }
}

class _FixedThemeMode extends ThemeModeNotifier {
  _FixedThemeMode(this._mode);

  final ThemeMode _mode;

  @override
  ThemeMode build() => _mode;
}

List<Override> _overridesForAdapter(
  DemoBackendAdapter adapter, {
  required bool authenticated,
  ThemeMode themeMode = ThemeMode.light,
}) {
  final storage = FakeTokenStorage(authenticated: authenticated);
  final dio = Dio(BaseOptions(baseUrl: 'https://test.local/api/v1'))
    ..httpClientAdapter = adapter;
  final rawDio = Dio(BaseOptions(baseUrl: 'https://test.local/api/v1'))
    ..httpClientAdapter = adapter;
  final apiClient = ApiClient(
    tokenStorage: storage,
    baseUrl: 'https://test.local/api/v1',
    dioOverride: dio,
    rawDioOverride: rawDio,
  );
  return <Override>[
    tokenStorageProvider.overrideWithValue(storage),
    apiClientProvider.overrideWithValue(apiClient),
    realtimeServiceProvider.overrideWithValue(
      FakeRealtimeService(tokenStorage: storage),
    ),
    audioCaptureAdapterProvider.overrideWithValue(FakeAudioCaptureAdapter()),
    oauthServiceProvider.overrideWithValue(FakeGoogleOAuthService()),
    themeModeProvider.overrideWith(() => _FixedThemeMode(themeMode)),
  ];
}

void main() {
  group('TrashlySplashOverlay', () {
    testWidgets(
      'renders Trashly wordmark and NIT Warangal footer cleanly in Light & Dark modes',
      (tester) async {
        for (final viewport in <Size>[
          const Size(360, 640),
          const Size(412, 915),
        ]) {
          for (final mode in <ThemeMode>[ThemeMode.light, ThemeMode.dark]) {
            tester.view.physicalSize = viewport;
            tester.view.devicePixelRatio = 1.0;
            addTearDown(() {
              tester.view.resetPhysicalSize();
              tester.view.resetDevicePixelRatio();
            });

            var exited = false;
            await tester.pumpWidget(
              MaterialApp(
                theme: TrashlyTheme.light,
                darkTheme: TrashlyTheme.dark,
                themeMode: mode,
                home: TrashlySplashOverlay(
                  isExiting: false,
                  onExited: () => exited = true,
                ),
              ),
            );
            await tester.pump(const Duration(milliseconds: 950));

            expect(find.text('Made for NIT Warangal'), findsOneWidget);
            expect(
              find.bySemanticsLabel(RegExp('Loading Trashly')),
              findsOneWidget,
            );
            expect(exited, isFalse);
            expect(tester.takeException(), isNull);
          }
        }
      },
    );

    testWidgets('plays exit choreography and invokes onExited callback',
        (tester) async {
      var exited = false;
      var exiting = false;

      await tester.pumpWidget(
        MaterialApp(
          theme: TrashlyTheme.light,
          home: StatefulBuilder(
            builder: (context, setState) {
              return Stack(
                children: <Widget>[
                  TrashlySplashOverlay(
                    isExiting: exiting,
                    onExited: () => exited = true,
                  ),
                  TextButton(
                    onPressed: () => setState(() => exiting = true),
                    child: const Text('Exit'),
                  ),
                ],
              );
            },
          ),
        ),
      );

      await tester.pump(const Duration(milliseconds: 950));
      expect(exited, isFalse);

      await tester.tap(find.text('Exit'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 520));

      expect(exited, isTrue);
      expect(tester.takeException(), isNull);
    });
  });

  group('TrashlyApp startup splash synced with backend', () {
    testWidgets(
      'holds splash while /auth/me is pending, then reveals Skeleton Home while /feed fetches, then shows hydrated posts',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final authMeGate = Completer<void>();
        final feedGate = Completer<void>();
        final adapter = _DelayedBackendAdapter(
          authenticated: true,
          onboarded: true,
          authMeGate: authMeGate,
          feedGate: feedGate,
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: _overridesForAdapter(adapter, authenticated: true),
            child: const TrashlyApp(
              enableStartupSplash: true,
              minSplashDuration: Duration.zero,
            ),
          ),
        );

        // First frames: splash is visible and held while /auth/me is pending.
        await tester.pump(const Duration(milliseconds: 200));
        expect(find.byType(TrashlySplashOverlay), findsOneWidget);
        expect(find.text('Made for NIT Warangal'), findsOneWidget);
        // Ensure splash sits inside a Material widget so Text never renders
        // Flutter's yellow debug double-underlines.
        expect(
          find.ancestor(
            of: find.text('Made for NIT Warangal'),
            matching: find.byType(Material),
          ),
          findsWidgets,
        );

        // Even after entrance duration passes, splash waits for /auth/me.
        await tester.pump(const Duration(milliseconds: 1200));
        expect(find.byType(TrashlySplashOverlay), findsOneWidget);

        // Complete /auth/me -> splash begins exit & /feed skeleton is revealed.
        authMeGate.complete();
        await tester.pumpAndSettle();

        expect(find.byType(TrashlySplashOverlay), findsNothing);
        expect(find.byType(CampusFeedScreen), findsOneWidget);
        expect(find.byType(TrashlyFeedSkeleton), findsOneWidget);
        expect(find.byType(FeedPostCard), findsNothing);

        // Complete /feed -> skeleton transitions to hydrated feed posts.
        feedGate.complete();
        await tester.pumpAndSettle();

        expect(find.byType(TrashlyFeedSkeleton), findsNothing);
        expect(find.byType(FeedPostCard), findsWidgets);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'unauthenticated startup exits splash cleanly to SignInScreen',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final adapter = _DelayedBackendAdapter(authenticated: false);
        await tester.pumpWidget(
          ProviderScope(
            overrides: _overridesForAdapter(adapter, authenticated: false),
            child: const TrashlyApp(
              enableStartupSplash: true,
              minSplashDuration: Duration.zero,
            ),
          ),
        );

        await tester.pumpAndSettle();
        expect(find.byType(TrashlySplashOverlay), findsNothing);
        expect(find.byType(SignInScreen), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'onboarding startup exits splash cleanly to IdentitySetupScreen',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final adapter = _DelayedBackendAdapter(
          authenticated: true,
          onboarded: false,
        );
        adapter.userJson = <String, dynamic>{
          ...adapter.userJson,
          'onboarded': false,
          'handle': '',
        };
        await tester.pumpWidget(
          ProviderScope(
            overrides: _overridesForAdapter(adapter, authenticated: true),
            child: const TrashlyApp(
              enableStartupSplash: true,
              minSplashDuration: Duration.zero,
            ),
          ),
        );

        await tester.pumpAndSettle();
        expect(find.byType(TrashlySplashOverlay), findsNothing);
        expect(find.byType(IdentitySetupScreen), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('Skeleton loaders', () {
    final skeletonCases = <(String name, Widget widget)>[
      ('TrashlyFeedSkeleton', const SingleChildScrollView(child: TrashlyFeedSkeleton())),
      (
        'TrashlyConfessionsSkeleton',
        const SingleChildScrollView(child: TrashlyConfessionsSkeleton()),
      ),
      (
        'TrashlyCampusHubSkeleton',
        const SingleChildScrollView(child: TrashlyCampusHubSkeleton()),
      ),
      (
        'TrashlyMessagesSkeleton',
        const SingleChildScrollView(child: TrashlyMessagesSkeleton()),
      ),
      ('TrashlyThreadSkeleton', const TrashlyThreadSkeleton()),
      (
        'TrashlyConnectSkeleton',
        const SingleChildScrollView(child: TrashlyConnectSkeleton()),
      ),
      ('TrashlyChatSkeleton', const TrashlyChatSkeleton()),
    ];

    for (final (name, widget) in skeletonCases) {
      testWidgets('$name renders cleanly in Light & Dark modes without overflow',
          (tester) async {
        for (final mode in <ThemeMode>[ThemeMode.light, ThemeMode.dark]) {
          tester.view.physicalSize = const Size(360, 640);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(() {
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
          });

          await tester.pumpWidget(
            MaterialApp(
              theme: TrashlyTheme.light,
              darkTheme: TrashlyTheme.dark,
              themeMode: mode,
              home: Scaffold(body: widget),
            ),
          );
          await tester.pump(const Duration(milliseconds: 100));

          expect(find.byType(LiquidGlassSkeletonCard), findsWidgets);
          expect(tester.takeException(), isNull);
        }
      });
    }

    testWidgets('TrashlyFeedSkeleton shimmer animation ticks cleanly when enabled',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: TrashlyTheme.light,
          home: const Scaffold(
            body: SingleChildScrollView(
              child: TrashlyFeedSkeleton(forceAnimateInTest: true),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(milliseconds: 900));
      expect(tester.takeException(), isNull);
    });
  });

  group('TrashlyApp system theme default & user override', () {
    testWidgets(
      'follows system brightness by default and uses user override when set',
      (tester) async {
        SharedPreferences.setMockInitialValues(<String, Object>{});
        final prefs = await SharedPreferences.getInstance();
        final adapter = _DelayedBackendAdapter(authenticated: false);
        final storage = FakeTokenStorage(authenticated: false);
        final dio = Dio(BaseOptions(baseUrl: 'https://test.local/api/v1'))
          ..httpClientAdapter = adapter;
        final rawDio = Dio(BaseOptions(baseUrl: 'https://test.local/api/v1'))
          ..httpClientAdapter = adapter;
        final apiClient = ApiClient(
          tokenStorage: storage,
          baseUrl: 'https://test.local/api/v1',
          dioOverride: dio,
          rawDioOverride: rawDio,
        );

        // System dark mode without any user preference -> Trashly renders dark theme.
        tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
        addTearDown(() {
          tester.platformDispatcher.clearPlatformBrightnessTestValue();
        });

        await tester.pumpWidget(
          ProviderScope(
            overrides: <Override>[
              sharedPreferencesProvider.overrideWithValue(prefs),
              tokenStorageProvider.overrideWithValue(storage),
              apiClientProvider.overrideWithValue(apiClient),
              realtimeServiceProvider.overrideWithValue(
                FakeRealtimeService(tokenStorage: storage),
              ),
              audioCaptureAdapterProvider.overrideWithValue(
                FakeAudioCaptureAdapter(),
              ),
              oauthServiceProvider.overrideWithValue(FakeGoogleOAuthService()),
            ],
            child: const TrashlyApp(),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          Theme.of(tester.element(find.byType(SignInScreen))).brightness,
          Brightness.dark,
        );

        // User explicitly sets Light mode -> stays light even when system is dark.
        final container = ProviderScope.containerOf(
          tester.element(find.byType(TrashlyApp)),
        );
        container.read(themeModeProvider.notifier).setThemeMode(ThemeMode.light);
        await tester.pumpAndSettle();

        expect(
          Theme.of(tester.element(find.byType(SignInScreen))).brightness,
          Brightness.light,
        );
        expect(
          Theme.of(tester.element(find.byType(SignInScreen)))
              .scaffoldBackgroundColor,
          isNot(AppColors.darkCanvas),
        );
      },
    );
  });
}
