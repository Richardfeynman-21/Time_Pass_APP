import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trashly/core/router/app_routes.dart';
import 'package:trashly/core/theme/app_spacing.dart';
import 'package:trashly/core/theme/app_theme.dart';
import 'package:trashly/core/widgets/trashly_button.dart';
import 'package:trashly/core/widgets/trashly_icon_button.dart';
import 'package:trashly/features/feed/presentation/screens/feed_search_screen.dart';
import 'package:trashly/features/feed/presentation/widgets/search_recent_chips.dart';

import '../../helpers/fake_api_client.dart';

Future<void> _pumpSearch(
  WidgetTester tester, {
  Size viewport = const Size(360, 640),
  ThemeMode themeMode = ThemeMode.light,
  double textScale = 1.0,
  EdgeInsets viewInsets = EdgeInsets.zero,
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
        home: const FeedSearchScreen(),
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
  );
  expect(RegExp(r'\bTP\b').hasMatch(joined), isFalse);
  expect(joined.contains('9:41'), isFalse);
  expect(joined.contains('Campus Mesh Active'), isFalse);
  expect(joined.contains('842 verified nodes online'), isFalse);
  expect(joined.contains('Encrypted ephemeral indexing'), isFalse);
  expect(joined.contains('Cafeteria Redshift'), isFalse);
}

void main() {
  group('FeedSearchScreen layout, theme & accessibility', () {
    testWidgets(
        'renders without overflow across 360x640, 412x915, 600x960 in Light and Dark themes',
        (tester) async {
      for (final viewport in <Size>[
        const Size(360, 640),
        const Size(412, 915),
        const Size(600, 960),
      ]) {
        for (final mode in <ThemeMode>[ThemeMode.light, ThemeMode.dark]) {
          await _pumpSearch(
            tester,
            viewport: viewport,
            themeMode: mode,
          );

          // Single back button only (no duplicate chevron_left).
          expect(find.byIcon(Icons.arrow_back), findsOneWidget);
          expect(find.byIcon(Icons.chevron_left), findsNothing);

          expect(find.text('Search Campus'), findsOneWidget);
          expect(find.text('RECENT SEARCHES'), findsOneWidget);
          expect(find.text('Trending on Campus'), findsOneWidget);
          expect(find.text('Visual Whispers'), findsOneWidget);
          expect(find.text('Suggested Channels & Tags'), findsOneWidget);
          expect(find.text('Night Canteen Coffee'), findsOneWidget);

          _assertNoLegacyBrandOrSlop(tester);
          expect(tester.takeException(), isNull);
        }
      }
    });

    testWidgets(
        'renders cleanly at 1.3x and 1.5x text scale and 300dp keyboard inset on 360x640',
        (tester) async {
      for (final scale in <double>[1.3, 1.5]) {
        await _pumpSearch(
          tester,
          viewport: const Size(360, 640),
          textScale: scale,
          viewInsets: const EdgeInsets.only(bottom: 300),
        );

        expect(find.byType(TextFormField), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets('all visible interactive buttons meet >= 48x48dp touch targets',
        (tester) async {
      await _pumpSearch(tester, viewport: const Size(360, 640));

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

      final clearAllSize = tester.getSize(find.byType(TextButton));
      expect(clearAllSize.width, greaterThanOrEqualTo(AppSpacing.minTouchTarget));
      expect(
        clearAllSize.height,
        greaterThanOrEqualTo(AppSpacing.minTouchTarget),
      );
    });
  });

  group('FeedSearchScreen interactions & filtering', () {
    testWidgets(
        'typing query filters results, clear button resets, and empty query shows fallback',
        (tester) async {
      await _pumpSearch(tester);

      await tester.enterText(find.byType(TextFormField), 'dosa');
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();

      expect(find.text('@velvet_chai'), findsOneWidget);
      expect(find.text('1 matching thread'), findsOneWidget);

      // Tap clear button (Icons.close inside TrashlyTextField).
      await tester.tap(find.bySemanticsLabel('Clear text'));
      await tester.pumpAndSettle();
      expect(find.text('Trending on Campus'), findsOneWidget);

      // No results query shows clean empty fallback.
      await tester.enterText(
        find.byType(TextFormField),
        'zzzz_nonexistent_topic_999',
      );
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();

      expect(
        find.text('No threads match "zzzz_nonexistent_topic_999"'),
        findsOneWidget,
      );
      await tester.tap(find.text('Clear Search'));
      await tester.pumpAndSettle();
      expect(find.text('Trending on Campus'), findsOneWidget);
    });

    testWidgets('removing every recent chip individually reveals empty state',
        (tester) async {
      await _pumpSearch(tester);

      final chipTerms = <String>[
        'Interstellar',
        'ECE Lab',
        'Hostel Wi-Fi',
        '@velvet_chai',
        'Library 2nd Floor',
      ];

      for (final term in chipTerms) {
        expect(find.text(term), findsOneWidget);
        final closeButton = find
            .descendant(
              of: find.byType(SearchRecentChips),
              matching: find.byIcon(Icons.close),
            )
            .first;
        await tester.tap(closeButton);
        await tester.pumpAndSettle();
        expect(find.text(term), findsNothing);
      }

      expect(find.byType(SearchRecentChips), findsNothing);
      expect(find.text('RECENT SEARCHES'), findsNothing);
      expect(find.text('No recent searches saved'), findsNothing);
    });

    testWidgets('Clear All recent searches hides the recent searches section',
        (tester) async {
      await _pumpSearch(tester);

      await tester.tap(find.text('Clear All'));
      await tester.pumpAndSettle();

      expect(find.byType(SearchRecentChips), findsNothing);
      expect(find.text('RECENT SEARCHES'), findsNothing);
      expect(find.text('No recent searches saved'), findsNothing);
    });

    testWidgets(
        'tapping #SpringSpree26 trending card populates search and View All Tags opens sheet',
        (tester) async {
      await _pumpSearch(tester);

      await tester.tap(find.text('#SpringSpree26'));
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();

      expect(find.text('1 matching thread'), findsOneWidget);
      expect(find.text('@cinema_owl'), findsOneWidget);

      await tester.tap(find.bySemanticsLabel('Clear text'));
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('View All Tags'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('View All Tags'));
      await tester.pumpAndSettle();

      expect(find.text('All Campus Tags'), findsOneWidget);
      await tester.tap(find.text('#FoodDebate'));
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();

      expect(find.text('@velvet_chai'), findsOneWidget);
    });

    testWidgets('GoRouter back navigation returns to /feed cleanly',
        (tester) async {
      final router = GoRouter(
        initialLocation: AppRoutes.feed,
        routes: <RouteBase>[
          GoRoute(
            path: AppRoutes.feed,
            builder: (context, _) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () => context.push(AppRoutes.feedSearch),
                  child: const Text('Go Search'),
                ),
              ),
            ),
          ),
          GoRoute(
            path: AppRoutes.feedSearch,
            builder: (_, _) => const FeedSearchScreen(),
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

      await tester.tap(find.text('Go Search'));
      await tester.pumpAndSettle();
      expect(find.text('Search Campus'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.arrow_back));
      await tester.pumpAndSettle();
      expect(find.text('Go Search'), findsOneWidget);
    });
  });
}
