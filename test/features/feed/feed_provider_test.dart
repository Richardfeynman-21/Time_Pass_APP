import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trashly/features/feed/domain/models/feed_models.dart';
import 'package:trashly/features/feed/presentation/providers/feed_provider.dart';

import '../../helpers/fake_api_client.dart';

void main() {
  group('FeedNotifier & filteredFeedPostsProvider', () {
    Future<ProviderContainer> createLoadedContainer() async {
      final backend = TestBackendBundle();
      final container = ProviderContainer(overrides: backend.overrides);
      addTearDown(container.dispose);
      await container.read(feedProvider.notifier).loadFeed();
      return container;
    }

    test('loads all 4 post kinds and default trending headline from backend',
        () async {
      final container = await createLoadedContainer();

      final state = container.read(feedProvider);
      expect(state.activeFilter, FeedFilter.hot);
      expect(state.activeWhisperPostId, isNull);
      expect(state.trendingHeadline, isNotEmpty);

      final kinds = state.posts.map((p) => p.kind).toSet();
      expect(
        kinds,
        containsAll(<FeedPostKind>{
          FeedPostKind.standard,
          FeedPostKind.guessWho,
          FeedPostKind.whisperAudio,
          FeedPostKind.autoPurge,
        }),
      );
    });

    test('setFilter filters and sorts stream per FeedFilter', () async {
      final container = await createLoadedContainer();
      final notifier = container.read(feedProvider.notifier);

      notifier.setFilter(FeedFilter.confessions);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      final confessions = container.read(filteredFeedPostsProvider);
      expect(confessions, isNotEmpty);
      expect(
        confessions.every((p) => p.kind == FeedPostKind.guessWho),
        isTrue,
      );

      notifier.setFilter(FeedFilter.whisper);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      final whispers = container.read(filteredFeedPostsProvider);
      expect(whispers, isNotEmpty);
      expect(
        whispers.every((p) => p.kind == FeedPostKind.whisperAudio),
        isTrue,
      );

      notifier.setFilter(FeedFilter.movies);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      final movies = container.read(filteredFeedPostsProvider);
      expect(movies, isNotEmpty);
      expect(
        movies.every((p) => p.category == FeedFilter.movies),
        isTrue,
      );

      notifier.setFilter(FeedFilter.top);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      final topPosts = container.read(filteredFeedPostsProvider);
      for (var i = 0; i < topPosts.length - 1; i++) {
        expect(
          topPosts[i].score,
          greaterThanOrEqualTo(topPosts[i + 1].score),
        );
      }
    });

    test('toggleVote updates score and VoteDirection across up/down/none',
        () async {
      final container = await createLoadedContainer();
      final notifier = container.read(feedProvider.notifier);

      final initialPost = container.read(feedProvider).posts.first;
      final baseScore = initialPost.score;
      expect(initialPost.userVote, VoteDirection.none);

      await notifier.toggleVote(initialPost.id, VoteDirection.up);
      var updated = container
          .read(feedProvider)
          .posts
          .firstWhere((p) => p.id == initialPost.id);
      expect(updated.userVote, VoteDirection.up);
      expect(updated.score, baseScore + 1);

      // Tapping up again reverts to none.
      await notifier.toggleVote(initialPost.id, VoteDirection.up);
      updated = container
          .read(feedProvider)
          .posts
          .firstWhere((p) => p.id == initialPost.id);
      expect(updated.userVote, VoteDirection.none);
      expect(updated.score, baseScore);

      // Tapping down from up swings score by -2.
      await notifier.toggleVote(initialPost.id, VoteDirection.up);
      await notifier.toggleVote(initialPost.id, VoteDirection.down);
      updated = container
          .read(feedProvider)
          .posts
          .firstWhere((p) => p.id == initialPost.id);
      expect(updated.userVote, VoteDirection.down);
      expect(updated.score, baseScore - 1);
    });

    test('toggleBookmark flips isBookmarked immutably', () async {
      final container = await createLoadedContainer();
      final notifier = container.read(feedProvider.notifier);

      final target = container.read(feedProvider).posts.first;
      expect(target.isBookmarked, isFalse);

      await notifier.toggleBookmark(target.id);
      final afterToggle = container
          .read(feedProvider)
          .posts
          .firstWhere((p) => p.id == target.id);
      expect(afterToggle.isBookmarked, isTrue);
    });

    test('toggleWhisperPlayback allows only one active whisper post at a time',
        () async {
      final container = await createLoadedContainer();
      final notifier = container.read(feedProvider.notifier);

      await notifier.toggleWhisperPlayback('3');
      expect(container.read(feedProvider).activeWhisperPostId, '3');

      await notifier.toggleWhisperPlayback('3');
      expect(container.read(feedProvider).activeWhisperPostId, isNull);

      await notifier.toggleWhisperPlayback('3');
      await notifier.toggleWhisperPlayback('4');
      expect(container.read(feedProvider).activeWhisperPostId, '4');
    });

    test('createPost prepends new post and makes it immediately visible',
        () async {
      final container = await createLoadedContainer();
      final notifier = container.read(feedProvider.notifier);

      final beforeCount = container.read(feedProvider).posts.length;
      final err = await notifier.createPost(
        title: 'Late night Maggi run',
        body: 'Who is heading to the night canteen at 11 PM?',
        kind: FeedPostKind.standard,
      );
      expect(err, isNull);

      final state = container.read(feedProvider);
      expect(state.posts.length, beforeCount + 1);
      expect(state.posts.first.title, 'Late night Maggi run');
      expect(state.activeFilter, FeedFilter.hot);
      expect(
        container.read(filteredFeedPostsProvider).first.title,
        'Late night Maggi run',
      );
    });
  });

  group('FeedSearchNotifier & searchResultsProvider', () {
    Future<ProviderContainer> createSearchContainer() async {
      final backend = TestBackendBundle();
      final container = ProviderContainer(overrides: backend.overrides);
      addTearDown(container.dispose);
      await container.read(feedSearchProvider.notifier).loadDiscovery();
      return container;
    }

    test('loads recent searches, trending, whispers, channels from backend',
        () async {
      final container = await createSearchContainer();

      final searchState = container.read(feedSearchProvider);
      expect(searchState.query, isEmpty);
      expect(searchState.recentSearches, isNotEmpty);
      expect(searchState.trendingTopics.length, 3);
      expect(searchState.visualWhispers.length, 2);
      expect(searchState.channels.length, 4);
      expect(searchState.allTags, isNotEmpty);
      expect(container.read(searchResultsProvider), isEmpty);
    });

    test('setQuery queries backend across title, body, handle, and tags',
        () async {
      final container = await createSearchContainer();
      final notifier = container.read(feedSearchProvider.notifier);

      notifier.setQuery('@velvet_chai');
      await Future<void>.delayed(const Duration(milliseconds: 360));
      final handleResults = container.read(searchResultsProvider);
      expect(handleResults, isNotEmpty);
      expect(
        handleResults.every((p) => p.authorHandle == '@velvet_chai'),
        isTrue,
      );

      notifier.setQuery('Interstellar');
      await Future<void>.delayed(const Duration(milliseconds: 360));
      final movieResults = container.read(searchResultsProvider);
      expect(movieResults.length, 1);
      expect(movieResults.first.title, contains('Interstellar'));

      notifier.setQuery('zzz_nonexistent_topic');
      await Future<void>.delayed(const Duration(milliseconds: 360));
      expect(container.read(searchResultsProvider), isEmpty);
    });

    test('removeRecentSearch and clearAllRecentSearches update chips cleanly',
        () async {
      final container = await createSearchContainer();
      final notifier = container.read(feedSearchProvider.notifier);

      final initial = container.read(feedSearchProvider).recentSearches;
      await notifier.removeRecentSearch(initial.first);
      expect(
        container.read(feedSearchProvider).recentSearches,
        isNot(contains(initial.first)),
      );

      await notifier.clearAllRecentSearches();
      expect(container.read(feedSearchProvider).recentSearches, isEmpty);
    });

    test('selectRecentOrTrending updates query and deduplicates recent list',
        () async {
      final container = await createSearchContainer();
      final notifier = container.read(feedSearchProvider.notifier);

      await notifier.selectRecentOrTrending('#SpringSpree26');
      await Future<void>.delayed(const Duration(milliseconds: 360));
      final state = container.read(feedSearchProvider);
      expect(state.query, '#SpringSpree26');
      expect(state.recentSearches.first, '#SpringSpree26');

      await notifier.selectRecentOrTrending('#SpringSpree26');
      await Future<void>.delayed(const Duration(milliseconds: 360));
      final occurrences = container
          .read(feedSearchProvider)
          .recentSearches
          .where((item) => item == '#SpringSpree26')
          .length;
      expect(occurrences, 1);
    });
  });
}
