import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';

import '../../../../core/media/media_upload_service.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/network/api_exception.dart';
import '../../../../core/network/paginated_result.dart';
import '../../../../core/network/realtime_service.dart';
import '../../../thread/domain/models/thread_models.dart';
import '../../../thread/presentation/providers/thread_provider.dart';
import '../../domain/models/feed_models.dart';

/// State controller for the main campus feed stream (`GET /feed`, `/posts/*`).
class FeedNotifier extends Notifier<FeedState> {
  AudioPlayer? _audioPlayer;
  StreamSubscription<PlayerState>? _playerStateSub;
  StreamSubscription<Duration>? _playerPosSub;
  StreamSubscription<RealtimeEvent>? _realtimeSub;
  bool _hasAttemptedInitialLoad = false;

  @override
  FeedState build() {
    _realtimeSub?.cancel();
    _realtimeSub = ref.read(realtimeServiceProvider).events.listen((event) {
      if (event.type == 'feed.post.metrics') {
        final postId = event.payload['post_id']?.toString();
        if (postId == null || postId.isEmpty) return;
        final score = (event.payload['score'] as num?)?.toInt();
        final commentCount = (event.payload['comment_count'] as num?)?.toInt();
        syncFromThread(
          postId,
          score: score,
          totalResponses: commentCount,
        );
      }
    });

    ref.onDispose(() {
      unawaited(_realtimeSub?.cancel());
      unawaited(_playerStateSub?.cancel());
      unawaited(_playerPosSub?.cancel());
      unawaited(_audioPlayer?.dispose());
    });

    return const FeedState(
      activeFilter: FeedFilter.hot,
      posts: <FeedPost>[],
      trendingHeadline: 'Live Campus Chatter',
    );
  }

  /// Ensures initial feed load runs once when the feed screen mounts.
  Future<void> ensureLoaded() async {
    if (_hasAttemptedInitialLoad) return;
    _hasAttemptedInitialLoad = true;
    await loadFeed(refresh: true);
  }

  /// Fetches `GET /feed?filter=...&limit=20`.
  Future<void> loadFeed({bool refresh = true}) async {
    if (refresh) {
      state = state.copyWith(isLoading: true, clearErrorMessage: true);
    } else {
      if (!state.hasMore || state.isLoadingMore || state.isLoading) return;
      state = state.copyWith(isLoadingMore: true, clearErrorMessage: true);
    }

    try {
      final json = await ref.read(apiClientProvider).getJson(
        '/feed',
        queryParameters: <String, dynamic>{
          'filter': state.activeFilter.name,
          'limit': 20,
          if (!refresh && state.nextCursor != null) 'cursor': state.nextCursor,
        },
      );
      final page = PaginatedResult<FeedPost>.fromJson(json, FeedPost.fromJson);
      if (!ref.mounted) return;
      final headline = json['trending_headline'] as String?;

      state = state.copyWith(
        posts: refresh ? page.items : <FeedPost>[...state.posts, ...page.items],
        nextCursor: page.nextCursor,
        trendingHeadline: (headline != null && headline.isNotEmpty)
            ? headline
            : state.trendingHeadline,
        isLoading: false,
        isLoadingMore: false,
        clearErrorMessage: true,
      );
    } on ApiException catch (error) {
      if (!ref.mounted) return;
      state = state.copyWith(
        isLoading: false,
        isLoadingMore: false,
        errorMessage: error.message,
      );
    } catch (_) {
      if (!ref.mounted) return;
      state = state.copyWith(
        isLoading: false,
        isLoadingMore: false,
        errorMessage: 'Could not load campus feed. Pull down to retry.',
      );
    }
  }

  Future<void> loadMore() => loadFeed(refresh: false);

  void setFilter(FeedFilter filter) {
    if (state.activeFilter == filter) return;
    _hasAttemptedInitialLoad = true;
    state = state.copyWith(
      activeFilter: filter,
      nextCursor: null,
    );
    unawaited(loadFeed(refresh: true));
  }

  /// Optimistic upvote/downvote via `POST /posts/{postId}/vote` with rollback.
  Future<String?> toggleVote(String postId, VoteDirection direction) async {
    final previousPosts = state.posts;
    FeedPost? updatedPost;
    final nextPosts = previousPosts.map((post) {
      if (post.id != postId) return post;
      final oldDelta = _voteDelta(post.userVote);
      final nextDirection =
          post.userVote == direction ? VoteDirection.none : direction;
      final newDelta = _voteDelta(nextDirection);
      updatedPost = post.copyWith(
        userVote: nextDirection,
        score: post.score - oldDelta + newDelta,
      );
      return updatedPost!;
    }).toList(growable: false);

    if (updatedPost == null) return null;
    state = state.copyWith(posts: nextPosts);
    ref.read(threadDirectoryProvider.notifier).syncFromFeedPost(updatedPost!);

    try {
      final response = await ref.read(apiClientProvider).postJson(
        '/posts/$postId/vote',
        data: <String, dynamic>{'direction': updatedPost!.userVote.name},
      );
      final serverScore = (response['score'] as num?)?.toInt();
      final serverVoteStr = response['user_vote'] as String?;
      if (serverScore != null || serverVoteStr != null) {
        final serverVote = switch (serverVoteStr) {
          'up' => VoteDirection.up,
          'down' => VoteDirection.down,
          'none' => VoteDirection.none,
          _ => updatedPost!.userVote,
        };
        final reconciled = updatedPost!.copyWith(
          score: serverScore ?? updatedPost!.score,
          userVote: serverVote,
        );
        state = state.copyWith(
          posts: state.posts
              .map((p) => p.id == postId ? reconciled : p)
              .toList(growable: false),
        );
        ref.read(threadDirectoryProvider.notifier).syncFromFeedPost(reconciled);
      }
      return null;
    } on ApiException catch (error) {
      state = state.copyWith(posts: previousPosts);
      final prev = previousPosts.where((p) => p.id == postId).firstOrNull;
      if (prev != null) {
        ref.read(threadDirectoryProvider.notifier).syncFromFeedPost(prev);
      }
      return error.message;
    } catch (_) {
      state = state.copyWith(posts: previousPosts);
      final prev = previousPosts.where((p) => p.id == postId).firstOrNull;
      if (prev != null) {
        ref.read(threadDirectoryProvider.notifier).syncFromFeedPost(prev);
      }
      return 'Failed to update vote.';
    }
  }

  /// Optimistic bookmark toggle via `POST`/`DELETE /posts/{postId}/bookmark`.
  Future<String?> toggleBookmark(String postId) async {
    final previousPosts = state.posts;
    FeedPost? updatedPost;
    final nextPosts = previousPosts.map((post) {
      if (post.id != postId) return post;
      updatedPost = post.copyWith(isBookmarked: !post.isBookmarked);
      return updatedPost!;
    }).toList(growable: false);

    if (updatedPost == null) return null;
    state = state.copyWith(posts: nextPosts);
    ref.read(threadDirectoryProvider.notifier).syncFromFeedPost(updatedPost!);

    try {
      final api = ref.read(apiClientProvider);
      if (updatedPost!.isBookmarked) {
        await api.postJson('/posts/$postId/bookmark');
      } else {
        await api.deleteJson('/posts/$postId/bookmark');
      }
      return null;
    } on ApiException catch (error) {
      state = state.copyWith(posts: previousPosts);
      final prev = previousPosts.where((p) => p.id == postId).firstOrNull;
      if (prev != null) {
        ref.read(threadDirectoryProvider.notifier).syncFromFeedPost(prev);
      }
      return error.message;
    } catch (_) {
      state = state.copyWith(posts: previousPosts);
      final prev = previousPosts.where((p) => p.id == postId).firstOrNull;
      if (prev != null) {
        ref.read(threadDirectoryProvider.notifier).syncFromFeedPost(prev);
      }
      return 'Could not update bookmark.';
    }
  }

  /// Optimistic structured poll vote via `POST /posts/{postId}/poll/vote`.
  Future<String?> votePoll(String postId, String optionId) async {
    final previousPosts = state.posts;
    FeedPost? updatedPost;
    final nextPosts = previousPosts.map((post) {
      if (post.id != postId || post.poll == null) return post;
      final poll = post.poll!;
      if (poll.userVotedOptionId == optionId) return post;
      final prevOptionId = poll.userVotedOptionId;
      final nextOptions = poll.options.map((opt) {
        if (opt.id == optionId) return opt.copyWith(votes: opt.votes + 1);
        if (opt.id == prevOptionId && opt.votes > 0) {
          return opt.copyWith(votes: opt.votes - 1);
        }
        return opt;
      }).toList(growable: false);
      updatedPost = post.copyWith(
        poll: poll.copyWith(options: nextOptions, userVotedOptionId: optionId),
      );
      return updatedPost!;
    }).toList(growable: false);

    if (updatedPost == null) return null;
    state = state.copyWith(posts: nextPosts);

    try {
      final response = await ref.read(apiClientProvider).postJson(
        '/posts/$postId/poll/vote',
        data: <String, dynamic>{'option_id': optionId},
      );
      final pollJson = response['poll'] as Map<String, dynamic>?;
      if (pollJson != null) {
        final serverPoll = PollSummary.fromJson(pollJson);
        state = state.copyWith(
          posts: state.posts
              .map((p) => p.id == postId ? p.copyWith(poll: serverPoll) : p)
              .toList(growable: false),
        );
      }
      return null;
    } on ApiException catch (error) {
      state = state.copyWith(posts: previousPosts);
      return error.message;
    } catch (_) {
      state = state.copyWith(posts: previousPosts);
      return 'Could not submit poll vote.';
    }
  }

  /// Reports a post via `POST /posts/{postId}/report`.
  Future<String?> reportPost(
    String postId, {
    required String reason,
    String? details,
  }) async {
    try {
      await ref.read(apiClientProvider).postJson(
        '/posts/$postId/report',
        data: <String, dynamic>{
          'reason': reason,
          if (details != null && details.trim().isNotEmpty)
            'details': details.trim(),
        },
      );
      return null;
    } on ApiException catch (error) {
      return error.message;
    } catch (_) {
      return 'Could not submit report.';
    }
  }

  /// Synchronizes vote, bookmark, or reply count updates originating from [ThreadDirectoryNotifier].
  void syncFromThread(
    String postId, {
    int? score,
    ThreadVoteDirection? userVote,
    bool? isBookmarked,
    int? totalResponses,
  }) {
    var changed = false;
    final mappedVote = userVote == null
        ? null
        : switch (userVote) {
            ThreadVoteDirection.none => VoteDirection.none,
            ThreadVoteDirection.up => VoteDirection.up,
            ThreadVoteDirection.down => VoteDirection.down,
          };

    final updatedPosts = state.posts.map((post) {
      if (post.id != postId) return post;
      changed = true;
      return post.copyWith(
        score: score ?? post.score,
        userVote: mappedVote ?? post.userVote,
        isBookmarked: isBookmarked ?? post.isBookmarked,
        commentCount: totalResponses ?? post.commentCount,
      );
    }).toList(growable: false);

    if (changed) {
      state = state.copyWith(posts: updatedPosts);
    }
  }

  void removePostLocally(String postId) {
    final next =
        state.posts.where((p) => p.id != postId).toList(growable: false);
    if (next.length != state.posts.length) {
      state = state.copyWith(posts: next);
    }
  }

  void prependExternalPost(FeedPost post) {
    state = state.copyWith(posts: <FeedPost>[post, ...state.posts]);
  }

  /// Plays or pauses whisper audio via `just_audio` (`audioUrl` or `/media/audio/{mediaId}`).
  Future<void> toggleWhisperPlayback(String postId) async {
    if (state.activeWhisperPostId == postId) {
      await _audioPlayer?.stop();
      state = state.copyWith(
        activeWhisperPostId: null,
        activeWhisperProgress: 0.0,
      );
      return;
    }

    final post = state.posts.where((p) => p.id == postId).firstOrNull;
    if (post == null) return;

    var url = post.audioUrl;
    if ((url == null || url.isEmpty) &&
        post.audioMediaId != null &&
        post.audioMediaId!.isNotEmpty) {
      url = await ref
          .read(mediaUploadServiceProvider)
          .fetchAudioStreamUrl(post.audioMediaId!);
    }

    state = state.copyWith(
      activeWhisperPostId: postId,
      activeWhisperProgress: 0.0,
    );

    if (url == null || url.isEmpty) return;

    try {
      _audioPlayer ??= AudioPlayer();
      await _playerStateSub?.cancel();
      await _playerPosSub?.cancel();

      _playerStateSub = _audioPlayer!.playerStateStream.listen((playerState) {
        if (playerState.processingState == ProcessingState.completed) {
          state = state.copyWith(
            activeWhisperPostId: null,
            activeWhisperProgress: 0.0,
          );
        }
      });

      _playerPosSub = _audioPlayer!.positionStream.listen((position) {
        final total = _audioPlayer?.duration;
        if (total != null &&
            total.inMilliseconds > 0 &&
            state.activeWhisperPostId == postId) {
          final progress =
              (position.inMilliseconds / total.inMilliseconds).clamp(0.0, 1.0);
          state = state.copyWith(activeWhisperProgress: progress);
        }
      });

      await _audioPlayer!.setUrl(url);
      await _audioPlayer!.play();
    } catch (_) {
      state = state.copyWith(
        activeWhisperPostId: null,
        activeWhisperProgress: 0.0,
      );
    }
  }

  /// Publishes a new post via `POST /posts` and prepends the server response.
  Future<String?> createPost({
    required String title,
    required String body,
    required FeedPostKind kind,
    String audience = 'campus',
    bool isAnon = false,
    String? locationLabel,
    List<String> tags = const <String>[],
    List<String> imageMediaIds = const <String>[],
    String? audioMediaId,
    String? voiceMask,
    List<String> pollOptions = const <String>[],
    int pollDurationHours = 24,
    int? expiresInHours,
  }) async {
    try {
      final response = await ref.read(apiClientProvider).postJson(
        '/posts',
        data: <String, dynamic>{
          'title': title.trim(),
          'body': body.trim(),
          'kind': kind.name,
          'audience': audience,
          'is_anon': isAnon,
          if (locationLabel != null && locationLabel.trim().isNotEmpty)
            'location_label': locationLabel.trim(),
          'tags': tags,
          if (imageMediaIds.isNotEmpty) 'image_media_ids': imageMediaIds,
          if (audioMediaId != null && audioMediaId.isNotEmpty)
            'audio_media_id': audioMediaId,
          if (voiceMask != null && voiceMask.isNotEmpty)
            'voice_mask': voiceMask,
          if (pollOptions.length >= 2)
            'poll': <String, dynamic>{
              'options': pollOptions,
              'duration_hours': pollDurationHours,
            },
          'expires_in_hours': ?expiresInHours,
        },
      );

      final created = FeedPost.fromJson(response);
      state = state.copyWith(
        activeFilter: FeedFilter.hot,
        posts: <FeedPost>[created, ...state.posts],
      );
      ref.read(threadDirectoryProvider.notifier).registerFeedPost(created);
      return null;
    } on ApiException catch (error) {
      return error.message;
    } catch (_) {
      return 'Could not publish post. Please try again.';
    }
  }

  int _voteDelta(VoteDirection direction) {
    return switch (direction) {
      VoteDirection.up => 1,
      VoteDirection.down => -1,
      VoteDirection.none => 0,
    };
  }
}

final feedProvider = NotifierProvider<FeedNotifier, FeedState>(
  FeedNotifier.new,
);

/// Derived list of posts for the active feed stream.
final filteredFeedPostsProvider = Provider<List<FeedPost>>((ref) {
  return ref.watch(feedProvider.select((s) => s.posts));
});

/// State controller for feed search query, recent chips, and discovery sections.
class FeedSearchNotifier extends Notifier<FeedSearchState> {
  Timer? _searchDebounce;
  int _searchSeq = 0;
  bool _hasLoadedDiscovery = false;

  @override
  FeedSearchState build() {
    ref.onDispose(() => _searchDebounce?.cancel());
    return const FeedSearchState(
      query: '',
      recentSearches: <String>[],
      trendingTopics: <TrendingTopic>[],
      visualWhispers: <VisualWhisperItem>[],
      channels: <CampusChannel>[],
      allTags: <String>[],
    );
  }

  Future<void> ensureDiscoveryLoaded() async {
    if (_hasLoadedDiscovery) return;
    _hasLoadedDiscovery = true;
    await loadDiscovery();
  }

  /// Loads `GET /search/discovery` and `GET /users/me/recent-searches`.
  Future<void> loadDiscovery() async {
    state = state.copyWith(isLoadingDiscovery: true, clearErrorMessage: true);
    final api = ref.read(apiClientProvider);
    try {
      final results = await Future.wait<Map<String, dynamic>>(<Future<Map<String, dynamic>>>[
        api.getJson('/search/discovery'),
        api.getJson('/users/me/recent-searches'),
      ]);

      final discovery = results[0];
      final recent = results[1];

      final topics =
          (discovery['trending_topics'] as List<dynamic>? ?? const <dynamic>[])
              .whereType<Map<String, dynamic>>()
              .map(TrendingTopic.fromJson)
              .toList(growable: false);
      final whispers =
          (discovery['visual_whispers'] as List<dynamic>? ?? const <dynamic>[])
              .whereType<Map<String, dynamic>>()
              .map(VisualWhisperItem.fromJson)
              .toList(growable: false);
      final channels =
          (discovery['channels'] as List<dynamic>? ?? const <dynamic>[])
              .whereType<Map<String, dynamic>>()
              .map(CampusChannel.fromJson)
              .toList(growable: false);
      final allTags =
          (discovery['all_tags'] as List<dynamic>? ?? const <dynamic>[])
              .map((e) => e.toString())
              .toList(growable: false);
      final recentTerms =
          (recent['terms'] as List<dynamic>? ?? const <dynamic>[])
              .map((e) => e.toString())
              .toList(growable: false);

      if (!ref.mounted) return;
      state = state.copyWith(
        recentSearches: recentTerms,
        trendingTopics: topics,
        visualWhispers: whispers,
        channels: channels,
        allTags: allTags,
        isLoadingDiscovery: false,
      );
    } on ApiException catch (error) {
      if (!ref.mounted) return;
      state = state.copyWith(
        isLoadingDiscovery: false,
        errorMessage: error.message,
      );
    } catch (_) {
      if (!ref.mounted) return;
      state = state.copyWith(
        isLoadingDiscovery: false,
        errorMessage: 'Could not load search discovery.',
      );
    }
  }

  void setQuery(String query) {
    if (state.query == query) return;
    _searchDebounce?.cancel();
    final trimmed = query.trim();

    if (trimmed.isEmpty) {
      _searchSeq += 1;
      state = state.copyWith(
        query: query,
        results: const <FeedPost>[],
        nextCursor: null,
        isLoading: false,
        clearErrorMessage: true,
      );
      return;
    }

    state = state.copyWith(query: query, isLoading: true, clearErrorMessage: true);
    final seq = ++_searchSeq;
    _searchDebounce = Timer(const Duration(milliseconds: 300), () {
      unawaited(_executeSearch(trimmed, seq: seq, refresh: true));
    });
  }

  Future<void> loadMoreResults() async {
    final trimmed = state.query.trim();
    if (trimmed.isEmpty || !state.hasMore || state.isLoadingMore) return;
    await _executeSearch(trimmed, seq: _searchSeq, refresh: false);
  }

  Future<void> _executeSearch(
    String query, {
    required int seq,
    required bool refresh,
  }) async {
    if (!refresh) {
      state = state.copyWith(isLoadingMore: true, clearErrorMessage: true);
    }
    try {
      final json = await ref.read(apiClientProvider).getJson(
        '/feed/search',
        queryParameters: <String, dynamic>{
          'q': query,
          'limit': 20,
          if (!refresh && state.nextCursor != null) 'cursor': state.nextCursor,
        },
      );
      if (!ref.mounted || seq != _searchSeq) return;
      final page = PaginatedResult<FeedPost>.fromJson(json, FeedPost.fromJson);
      state = state.copyWith(
        results:
            refresh ? page.items : <FeedPost>[...state.results, ...page.items],
        nextCursor: page.nextCursor,
        isLoading: false,
        isLoadingMore: false,
        clearErrorMessage: true,
      );
    } on ApiException catch (error) {
      if (!ref.mounted || seq != _searchSeq) return;
      state = state.copyWith(
        isLoading: false,
        isLoadingMore: false,
        errorMessage: error.message,
      );
    } catch (_) {
      if (!ref.mounted || seq != _searchSeq) return;
      state = state.copyWith(
        isLoading: false,
        isLoadingMore: false,
        errorMessage: 'Search failed. Try again.',
      );
    }
  }

  Future<void> selectRecentOrTrending(String term) async {
    final trimmed = term.trim();
    if (trimmed.isEmpty) return;
    _searchDebounce?.cancel();

    final updatedRecent = <String>[
      trimmed,
      ...state.recentSearches.where((item) => item != trimmed),
    ];
    final seq = ++_searchSeq;
    state = state.copyWith(
      query: trimmed,
      recentSearches: updatedRecent,
      isLoading: true,
      clearErrorMessage: true,
    );

    unawaited(_executeSearch(trimmed, seq: seq, refresh: true));
    try {
      final response = await ref.read(apiClientProvider).postJson(
        '/users/me/recent-searches',
        data: <String, dynamic>{'term': trimmed},
      );
      final terms = (response['terms'] as List<dynamic>? ?? const <dynamic>[])
          .map((e) => e.toString())
          .toList(growable: false);
      if (terms.isNotEmpty) {
        state = state.copyWith(recentSearches: terms);
      }
    } catch (_) {}
  }

  Future<void> removeRecentSearch(String term) async {
    final previous = state.recentSearches;
    state = state.copyWith(
      recentSearches:
          previous.where((item) => item != term).toList(growable: false),
    );
    try {
      await ref.read(apiClientProvider).deleteJson(
        '/users/me/recent-searches',
        queryParameters: <String, dynamic>{'term': term},
      );
    } catch (_) {
      state = state.copyWith(recentSearches: previous);
    }
  }

  Future<void> clearAllRecentSearches() async {
    if (state.recentSearches.isEmpty) return;
    final previous = state.recentSearches;
    state = state.copyWith(recentSearches: const <String>[]);
    try {
      await ref.read(apiClientProvider).deleteJson('/users/me/recent-searches');
    } catch (_) {
      state = state.copyWith(recentSearches: previous);
    }
  }
}

final feedSearchProvider =
    NotifierProvider<FeedSearchNotifier, FeedSearchState>(
  FeedSearchNotifier.new,
);

/// Derived search results returned by `GET /feed/search`.
final searchResultsProvider = Provider<List<FeedPost>>((ref) {
  return ref.watch(feedSearchProvider.select((s) => s.results));
});
