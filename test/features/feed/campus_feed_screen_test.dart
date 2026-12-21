import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trashly/core/router/app_routes.dart';
import 'package:trashly/core/session/session_provider.dart';
import 'package:trashly/core/theme/app_colors.dart';
import 'package:trashly/core/theme/app_spacing.dart';
import 'package:trashly/core/theme/app_theme.dart';
import 'package:trashly/core/widgets/trashly_avatar.dart';
import 'package:trashly/core/widgets/trashly_button.dart';
import 'package:trashly/core/widgets/trashly_cached_image.dart';
import 'package:trashly/core/widgets/trashly_chrome_visibility.dart';
import 'package:trashly/core/widgets/trashly_icon_button.dart';
import 'package:trashly/core/widgets/trashly_post_media_preview.dart';
import 'package:trashly/core/widgets/trashly_shell_scaffold.dart';
import 'package:trashly/features/feed/presentation/screens/campus_feed_screen.dart';
import 'package:trashly/features/feed/presentation/widgets/feed_filter_strip.dart';
import 'package:trashly/features/feed/presentation/widgets/feed_guess_who_card.dart';
import 'package:trashly/features/profile/domain/models/profile_models.dart';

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

          expect(find.text('Campus Feed'), findsOneWidget);
          expect(find.byIcon(Icons.search), findsOneWidget);
          expect(find.byType(FloatingActionButton), findsOneWidget);
          expect(find.byType(AppBar), findsNothing);

          if (viewport.width < 600) {
            expect(find.byType(StitchFloatingNavBar), findsOneWidget);
            expect(find.byType(NavigationRail), findsNothing);
          } else {
            expect(find.byType(NavigationRail), findsOneWidget);
            expect(find.byType(StitchFloatingNavBar), findsNothing);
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

        expect(find.text('Campus Feed'), findsOneWidget);
        expect(find.text('All'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets('standalone mode includes SafeArea and custom header without shell nav',
        (tester) async {
      await _pumpFeed(
        tester,
        viewport: const Size(360, 640),
        embeddedInShell: false,
      );

      expect(find.byType(SafeArea), findsWidgets);
      expect(find.text('Campus Feed'), findsOneWidget);
      expect(find.byType(AppBar), findsNothing);
      expect(find.byType(StitchFloatingNavBar), findsNothing);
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
      expect(find.text('@anonymous'), findsOneWidget);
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
      expect(find.text('@silent_circuit'), findsOneWidget);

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

    testWidgets('like toggle updates tabular score 142 -> 143 -> 142',
        (tester) async {
      await _pumpFeed(tester, embeddedInShell: true);

      expect(find.text('142'), findsOneWidget);

      await tester.ensureVisible(find.byIcon(Icons.favorite_border).first);
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.favorite_border).first);
      await tester.pumpAndSettle();
      expect(find.text('143'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.favorite).first);
      await tester.pumpAndSettle();
      expect(find.text('142'), findsOneWidget);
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
      await tester.ensureVisible(find.text('Whisper'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Whisper'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.byIcon(Icons.play_arrow));
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.play_arrow), findsOneWidget);
      await tester.tap(find.byIcon(Icons.play_arrow));
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.pause), findsOneWidget);
      expect(find.text('Playing · 0:18'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.pause));
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.play_arrow), findsOneWidget);
    });

    testWidgets(
        'compose FAB opens keyboard-safe composer, guards empty post, and publishes post',
        (tester) async {
      await _pumpFeed(
        tester,
        viewport: const Size(360, 640),
        embeddedInShell: true,
      );

      await tester.tap(find.byType(FloatingActionButton));
      await tester.pumpAndSettle();

      expect(find.text('New Post'), findsOneWidget);

      // Simulate 300dp soft keyboard inset while composer is open.
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      // Empty publish should keep composer open because Post button is disabled.
      await tester.ensureVisible(find.text('Post'));
      await tester.tap(find.text('Post'));
      await tester.pumpAndSettle();
      expect(find.text('New Post'), findsOneWidget);

      // Fill body (first line becomes title) and publish.
      final field = find.byType(TextField).first;
      await tester.enterText(
        field,
        'Midnight Samosa Drop\nFresh batch just arrived at the night canteen!',
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Post'));
      await tester.tap(find.text('Post'));
      await tester.pumpAndSettle();

      expect(find.text('New Post'), findsNothing);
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

      final backend = TestBackendBundle();
      await tester.pumpWidget(
        ProviderScope(
          overrides: backend.overrides,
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
        find.text('Interstellar IMAX re-release meetup at Warangal?'),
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

    testWidgets(
        'uses Polls filter (no Movies), right-aligned profile icon, red compose FAB, and auto-hides header + filters on scroll',
        (tester) async {
      await _pumpFeed(
        tester,
        viewport: const Size(412, 720),
        themeMode: ThemeMode.light,
        embeddedInShell: true,
      );

      // Filters strip has Polls and does not show Movies.
      expect(
        find.descendant(
          of: find.byType(FeedFilterStrip),
          matching: find.text('Polls'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(FeedFilterStrip),
          matching: find.text('Movies'),
        ),
        findsNothing,
      );

      // Profile button sits to the right of both 'Campus Feed' title and Search icon.
      final titleRect = tester.getRect(find.text('Campus Feed'));
      final searchRect = tester.getRect(find.byIcon(Icons.search));
      final profileRect = tester.getRect(find.byType(StitchProfileHeaderButton));
      expect(profileRect.center.dx, greaterThan(titleRect.right));
      expect(profileRect.center.dx, greaterThan(searchRect.center.dx));

      // Compose FAB is Trashly brand red in light mode.
      final fab = tester.widget<FloatingActionButton>(
        find.byType(FloatingActionButton),
      );
      expect(fab.backgroundColor, AppColors.lightBrandRed);

      // Initially both header logo bar and filter strip are visible inside TrashlyAutoHideHeader.
      final headerFinder = find.byType(TrashlyAutoHideHeader);
      expect(headerFinder, findsOneWidget);
      final initialHeaderHeight = tester.getSize(headerFinder).height;
      expect(initialHeaderHeight, greaterThan(90));
      expect(tester.getSize(find.byType(FeedFilterStrip)).height, greaterThan(0));

      // Drag down gradually without hitting maxScrollExtent end-reveal: hides BOTH logo bar and filter strip.
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -140));
      await tester.pumpAndSettle(const Duration(milliseconds: 350));

      expect(tester.getSize(headerFinder).height, lessThanOrEqualTo(0.5));

      // Top X-style overlay uses zero BackdropFilter blur passes above scroll content.
      expect(
        find.byKey(const ValueKey<String>('trashly_x_expanded_backdrop')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('trashly_x_status_scrim')),
        findsOneWidget,
      );

      // Scrolling back up reveals both again.
      await tester.drag(find.byType(CustomScrollView), const Offset(0, 120));
      await tester.pumpAndSettle(const Duration(milliseconds: 350));

      expect(tester.getSize(headerFinder).height, greaterThan(90));
    });

    testWidgets(
        'collapsed top status-bar scrim feathers smoothly below notch with zero top BackdropFilter',
        (tester) async {
      tester.view.padding = const FakeViewPadding(top: 44);
      addTearDown(tester.view.resetPadding);

      await _pumpFeed(
        tester,
        viewport: const Size(412, 720),
        themeMode: ThemeMode.light,
        embeddedInShell: true,
      );

      // Drag down to auto-hide logo bar and filter strip.
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -140));
      await tester.pumpAndSettle(const Duration(milliseconds: 350));

      // Top smooth X-style scrim uses zero BackdropFilter blur passes.
      final topBlurs = find
          .byType(BackdropFilter)
          .evaluate()
          .map((e) => tester.getRect(find.byWidget(e.widget)))
          .where((rect) => rect.top < 100)
          .toList();
      expect(topBlurs, isEmpty);

      // Collapsed X-style scrim covers (44 + 28) * 0.45 = 32.4dp (less than half of 72dp).
      final collapsedGradientRect = tester.getRect(
        find.byKey(const ValueKey<String>('trashly_x_status_scrim')),
      );
      expect(collapsedGradientRect.height, closeTo(32.4, 0.5));
    });

    testWidgets(
        'displays current user avatar emoji on composer and their non-anonymous posts',
        (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final backend = TestBackendBundle();
      backend.adapter.posts.insert(0, <String, dynamic>{
        'id': 'own_post_no_emoji',
        'kind': 'standard',
        'author_handle': '@campus_owl_26',
        'time_ago': '1m ago',
        'title': 'My own post without explicit emoji field',
        'body': 'Avatar should fall back to session user avatarEmoji.',
        'score': 1,
        'user_vote': 'up',
        'comment_count': 0,
        'is_bookmarked': false,
      });

      await tester.pumpWidget(
        ProviderScope(
          overrides: backend.overrides,
          child: MaterialApp(
            theme: TrashlyTheme.light,
            home: const CampusFeedScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Hydrate sessionProvider with the user's profile (avatarEmoji: '🦉', handle: 'campus_owl_26').
      final container = ProviderScope.containerOf(
        tester.element(find.byType(CampusFeedScreen)),
      );
      container.read(sessionProvider.notifier).updateUser(
            UserProfileState.fromJson(backend.adapter.userJson),
          );
      await tester.pumpAndSettle();

      // Shown in inline composer row + on the user's own post card (2 occurrences).
      expect(find.text('🦉'), findsNWidgets(2));
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'post media previews disable fadeIn saveLayer and handle prewarming safely',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: TrashlyTheme.light,
          home: Scaffold(
            body: Builder(
              builder: (context) {
                TrashlyPostMediaPreview.prewarmPostMedia(
                  context,
                  const <String>['https://example.com/prewarm.png'],
                );
                return const TrashlyPostMediaPreview(
                  imageUrls: <String>['https://example.com/post.png'],
                );
              },
            ),
          ),
        ),
      );

      final cachedImage = tester.widget<TrashlyCachedImage>(
        find.byType(TrashlyCachedImage),
      );
      expect(cachedImage.fadeIn, isFalse);
      expect(
        find.descendant(
          of: find.byType(TrashlyPostMediaPreview),
          matching: find.byType(AnimatedOpacity),
        ),
        findsNothing,
      );
    });

    testWidgets(
        'completely anonymous feed posts display bundled anonymous avatar assets',
        (tester) async {
      await _pumpFeed(tester, embeddedInShell: true);

      // Post id '2' in DemoBackendAdapter is @anonymous (FeedGuessWhoCard).
      final guessWhoCard = find.byType(FeedGuessWhoCard);
      expect(guessWhoCard, findsOneWidget);

      final avatarFinder = find.descendant(
        of: guessWhoCard,
        matching: find.byType(TrashlyAvatar),
      );
      final avatar = tester.widget<TrashlyAvatar>(avatarFinder);
      expect(avatar.assetPath, isIn(TrashlyAnonAvatars.assets));
      expect(
        find.descendant(of: avatarFinder, matching: find.byType(Image)),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });
  });
}
