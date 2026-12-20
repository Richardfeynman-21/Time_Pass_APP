import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trashly/core/cache/local_cache_store.dart';
import 'package:trashly/core/network/realtime_service.dart';
import 'package:trashly/features/confessions/presentation/providers/confession_provider.dart';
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

    test('loads all 3 post kinds and default trending headline from backend',
        () async {
      final container = await createLoadedContainer();

      final state = container.read(feedProvider);
      expect(state.activeFilter, FeedFilter.all);
      expect(state.activeWhisperPostId, isNull);
      expect(state.trendingHeadline, isNotEmpty);

      final kinds = state.posts.map((p) => p.kind).toSet();
      expect(
        kinds,
        containsAll(<FeedPostKind>{
          FeedPostKind.standard,
          FeedPostKind.guessWho,
          FeedPostKind.whisperAudio,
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

      notifier.setFilter(FeedFilter.polls);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      final polls = container.read(filteredFeedPostsProvider);
      expect(polls, isNotEmpty);
      expect(
        polls.every((p) => p.category == FeedFilter.polls),
        isTrue,
      );

      notifier.setFilter(FeedFilter.all);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      final allPosts = container.read(filteredFeedPostsProvider);
      expect(allPosts, isNotEmpty);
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

    test('toggleWhisperPlayback resolves same-origin URLs with auth headers and resets on completion',
        () async {
      final backend = TestBackendBundle();
      final container = ProviderContainer(overrides: backend.overrides);
      addTearDown(container.dispose);
      final notifier = container.read(feedProvider.notifier);

      notifier.prependExternalPost(
        const FeedPost(
          id: 'w_rel',
          kind: FeedPostKind.whisperAudio,
          authorHandle: '@tester',
          timeAgo: 'Just now',
          title: 'Whisper',
          body: 'Test',
          score: 1,
          audioMediaId: 'aud_rel',
          audioUrl: '/media/audio/aud_rel',
          audioDurationLabel: '0:05',
        ),
      );

      final err = await notifier.toggleWhisperPlayback('w_rel');
      expect(err, isNull);
      expect(container.read(feedProvider).activeWhisperPostId, 'w_rel');
      expect(
        backend.audioPlayback.lastUrl,
        'https://test.trashly.local/media/audio/aud_rel',
      );
      expect(
        backend.audioPlayback.lastHeaders?['Authorization'],
        'Bearer test-access-token',
      );

      backend.audioPlayback.emitProgress(0.6);
      expect(container.read(feedProvider).activeWhisperProgress, 0.6);

      backend.audioPlayback.emitCompleted();
      expect(container.read(feedProvider).activeWhisperPostId, isNull);
      expect(container.read(feedProvider).activeWhisperProgress, 0.0);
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
      expect(state.activeFilter, FeedFilter.all);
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

  group('Comment count parsing & synchronization', () {
    test('FeedPost.fromJson falls back to total_responses when comment_count is absent', () {
      final post = FeedPost.fromJson(const <String, dynamic>{
        'id': 'p_fallback',
        'kind': 'standard',
        'author_handle': '@tester',
        'time_ago': 'Just now',
        'title': 'Fallback test',
        'body': 'Checking total_responses fallback.',
        'score': 5,
        'total_responses': 9,
      });

      expect(post.commentCount, 9);
    });

    test('syncFromThread updates in-memory feed, disk cache, and search results',
        () async {
      final backend = TestBackendBundle();
      final cacheStore = PrefsLocalCacheStore(MemoryKeyValueBackend());
      final container = ProviderContainer(
        overrides: [
          ...backend.overrides,
          localCacheStoreProvider.overrideWithValue(cacheStore),
        ],
      );
      addTearDown(container.dispose);

      await container.read(feedProvider.notifier).loadFeed();
      container.read(feedSearchProvider.notifier).setQuery('Interstellar');
      await Future<void>.delayed(const Duration(milliseconds: 360));

      container.read(feedProvider.notifier).syncFromThread(
            '1',
            totalResponses: 17,
          );
      await Future<void>.delayed(const Duration(milliseconds: 10));

      final feedPost =
          container.read(feedProvider).posts.firstWhere((p) => p.id == '1');
      expect(feedPost.commentCount, 17);

      final searchPost = container
          .read(searchResultsProvider)
          .firstWhere((p) => p.id == '1');
      expect(searchPost.commentCount, 17);

      final cachedEntry = cacheStore.readJson<Map<String, dynamic>>(
        'feed_page1_all',
        parser: (data) => Map<String, dynamic>.from(data as Map),
      );
      expect(cachedEntry, isNotNull);
      final cachedItems =
          (cachedEntry!.value['items'] as List<dynamic>).cast<Map<String, dynamic>>();
      final cachedPost1 = cachedItems.firstWhere((item) => item['id'] == '1');
      expect(cachedPost1['comment_count'], 17);
    });

    test('feed.post.metrics event accepts total_responses fallback', () async {
      final backend = TestBackendBundle();
      final container = ProviderContainer(overrides: backend.overrides);
      addTearDown(container.dispose);

      await container.read(feedProvider.notifier).loadFeed();
      backend.realtimeService.emit(
        const RealtimeEvent(
          type: 'feed.post.metrics',
          payload: <String, dynamic>{
            'post_id': '1',
            'score': 150,
            'total_responses': 22,
          },
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 10));

      final updated =
          container.read(feedProvider).posts.firstWhere((p) => p.id == '1');
      expect(updated.score, 150);
      expect(updated.commentCount, 22);
    });

    test('submitGuess syncs updated guess count to matching Guess Who feed post',
        () async {
      final backend = TestBackendBundle();
      final container = ProviderContainer(overrides: backend.overrides);
      addTearDown(container.dispose);

      await container.read(feedProvider.notifier).loadFeed();
      await container.read(confessionsProvider.notifier).loadConfessions();

      final err = await container
          .read(confessionsProvider.notifier)
          .submitGuess(confessionId: 'conf_202', rawGuess: 'Could be Ananya?');
      expect(err, isNull);

      final expectedCount = container
          .read(confessionsProvider)
          .confessions
          .firstWhere((c) => c.id == 'conf_202')
          .guessCount;
      final feedPost = container
          .read(feedProvider)
          .posts
          .firstWhere((p) => p.targetConfessionId == 'conf_202');
      expect(feedPost.commentCount, expectedCount);
    });
  });

  group('Multi-select polls', () {
    test('createPost with allowMultiple supports toggling multiple options and clearing',
        () async {
      final backend = TestBackendBundle();
      final container = ProviderContainer(overrides: backend.overrides);
      addTearDown(container.dispose);

      final feed = container.read(feedProvider.notifier);
      await feed.loadFeed();

      final createErr = await feed.createPost(
        title: 'Best weekend plan?',
        body: 'Pick all that work for you',
        kind: FeedPostKind.standard,
        pollOptions: const <String>['Coding', 'Movie', 'Trek'],
        pollAllowMultiple: true,
      );
      expect(createErr, isNull);

      final created = container.read(feedProvider).posts.first;
      expect(created.poll, isNotNull);
      expect(created.poll!.allowMultiple, isTrue);
      expect(created.poll!.selectedOptionIds, isEmpty);

      final opt0 = created.poll!.options[0].id;
      final opt1 = created.poll!.options[1].id;

      expect(await feed.votePoll(created.id, opt0), isNull);
      var after = container
          .read(feedProvider)
          .posts
          .firstWhere((p) => p.id == created.id)
          .poll!;
      expect(after.selectedOptionIds, <String>[opt0]);
      expect(after.totalVotes, 1);

      expect(await feed.votePoll(created.id, opt1), isNull);
      after = container
          .read(feedProvider)
          .posts
          .firstWhere((p) => p.id == created.id)
          .poll!;
      expect(after.selectedOptionIds, containsAll(<String>[opt0, opt1]));
      expect(after.totalVotes, 2);

      // Deselect first option
      expect(await feed.votePoll(created.id, opt0), isNull);
      after = container
          .read(feedProvider)
          .posts
          .firstWhere((p) => p.id == created.id)
          .poll!;
      expect(after.selectedOptionIds, <String>[opt1]);
      expect(after.totalVotes, 1);

      // Deselect last option -> clears vote
      expect(await feed.votePoll(created.id, opt1), isNull);
      after = container
          .read(feedProvider)
          .posts
          .firstWhere((p) => p.id == created.id)
          .poll!;
      expect(after.selectedOptionIds, isEmpty);
      expect(after.totalVotes, 0);
    });
  });
}
