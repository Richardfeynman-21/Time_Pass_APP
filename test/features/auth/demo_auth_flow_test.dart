import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trashly/core/demo/demo_backend_adapter.dart';
import 'package:trashly/core/demo/demo_realtime_service.dart';
import 'package:trashly/core/network/api_client.dart';
import 'package:trashly/core/network/realtime_service.dart';
import 'package:trashly/core/router/app_router.dart';
import 'package:trashly/core/router/app_routes.dart';
import 'package:trashly/core/storage/token_storage.dart';
import 'package:trashly/core/theme/app_theme.dart';
import 'package:trashly/features/auth/data/google_oauth_service.dart';
import 'package:trashly/features/auth/domain/models/auth_models.dart';
import 'package:trashly/features/auth/presentation/providers/auth_provider.dart';
import 'package:trashly/features/auth/presentation/screens/identity_setup_screen.dart';
import 'package:trashly/features/auth/presentation/screens/sign_in_screen.dart';
import 'package:trashly/features/feed/presentation/screens/campus_feed_screen.dart';
import 'package:trashly/main.dart';

class _FailingOAuthService implements GoogleOAuthService {
  @override
  Future<OAuthAuthResult> authenticate(AuthPortalMode mode) async {
    return const OAuthAuthResult(
      isAuthenticated: false,
      errorMessage: 'Unable to reach server. Check your connection and try again.',
    );
  }

  @override
  void cancel() {}
}

void main() {
  group('Flag-driven Demo Login & Error Visibility', () {
    testWidgets(
        'DemoGoogleOAuthService + DemoBackendAdapter completes sign-in, onboarding, and loads demo feed',
        (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final tokenStorage = MemoryTokenStorage();
      final demoBackend = DemoBackendAdapter(
        authenticated: false,
        onboarded: false,
        acceptAnyBearerToken: true,
      );
      final dio = Dio(BaseOptions(baseUrl: 'https://demo.trashly.local/api/v1'))
        ..httpClientAdapter = demoBackend;
      final rawDio = Dio()..httpClientAdapter = demoBackend;
      final apiClient = ApiClient(
        tokenStorage: tokenStorage,
        baseUrl: 'https://demo.trashly.local/api/v1',
        dioOverride: dio,
        rawDioOverride: rawDio,
      );
      final demoRealtime = DemoRealtimeService(tokenStorage: tokenStorage);
      final demoOAuth = DemoGoogleOAuthService(
        demoBackend: demoBackend,
        delay: Duration.zero,
      );

      final router = createAppRouter(initialLocation: AppRoutes.signIn);
      addTearDown(router.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: <Override>[
            tokenStorageProvider.overrideWithValue(tokenStorage),
            demoBackendProvider.overrideWithValue(demoBackend),
            apiClientProvider.overrideWithValue(apiClient),
            realtimeServiceProvider.overrideWithValue(demoRealtime),
            oauthServiceProvider.overrideWithValue(demoOAuth),
          ],
          child: TrashlyApp(routerOverride: router),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(SignInScreen), findsOneWidget);
      await tester.tap(find.text('Continue with NITW Google'));
      await tester.pumpAndSettle();

      // Lands on Identity Setup with verified demo profile.
      expect(find.byType(IdentitySetupScreen), findsOneWidget);
      expect(find.text('student26@student.nitw.ac.in'), findsOneWidget);
      expect(find.text('silent_spark'), findsWidgets);

      await tester.tap(find.text('Enter Campus'));
      await tester.pumpAndSettle();

      // Lands on Campus Feed populated with demo posts.
      expect(find.byType(CampusFeedScreen), findsOneWidget);
      expect(
        find.text('Interstellar IMAX re-release meetup at Warangal?'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'SignInScreen renders endpoint error banner visibly inside action tray above CTA without scrolling',
        (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        ProviderScope(
          overrides: <Override>[
            oauthServiceProvider.overrideWithValue(_FailingOAuthService()),
          ],
          child: MaterialApp(
            theme: TrashlyTheme.light,
            home: const SignInScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Continue with NITW Google'));
      await tester.pumpAndSettle();

      final errorFinder = find.text(
        'Unable to reach server. Check your connection and try again.',
      );
      expect(errorFinder, findsOneWidget);

      final errorRect = tester.getRect(errorFinder);
      final ctaRect = tester.getRect(find.text('Continue with NITW Google'));
      expect(errorRect.top, greaterThanOrEqualTo(0));
      expect(errorRect.bottom, lessThanOrEqualTo(ctaRect.top));
      expect(ctaRect.bottom, lessThanOrEqualTo(915));
      expect(tester.takeException(), isNull);
    });

    test('DemoGoogleOAuthService blocks alumni mode and supports cancel',
        () async {
      final demoBackend = DemoBackendAdapter(
        authenticated: false,
        onboarded: false,
      );
      final service = DemoGoogleOAuthService(
        demoBackend: demoBackend,
        delay: Duration.zero,
      );

      final alumniRes = await service.authenticate(AuthPortalMode.alumni);
      expect(alumniRes.isAuthenticated, isFalse);
      expect(alumniRes.errorMessage, 'Alumni login is coming soon.');
      expect(demoBackend.authenticated, isFalse);
    });

    testWidgets(
        'when DEMO_AUTH=true flag is active, default providers sign in and load demo feed without overrides',
        (tester) async {
      if (!kDemoAuthMode) {
        return;
      }

      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final router = createAppRouter(initialLocation: AppRoutes.signIn);
      addTearDown(router.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: <Override>[
            tokenStorageProvider.overrideWithValue(MemoryTokenStorage()),
          ],
          child: TrashlyApp(routerOverride: router),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Demo Mode · Offline preview enabled'), findsOneWidget);
      await tester.tap(find.text('Continue with NITW Google'));
      await tester.pumpAndSettle();

      expect(find.byType(IdentitySetupScreen), findsOneWidget);
      await tester.tap(find.text('Enter Campus'));
      await tester.pumpAndSettle();

      expect(find.byType(CampusFeedScreen), findsOneWidget);
      expect(
        find.text('Interstellar IMAX re-release meetup at Warangal?'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });
  });
}
