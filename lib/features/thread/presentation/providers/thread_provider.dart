import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/cache/local_cache_store.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/network/api_exception.dart';
import '../../../../core/network/realtime_service.dart';
import '../../../../core/session/session_provider.dart';
import '../../../feed/domain/models/feed_models.dart';
import '../../../feed/presentation/providers/feed_provider.dart';
import '../../domain/models/thread_models.dart';

/// Riverpod 3 state controller for thread details, votes, sorting, and replies.
class ThreadDirectoryNotifier extends Notifier<ThreadDirectoryState> {
  static const int _maxInMemoryThreads = 60;
  static const int _maxDiskCachedThreads = 40;
  static const String _diskBucket = 'threads';
  static const Duration _threadFreshnessWindow = Duration(seconds: 45);

  StreamSubscription<RealtimeEvent>? _realtimeSub;
  final Map<String, DateTime> _lastFetchedAt = <String, DateTime>{};
  final Set<String> _submittingThreadIds = <String>{};
  final Set<String> _votingThreadIds = <String>{};
  final Set<String> _pollingThreadIds = <String>{};
  final Set<String> _bookmarkingThreadIds = <String>{};
  final Set<String> _mutingThreadIds = <String>{};
  final Set<String> _hidingThreadIds = <String>{};
  final Set<String> _reportingThreadIds = <String>{};
  final Map<String, int> _commentVoteSeq = <String, int>{};
  final Map<String, String> _inFlightCommentVoteDir = <String, String>{};
  final Map<String, int> _threadLoadSeq = <String, int>{};

  @override
  ThreadDirectoryState build() {
    ref.listen<SessionStatus>(
      sessionProvider.select((s) => s.status),
      (prev, next) {
        if (next == SessionStatus.unauthenticated &&
            prev != null &&
            prev != SessionStatus.unauthenticated) {
          ref.invalidateSelf();
        }
      },
    );
    final handle = ref.watch(sessionProvider.select((s) => s.formattedHandle));

    _realtimeSub?.cancel();
    _realtimeSub = ref.read(realtimeServiceProvider).events.listen((event) {
      if (event.type == 'feed.post.metrics') {
        final postId = event.payload['post_id']?.toString();
        if (postId == null) return;
        final existing = state.threadsById[postId];
        if (existing == null) return;
        final score = (event.payload['score'] as num?)?.toInt();
        final commentCount = (event.payload['comment_count'] as num?)?.toInt() ??
            (event.payload['total_responses'] as num?)?.toInt();
        _putThread(
          existing.copyWith(
            score: score ?? existing.score,
            totalResponses: commentCount ?? existing.totalResponses,
          ),
        );
      }
    });

    ref.onDispose(() => unawaited(_realtimeSub?.cancel()));

    return ThreadDirectoryState(
      threadsById: const <String, ThreadDetail>{},
      currentUserHandle: handle,
    );
  }

  /// Fetches `GET /threads/{threadId}?sort=...`.
  Future<void> loadThread(
    String threadId, {
    CommentSortOrder? sort,
    bool force = false,
  }) async {
    final activeSort = sort ?? state.sortOrder;
    final fetchKey = '${threadId}_${activeSort.apiValue}';
    final existingThread = state.threadsById[threadId];
    final lastFetched = _lastFetchedAt[fetchKey];
    if (!force &&
        existingThread != null &&
        lastFetched != null &&
        (existingThread.comments.isNotEmpty ||
            existingThread.totalResponses == 0) &&
        DateTime.now().difference(lastFetched) < _threadFreshnessWindow) {
      return;
    }
    if (!force && state.loadingThreadIds.contains(threadId)) return;
    final loadSeq = (_threadLoadSeq[threadId] ?? 0) + 1;
    _threadLoadSeq[threadId] = loadSeq;

    final nextLoading = <String>{...state.loadingThreadIds, threadId};
    final nextErrors = Map<String, String>.from(state.errorsByThreadId)
      ..remove(threadId);
    state = state.copyWith(
      loadingThreadIds: nextLoading,
      errorsByThreadId: nextErrors,
    );

    if (existingThread == null || existingThread.comments.isEmpty) {
      final cachedEntry = ref.read(localCacheStoreProvider).readLruEntry<Map<String, dynamic>>(
        _diskBucket,
        fetchKey,
        parser: (data) => Map<String, dynamic>.from(data as Map),
      );
      if (cachedEntry != null) {
        final hydrated = _mergeThreadWithFallbacks(
          ThreadDetail.fromJson(cachedEntry.value),
          threadId,
        );
        _putThread(hydrated);
      }
    }

    try {
      final json = await ref.read(apiClientProvider).getJson(
        '/threads/$threadId',
        queryParameters: <String, dynamic>{'sort': activeSort.apiValue},
      );
      if (!ref.mounted || _threadLoadSeq[threadId] != loadSeq) return;
      _lastFetchedAt[fetchKey] = DateTime.now();
      unawaited(
        ref.read(localCacheStoreProvider).writeLruEntry(
          _diskBucket,
          fetchKey,
          json,
          maxEntries: _maxDiskCachedThreads,
        ),
      );
      final detail = _mergeThreadWithFallbacks(
        ThreadDetail.fromJson(json),
        threadId,
      );

      final updatedMap = Map<String, ThreadDetail>.from(state.threadsById);
      updatedMap.remove(threadId);
      updatedMap[threadId] = detail;
      _trimMemoryThreads(updatedMap);
      state = state.copyWith(
        threadsById: updatedMap,
        loadingThreadIds:
            state.loadingThreadIds.where((id) => id != threadId).toSet(),
      );
      ref.read(feedProvider.notifier).syncFromThread(
            threadId,
            totalResponses: detail.totalResponses,
          );
    } on ApiException catch (error) {
      final errors = Map<String, String>.from(state.errorsByThreadId);
      errors[threadId] = error.message;
      state = state.copyWith(
        loadingThreadIds:
            state.loadingThreadIds.where((id) => id != threadId).toSet(),
        errorsByThreadId: errors,
      );
    } catch (_) {
      final errors = Map<String, String>.from(state.errorsByThreadId);
      errors[threadId] = 'Could not load thread details.';
      state = state.copyWith(
        loadingThreadIds:
            state.loadingThreadIds.where((id) => id != threadId).toSet(),
        errorsByThreadId: errors,
      );
    }
  }

  /// Registers a newly created feed post so `/thread/:id` has immediate metadata while fetching comments.
  void registerFeedPost(FeedPost post) {
    _putThread(_threadFromFeedPost(post));
  }

  /// Synchronizes vote, poll, audio, and bookmark updates originating from [FeedNotifier].
  void syncFromFeedPost(FeedPost post) {
    final existing = state.threadsById[post.id];
    if (existing == null) {
      _putThread(_threadFromFeedPost(post));
      return;
    }
    _putThread(
      existing.copyWith(
        kind: post.kind,
        score: post.score,
        userVote: _toThreadVote(post.userVote),
        isBookmarked: post.isBookmarked,
        poll: post.poll ?? existing.poll,
        audioMediaId: post.audioMediaId ?? existing.audioMediaId,
        audioUrl: post.audioUrl ?? existing.audioUrl,
        voiceMask: post.voiceMask ?? existing.voiceMask,
        audioDurationLabel:
            post.audioDurationLabel ?? existing.audioDurationLabel,
        waveformBars: post.waveformBars.isNotEmpty
            ? post.waveformBars
            : existing.waveformBars,
        clues: post.clues.isNotEmpty ? post.clues : existing.clues,
        guessesRemaining: post.guessesRemaining > 0
            ? post.guessesRemaining
            : existing.guessesRemaining,
        targetConfessionId:
            post.targetConfessionId ?? existing.targetConfessionId,
      ),
    );
  }

  /// Optimistic structured poll vote via `POST /posts/{threadId}/poll/vote`.
  Future<String?> votePoll(String threadId, String optionId) async {
    if (!_pollingThreadIds.add(threadId)) return null;
    final current = state.threadForId(threadId);
    if (current == null || current.poll == null) {
      _pollingThreadIds.remove(threadId);
      return null;
    }
    final poll = current.poll!;
    if (poll.userVotedOptionId == optionId) {
      _pollingThreadIds.remove(threadId);
      return null;
    }

    final prevOptionId = poll.userVotedOptionId;
    final nextOptions = poll.options.map((opt) {
      if (opt.id == optionId) return opt.copyWith(votes: opt.votes + 1);
      if (opt.id == prevOptionId && opt.votes > 0) {
        return opt.copyWith(votes: opt.votes - 1);
      }
      return opt;
    }).toList(growable: false);
    final updatedPoll =
        poll.copyWith(options: nextOptions, userVotedOptionId: optionId);
    final updated = current.copyWith(poll: updatedPoll);
    _putThread(updated);
    ref.read(feedProvider.notifier).syncFromThread(
          threadId,
          poll: updatedPoll,
        );

    try {
      final response = await ref.read(apiClientProvider).postJson(
        '/posts/$threadId/poll/vote',
        data: <String, dynamic>{'option_id': optionId},
      );
      if (!ref.mounted) return null;
      final pollJson = response['poll'] as Map<String, dynamic>?;
      if (pollJson != null) {
        final serverPoll = PollSummary.fromJson(pollJson);
        final latest = state.threadForId(threadId);
        if (latest != null) {
          _putThread(latest.copyWith(poll: serverPoll));
        }
        ref.read(feedProvider.notifier).syncFromThread(
              threadId,
              poll: serverPoll,
            );
      }
      return null;
    } on ApiException catch (error) {
      if (ref.mounted) {
        _putThread(current);
        ref.read(feedProvider.notifier).syncFromThread(
              threadId,
              poll: current.poll,
            );
      }
      return error.message;
    } catch (_) {
      if (ref.mounted) {
        _putThread(current);
        ref.read(feedProvider.notifier).syncFromThread(
              threadId,
              poll: current.poll,
            );
      }
      return 'Could not submit poll vote.';
    } finally {
      _pollingThreadIds.remove(threadId);
    }
  }

  /// Plays or pauses whisper audio for [threadId], coordinated with [FeedNotifier].
  Future<String?> toggleWhisperPlayback(String threadId) async {
    final current = state.threadForId(threadId);
    return ref.read(feedProvider.notifier).toggleWhisperPlayback(
          threadId,
          audioUrl: current?.audioUrl,
          audioMediaId: current?.audioMediaId,
          allowExternal: true,
        );
  }

  /// Optimistic upvote/downvote via `POST /posts/{threadId}/vote` with rollback.
  Future<String?> toggleThreadVote(
    String threadId,
    ThreadVoteDirection direction,
  ) async {
    if (direction == ThreadVoteDirection.none) return null;
    if (!_votingThreadIds.add(threadId)) return null;
    final current = state.threadForId(threadId);
    if (current == null) {
      _votingThreadIds.remove(threadId);
      return null;
    }

    final nextVote =
        current.userVote == direction ? ThreadVoteDirection.none : direction;
    final oldDelta = _voteDelta(current.userVote);
    final newDelta = _voteDelta(nextVote);
    final updated = current.copyWith(
      userVote: nextVote,
      score: current.score + (newDelta - oldDelta),
    );
    _putThread(updated);
    ref.read(feedProvider.notifier).syncFromThread(
          threadId,
          score: updated.score,
          userVote: updated.userVote,
        );

    try {
      await ref.read(apiClientProvider).postJson(
        '/posts/$threadId/vote',
        data: <String, dynamic>{'direction': nextVote.name},
      );
      return null;
    } on ApiException catch (error) {
      if (ref.mounted) {
        _putThread(current);
        ref.read(feedProvider.notifier).syncFromThread(
              threadId,
              score: current.score,
              userVote: current.userVote,
            );
      }
      return error.message;
    } catch (_) {
      if (ref.mounted) {
        _putThread(current);
        ref.read(feedProvider.notifier).syncFromThread(
              threadId,
              score: current.score,
              userVote: current.userVote,
            );
      }
      return 'Could not update vote.';
    } finally {
      _votingThreadIds.remove(threadId);
    }
  }

  /// Optimistic bookmark toggle via `POST`/`DELETE /posts/{threadId}/bookmark`.
  Future<String?> toggleBookmark(String threadId) async {
    if (!_bookmarkingThreadIds.add(threadId)) return null;
    final current = state.threadForId(threadId);
    if (current == null) {
      _bookmarkingThreadIds.remove(threadId);
      return null;
    }
    final updated = current.copyWith(isBookmarked: !current.isBookmarked);
    _putThread(updated);
    ref.read(feedProvider.notifier).syncFromThread(
          threadId,
          isBookmarked: updated.isBookmarked,
        );

    try {
      final api = ref.read(apiClientProvider);
      if (updated.isBookmarked) {
        await api.postJson('/posts/$threadId/bookmark');
      } else {
        await api.deleteJson('/posts/$threadId/bookmark');
      }
      return null;
    } on ApiException catch (error) {
      if (ref.mounted) {
        _putThread(current);
        ref.read(feedProvider.notifier).syncFromThread(
              threadId,
              isBookmarked: current.isBookmarked,
            );
      }
      return error.message;
    } catch (_) {
      if (ref.mounted) {
        _putThread(current);
        ref.read(feedProvider.notifier).syncFromThread(
              threadId,
              isBookmarked: current.isBookmarked,
            );
      }
      return 'Could not update bookmark.';
    } finally {
      _bookmarkingThreadIds.remove(threadId);
    }
  }

  /// Toggles muted notifications via `POST`/`DELETE /posts/{threadId}/mute`.
  Future<String?> toggleMute(String threadId) async {
    if (!_mutingThreadIds.add(threadId)) return null;
    final current = state.threadForId(threadId);
    if (current == null) {
      _mutingThreadIds.remove(threadId);
      return null;
    }
    final updated = current.copyWith(isMuted: !current.isMuted);
    _putThread(updated);
    try {
      final api = ref.read(apiClientProvider);
      if (updated.isMuted) {
        await api.postJson('/posts/$threadId/mute');
      } else {
        await api.deleteJson('/posts/$threadId/mute');
      }
      return null;
    } on ApiException catch (error) {
      if (ref.mounted) _putThread(current);
      return error.message;
    } catch (_) {
      if (ref.mounted) _putThread(current);
      return 'Could not update mute state.';
    } finally {
      _mutingThreadIds.remove(threadId);
    }
  }

  /// Hides/unhides thread via `POST`/`DELETE /posts/{threadId}/hide`.
  Future<String?> hideThread(String threadId, {bool hidden = true}) async {
    if (!_hidingThreadIds.add(threadId)) return null;
    final current = state.threadForId(threadId);
    if (current == null) {
      _hidingThreadIds.remove(threadId);
      return null;
    }
    _putThread(current.copyWith(isHidden: hidden));
    try {
      final api = ref.read(apiClientProvider);
      if (hidden) {
        await api.postJson('/posts/$threadId/hide');
        ref.read(feedProvider.notifier).removePostLocally(threadId);
      } else {
        await api.deleteJson('/posts/$threadId/hide');
      }
      return null;
    } on ApiException catch (error) {
      if (ref.mounted) _putThread(current);
      return error.message;
    } catch (_) {
      if (ref.mounted) _putThread(current);
      return 'Could not update thread visibility.';
    } finally {
      _hidingThreadIds.remove(threadId);
    }
  }

  /// Reports thread via `POST /posts/{threadId}/report`.
  Future<String?> reportThread(
    String threadId, {
    String reason = 'other',
    String? details,
  }) async {
    if (!_reportingThreadIds.add(threadId)) return null;
    final current = state.threadForId(threadId);
    if (current == null) {
      _reportingThreadIds.remove(threadId);
      return null;
    }
    _putThread(current.copyWith(isReported: true));
    try {
      await ref.read(apiClientProvider).postJson(
        '/posts/$threadId/report',
        data: <String, dynamic>{
          'reason': reason,
          if (details != null && details.isNotEmpty) 'details': details,
        },
      );
      return null;
    } on ApiException catch (error) {
      if (ref.mounted) _putThread(current);
      return error.message;
    } catch (_) {
      if (ref.mounted) _putThread(current);
      return 'Could not report thread.';
    } finally {
      _reportingThreadIds.remove(threadId);
    }
  }

  /// Updates [CommentSortOrder] and refreshes `GET /threads/{threadId}?sort=...`.
  void setSortOrder(CommentSortOrder order, {String? threadId}) {
    if (state.sortOrder == order) return;
    state = state.copyWith(sortOrder: order);
    if (threadId != null) {
      unawaited(loadThread(threadId, sort: order, force: true));
    }
  }

  void setReplyingTo({String? handle, String? commentId}) {
    if (handle == null && commentId == null) {
      clearReplyingTo();
      return;
    }
    state = state.copyWith(
      replyingToHandle: handle,
      replyingToCommentId: commentId,
    );
  }

  void clearReplyingTo() {
    state = state.copyWith(
      clearReplyingToHandle: true,
      clearReplyingToCommentId: true,
    );
  }

  ThreadComment? _findComment(List<ThreadComment> comments, String commentId) {
    for (final comment in comments) {
      if (comment.id == commentId) return comment;
      final nested = _findComment(comment.replies, commentId);
      if (nested != null) return nested;
    }
    return null;
  }

  /// Optimistic upvote toggle on a comment via `POST /comments/{commentId}/vote`.
  Future<String?> toggleCommentUpvote(String threadId, String commentId) async {
    final current = state.threadForId(threadId);
    if (current == null) return null;
    final targetComment = _findComment(current.comments, commentId);
    if (targetComment == null) return null;

    final nextDirection = targetComment.isUpvoted ? 'none' : 'up';
    if (_inFlightCommentVoteDir[commentId] == nextDirection) return null;

    final seq = (_commentVoteSeq[commentId] ?? 0) + 1;
    _commentVoteSeq[commentId] = seq;
    _inFlightCommentVoteDir[commentId] = nextDirection;

    final updatedComments = _toggleUpvoteRecursive(
      current.comments,
      commentId,
      onFound: (_) {},
    );
    _putThread(current.copyWith(comments: updatedComments));

    try {
      await ref.read(apiClientProvider).postJson(
        '/comments/$commentId/vote',
        data: <String, dynamic>{
          'direction': nextDirection,
        },
      );
      return null;
    } on ApiException catch (error) {
      if (ref.mounted && seq == _commentVoteSeq[commentId]) {
        _putThread(current);
      }
      return error.message;
    } catch (_) {
      if (ref.mounted && seq == _commentVoteSeq[commentId]) {
        _putThread(current);
      }
      return 'Could not update comment vote.';
    } finally {
      if (seq == _commentVoteSeq[commentId]) {
        _inFlightCommentVoteDir.remove(commentId);
      }
    }
  }

  /// Submits a reply via `POST /posts/{threadId}/comments`.
  /// Guards against concurrent duplicate submissions on the same thread.
  /// Returns `null` on success, or an error string (e.g. `DOXX_BLOCKED`) on failure.
  Future<String?> submitReply(String threadId, String rawBody) async {
    if (ref.read(sessionProvider).isGenderMissing) {
      return 'Commenting is disabled because your account gender is not specified.';
    }
    final trimmed = rawBody.trim();
    if (trimmed.isEmpty) {
      return 'Enter a reply before sending.';
    }

    if (_submittingThreadIds.contains(threadId)) {
      return null;
    }

    final current = state.threadForId(threadId);
    if (current == null) return 'Thread is still loading.';

    final targetId = state.replyingToCommentId;
    final clientNonce = 'reply_${DateTime.now().microsecondsSinceEpoch}';
    _submittingThreadIds.add(threadId);
    try {
      final response = await ref.read(apiClientProvider).postJson(
        '/posts/$threadId/comments',
        data: <String, dynamic>{
          'body': trimmed,
          'parent_comment_id': targetId,
          'client_nonce': clientNonce,
        },
      );

      final latest = state.threadForId(threadId) ?? current;
      final commentJson = response['comment'] as Map<String, dynamic>? ??
          (response.containsKey('id') && response.containsKey('body')
              ? response
              : null);
      final newReply = commentJson != null
          ? ThreadComment.fromJson(commentJson)
          : ThreadComment(
              id: 'tmp_${DateTime.now().microsecondsSinceEpoch}',
              authorHandle: state.currentUserHandle.isEmpty
                  ? '@anonymous'
                  : state.currentUserHandle,
              isOp: state.currentUserHandle == latest.authorHandle,
              authorMeta: 'Just now',
              body: trimmed,
              score: 1,
              isUpvoted: true,
              timeAgo: 'now',
              ageMinutes: 0,
            );

      final totalResponses =
          (response['total_responses'] as num?)?.toInt() ??
              (latest.totalResponses + 1);

      List<ThreadComment> updatedComments = latest.comments;
      if (!_containsCommentId(latest.comments, newReply.id)) {
        var insertedNested = false;
        if (targetId != null) {
          updatedComments = _appendNestedReply(
            latest.comments,
            targetId,
            newReply,
            onInserted: () => insertedNested = true,
          );
          if (!insertedNested) {
            updatedComments = <ThreadComment>[...latest.comments, newReply];
          }
        } else {
          updatedComments = <ThreadComment>[...latest.comments, newReply];
        }
      }

      final updatedThread = latest.copyWith(
        comments: updatedComments,
        totalResponses: totalResponses,
      );

      final nextMap = Map<String, ThreadDetail>.from(state.threadsById);
      nextMap[updatedThread.id] = updatedThread;

      state = state.copyWith(
        threadsById: nextMap,
        clearReplyingToHandle: true,
        clearReplyingToCommentId: true,
      );
      ref.read(feedProvider.notifier).syncFromThread(
            threadId,
            totalResponses: updatedThread.totalResponses,
          );
      return null;
    } on ApiException catch (error) {
      return error.message;
    } catch (_) {
      return 'Could not submit reply. Please try again.';
    } finally {
      _submittingThreadIds.remove(threadId);
    }
  }

  bool _containsCommentId(List<ThreadComment> comments, String targetId) {
    if (targetId.isEmpty) return false;
    for (final comment in comments) {
      if (comment.id == targetId) return true;
      if (comment.replies.isNotEmpty &&
          _containsCommentId(comment.replies, targetId)) {
        return true;
      }
    }
    return false;
  }

  ThreadDetail _threadFromFeedPost(FeedPost post) {
    return ThreadDetail(
      id: post.id,
      kind: post.kind,
      authorHandle: post.authorHandle,
      authorMeta: post.timeAgo,
      genderLabel: post.genderLabel,
      authorBadge: post.authorBadge,
      authorAvatarEmoji: post.authorAvatarEmoji,
      authorAvatarUrl: post.authorAvatarUrl,
      title: post.title,
      body: post.body,
      imageUrl: post.imageUrl,
      imageUrls: post.imageUrls,
      tags: post.tags,
      score: post.score,
      userVote: _toThreadVote(post.userVote),
      totalResponses: post.commentCount,
      isBookmarked: post.isBookmarked,
      poll: post.poll,
      audioMediaId: post.audioMediaId,
      audioUrl: post.audioUrl,
      voiceMask: post.voiceMask,
      audioDurationLabel: post.audioDurationLabel,
      waveformBars: post.waveformBars,
      clues: post.clues,
      guessesRemaining: post.guessesRemaining,
      targetConfessionId: post.targetConfessionId,
    );
  }

  ThreadVoteDirection _toThreadVote(VoteDirection direction) {
    return switch (direction) {
      VoteDirection.none => ThreadVoteDirection.none,
      VoteDirection.up => ThreadVoteDirection.up,
      VoteDirection.down => ThreadVoteDirection.down,
    };
  }

  ThreadDetail _mergeThreadWithFallbacks(ThreadDetail detail, String threadId) {
    final existing = state.threadsById[threadId];
    final feedPost = ref
        .read(feedProvider)
        .posts
        .where((p) => p.id == threadId)
        .firstOrNull;
    final fallbackPoll = detail.poll ?? existing?.poll ?? feedPost?.poll;
    final fallbackAudioUrl =
        (detail.audioUrl != null && detail.audioUrl!.isNotEmpty)
            ? detail.audioUrl
            : ((existing?.audioUrl != null && existing!.audioUrl!.isNotEmpty)
                ? existing.audioUrl
                : feedPost?.audioUrl);
    final fallbackAudioMediaId = detail.audioMediaId ??
        existing?.audioMediaId ??
        feedPost?.audioMediaId;
    final fallbackVoiceMask =
        detail.voiceMask ?? existing?.voiceMask ?? feedPost?.voiceMask;
    final fallbackDuration = detail.audioDurationLabel ??
        existing?.audioDurationLabel ??
        feedPost?.audioDurationLabel;
    final fallbackBars = detail.waveformBars.isNotEmpty
        ? detail.waveformBars
        : (existing?.waveformBars.isNotEmpty == true
            ? existing!.waveformBars
            : (feedPost?.waveformBars ?? const <double>[]));
    final fallbackKind = detail.kind != FeedPostKind.standard
        ? detail.kind
        : (existing != null && existing.kind != FeedPostKind.standard
            ? existing.kind
            : (feedPost?.kind ?? FeedPostKind.standard));
    final fallbackClues = detail.clues.isNotEmpty
        ? detail.clues
        : (existing?.clues.isNotEmpty == true
            ? existing!.clues
            : (feedPost?.clues ?? const <String>[]));
    final fallbackGuesses = detail.guessesRemaining > 0
        ? detail.guessesRemaining
        : (existing?.guessesRemaining ?? feedPost?.guessesRemaining ?? 0);
    final fallbackConfId = detail.targetConfessionId ??
        existing?.targetConfessionId ??
        feedPost?.targetConfessionId;

    return detail.copyWith(
      kind: fallbackKind,
      poll: fallbackPoll,
      audioUrl: fallbackAudioUrl,
      audioMediaId: fallbackAudioMediaId,
      voiceMask: fallbackVoiceMask,
      audioDurationLabel: fallbackDuration,
      waveformBars: fallbackBars,
      clues: fallbackClues,
      guessesRemaining: fallbackGuesses,
      targetConfessionId: fallbackConfId,
    );
  }

  void _trimMemoryThreads(Map<String, ThreadDetail> map) {
    while (map.length > _maxInMemoryThreads) {
      final oldestKey = map.keys.firstWhere(
        (k) => !state.loadingThreadIds.contains(k),
        orElse: () => '',
      );
      if (oldestKey.isEmpty) break;
      map.remove(oldestKey);
    }
  }

  void _putThread(ThreadDetail updated) {
    final nextMap = Map<String, ThreadDetail>.from(state.threadsById);
    nextMap.remove(updated.id);
    nextMap[updated.id] = updated;
    _trimMemoryThreads(nextMap);
    state = state.copyWith(threadsById: nextMap);
  }

  int _voteDelta(ThreadVoteDirection direction) {
    return switch (direction) {
      ThreadVoteDirection.none => 0,
      ThreadVoteDirection.up => 1,
      ThreadVoteDirection.down => -1,
    };
  }

  List<ThreadComment> _toggleUpvoteRecursive(
    List<ThreadComment> comments,
    String targetId, {
    required void Function(bool wasUpvoted) onFound,
  }) {
    return comments.map((comment) {
      if (comment.id == targetId) {
        onFound(comment.isUpvoted);
        final nextUpvoted = !comment.isUpvoted;
        return comment.copyWith(
          isUpvoted: nextUpvoted,
          score: nextUpvoted ? comment.score + 1 : comment.score - 1,
        );
      }
      if (comment.replies.isNotEmpty) {
        return comment.copyWith(
          replies: _toggleUpvoteRecursive(
            comment.replies,
            targetId,
            onFound: onFound,
          ),
        );
      }
      return comment;
    }).toList(growable: false);
  }

  List<ThreadComment> _appendNestedReply(
    List<ThreadComment> comments,
    String targetId,
    ThreadComment newReply, {
    required void Function() onInserted,
  }) {
    return comments.map((comment) {
      if (comment.id == targetId) {
        onInserted();
        return comment.copyWith(
          replies: <ThreadComment>[...comment.replies, newReply],
        );
      }
      if (comment.replies.isNotEmpty) {
        return comment.copyWith(
          replies: _appendNestedReply(
            comment.replies,
            targetId,
            newReply,
            onInserted: onInserted,
          ),
        );
      }
      return comment;
    }).toList(growable: false);
  }
}

/// Global Riverpod provider for [ThreadDirectoryNotifier].
final threadDirectoryProvider =
    NotifierProvider<ThreadDirectoryNotifier, ThreadDirectoryState>(
  ThreadDirectoryNotifier.new,
);
