import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trashly/core/router/app_routes.dart';
import 'package:trashly/core/theme/app_theme.dart';
import 'package:trashly/features/confessions/presentation/providers/confession_provider.dart';
import 'package:trashly/features/confessions/presentation/screens/guess_who_screen.dart';
import 'package:trashly/features/confessions/presentation/screens/guesses_screen.dart';
import 'package:trashly/features/feed/domain/models/feed_models.dart';
import 'package:trashly/features/feed/presentation/providers/feed_provider.dart';
import 'package:trashly/features/feed/presentation/screens/campus_feed_screen.dart';
import 'package:trashly/features/feed/presentation/screens/feed_search_screen.dart';

import '../../helpers/fake_api_client.dart';

void main() {
  group('Feed confession navigation & redirects', () {
    testWidgets(
        'tapping a confession card in CampusFeedScreen opens its GuessesScreen instead of ThreadDetailScreen',
        (tester) async {
      final router = GoRouter(
        initialLocation: AppRoutes.feed,
        routes: <RouteBase>[
          GoRoute(
            path: AppRoutes.feed,
            builder: (_, _) => const CampusFeedScreen(embeddedInShell: false),
          ),
          GoRoute(
            path: AppRoutes.threadDetail,
            builder: (_, state) => Scaffold(
              body: Text('Unexpected Thread ${state.pathParameters['id']}'),
            ),
          ),
          GoRoute(
            path: AppRoutes.confessions,
            builder: (_, _) => const GuessWhoScreen(),
          ),
          GoRoute(
            path: AppRoutes.confessionGuesses,
            builder: (_, state) => GuessesScreen(
              confessionId: state.pathParameters['id'] ?? '',
            ),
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

      final confessionTitle = find.text(
        'Acoustic session on the 1.8K terrace past midnight',
      );
      await tester.scrollUntilVisible(
        confessionTitle,
        200,
        scrollable: find.descendant(
          of: find.byType(CustomScrollView),
          matching: find.byType(Scrollable),
        ).first,
      );
      await tester.ensureVisible(confessionTitle);
      await tester.pumpAndSettle();
      await tester.tap(confessionTitle);
      await tester.pumpAndSettle();

      expect(find.byType(GuessesScreen), findsOneWidget);
      expect(find.text('Confession #202'), findsOneWidget);
      expect(find.textContaining('Unexpected Thread'), findsNothing);
    });

    testWidgets(
        'tapping a confession card in FeedSearchScreen opens its GuessesScreen',
        (tester) async {
      final router = GoRouter(
        initialLocation: AppRoutes.feedSearch,
        routes: <RouteBase>[
          GoRoute(
            path: AppRoutes.feed,
            builder: (_, _) => const CampusFeedScreen(embeddedInShell: false),
          ),
          GoRoute(
            path: AppRoutes.feedSearch,
            builder: (_, _) => const FeedSearchScreen(),
          ),
          GoRoute(
            path: AppRoutes.threadDetail,
            builder: (_, state) => Scaffold(
              body: Text('Unexpected Thread ${state.pathParameters['id']}'),
            ),
          ),
          GoRoute(
            path: AppRoutes.confessions,
            builder: (_, _) => const GuessWhoScreen(),
          ),
          GoRoute(
            path: AppRoutes.confessionGuesses,
            builder: (_, state) => GuessesScreen(
              confessionId: state.pathParameters['id'] ?? '',
            ),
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

      await tester.enterText(find.byType(TextField).first, 'Acoustic');
      await tester.pump(const Duration(milliseconds: 360));
      await tester.pumpAndSettle();

      final resultTitle = find.text(
        'Acoustic session on the 1.8K terrace past midnight',
      );
      expect(resultTitle, findsOneWidget);
      await tester.tap(resultTitle);
      await tester.pumpAndSettle();

      expect(find.byType(GuessesScreen), findsOneWidget);
      expect(find.text('Confession #202'), findsOneWidget);
      expect(find.textContaining('Unexpected Thread'), findsNothing);
    });

    test('publishing a confession registers a linked FeedPost in feedProvider',
        () async {
      final backend = TestBackendBundle();
      final container = ProviderContainer(overrides: backend.overrides);
      addTearDown(container.dispose);

      final error =
          await container.read(confessionsProvider.notifier).publishConfession(
                body:
                    'Someone played flute near the central library steps late night.',
                hostel: '1.8K',
                firstLetter: 'A',
                branch: 'CSE',
              );
      expect(error, isNull);

      final latestConfession =
          container.read(confessionsProvider).confessions.first;
      final latestFeedPost = container.read(feedProvider).posts.first;

      expect(latestFeedPost.kind, FeedPostKind.guessWho);
      expect(latestFeedPost.targetConfessionId, latestConfession.id);
    });
  });
}
