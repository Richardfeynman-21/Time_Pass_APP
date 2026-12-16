import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:trashly/core/router/app_router.dart';
import 'package:trashly/core/router/app_routes.dart';
import 'package:trashly/core/session/session_provider.dart';
import 'package:trashly/core/theme/app_colors.dart';
import 'package:trashly/core/theme/app_spacing.dart';
import 'package:trashly/core/theme/app_theme.dart';
import 'package:trashly/features/auth/presentation/screens/campus_tour_screen.dart';
import 'package:trashly/features/feed/presentation/screens/campus_feed_screen.dart';
import 'package:trashly/features/profile/domain/models/profile_models.dart';
import 'package:trashly/main.dart';

import '../../helpers/fake_api_client.dart';

Future<void> _pumpTour(
  WidgetTester tester, {
  Size viewport = const Size(360, 640),
  ThemeMode themeMode = ThemeMode.light,
  TextScaler textScaler = TextScaler.noScaling,
}) async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final prefs = await SharedPreferences.getInstance();

  tester.view.physicalSize = viewport;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  final backend = TestBackendBundle(authenticated: true, onboarded: true);

  await tester.pumpWidget(
    ProviderScope(
      overrides: <Override>[
        sharedPreferencesProvider.overrideWithValue(prefs),
        ...backend.overrides,
      ],
      child: MaterialApp(
        theme: TrashlyTheme.light,
        darkTheme: TrashlyTheme.dark,
        themeMode: themeMode,
        builder: (context, child) {
          final mq = MediaQuery.of(context);
          return MediaQuery(
            data: mq.copyWith(textScaler: textScaler),
            child: child!,
          );
        },
        home: const CampusTourScreen(),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('CampusTourScreen', () {
    for (final viewport in <Size>[
      const Size(360, 640),
      const Size(412, 915),
      const Size(600, 960),
    ]) {
      for (final mode in <ThemeMode>[ThemeMode.light, ThemeMode.dark]) {
        testWidgets(
            'renders cleanly without overflow at ${viewport.width.toInt()}x${viewport.height.toInt()} in $mode',
            (tester) async {
          await _pumpTour(
            tester,
            viewport: viewport,
            themeMode: mode,
            textScaler: viewport.width <= 360
                ? const TextScaler.linear(1.3)
                : TextScaler.noScaling,
          );

          expect(find.text('Campus Guide'), findsOneWidget);
          expect(find.text('Step 1 of 6'), findsOneWidget);
          expect(find.text('WHAT EACH OPTION MEANS'), findsOneWidget);
          expect(find.text('Bottom Capsule Tabs'), findsOneWidget);

          final skipSize = tester.getSize(
            find.byKey(const ValueKey<String>('onboarding_tour_skip')),
          );
          expect(skipSize.width, greaterThanOrEqualTo(AppSpacing.minTouchTarget));
          expect(skipSize.height, greaterThanOrEqualTo(AppSpacing.minTouchTarget));

          final scaffold = tester.widget<Scaffold>(find.byType(Scaffold).first);
          expect(
            scaffold.backgroundColor,
            mode == ThemeMode.dark ? AppColors.darkCanvas : AppColors.lightCanvas,
          );
          expect(tester.takeException(), isNull);
        });
      }
    }

    testWidgets('renders cleanly at 1.5x text scale without overflow',
        (tester) async {
      await _pumpTour(
        tester,
        viewport: const Size(360, 640),
        textScaler: const TextScaler.linear(1.5),
      );

      expect(find.text('Campus Guide'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('steps through all 6 guide pages, supports Back, and completes',
        (tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final prefs = await SharedPreferences.getInstance();

      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final backend = TestBackendBundle(authenticated: true, onboarded: true);
      final router = createAppRouter(initialLocation: AppRoutes.onboardingTour);
      addTearDown(router.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: <Override>[
            sharedPreferencesProvider.overrideWithValue(prefs),
            ...backend.overrides,
          ],
          child: TrashlyApp(routerOverride: router),
        ),
      );
      await tester.pumpAndSettle();

      // Seed user & mark tour active on session as completeOnboarding does.
      final container = ProviderScope.containerOf(
        tester.element(find.byType(CampusTourScreen)),
      );
      container.read(sessionProvider.notifier).updateUser(
            UserProfileState.fromJson(backend.adapter.userJson),
          );
      container.read(sessionProvider.notifier).startAppTour();
      await tester.pumpAndSettle();
      expect(container.read(sessionProvider).showFirstTimeTour, isTrue);

      final expectedTitles = <String>[
        'Campus Feed & Posts',
        'Guess Who Confessions',
        'Official Campus Hub',
        'Campus Connect & Requests',
        'Profile, My Activity & Safety',
      ];

      for (var i = 0; i < expectedTitles.length; i++) {
        await tester.tap(
          find.byKey(const ValueKey<String>('onboarding_tour_next')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Step ${i + 2} of 6'), findsOneWidget);
        expect(find.text(expectedTitles[i]), findsOneWidget);
      }

      // Back button returns cleanly to Step 5.
      await tester.tap(
        find.byKey(const ValueKey<String>('onboarding_tour_back')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Step 5 of 6'), findsOneWidget);
      expect(find.text('Campus Connect & Requests'), findsOneWidget);

      // Advance back to Step 6 and finish.
      await tester.tap(
        find.byKey(const ValueKey<String>('onboarding_tour_next')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Start Exploring'), findsOneWidget);

      await tester.tap(
        find.byKey(const ValueKey<String>('onboarding_tour_next')),
      );
      await tester.pumpAndSettle();

      expect(container.read(sessionProvider).showFirstTimeTour, isFalse);
      expect(find.byType(CampusFeedScreen), findsOneWidget);
      final expectedHandle =
          (backend.adapter.userJson['handle'] as String).toLowerCase();
      expect(
        prefs.getBool('trashly_tour_seen_v1_$expectedHandle'),
        isTrue,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'first-time completeOnboarding enables tour and skip navigates cleanly to feed',
        (tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final prefs = await SharedPreferences.getInstance();

      final container = ProviderContainer(
        overrides: <Override>[
          sharedPreferencesProvider.overrideWithValue(prefs),
        ],
      );
      addTearDown(container.dispose);

      final newUser = UserProfileState.fromJson(const <String, dynamic>{
        'handle': 'fresh_owl_26',
        'locked_email': 'fresh@student.nitw.ac.in',
        'gender': 'Female',
      });

      await container.read(sessionProvider.notifier).completeOnboarding(newUser);
      expect(container.read(sessionProvider).status, SessionStatus.authenticated);
      expect(container.read(sessionProvider).showFirstTimeTour, isTrue);

      await container.read(sessionProvider.notifier).completeAppTour();
      expect(container.read(sessionProvider).showFirstTimeTour, isFalse);
      expect(prefs.getBool('trashly_tour_seen_v1_fresh_owl_26'), isTrue);

      // Completing onboarding again for the same handle does not re-trigger the tour.
      await container.read(sessionProvider.notifier).completeOnboarding(newUser);
      expect(container.read(sessionProvider).showFirstTimeTour, isFalse);
    });

    testWidgets('appRouterProvider redirects newly onboarded account to tour then feed',
        (tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final prefs = await SharedPreferences.getInstance();

      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final backend = TestBackendBundle(authenticated: true, onboarded: false);

      await tester.pumpWidget(
        ProviderScope(
          overrides: <Override>[
            sharedPreferencesProvider.overrideWithValue(prefs),
            ...backend.overrides,
          ],
          child: const TrashlyApp(enableStartupSplash: false),
        ),
      );

      final container = ProviderScope.containerOf(
        tester.element(find.byType(TrashlyApp)),
      );
      final user = UserProfileState.fromJson(backend.adapter.userJson);
      await container.read(sessionProvider.notifier).completeOnboarding(user);
      await tester.pumpAndSettle();

      expect(find.byType(CampusTourScreen), findsOneWidget);

      await tester.tap(
        find.byKey(const ValueKey<String>('onboarding_tour_skip')),
      );
      await tester.pumpAndSettle();

      expect(find.byType(CampusFeedScreen), findsOneWidget);
      expect(container.read(sessionProvider).showFirstTimeTour, isFalse);
      expect(tester.takeException(), isNull);
    });
  });
}
