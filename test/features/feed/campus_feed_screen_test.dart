import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trashly/core/router/app_routes.dart';
import 'package:trashly/core/theme/app_spacing.dart';
import 'package:trashly/core/theme/app_theme.dart';
import 'package:trashly/core/widgets/trashly_button.dart';
import 'package:trashly/core/widgets/trashly_icon_button.dart';
import 'package:trashly/core/widgets/trashly_shell_scaffold.dart';
import 'package:trashly/features/feed/presentation/screens/campus_feed_screen.dart';
import 'package:trashly/features/feed/presentation/widgets/feed_filter_strip.dart';

import '../../helpers/fake_api_client.dart';

Future<void> _pumpFeed(
  WidgetTester tester, {
  Size viewport = const Size(360, 640),
  ThemeMode themeMode = ThemeMode.light,
  double textScale = 1.0,
  EdgeInsets viewInsets = EdgeInsets.zero,
  bool embeddedInShell = false,
}) async {
  tester.view.physicalSize = viewport;
  tester.view.devicePixelRatio = 1.0;
  tester.view.viewInsets = FakeViewPadding(
    left: viewInsets.left,
    top: viewInsets.top,
    right: viewInsets.right,
    bottom: viewInsets.bottom,
  );
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
    tester.view.resetViewInsets();
  });

  final Widget child = embeddedInShell
      ? TrashlyShellScaffold(
          selectedIndex: 0,
          title: 'Campus Feed',
          onDestinationSelected: (_) {},
          body: const CampusFeedScreen(embeddedInShell: true),
        )
      : const CampusFeedScreen(embeddedInShell: false);

  final backend = TestBackendBundle();
  await tester.pumpWidget(
    ProviderScope(
      overrides: backend.overrides,
      child: MaterialApp(
        theme: TrashlyTheme.light,
        darkTheme: TrashlyTheme.dark,
        themeMode: themeMode,
        builder: (context, appChild) {
          final mq = MediaQuery.of(context);
          return MediaQuery(
            data: mq.copyWith(textScaler: TextScaler.linear(textScale)),
            child: appChild!,
          );
        },
        home: child,
      ),
    ),
  );
  await tester.pumpAndSettle(const Duration(seconds: 2));
}

void _assertNoLegacyBrandOrSlop(WidgetTester tester) {
  final allTexts = <String>[];
  for (final element in find.byType(Text).evaluate()) {
    final t = element.widget as Text;
    final data = t.data ?? t.textSpan?.toPlainText() ?? '';
    if (data.isNotEmpty) allTexts.add(data);
  }
  final joined = allTexts.join('\n');
  expect(
    RegExp(r'time[\s_-]*pass', caseSensitive: false).hasMatch(joined),
    isFalse,
    reason: 'Legacy TimePass string found in feed UI',
  );
  expect(
    RegExp(r'\bTP\b').hasMatch(joined),
    isFalse,
    reason: 'Legacy TP badge found in feed UI',
  );
  expect(joined.contains('IIT-M Zone'), isFalse);
  expect(joined.contains('9:41'), isFalse);
  expect(joined.contains('Campus Mesh Active'), isFalse);
}

void main() {
  group('CampusFeedScreen layout, theme & accessibility', () {
    testWidgets(
        'renders without overflow across 360x640, 412x915, 600x960 in Light and Dark themes',
        (tester) async {
      for (final viewport in <Size>[
        const Size(360, 640),
        const Size(412, 915),
        const Size(600, 960),
      ]) {
        for (final mode in <ThemeMode>[ThemeMode.light, ThemeMode.dark]) {
          await _pumpFeed(
            tester,
            viewport: viewport,
            themeMode: mode,
            embeddedInShell: true,
          );

          expect(find.text('Campus'), findsWidgets);
          expect(find.text('Live'), findsOneWidget);
          expect(find.byType(FloatingActionButton), findsOneWidget);
          expect(find.byType(AppBar), findsOneWidget);

          if (viewport.width < 600) {
            expect(find.byType(NavigationBar), findsOneWidget);
            expect(find.byType(NavigationRail), findsNothing);
          } else {
            expect(find.byType(NavigationRail), findsOneWidget);
            expect(find.byType(NavigationBar), findsNothing);
          }

          _assertNoLegacyBrandOrSlop(tester);
          expect(tester.takeException(), isNull);
        }
      }
    });

    testWidgets(
        'renders cleanly at 1.3x and 1.5x text scale on 360x640 without overflow',
        (tester) async {
      for (final scale in <double>[1.3, 1.5]) {
        await _pumpFeed(
          tester,
          viewport: const Size(360, 640),
          textScale: scale,
          embeddedInShell: true,
        );

        expect(find.text('Campus'), findsWidgets);
        expect(find.text('All'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets('standalone mode includes SafeArea and single AppBar',
        (tester) async {
      await _pumpFeed(
        tester,
        viewport: const Size(360, 640),
        embeddedInShell: false,
      );

      expect(find.byType(SafeArea), findsWidgets);
      expect(find.byType(AppBar), findsOneWidget);
      expect(find.byType(NavigationBar), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('interactive buttons meet >= 48x48dp minimum touch targets',
        (tester) async {
      await _pumpFeed(
        tester,
        viewport: const Size(360, 640),
        embeddedInShell: true,
      );

      for (final element in find.byType(TrashlyIconButton).evaluate()) {
        final size = tester.getSize(find.byWidget(element.widget));
        expect(size.width, greaterThanOrEqualTo(AppSpacing.minTouchTarget));
        expect(size.height, greaterThanOrEqualTo(AppSpacing.minTouchTarget));
      }

      for (final element in find.byType(TrashlyButton).evaluate()) {
        final size = tester.getSize(find.byWidget(element.widget));
        expect(size.width, greaterThanOrEqualTo(AppSpacing.minTouchTarget));
        expect(size.height, greaterThanOrEqualTo(AppSpacing.minTouchTarget));
      }

      final fabSize = tester.getSize(find.byType(FloatingActionButton));
      expect(fabSize.width, greaterThanOrEqualTo(AppSpacing.minTouchTarget));
      expect(fabSize.height, greaterThanOrEqualTo(AppSpacing.minTouchTarget));
    });
  });

  group('CampusFeedScreen interactions & Compose sheet', () {
    testWidgets('filter pills filter feed stream and update cards',
        (tester) async {
      await _pumpFeed(tester, embeddedInShell: true);

      expect(find.text('@velvet_chai'), findsOneWidget);

      final filterScrollable = find.descendant(
        of: find.byType(FeedFilterStrip),
        matching: find.byType(Scrollable),
      );

      await tester.scrollUntilVisible(
        find.text('Confessions'),
        120,
        scrollable: filterScrollable,
      );
      await tester.ensureVisible(find.text('Confessions'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Confessions'));
      await tester.pumpAndSettle();
      expect(find.text('@quantum_drifter'), findsOneWidget);
      expect(find.text('@velvet_chai'), findsNothing);

      await tester.scrollUntilVisible(
        find.text('Whisper'),
        120,
        scrollable: filterScrollable,
      );
      await tester.ensureVisible(find.text('Whisper'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Whisper'));
      await tester.pumpAndSettle();
      expect(find.text('@echo_campus'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('All'),
        -120,
        scrollable: filterScrollable,
      );
      await tester.ensureVisible(find.text('All'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('All'));
      await tester.pumpAndSettle();
      expect(find.text('@velvet_chai'), findsOneWidget);
    });

    testWidgets('upvote and downvote toggle tabular score 142 -> 143 -> 142 -> 141',
        (tester) async {
      await _pumpFeed(tester, embeddedInShell: true);

      expect(find.text('142'), findsOneWidget);

      await tester.ensureVisible(find.byIcon(Icons.arrow_upward).first);
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.arrow_upward).first);
      await tester.pumpAndSettle();
      expect(find.text('143'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.arrow_upward).first);
      await tester.pumpAndSettle();
      expect(find.text('142'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.arrow_downward).first);
      await tester.pumpAndSettle();
      expect(find.text('141'), findsOneWidget);
    });

    testWidgets('inline Whisper card toggles play/pause state offline',
        (tester) async {
      await _pumpFeed(tester, embeddedInShell: true);

      final filterScrollable = find.descendant(
        of: find.byType(FeedFilterStrip),
        matching: find.byType(Scrollable),
      );
      await tester.scrollUntilVisible(
        find.text('Whisper'),
        120,
        scrollable: filterScrollable,
      );
      await tester.tap(find.text('Whisper'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.byIcon(Icons.play_arrow));
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.play_arrow), findsOneWidget);
      await tester.tap(find.byIcon(Icons.play_arrow));
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.pause), findsOneWidget);
      expect(find.text('Playing · 0:22'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.pause));
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.play_arrow), findsOneWidget);
    });

    testWidgets(
        'compose FAB opens keyboard-safe sheet, validates empty body, and publishes post',
        (tester) async {
      await _pumpFeed(
        tester,
        viewport: const Size(360, 640),
        embeddedInShell: true,
      );

      await tester.tap(find.byType(FloatingActionButton));
      await tester.pumpAndSettle();

      expect(find.text('New Campus Post'), findsOneWidget);

      // Simulate 300dp soft keyboard inset while sheet is open.
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      // Empty publish should show validation error and stay open.
      await tester.ensureVisible(find.text('Publish to Feed'));
      await tester.tap(find.text('Publish to Feed'));
      await tester.pumpAndSettle();
      expect(
        find.text('Write a message before publishing to the feed.'),
        findsOneWidget,
      );

      // Fill title & body and publish.
      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'Midnight Samosa Drop');
      await tester.enterText(
        fields.at(1),
        'Fresh batch just arrived at the night canteen!',
      );
      await tester.ensureVisible(find.text('Publish to Feed'));
      await tester.tap(find.text('Publish to Feed'));
      await tester.pumpAndSettle();

      expect(find.text('New Campus Post'), findsNothing);
      expect(find.text('Midnight Samosa Drop'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('GoRouter navigation from feed reaches search, thread, and confessions',
        (tester) async {
      final router = GoRouter(
        initialLocation: AppRoutes.feed,
        routes: <RouteBase>[
          GoRoute(
            path: AppRoutes.feed,
            builder: (_, _) => const CampusFeedScreen(embeddedInShell: false),
          ),
          GoRoute(
            path: AppRoutes.feedSearch,
            builder: (_, _) => const Scaffold(body: Text('Search Route')),
          ),
          GoRoute(
            path: AppRoutes.threadDetail,
            builder: (_, state) => Scaffold(
              body: Text('Thread Route ${state.pathParameters['id']}'),
            ),
          ),
          GoRoute(
            path: AppRoutes.confessions,
            builder: (_, _) => const Scaffold(body: Text('Confessions Route')),
          ),
        ],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp.router(
            theme: TrashlyTheme.light,
            routerConfig: router,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Search icon navigates to /feed/search
      await tester.tap(find.byIcon(Icons.search));
      await tester.pumpAndSettle();
      expect(find.text('Search Route'), findsOneWidget);

      router.pop();
      await tester.pumpAndSettle();

      // Tapping first card navigates to /thread/1
      await tester.tap(
        find.text('Unpopular opinion: 1.8K mess dosa beats every food court stall'),
      );
      await tester.pumpAndSettle();
      expect(find.text('Thread Route 1'), findsOneWidget);

      router.pop();
      await tester.pumpAndSettle();

      // Guess Who Submit Guess navigates to /confessions
      await tester.scrollUntilVisible(
        find.text('Submit Guess'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(find.text('Submit Guess'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Submit Guess'));
      await tester.pumpAndSettle();
      expect(find.text('Confessions Route'), findsOneWidget);
    });
  });
}
