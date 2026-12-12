import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trashly/core/router/app_routes.dart';
import 'package:trashly/core/theme/app_colors.dart';
import 'package:trashly/core/theme/app_theme.dart';
import 'package:trashly/core/widgets/trashly_shell_scaffold.dart';
import 'package:trashly/features/connect/presentation/screens/campus_connect_screen.dart';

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
            expect(find.text('Connect'), findsOneWidget);
            expect(find.text('Verified Students'), findsOneWidget);
            expect(find.text('@coffee_at_2am'), findsOneWidget);
            expect(find.text('CURRENTLY WATCHING'), findsOneWidget);
            expect(find.text('Dune Part Two & Severance'), findsOneWidget);
            expect(find.text('FAVORITE CAMPUS SPOT'), findsOneWidget);
            expect(find.text('Library terrace after 8 PM'), findsOneWidget);
            expect(find.text('Vibe & Interests'), findsOneWidget);
            expect(find.text('🌙 Night Owl'), findsOneWidget);
            expect(
              find.text('Real identity stays private until mutual reveal'),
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
        'connect_messages_button',
        'connect_filter_button',
        'connect_more_button',
        'connect_pass_button',
        'connect_wave_button',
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

      final themeToggleSize = tester.getSize(
        find.byType(TrashlyThemeToggleButton),
      );
      expect(themeToggleSize.width, greaterThanOrEqualTo(48));
      expect(themeToggleSize.height, greaterThanOrEqualTo(48));

      expect(find.bySemanticsLabel('Pass'), findsOneWidget);
      expect(find.bySemanticsLabel('Wave'), findsOneWidget);
      expect(find.bySemanticsLabel('Like'), findsOneWidget);
    });
  });

  group('CampusConnectScreen interactions', () {
    testWidgets('Pass, Wave, Like, end-of-deck, and Review Profiles work',
        (tester) async {
      await _pumpConnectScreen(tester, viewport: const Size(412, 915));

      expect(find.text('@coffee_at_2am'), findsOneWidget);

      // Wave keeps card active and shows feedback.
      await tester.tap(find.byKey(const ValueKey<String>('connect_wave_button')));
      await tester.pumpAndSettle();
      expect(find.text('@coffee_at_2am'), findsOneWidget);
      expect(find.text('Waved at @coffee_at_2am'), findsOneWidget);

      // Pass advances to @botanics_dept.
      await tester.tap(find.byKey(const ValueKey<String>('connect_pass_button')));
      await tester.pumpAndSettle();
      expect(find.text('@botanics_dept'), findsOneWidget);

      // Like advances to @zero_gravity.
      await tester.tap(find.byKey(const ValueKey<String>('connect_like_button')));
      await tester.pumpAndSettle();
      expect(find.text('@zero_gravity'), findsOneWidget);

      // Like @zero_gravity (mutual match candidate) exhausts deck.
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

    testWidgets('Filter sheet switches audience filter cleanly', (tester) async {
      await _pumpConnectScreen(tester, viewport: const Size(412, 915));

      await tester.tap(find.byKey(const ValueKey<String>('connect_filter_button')));
      await tester.pumpAndSettle();

      expect(find.text('Filter Campus Profiles'), findsOneWidget);
      await tester.tap(find.text('STEM & Outdoors'));
      await tester.pumpAndSettle();

      expect(find.text('STEM & Outdoors'), findsOneWidget);
      expect(find.text('@botanics_dept'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'disposing CampusConnectScreen while filter sheet is open does not throw StateError on resolve',
        (tester) async {
      final showConnect = ValueNotifier<bool>(true);
      addTearDown(showConnect.dispose);

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: TrashlyTheme.light,
            darkTheme: TrashlyTheme.dark,
            home: ValueListenableBuilder<bool>(
              valueListenable: showConnect,
              builder: (_, isVisible, _) {
                if (isVisible) {
                  return const CampusConnectScreen();
                }
                return const Scaffold(
                  body: Center(child: Text('Replaced Screen')),
                );
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey<String>('connect_filter_button')));
      await tester.pumpAndSettle();
      expect(find.text('Filter Campus Profiles'), findsOneWidget);

      // Replace/dispose CampusConnectScreen while the modal bottom sheet is open.
      showConnect.value = false;
      await tester.pumpAndSettle();
      expect(find.byType(CampusConnectScreen), findsNothing);
      expect(find.text('Filter Campus Profiles'), findsOneWidget);

      // Resolve the sheet by picking a different filter; mounted guard must prevent StateError.
      await tester.tap(find.text('STEM & Outdoors'));
      await tester.pumpAndSettle();

      expect(find.text('Replaced Screen'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('more_horiz options sheet supports Wave, Hide, Report, and Cancel',
        (tester) async {
      await _pumpConnectScreen(tester, viewport: const Size(412, 915));

      await tester.tap(find.byKey(const ValueKey<String>('connect_more_button')));
      await tester.pumpAndSettle();

      expect(find.text('Profile Options'), findsOneWidget);
      expect(find.text('Send Quick Wave'), findsOneWidget);
      expect(find.text('Hide Profile'), findsOneWidget);
      expect(find.text('Report Profile'), findsOneWidget);

      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(find.text('@coffee_at_2am'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey<String>('connect_more_button')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Send Quick Wave'));
      await tester.pumpAndSettle();
      expect(find.text('Waved at @coffee_at_2am'), findsOneWidget);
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

    testWidgets('top bar navigation routes cleanly to Messages and Back',
        (tester) async {
      await _pumpConnectScreen(
        tester,
        viewport: const Size(412, 915),
        withRouter: true,
      );

      await tester.tap(find.byKey(const ValueKey<String>('connect_messages_button')));
      await tester.pumpAndSettle();

      expect(find.text('Messages Route Stub'), findsOneWidget);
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

    testWidgets('standalone messages button opens Connect & Messages info sheet',
        (tester) async {
      await _pumpConnectScreen(
        tester,
        viewport: const Size(360, 640),
        withRouter: false,
      );

      await tester.tap(find.byKey(const ValueKey<String>('connect_messages_button')));
      await tester.pumpAndSettle();

      expect(find.text('Connect & Messages'), findsOneWidget);
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();

      expect(find.text('Connect & Messages'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });

  group('Rebrand & de-slop verification', () {
    testWidgets('contains zero forbidden strings and zero drop shadows',
        (tester) async {
      await _pumpConnectScreen(tester, viewport: const Size(412, 915));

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

      // Verify zero BoxShadow on rendered DecoratedBox/Container widgets.
      final decoratedBoxes =
          tester.widgetList<DecoratedBox>(find.byType(DecoratedBox));
      for (final box in decoratedBoxes) {
        final dec = box.decoration;
        if (dec is BoxDecoration) {
          expect(dec.boxShadow ?? const <BoxShadow>[], isEmpty);
        }
      }
    });

    test('source files under lib/features/connect contain zero slop tokens', () {
      final connectDir = Directory('lib/features/connect');
      expect(connectDir.existsSync(), isTrue);

      final forbiddenPattern = RegExp(
        r'timepass|time pass|\bTP\b|9:41|142 anonymous|Plus Jakarta|Playfair|BoxShadow|animate-ping|animate-bounce',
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
  });
}
