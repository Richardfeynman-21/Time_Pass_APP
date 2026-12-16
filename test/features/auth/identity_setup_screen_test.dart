import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trashly/core/router/app_routes.dart';
import 'package:trashly/core/session/session_provider.dart';
import 'package:trashly/core/theme/app_theme.dart';
import 'package:trashly/core/widgets/trashly_icon_button.dart';
import 'package:trashly/core/widgets/trashly_shell_scaffold.dart';
import 'package:trashly/features/auth/domain/models/auth_models.dart';
import 'package:trashly/features/auth/presentation/screens/identity_setup_screen.dart';
import 'package:trashly/features/profile/domain/models/profile_models.dart';

import '../../helpers/fake_api_client.dart';

class _OnboardingSessionNotifier extends SessionNotifier {
  _OnboardingSessionNotifier(this._initial);

  final SessionState _initial;

  @override
  SessionState build() => _initial;
}

Future<void> _pumpIdentitySetup(
  WidgetTester tester, {
  Size viewport = const Size(360, 640),
  ThemeMode themeMode = ThemeMode.light,
  TextScaler textScaler = TextScaler.noScaling,
  EdgeInsets viewInsets = EdgeInsets.zero,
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

  final backend = TestBackendBundle(authenticated: true, onboarded: false);
  final seededSession = SessionState(
    status: SessionStatus.onboarding,
    verifiedProfile: VerifiedCampusProfile.fromJson(
      backend.adapter.verifiedProfileJson,
    ),
    user: const UserProfileState.empty().copyWith(handle: 'campus_owl_26'),
  );

  await tester.pumpWidget(
    ProviderScope(
      overrides: <Override>[
        sessionProvider.overrideWith(
          () => _OnboardingSessionNotifier(seededSession),
        ),
        ...backend.overrides,
      ],
      child: MaterialApp(
        theme: TrashlyTheme.light,
        darkTheme: TrashlyTheme.dark,
        themeMode: themeMode,
        builder: (context, child) {
          final mq = MediaQuery.of(context);
          return MediaQuery(
            data: mq.copyWith(
              textScaler: textScaler,
              viewInsets: viewInsets,
            ),
            child: child!,
          );
        },
        home: const IdentitySetupScreen(),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Finder _enterCampusButtonFinder() => find.ancestor(
      of: find.text('Enter Campus'),
      matching: find.byType(InkWell),
    ).first;

void main() {
  group('IdentitySetupScreen', () {
    for (final viewport in <Size>[
      const Size(360, 640),
      const Size(412, 915),
      const Size(600, 960),
      const Size(768, 1024),
    ]) {
      for (final mode in <ThemeMode>[ThemeMode.light, ThemeMode.dark]) {
        testWidgets(
            'renders cleanly without overflow at ${viewport.width.toInt()}x${viewport.height.toInt()} in $mode',
            (tester) async {
          await _pumpIdentitySetup(tester, viewport: viewport, themeMode: mode);

          expect(find.text('Step 2 of 2'), findsOneWidget);
          expect(find.text('Your Campus Identity'), findsOneWidget);
          expect(
            find.textContaining(
              RegExp('Verified From Google OAuth', caseSensitive: false),
            ),
            findsOneWidget,
          );
          expect(find.text('Permanently locked'), findsOneWidget);
          expect(find.text('Female'), findsOneWidget);
          expect(
            find.text("@student.nitw.ac.in · Class of '26"),
            findsOneWidget,
          );
          expect(find.text('Enter Campus'), findsOneWidget);
          expect(tester.takeException(), isNull);
        });
      }
    }

    testWidgets('respects SafeArea system top and bottom insets', (tester) async {
      await _pumpIdentitySetup(
        tester,
        viewport: const Size(360, 640),
        padding: const EdgeInsets.only(top: 24, bottom: 24),
      );

      expect(find.byType(SafeArea), findsWidgets);
      final backRect = tester.getRect(
        find.ancestor(
          of: find.byIcon(Icons.arrow_back_ios_new),
          matching: find.byType(TrashlyIconButton),
        ),
      );
      final toggleRect = tester.getRect(find.byType(TrashlyThemeToggleButton));
      final ctaRect = tester.getRect(_enterCampusButtonFinder());

      expect(backRect.top, greaterThanOrEqualTo(24));
      expect(toggleRect.top, greaterThanOrEqualTo(24));
      expect(ctaRect.bottom, lessThanOrEqualTo(640 - 24));
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'handles 1.3x/1.5x text scale and simulated keyboard viewInsets without overflow or occlusion',
        (tester) async {
      await _pumpIdentitySetup(
        tester,
        viewport: const Size(360, 640),
        textScaler: const TextScaler.linear(1.3),
      );
      expect(tester.takeException(), isNull);

      await _pumpIdentitySetup(
        tester,
        viewport: const Size(360, 640),
        textScaler: const TextScaler.linear(1.5),
      );
      expect(tester.takeException(), isNull);

      await _pumpIdentitySetup(
        tester,
        viewport: const Size(360, 640),
        textScaler: const TextScaler.linear(1.3),
        viewInsets: const EdgeInsets.only(bottom: 300),
      );

      final fieldFinder = find.byType(TextField);
      final ctaFinder = _enterCampusButtonFinder();
      await tester.ensureVisible(fieldFinder);
      await tester.pumpAndSettle();
      expect(tester.getRect(fieldFinder).bottom, lessThanOrEqualTo(340));

      await tester.ensureVisible(ctaFinder);
      await tester.pumpAndSettle();
      expect(tester.getRect(ctaFinder).bottom, lessThanOrEqualTo(340));
      expect(tester.takeException(), isNull);
    });

    testWidgets('contains zero banned legacy or AI-slop strings', (tester) async {
      await _pumpIdentitySetup(tester);

      const banned = <String>[
        'TimePass',
        'Time Pass',
        'Time pass',
        'TP',
        '9:41',
        'why 9:41',
        'Zero-Knowledge',
        'Zero-Knowledge Architecture',
        'Cryptographic',
        'cryptographic campus token',
      ];
      for (final term in banned) {
        expect(find.textContaining(term), findsNothing, reason: 'Found $term');
      }
    });

    testWidgets(
        'live handle validation enforces empty, 3-char lower bound, special char filter, max 20 chars, and taken state',
        (tester) async {
      await _pumpIdentitySetup(tester, viewport: const Size(412, 915));

      expect(find.text('Available'), findsOneWidget);
      final fieldFinder = find.byType(TextField);
      expect(fieldFinder, findsOneWidget);

      await tester.enterText(fieldFinder, '');
      await tester.pumpAndSettle();
      expect(find.text('Too short'), findsOneWidget);
      expect(
        tester.widget<InkWell>(_enterCampusButtonFinder()).onTap,
        isNull,
      );

      await tester.enterText(fieldFinder, 'ab');
      await tester.pumpAndSettle();

      expect(find.text('Too short'), findsOneWidget);
      expect(find.text('Available'), findsNothing);
      expect(
        tester.widget<InkWell>(_enterCampusButtonFinder()).onTap,
        isNull,
      );

      await tester.enterText(fieldFinder, 'nit');
      await tester.pump(const Duration(milliseconds: 420));
      await tester.pumpAndSettle();
      expect(find.text('Available'), findsOneWidget);
      expect(
        tester.widget<InkWell>(_enterCampusButtonFinder()).onTap,
        isNotNull,
      );

      await tester.enterText(fieldFinder, 'admin');
      await tester.pump(const Duration(milliseconds: 420));
      await tester.pumpAndSettle();
      expect(find.text('Taken'), findsOneWidget);
      expect(
        tester.widget<InkWell>(_enterCampusButtonFinder()).onTap,
        isNull,
      );

      await tester.enterText(fieldFinder, 'bad!@#handle_1234567890123');
      await tester.pump(const Duration(milliseconds: 420));
      await tester.pumpAndSettle();
      final currentText = tester.widget<TextField>(fieldFinder).controller!.text;
      expect(currentText, 'badhandle_1234567890');
      expect(currentText.length, 20);
      expect(find.text('Available'), findsOneWidget);
      expect(
        tester.widget<InkWell>(_enterCampusButtonFinder()).onTap,
        isNotNull,
      );
    });

    testWidgets('Regenerate and quick-pick chips update the text field',
        (tester) async {
      await _pumpIdentitySetup(tester, viewport: const Size(412, 915));

      TextField field() => tester.widget<TextField>(find.byType(TextField));
      final initialText = field().controller!.text;
      expect(initialText, 'campus_owl_26');

      for (final chipHandle in <String>[
        'silent_spark',
        'mess_critic',
        'library_ghost',
      ]) {
        await tester.ensureVisible(find.text('@$chipHandle'));
        await tester.tap(find.text('@$chipHandle'));
        await tester.pumpAndSettle();
        expect(field().controller!.text, chipHandle);
        expect(find.text('Available'), findsOneWidget);
      }

      final beforeRegenerate = field().controller!.text;
      await tester.tap(find.text('Regenerate'));
      await tester.pumpAndSettle();
      expect(field().controller!.text, isNot(equals(beforeRegenerate)));
      expect(find.text('Available'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('interactive touch targets satisfy >= 48dp minimum size',
        (tester) async {
      await _pumpIdentitySetup(tester, viewport: const Size(412, 915));

      final backButtonFinder = find.ancestor(
        of: find.byIcon(Icons.arrow_back_ios_new),
        matching: find.byType(TrashlyIconButton),
      );
      final backSize = tester.getSize(backButtonFinder);
      expect(backSize.width, greaterThanOrEqualTo(48));
      expect(backSize.height, greaterThanOrEqualTo(48));

      final themeToggleSize =
          tester.getSize(find.byType(TrashlyThemeToggleButton));
      expect(themeToggleSize.width, greaterThanOrEqualTo(48));
      expect(themeToggleSize.height, greaterThanOrEqualTo(48));

      final regenerateSize = tester.getSize(
        find.ancestor(
          of: find.text('Regenerate'),
          matching: find.byType(InkWell),
        ).first,
      );
      expect(regenerateSize.height, greaterThanOrEqualTo(48));

      for (final chip in <String>[
        '@silent_spark',
        '@mess_critic',
        '@library_ghost',
      ]) {
        final chipSize = tester.getSize(
          find.ancestor(
            of: find.text(chip),
            matching: find.byType(InkWell),
          ).first,
        );
        expect(chipSize.height, greaterThanOrEqualTo(48));
        expect(chipSize.width, greaterThanOrEqualTo(48));
      }

      final ctaSize = tester.getSize(_enterCampusButtonFinder());
      expect(ctaSize.height, greaterThanOrEqualTo(48));
    });

    testWidgets('Enter Campus navigates to /feed and Back returns to /sign-in',
        (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final router = GoRouter(
        initialLocation: AppRoutes.onboardingIdentity,
        routes: <RouteBase>[
          GoRoute(
            path: AppRoutes.signIn,
            builder: (context, state) =>
                const Scaffold(body: Center(child: Text('Sign In Route'))),
          ),
          GoRoute(
            path: AppRoutes.onboardingIdentity,
            builder: (context, state) => const IdentitySetupScreen(),
          ),
          GoRoute(
            path: AppRoutes.feed,
            builder: (context, state) =>
                const Scaffold(body: Center(child: Text('Feed Route'))),
          ),
        ],
      );
      addTearDown(router.dispose);

      final backend = TestBackendBundle(authenticated: true, onboarded: false);
      final seededSession = SessionState(
        status: SessionStatus.onboarding,
        verifiedProfile: VerifiedCampusProfile.fromJson(
          backend.adapter.verifiedProfileJson,
        ),
        user: const UserProfileState.empty().copyWith(handle: 'campus_owl_26'),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: <Override>[
            sessionProvider.overrideWith(
              () => _OnboardingSessionNotifier(seededSession),
            ),
            ...backend.overrides,
          ],
          child: MaterialApp.router(
            theme: TrashlyTheme.light,
            routerConfig: router,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Enter Campus'));
      await tester.pumpAndSettle();
      expect(find.text('Feed Route'), findsOneWidget);

      router.go(AppRoutes.onboardingIdentity);
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.arrow_back_ios_new));
      await tester.pumpAndSettle();
      expect(find.text('Sign In Route'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
