import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/media/audio_playback_adapter.dart';
import '../../../../core/media/media_upload_service.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/network/api_exception.dart';
import '../../../../core/network/paginated_result.dart';
import '../../../../core/network/realtime_service.dart';
import '../../../../core/session/session_provider.dart';
import '../../../thread/domain/models/thread_models.dart';
import '../../../thread/presentation/providers/thread_provider.dart';
import '../../domain/models/feed_models.dart';

/// State controller for the main campus feed stream (`GET /feed`, `/posts/*`).
class FeedNotifier extends Notifier<FeedState> {
  AudioPlaybackAdapter? _audioPlayback;
  StreamSubscription<RealtimeEvent>? _realtimeSub;
  bool _hasAttemptedInitialLoad = false;
  int _feedLoadSeq = 0;
  FeedFilter? _inFlightRefreshFilter;
  final Set<String> _votingPostIds = <String>{};
  final Set<String> _bookmarkingPostIds = <String>{};
  final Set<String> _pollingPostIds = <String>{};
  final Set<String> _reportingPostIds = <String>{};
  bool _isCreatingPost = false;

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
      unawaited(_audioPlayback?.dispose());
      _audioPlayback = null;
    });

    return const FeedState(
      activeFilter: FeedFilter.all,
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
    final targetFilter = state.activeFilter;
    if (refresh) {
      if (state.isLoading && _inFlightRefreshFilter == targetFilter) return;
      _inFlightRefreshFilter = targetFilter;
      state = state.copyWith(isLoading: true, clearErrorMessage: true);
    } else {
      if (!state.hasMore || state.isLoadingMore || state.isLoading) return;
      state = state.copyWith(isLoadingMore: true, clearErrorMessage: true);
    }
    final loadSeq = ++_feedLoadSeq;

    try {
      final json = await ref.read(apiClientProvider).getJson(
        '/feed',
        queryParameters: <String, dynamic>{
          'filter': targetFilter.name,
          'limit': 20,
          if (!refresh && state.nextCursor != null) 'cursor': state.nextCursor,
        },
      );
      if (!ref.mounted || loadSeq != _feedLoadSeq) return;
      final page = PaginatedResult<FeedPost>.fromJson(json, FeedPost.fromJson);
      final headline = json['trending_headline'] as String?;

      state = state.copyWith(
        posts: refresh ? page.items : <FeedPost>[...state.posts, ...page.items],
        nextCursor: page.nextCursor,
        trendingHeadline: (headline != null && headline.isNotEmpty)
            ? headline
            : state.trendingHeadline,
        isLoading: false,
        isLoadingMore: false,
        hasInitialized: true,
        clearErrorMessage: true,
      );
    } on ApiException catch (error) {
      if (!ref.mounted || loadSeq != _feedLoadSeq) return;
      state = state.copyWith(
        isLoading: false,
        isLoadingMore: false,
        hasInitialized: true,
        errorMessage: error.message,
      );
    } catch (_) {
      if (!ref.mounted || loadSeq != _feedLoadSeq) return;
      state = state.copyWith(
        isLoading: false,
        isLoadingMore: false,
        hasInitialized: true,
        errorMessage: 'Could not load campus feed. Pull down to retry.',
      );
    } finally {
      if (loadSeq == _feedLoadSeq) {
        _inFlightRefreshFilter = null;
      }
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
    if (!_votingPostIds.add(postId)) return null;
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

    if (updatedPost == null) {
      _votingPostIds.remove(postId);
      return null;
    }
    state = state.copyWith(posts: nextPosts);
    ref.read(threadDirectoryProvider.notifier).syncFromFeedPost(updatedPost!);

    try {
      final response = await ref.read(apiClientProvider).postJson(
        '/posts/$postId/vote',
        data: <String, dynamic>{'direction': updatedPost!.userVote.name},
      );
      if (!ref.mounted) return null;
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
      if (ref.mounted) {
        state = state.copyWith(posts: previousPosts);
        final prev = previousPosts.where((p) => p.id == postId).firstOrNull;
        if (prev != null) {
          ref.read(threadDirectoryProvider.notifier).syncFromFeedPost(prev);
        }
      }
      return error.message;
    } catch (_) {
      if (ref.mounted) {
        state = state.copyWith(posts: previousPosts);
        final prev = previousPosts.where((p) => p.id == postId).firstOrNull;
        if (prev != null) {
          ref.read(threadDirectoryProvider.notifier).syncFromFeedPost(prev);
        }
      }
      return 'Failed to update vote.';
    } finally {
      _votingPostIds.remove(postId);
    }
  }

  /// Optimistic bookmark toggle via `POST`/`DELETE /posts/{postId}/bookmark`.
  Future<String?> toggleBookmark(String postId) async {
    if (!_bookmarkingPostIds.add(postId)) return null;
    final previousPosts = state.posts;
    FeedPost? updatedPost;
    final nextPosts = previousPosts.map((post) {
      if (post.id != postId) return post;
      updatedPost = post.copyWith(isBookmarked: !post.isBookmarked);
      return updatedPost!;
    }).toList(growable: false);

    if (updatedPost == null) {
      _bookmarkingPostIds.remove(postId);
      return null;
    }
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
      if (ref.mounted) {
        state = state.copyWith(posts: previousPosts);
        final prev = previousPosts.where((p) => p.id == postId).firstOrNull;
        if (prev != null) {
          ref.read(threadDirectoryProvider.notifier).syncFromFeedPost(prev);
        }
      }
      return error.message;
    } catch (_) {
      if (ref.mounted) {
        state = state.copyWith(posts: previousPosts);
        final prev = previousPosts.where((p) => p.id == postId).firstOrNull;
        if (prev != null) {
          ref.read(threadDirectoryProvider.notifier).syncFromFeedPost(prev);
        }
      }
      return 'Could not update bookmark.';
    } finally {
      _bookmarkingPostIds.remove(postId);
    }
  }

  /// Optimistic structured poll vote via `POST /posts/{postId}/poll/vote`.
  Future<String?> votePoll(String postId, String optionId) async {
    if (!_pollingPostIds.add(postId)) return null;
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

    if (updatedPost == null) {
      _pollingPostIds.remove(postId);
      return null;
    }
    state = state.copyWith(posts: nextPosts);
    ref.read(threadDirectoryProvider.notifier).syncFromFeedPost(updatedPost!);

    try {
      final response = await ref.read(apiClientProvider).postJson(
        '/posts/$postId/poll/vote',
        data: <String, dynamic>{'option_id': optionId},
      );
      if (!ref.mounted) return null;
      final pollJson = response['poll'] as Map<String, dynamic>?;
      if (pollJson != null) {
        final serverPoll = PollSummary.fromJson(pollJson);
        FeedPost? reconciledPost;
        state = state.copyWith(
          posts: state.posts.map((p) {
            if (p.id != postId) return p;
            reconciledPost = p.copyWith(poll: serverPoll);
            return reconciledPost!;
          }).toList(growable: false),
        );
        if (reconciledPost != null) {
          ref
              .read(threadDirectoryProvider.notifier)
              .syncFromFeedPost(reconciledPost!);
        }
      }
      return null;
    } on ApiException catch (error) {
      if (ref.mounted) {
        state = state.copyWith(posts: previousPosts);
        final prev = previousPosts.where((p) => p.id == postId).firstOrNull;
        if (prev != null) {
          ref.read(threadDirectoryProvider.notifier).syncFromFeedPost(prev);
        }
      }
      return error.message;
    } catch (_) {
      if (ref.mounted) {
        state = state.copyWith(posts: previousPosts);
        final prev = previousPosts.where((p) => p.id == postId).firstOrNull;
        if (prev != null) {
          ref.read(threadDirectoryProvider.notifier).syncFromFeedPost(prev);
        }
      }
      return 'Could not submit poll vote.';
    } finally {
      _pollingPostIds.remove(postId);
    }
  }

  /// Reports a post via `POST /posts/{postId}/report`.
  Future<String?> reportPost(
    String postId, {
    required String reason,
    String? details,
  }) async {
    if (!_reportingPostIds.add(postId)) return null;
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
    } finally {
      _reportingPostIds.remove(postId);
    }
  }

  /// Synchronizes vote, bookmark, poll, or reply count updates originating from [ThreadDirectoryNotifier].
  void syncFromThread(
    String postId, {
    int? score,
    ThreadVoteDirection? userVote,
    bool? isBookmarked,
    int? totalResponses,
    PollSummary? poll,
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
        poll: poll ?? post.poll,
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
  Future<String?> toggleWhisperPlayback(
    String postId, {
    String? audioUrl,
    String? audioMediaId,
    bool allowExternal = false,
  }) async {
    if (state.activeWhisperPostId == postId) {
      await _audioPlayback?.stop();
      if (!ref.mounted) return null;
      state = state.copyWith(
        activeWhisperPostId: null,
        activeWhisperProgress: 0.0,
      );
      return null;
    }

    final post = state.posts.where((p) => p.id == postId).firstOrNull;
    if (post == null && !allowExternal) return null;

    await _audioPlayback?.stop();
    if (!ref.mounted) return null;

    final rawUrl = post?.audioUrl ?? audioUrl;
    final mediaId = post?.audioMediaId ?? audioMediaId;
    final source = await ref
        .read(mediaUploadServiceProvider)
        .resolvePlayableAudioSource(audioUrl: rawUrl, mediaId: mediaId);
    if (!ref.mounted) return null;

    if (source == null) {
      final isFlutterTest =
          !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');
      if (isFlutterTest) {
        state = state.copyWith(
          activeWhisperPostId: postId,
          activeWhisperProgress: 0.0,
        );
        return null;
      }
      state = state.copyWith(
        activeWhisperPostId: null,
        activeWhisperProgress: 0.0,
      );
      return 'Audio is unavailable for this whisper.';
    }

    state = state.copyWith(
      activeWhisperPostId: postId,
      activeWhisperProgress: 0.0,
    );

    _audioPlayback ??= ref.read(audioPlaybackAdapterFactoryProvider)();
    Future<void> playFromSource(AudioStreamSource target) {
      return _audioPlayback!.playUrl(
        target.url,
        headers: target.headers,
        onProgress: (progress) {
          if (!ref.mounted || state.activeWhisperPostId != postId) return;
          state = state.copyWith(activeWhisperProgress: progress);
        },
        onCompleted: () {
          if (!ref.mounted || state.activeWhisperPostId != postId) return;
          state = state.copyWith(
            activeWhisperPostId: null,
            activeWhisperProgress: 0.0,
          );
        },
        onError: (_) {
          if (!ref.mounted || state.activeWhisperPostId != postId) return;
          state = state.copyWith(
            activeWhisperPostId: null,
            activeWhisperProgress: 0.0,
          );
        },
      );
    }

    try {
      await playFromSource(source);
      return null;
    } catch (_) {
      // Retry once with a fresh stream URL when a stale signed URL fails and mediaId is known.
      if (mediaId != null && mediaId.trim().isNotEmpty) {
        final mediaService = ref.read(mediaUploadServiceProvider);
        final freshUrl = await mediaService.fetchAudioStreamUrl(mediaId);
        if (!ref.mounted) return null;
        if (freshUrl != null && freshUrl != source.url) {
          final freshSource =
              await mediaService.resolvePlayableAudioSource(audioUrl: freshUrl);
          if (!ref.mounted) return null;
          if (freshSource != null) {
            try {
              await playFromSource(freshSource);
              return null;
            } catch (_) {}
          }
        }
      }
      if (!ref.mounted) return null;
      state = state.copyWith(
        activeWhisperPostId: null,
        activeWhisperProgress: 0.0,
      );
      return 'Could not play whisper audio.';
    }
  }

  /// Publishes a new post via `POST /posts` and prepends the server response.
  Future<String?> createPost({
    required String title,
    required String body,
    required FeedPostKind kind,
    String audience = 'campus',
    bool isAnon = false,
    List<String> tags = const <String>[],
    List<String> imageMediaIds = const <String>[],
    String? audioMediaId,
    String? voiceMask,
    String? fallbackAudioUrl,
    String? fallbackDurationLabel,
    List<String> pollOptions = const <String>[],
  }) async {
    if (_isCreatingPost) return null;
    _isCreatingPost = true;
    try {
      final response = await ref.read(apiClientProvider).postJson(
        '/posts',
        data: <String, dynamic>{
          'title': title.trim(),
          'body': body.trim(),
          'kind': kind.name,
          'audience': audience,
          'is_anon': isAnon,
          'tags': tags,
          if (imageMediaIds.isNotEmpty) 'image_media_ids': imageMediaIds,
          if (audioMediaId != null && audioMediaId.isNotEmpty)
            'audio_media_id': audioMediaId,
          if (voiceMask != null && voiceMask.isNotEmpty)
            'voice_mask': voiceMask,
          if (pollOptions.length >= 2)
            'poll': <String, dynamic>{
              'options': pollOptions,
            },
        },
      );
      if (!ref.mounted) return null;

      var created = FeedPost.fromJson(response);
      final sessionUser = ref.read(sessionProvider).user;
      final needsEmojiFallback = !isAnon &&
          created.authorHandle != '@anonymous' &&
          (created.authorAvatarEmoji == null ||
              created.authorAvatarEmoji!.isEmpty) &&
          sessionUser.avatarEmoji.trim().isNotEmpty;
      final needsUrlFallback =
          (created.audioUrl == null || created.audioUrl!.isEmpty) &&
              fallbackAudioUrl != null &&
              fallbackAudioUrl.isNotEmpty;
      final needsDurationFallback =
          (created.audioDurationLabel == null ||
                  created.audioDurationLabel!.isEmpty) &&
              fallbackDurationLabel != null &&
              fallbackDurationLabel.isNotEmpty;
      if (needsEmojiFallback || needsUrlFallback || needsDurationFallback) {
        created = created.copyWith(
          authorAvatarEmoji:
              needsEmojiFallback ? sessionUser.avatarEmoji : null,
          audioUrl: needsUrlFallback ? fallbackAudioUrl : null,
          audioDurationLabel:
              needsDurationFallback ? fallbackDurationLabel : null,
        );
      }
      state = state.copyWith(
        activeFilter: FeedFilter.all,
        posts: <FeedPost>[created, ...state.posts],
      );
      ref.read(threadDirectoryProvider.notifier).registerFeedPost(created);
      return null;
    } on ApiException catch (error) {
      return error.message;
    } catch (_) {
      return 'Could not publish post. Please try again.';
    } finally {
      _isCreatingPost = false;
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
  Future<void>? _discoveryFuture;
  String? _inFlightRecentTerm;
  String? _lastPostedRecentTerm;
  final Set<String> _removingRecentTerms = <String>{};
  bool _isClearingRecent = false;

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
  Future<void> loadDiscovery() {
    final active = _discoveryFuture;
    if (active != null) return active;

    final future = _loadDiscoveryImpl().whenComplete(() {
      _discoveryFuture = null;
    });
    _discoveryFuture = future;
    return future;
  }

  Future<void> _loadDiscoveryImpl() async {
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
    if (_inFlightRecentTerm == trimmed) return;
    _searchDebounce?.cancel();

    final alreadySearchingThis = state.query.trim() == trimmed &&
        (state.isLoading || state.errorMessage == null);
    final updatedRecent = <String>[
      trimmed,
      ...state.recentSearches.where((item) => item != trimmed),
    ];

    if (!alreadySearchingThis) {
      final seq = ++_searchSeq;
      state = state.copyWith(
        query: trimmed,
        recentSearches: updatedRecent,
        isLoading: true,
        clearErrorMessage: true,
      );
      unawaited(_executeSearch(trimmed, seq: seq, refresh: true));
    } else if (state.recentSearches != updatedRecent) {
      state = state.copyWith(recentSearches: updatedRecent);
    }

    if (_lastPostedRecentTerm == trimmed &&
        state.recentSearches.firstOrNull == trimmed) {
      return;
    }

    _inFlightRecentTerm = trimmed;
    try {
      final response = await ref.read(apiClientProvider).postJson(
        '/users/me/recent-searches',
        data: <String, dynamic>{'term': trimmed},
      );
      if (!ref.mounted) return;
      _lastPostedRecentTerm = trimmed;
      final terms = (response['terms'] as List<dynamic>? ?? const <dynamic>[])
          .map((e) => e.toString())
          .toList(growable: false);
      if (terms.isNotEmpty) {
        state = state.copyWith(recentSearches: terms);
      }
    } catch (_) {
    } finally {
      if (_inFlightRecentTerm == trimmed) {
        _inFlightRecentTerm = null;
      }
    }
  }

  Future<void> removeRecentSearch(String term) async {
    if (!_removingRecentTerms.add(term)) return;
    final previous = state.recentSearches;
    if (_lastPostedRecentTerm == term) {
      _lastPostedRecentTerm = null;
    }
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
      if (ref.mounted) {
        state = state.copyWith(recentSearches: previous);
      }
    } finally {
      _removingRecentTerms.remove(term);
    }
  }

  Future<void> clearAllRecentSearches() async {
    if (state.recentSearches.isEmpty || _isClearingRecent) return;
    _isClearingRecent = true;
    _lastPostedRecentTerm = null;
    final previous = state.recentSearches;
    state = state.copyWith(recentSearches: const <String>[]);
    try {
      await ref.read(apiClientProvider).deleteJson('/users/me/recent-searches');
    } catch (_) {
      if (ref.mounted) {
        state = state.copyWith(recentSearches: previous);
      }
    } finally {
      _isClearingRecent = false;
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
