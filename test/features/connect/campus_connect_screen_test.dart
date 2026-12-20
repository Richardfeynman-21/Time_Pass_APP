import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trashly/core/router/app_routes.dart';
import 'package:trashly/core/theme/app_colors.dart';
import 'package:trashly/core/theme/app_theme.dart';
import 'package:trashly/core/widgets/trashly_shell_scaffold.dart';
import 'package:trashly/features/connect/domain/models/connect_models.dart';
import 'package:trashly/features/connect/presentation/screens/campus_connect_screen.dart';
import 'package:trashly/features/connect/presentation/screens/connect_requests_screen.dart';
import 'package:trashly/features/connect/presentation/screens/mutual_match_screen.dart';
import 'package:trashly/features/connect/presentation/widgets/connect_deck_loading_view.dart';

import '../../helpers/fake_api_client.dart';

Future<void> _pumpConnectScreen(
  WidgetTester tester, {
  Size viewport = const Size(360, 640),
  ThemeMode themeMode = ThemeMode.light,
  double textScale = 1.0,
  EdgeInsets viewInsets = EdgeInsets.zero,
  EdgeInsets viewPadding = const EdgeInsets.only(top: 24, bottom: 24),
  bool withRouter = false,
}) async {
  tester.view.physicalSize = viewport;
  tester.view.devicePixelRatio = 1.0;
  tester.view.viewPadding = FakeViewPadding(
    left: viewPadding.left,
    top: viewPadding.top,
    right: viewPadding.right,
    bottom: viewPadding.bottom,
  );
  tester.view.padding = FakeViewPadding(
    left: viewPadding.left,
    top: viewPadding.top,
    right: viewPadding.right,
    bottom: viewPadding.bottom,
  );
  tester.view.viewInsets = FakeViewPadding(
    left: viewInsets.left,
    top: viewInsets.top,
    right: viewInsets.right,
    bottom: viewInsets.bottom,
  );
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
    tester.view.resetViewPadding();
    tester.view.resetPadding();
    tester.view.resetViewInsets();
  });

  Widget wrapMediaQuery(Widget child) {
    return Builder(
      builder: (context) {
        final mq = MediaQuery.of(context);
        return MediaQuery(
          data: mq.copyWith(textScaler: TextScaler.linear(textScale)),
          child: child,
        );
      },
    );
  }

  final backend = TestBackendBundle();
  if (withRouter) {
    final router = GoRouter(
      initialLocation: AppRoutes.connect,
      routes: <RouteBase>[
        GoRoute(
          path: AppRoutes.connect,
          builder: (_, _) => const CampusConnectScreen(),
        ),
        GoRoute(
          path: AppRoutes.messages,
          builder: (_, _) => const Scaffold(
            body: Center(child: Text('Messages Route Stub')),
          ),
        ),
        GoRoute(
          path: AppRoutes.profile,
          builder: (_, _) => const Scaffold(
            body: Center(child: Text('Profile Route Stub')),
          ),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: backend.overrides,
        child: MaterialApp.router(
          theme: TrashlyTheme.light,
          darkTheme: TrashlyTheme.dark,
          themeMode: themeMode,
          routerConfig: router,
          builder: (_, child) => wrapMediaQuery(child!),
        ),
      ),
    );
  } else {
    await tester.pumpWidget(
      ProviderScope(
        overrides: backend.overrides,
        child: MaterialApp(
          theme: TrashlyTheme.light,
          darkTheme: TrashlyTheme.dark,
          themeMode: themeMode,
          builder: (_, child) => wrapMediaQuery(child!),
          home: const CampusConnectScreen(),
        ),
      ),
    );
  }

  await tester.pumpAndSettle();
}

void main() {
  group('CampusConnectScreen layout & theme matrix', () {
    for (final viewport in <Size>[
      const Size(360, 640),
      const Size(412, 915),
      const Size(600, 960),
    ]) {
      for (final mode in <ThemeMode>[ThemeMode.light, ThemeMode.dark]) {
        testWidgets(
          'renders cleanly without overflow at ${viewport.width.toInt()}x${viewport.height.toInt()} in $mode',
          (tester) async {
            await _pumpConnectScreen(
              tester,
              viewport: viewport,
              themeMode: mode,
            );

            expect(find.text('Campus Connect'), findsOneWidget);
            expect(find.text('Trashly'), findsOneWidget);
            expect(find.text('Verified Students'), findsNothing);
            expect(find.text('@coffee_at_2am'), findsOneWidget);
            expect(find.text('CURRENTLY WATCHING'), findsOneWidget);
            expect(find.text('Dune Part Two & Severance'), findsOneWidget);
            expect(find.text('FAVORITE CAMPUS SPOT'), findsOneWidget);
            expect(
              find.text('Library terrace right after midnight rain'),
              findsOneWidget,
            );
            expect(find.text('VIBE & INTERESTS'), findsOneWidget);
            expect(find.text('Night Owl'), findsOneWidget);
            expect(
              find.text('Real identity encrypted until mutual reveal'),
              findsOneWidget,
            );
            expect(tester.takeException(), isNull);
          },
        );
      }
    }

    testWidgets('uses Obsidian Dark #000000 canvas and #FF2E2E Like CTA',
        (tester) async {
      await _pumpConnectScreen(
        tester,
        viewport: const Size(412, 915),
        themeMode: ThemeMode.dark,
      );

      final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
      expect(scaffold.resizeToAvoidBottomInset, isTrue);

      final scaffoldContext = tester.element(find.byType(Scaffold));
      expect(
        Theme.of(scaffoldContext).scaffoldBackgroundColor,
        AppColors.darkCanvas,
      );

      final likeContainerFinder = find.descendant(
        of: find.byKey(const ValueKey<String>('connect_like_button')),
        matching: find.byType(Container),
      );
      final likeContainer = tester.widget<Container>(likeContainerFinder.first);
      final decoration = likeContainer.decoration as BoxDecoration?;
      expect(decoration?.color, AppColors.darkPrimaryAccent);
      expect(tester.takeException(), isNull);
    });

    testWidgets('handles 1.3x textScaler at 360x640 and 600x960 without overflow',
        (tester) async {
      for (final viewport in <Size>[
        const Size(360, 640),
        const Size(600, 960),
      ]) {
        await _pumpConnectScreen(
          tester,
          viewport: viewport,
          textScale: 1.3,
        );

        expect(find.text('Campus Connect'), findsOneWidget);
        expect(find.text('@coffee_at_2am'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets('handles keyboard viewInsets bottom=300 at 360x640 without overflow',
        (tester) async {
      await _pumpConnectScreen(
        tester,
        viewport: const Size(360, 640),
        viewInsets: const EdgeInsets.only(bottom: 300),
      );

      expect(find.text('Campus Connect'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('respects SafeArea system insets at top=24 and bottom=24',
        (tester) async {
      await _pumpConnectScreen(
        tester,
        viewport: const Size(412, 915),
        viewPadding: const EdgeInsets.only(top: 24, bottom: 24),
      );

      expect(find.byType(SafeArea), findsOneWidget);
      final backRect = tester.getRect(
        find.byKey(const ValueKey<String>('connect_back_button')),
      );
      final likeRect = tester.getRect(
        find.byKey(const ValueKey<String>('connect_like_button')),
      );
      expect(backRect.top, greaterThanOrEqualTo(24));
      expect(likeRect.bottom, lessThanOrEqualTo(915 - 24));
      expect(tester.takeException(), isNull);
    });
  });

  group('CampusConnectScreen accessibility & touch targets', () {
    testWidgets('enforces >= 48x48dp interactive hitboxes on all controls',
        (tester) async {
      await _pumpConnectScreen(tester, viewport: const Size(412, 915));

      final keys = <String>[
        'connect_back_button',
        'connect_requests_button',
        'connect_more_button',
        'connect_pass_button',
        'connect_like_button',
      ];

      for (final keyName in keys) {
        final finder = find.byKey(ValueKey<String>(keyName));
        expect(finder, findsOneWidget, reason: 'Missing $keyName');
        final size = tester.getSize(finder);
        expect(
          size.width,
          greaterThanOrEqualTo(48),
          reason: '$keyName width < 48',
        );
        expect(
          size.height,
          greaterThanOrEqualTo(48),
          reason: '$keyName height < 48',
        );
      }

      final profileBtnSize = tester.getSize(
        find.byType(StitchProfileHeaderButton),
      );
      expect(profileBtnSize.width, greaterThanOrEqualTo(48));
      expect(profileBtnSize.height, greaterThanOrEqualTo(48));

      expect(find.bySemanticsLabel('Pass'), findsOneWidget);
      expect(find.byKey(const ValueKey<String>('connect_wave_button')), findsNothing);
      expect(find.bySemanticsLabel('Wave'), findsNothing);
      expect(find.bySemanticsLabel('Like'), findsOneWidget);
    });
  });

  group('CampusConnectScreen interactions', () {
    testWidgets('Pass, Like, end-of-deck, and Review Profiles work without Wave',
        (tester) async {
      await _pumpConnectScreen(tester, viewport: const Size(412, 915));

      expect(find.text('@coffee_at_2am'), findsOneWidget);
      expect(find.byKey(const ValueKey<String>('connect_wave_button')), findsNothing);

      // Pass advances to @botanics_dept.
      await tester.tap(find.byKey(const ValueKey<String>('connect_pass_button')));
      await tester.pumpAndSettle();
      expect(find.text('@botanics_dept'), findsOneWidget);

      // Like advances to @zero_gravity.
      await tester.tap(find.byKey(const ValueKey<String>('connect_like_button')));
      await tester.pumpAndSettle();
      expect(find.text('@zero_gravity'), findsOneWidget);

      // Like @zero_gravity exhausts deck.
      await tester.tap(find.byKey(const ValueKey<String>('connect_like_button')));
      await tester.pumpAndSettle();
      expect(find.text("You're all caught up"), findsOneWidget);
      expect(find.text('Review Profiles'), findsOneWidget);

      // Review Profiles resets back to @coffee_at_2am.
      await tester.tap(find.text('Review Profiles'));
      await tester.pumpAndSettle();
      expect(find.text('@coffee_at_2am'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Connect Requests button opens ConnectRequestsScreen with accept/decline',
        (tester) async {
      await _pumpConnectScreen(tester, viewport: const Size(412, 915));

      expect(find.text('Connect Requests'), findsOneWidget);
      expect(find.text('2 new'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey<String>('connect_requests_button')));
      await tester.pumpAndSettle();

      expect(find.byType(ConnectRequestsScreen), findsOneWidget);
      expect(find.text('@midnight_synth'), findsOneWidget);
      expect(find.text('@golden_hour_lens'), findsOneWidget);

      await tester.tap(
        find.byKey(const ValueKey<String>('connect_request_decline_req_2')),
      );
      await tester.pumpAndSettle();
      expect(find.text('@golden_hour_lens'), findsNothing);
      expect(find.text('@midnight_synth'), findsOneWidget);

      await tester.tap(
        find.byKey(const ValueKey<String>('connect_request_accept_req_1')),
      );
      await tester.pumpAndSettle();
      expect(find.text("It's a match"), findsOneWidget);
      expect(find.text('Start chatting anonymously'), findsOneWidget);
      expect(find.text('Keep swiping'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'ConnectRequestsScreen shows Mutual Reveal Requests filter and allows accepting',
        (tester) async {
      await _pumpConnectScreen(tester, viewport: const Size(412, 915));

      await tester.tap(find.byKey(const ValueKey<String>('connect_requests_button')));
      await tester.pumpAndSettle();

      await tester.tap(
        find.byKey(const ValueKey<String>('requests_filter_mutual_reveal')),
      );
      await tester.pumpAndSettle();

      expect(find.text('Mutual Reveal Requests'), findsOneWidget);
      expect(find.text('@midnight_synth'), findsNothing);
      expect(find.text('@night_owl_404'), findsOneWidget);

      await tester.tap(
        find.byKey(const ValueKey<String>('mutual_reveal_accept_3')),
      );
      await tester.pumpAndSettle();

      expect(find.text('Identity Revealed'), findsOneWidget);
      expect(find.textContaining("Rohan K. (ME '25)"), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('strict deck gate blocks viewing profiles until deck is created',
        (tester) async {
      final backend = TestBackendBundle(onboarded: false);
      await tester.pumpWidget(
        ProviderScope(
          overrides: backend.overrides,
          child: const MaterialApp(
            home: CampusConnectScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Create your Match Deck first'), findsOneWidget);
      expect(
        find.byKey(const ValueKey<String>('create_deck_gate_cta')),
        findsOneWidget,
      );
      expect(find.text('@coffee_at_2am'), findsNothing);
      expect(find.byKey(const ValueKey<String>('connect_like_button')), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('more_horiz options sheet supports Hide, Report, and Cancel (no Wave)',
        (tester) async {
      await _pumpConnectScreen(tester, viewport: const Size(412, 915));

      await tester.tap(find.byKey(const ValueKey<String>('connect_more_button')));
      await tester.pumpAndSettle();

      expect(find.text('Profile Options'), findsOneWidget);
      expect(find.text('Send Quick Wave'), findsNothing);
      expect(find.text('Hide Profile'), findsOneWidget);
      expect(find.text('Report Profile'), findsOneWidget);

      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(find.text('@coffee_at_2am'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey<String>('connect_more_button')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Hide Profile'));
      await tester.pumpAndSettle();
      expect(find.text('@botanics_dept'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey<String>('connect_more_button')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Report Profile'));
      await tester.pumpAndSettle();
      expect(find.text('Reported @botanics_dept for review'), findsOneWidget);
      expect(find.text('@zero_gravity'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('top bar profile button routes cleanly to Profile',
        (tester) async {
      await _pumpConnectScreen(
        tester,
        viewport: const Size(412, 915),
        withRouter: true,
      );

      await tester.tap(find.byType(StitchProfileHeaderButton));
      await tester.pumpAndSettle();

      expect(find.text('Profile Route Stub'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('back button routes to Messages fallback at root when router present',
        (tester) async {
      await _pumpConnectScreen(
        tester,
        viewport: const Size(412, 915),
        withRouter: true,
      );

      await tester.tap(find.byKey(const ValueKey<String>('connect_back_button')));
      await tester.pumpAndSettle();

      expect(find.text('Messages Route Stub'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('Rebrand & de-slop verification', () {
    testWidgets('contains zero forbidden strings and zero dark-mode drop shadows',
        (tester) async {
      await _pumpConnectScreen(
        tester,
        viewport: const Size(412, 915),
        themeMode: ThemeMode.dark,
      );

      const forbiddenTexts = <String>[
        'TimePass',
        'Time Pass',
        'Time pass',
        '9:41',
        'why 9:41',
        '142 anonymous matches sparked tonight',
      ];
      for (final text in forbiddenTexts) {
        expect(find.textContaining(text), findsNothing);
      }

      // Verify zero Material elevation > 0 on rendered cards/surfaces.
      final materials = tester.widgetList<Material>(find.byType(Material));
      for (final material in materials) {
        expect(material.elevation, 0);
      }
    });

    test('source files under lib/features/connect contain zero slop tokens', () {
      final connectDir = Directory('lib/features/connect');
      expect(connectDir.existsSync(), isTrue);

      final forbiddenPattern = RegExp(
        r'timepass|time pass|\bTP\b|9:41|142 anonymous|animate-ping|animate-bounce',
        caseSensitive: false,
      );

      for (final entity in connectDir.listSync(recursive: true)) {
        if (entity is File && entity.path.endsWith('.dart')) {
          final content = entity.readAsStringSync();
          expect(
            forbiddenPattern.hasMatch(content),
            isFalse,
            reason: 'Forbidden slop pattern found in ${entity.path}',
          );
        }
      }
    });

    testWidgets(
      'ConnectDeckLoadingView and MutualMatchScreen render cleanly at 360x640 in light and dark themes',
      (tester) async {
        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        for (final theme in <ThemeData>[TrashlyTheme.light, TrashlyTheme.dark]) {
          await tester.pumpWidget(
            MaterialApp(
              theme: theme,
              home: const Scaffold(
                body: SingleChildScrollView(
                  padding: EdgeInsets.all(16),
                  child: ConnectDeckLoadingView(),
                ),
              ),
            ),
          );
          await tester.pump();
          expect(
            find.bySemanticsLabel('Loading campus connect deck'),
            findsOneWidget,
          );
          expect(tester.takeException(), isNull);

          await tester.pumpWidget(
            ProviderScope(
              child: MaterialApp(
                theme: theme,
                home: MutualMatchScreen(
                  profile: const ConnectProfile(
                    id: 'match_demo',
                    emoji: '☕',
                    handle: '@coffee_at_2am',
                    genderSymbol: '♀',
                    genderLabel: 'Female',
                    verificationLabel: 'Verified',
                    prompts: <ConnectPrompt>[
                      ConnectPrompt(
                        label: 'CAMPUS SPOT',
                        answer: 'Library terrace after 8 PM',
                        icon: Icons.local_cafe_outlined,
                      ),
                    ],
                    vibeTags: <String>['Night Owl'],
                    audienceTags: <ConnectAudienceFilter>{
                      ConnectAudienceFilter.verifiedStudents,
                    },
                  ),
                  onMessagePressed: () {},
                  onKeepSwiping: () {},
                ),
              ),
            ),
          );
          await tester.pump();
          expect(find.text("It's a match"), findsOneWidget);
          expect(find.text('Start chatting anonymously'), findsOneWidget);
          expect(find.text('Keep swiping'), findsOneWidget);
          expect(tester.takeException(), isNull);
        }
      },
    );
  });
}
