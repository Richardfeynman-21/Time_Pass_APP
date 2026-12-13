import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trashly/core/router/app_routes.dart';
import 'package:trashly/core/theme/app_theme.dart';
import 'package:trashly/core/widgets/trashly_shell_scaffold.dart';
import 'package:trashly/features/auth/data/google_oauth_service.dart';
import 'package:trashly/features/auth/domain/models/auth_models.dart';
import 'package:trashly/features/auth/presentation/providers/auth_provider.dart';
import 'package:trashly/features/auth/presentation/screens/sign_in_screen.dart';

class _FakeGoogleOAuthService implements GoogleOAuthService {
  _FakeGoogleOAuthService({this.shouldSucceed = true, this.errorMessage});

  final bool shouldSucceed;
  final String? errorMessage;

  @override
  Future<OAuthAuthResult> authenticate(AuthPortalMode mode) async {
    if (!shouldSucceed) {
      return OAuthAuthResult(
        isAuthenticated: false,
        errorMessage: errorMessage ?? 'Non-NITW account rejected.',
      );
    }
    return OAuthAuthResult(
      isAuthenticated: true,
      verifiedProfile: VerifiedCampusProfile(
        genderLabel: 'Male',
        domainLabel: mode == AuthPortalMode.student
            ? "@student.nitw.ac.in · Batch '25"
            : 'Verified Alumni',
        cohortBadge: 'Permanently locked',
        mode: mode,
        email: mode == AuthPortalMode.student
            ? 'ar25ecb0b08@student.nitw.ac.in'
            : 'alumni@gmail.com',
        isNitwStudent: mode == AuthPortalMode.student,
      ),
    );
  }

  @override
  void cancel() {}
}

Future<void> _pumpSignIn(
  WidgetTester tester, {
  Size viewport = const Size(360, 640),
  ThemeMode themeMode = ThemeMode.light,
  TextScaler textScaler = TextScaler.noScaling,
  EdgeInsets padding = EdgeInsets.zero,
}) async {
  tester.view.physicalSize = viewport;
  tester.view.devicePixelRatio = 1.0;
  tester.view.padding = FakeViewPadding(
    top: padding.top,
    bottom: padding.bottom,
    left: padding.left,
    right: padding.right,
  );
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
    tester.view.resetPadding();
  });

  await tester.pumpWidget(
    ProviderScope(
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
        home: const SignInScreen(),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('SignInScreen', () {
    for (final viewport in <Size>[
      const Size(360, 640),
      const Size(412, 915),
      const Size(600, 960),
    ]) {
      for (final mode in <ThemeMode>[ThemeMode.light, ThemeMode.dark]) {
        testWidgets(
            'renders cleanly without overflow at ${viewport.width.toInt()}x${viewport.height.toInt()} in $mode',
            (tester) async {
          await _pumpSignIn(tester, viewport: viewport, themeMode: mode);

          expect(find.text('Trashly'), findsOneWidget);
          expect(find.text('Students'), findsOneWidget);
          expect(find.text('Alumni'), findsOneWidget);
          expect(find.text('Continue with NITW Google'), findsOneWidget);
          expect(tester.takeException(), isNull);
        });
      }
    }

    testWidgets('respects SafeArea system top and bottom insets', (tester) async {
      await _pumpSignIn(
        tester,
        viewport: const Size(360, 640),
        padding: const EdgeInsets.only(top: 24, bottom: 24),
      );

      expect(find.byType(SafeArea), findsWidgets);
      final toggleRect = tester.getRect(find.byType(TrashlyThemeToggleButton));
      final ctaRect = tester.getRect(
        find.ancestor(
          of: find.text('Continue with NITW Google'),
          matching: find.byType(InkWell),
        ).first,
      );
      final honorRect = tester.getRect(
        find.ancestor(
          of: find.text('Terms'),
          matching: find.byType(InkWell),
        ).first,
      );

      expect(toggleRect.top, greaterThanOrEqualTo(24));
      expect(ctaRect.bottom, lessThanOrEqualTo(640 - 24));
      expect(honorRect.bottom, lessThanOrEqualTo(640 - 24));
      expect(tester.takeException(), isNull);
    });

    testWidgets('renders cleanly at 1.3x and 1.5x text scale on 360x640',
        (tester) async {
      for (final scale in <double>[1.3, 1.5]) {
        await _pumpSignIn(
          tester,
          viewport: const Size(360, 640),
          textScaler: TextScaler.linear(scale),
        );

        expect(find.text('Trashly'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets('contains zero banned legacy or AI-slop strings', (tester) async {
      await _pumpSignIn(tester);

      const banned = <String>[
        'TimePass',
        'Time Pass',
        'Time pass',
        'TP',
        '9:41',
        'why 9:41',
        "Contacts Admins's",
        'Ug & PG STUDENT',
        'Zero-Knowledge',
        'Cryptographic Identity Shield',
      ];
      for (final term in banned) {
        expect(find.textContaining(term), findsNothing, reason: 'Found $term');
      }
    });

    testWidgets('mode switcher toggles between Students and Alumni',
        (tester) async {
      await _pumpSignIn(tester, viewport: const Size(412, 915));

      expect(find.text('Continue with NITW Google'), findsOneWidget);
      expect(find.textContaining('@student.nitw.ac.in'), findsOneWidget);

      await tester.tap(find.text('Alumni'));
      await tester.pumpAndSettle();

      expect(find.text('Alumni login is coming soon'), findsOneWidget);
      expect(find.text('Notify me / I want this'), findsOneWidget);
      expect(find.text('Continue with Google'), findsNothing);
      expect(find.text('Continue with NITW Google'), findsNothing);

      await tester.tap(find.text('Students'));
      await tester.pumpAndSettle();

      expect(find.text('Continue with NITW Google'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('mode switcher toggles cleanly on 360x640 at 1.3x text scale',
        (tester) async {
      await _pumpSignIn(
        tester,
        viewport: const Size(360, 640),
        textScaler: const TextScaler.linear(1.3),
      );

      await tester.tap(find.text('Alumni'));
      await tester.pumpAndSettle();
      expect(find.text('Alumni login is coming soon'), findsOneWidget);

      await tester.tap(find.text('Students'));
      await tester.pumpAndSettle();
      expect(find.text('Continue with NITW Google'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('webmail help sheet and honor code dialog open and close cleanly on 360x640',
        (tester) async {
      await _pumpSignIn(tester, viewport: const Size(360, 640));

      final helpFinder = find.textContaining('Contact admins');
      expect(helpFinder, findsOneWidget);
      await tester.ensureVisible(helpFinder);
      await tester.tap(helpFinder);
      await tester.pumpAndSettle();

      expect(find.text('NITW Student Webmail Help'), findsOneWidget);
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();
      expect(find.text('NITW Student Webmail Help'), findsNothing);

      final policyFinder = find.text('Terms');
      expect(policyFinder, findsOneWidget);
      await tester.ensureVisible(policyFinder);
      await tester.tap(policyFinder);
      await tester.pumpAndSettle();

      expect(find.text('NITW Honor Code & Anti-Doxxing Policy'), findsOneWidget);
      await tester.tap(find.text('Got it'));
      await tester.pumpAndSettle();
      expect(find.text('NITW Honor Code & Anti-Doxxing Policy'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('interactive touch targets satisfy >= 48dp minimum height',
        (tester) async {
      await _pumpSignIn(tester, viewport: const Size(412, 915));

      final themeToggleSize =
          tester.getSize(find.byType(TrashlyThemeToggleButton));
      expect(themeToggleSize.width, greaterThanOrEqualTo(48));
      expect(themeToggleSize.height, greaterThanOrEqualTo(48));

      final ctaSize = tester.getSize(
        find.ancestor(
          of: find.text('Continue with NITW Google'),
          matching: find.byType(InkWell),
        ).first,
      );
      expect(ctaSize.height, greaterThanOrEqualTo(48));

      final studentTabSize = tester.getSize(
        find.ancestor(
          of: find.text('Students'),
          matching: find.byType(InkWell),
        ).first,
      );
      expect(studentTabSize.height, greaterThanOrEqualTo(48));

      final alumniTabSize = tester.getSize(
        find.ancestor(
          of: find.text('Alumni'),
          matching: find.byType(InkWell),
        ).first,
      );
      expect(alumniTabSize.height, greaterThanOrEqualTo(48));

      final helpTargetSize = tester.getSize(
        find.ancestor(
          of: find.textContaining('Contact admins'),
          matching: find.byType(InkWell),
        ).first,
      );
      expect(helpTargetSize.height, greaterThanOrEqualTo(48));

      final honorTargetSize = tester.getSize(
        find.ancestor(
          of: find.text('Terms'),
          matching: find.byType(InkWell),
        ).first,
      );
      expect(honorTargetSize.height, greaterThanOrEqualTo(48));
    });

    testWidgets('tapping Google CTA navigates to onboarding identity via GoRouter',
        (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final router = GoRouter(
        initialLocation: AppRoutes.signIn,
        routes: <RouteBase>[
          GoRoute(
            path: AppRoutes.signIn,
            builder: (context, state) => const SignInScreen(),
          ),
          GoRoute(
            path: AppRoutes.onboardingIdentity,
            builder: (context, state) =>
                const Scaffold(body: Center(child: Text('Onboarding Route'))),
          ),
        ],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            oauthServiceProvider.overrideWithValue(_FakeGoogleOAuthService()),
          ],
          child: MaterialApp.router(
            theme: TrashlyTheme.light,
            routerConfig: router,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Continue with NITW Google'));
      await tester.pumpAndSettle();

      expect(find.text('Onboarding Route'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('tapping Alumni shows Coming Soon without Google sign-in CTA',
        (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final router = GoRouter(
        initialLocation: AppRoutes.signIn,
        routes: <RouteBase>[
          GoRoute(
            path: AppRoutes.signIn,
            builder: (context, state) => const SignInScreen(),
          ),
          GoRoute(
            path: AppRoutes.onboardingIdentity,
            builder: (context, state) =>
                const Scaffold(body: Center(child: Text('Onboarding Route'))),
          ),
        ],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            oauthServiceProvider.overrideWithValue(_FakeGoogleOAuthService()),
          ],
          child: MaterialApp.router(
            theme: TrashlyTheme.light,
            routerConfig: router,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Alumni'));
      await tester.pumpAndSettle();

      expect(find.text('Alumni login is coming soon'), findsOneWidget);
      expect(find.text('Continue with Google'), findsNothing);
      expect(find.text('Onboarding Route'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('displays error card when non-NITW email is rejected',
        (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            oauthServiceProvider.overrideWithValue(
              _FakeGoogleOAuthService(
                shouldSucceed: false,
                errorMessage: "Expected '@student.nitw.ac.in'.",
              ),
            ),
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

      expect(find.text("Expected '@student.nitw.ac.in'."), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
