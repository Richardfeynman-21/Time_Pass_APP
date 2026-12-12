import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/api_client.dart';
import '../../../../core/network/api_exception.dart';
import '../../../../core/network/realtime_service.dart';
import '../../../../core/session/session_provider.dart';
import '../../../feed/domain/models/feed_models.dart';
import '../../../feed/presentation/providers/feed_provider.dart';
import '../../domain/models/thread_models.dart';

/// Riverpod 3 state controller for thread details, votes, sorting, and replies.
class ThreadDirectoryNotifier extends Notifier<ThreadDirectoryState> {
  StreamSubscription<RealtimeEvent>? _realtimeSub;

  @override
  ThreadDirectoryState build() {
    final handle = ref.watch(sessionProvider.select((s) => s.formattedHandle));

    _realtimeSub?.cancel();
    _realtimeSub = ref.read(realtimeServiceProvider).events.listen((event) {
      if (event.type == 'feed.post.metrics') {
        final postId = event.payload['post_id']?.toString();
        if (postId == null) return;
        final existing = state.threadsById[postId];
        if (existing == null) return;
        final score = (event.payload['score'] as num?)?.toInt();
        final commentCount = (event.payload['comment_count'] as num?)?.toInt();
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
    if (!force && state.loadingThreadIds.contains(threadId)) return;

    final nextLoading = <String>{...state.loadingThreadIds, threadId};
    final nextErrors = Map<String, String>.from(state.errorsByThreadId)
      ..remove(threadId);
    state = state.copyWith(
      loadingThreadIds: nextLoading,
      errorsByThreadId: nextErrors,
    );

    try {
      final json = await ref.read(apiClientProvider).getJson(
        '/threads/$threadId',
        queryParameters: <String, dynamic>{'sort': activeSort.apiValue},
      );
      final detail = ThreadDetail.fromJson(json);
      final updatedMap = Map<String, ThreadDetail>.from(state.threadsById);
      updatedMap[threadId] = detail;
      state = state.copyWith(
        threadsById: updatedMap,
        loadingThreadIds:
            state.loadingThreadIds.where((id) => id != threadId).toSet(),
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

  /// Synchronizes vote and bookmark updates originating from [FeedNotifier].
  void syncFromFeedPost(FeedPost post) {
    final existing = state.threadsById[post.id];
    if (existing == null) {
      _putThread(_threadFromFeedPost(post));
      return;
    }
    _putThread(
      existing.copyWith(
        score: post.score,
        userVote: _toThreadVote(post.userVote),
        isBookmarked: post.isBookmarked,
        totalResponses: post.commentCount,
        poll: post.poll,
      ),
    );
  }

  /// Optimistic upvote/downvote via `POST /posts/{threadId}/vote` with rollback.
  Future<String?> toggleThreadVote(
    String threadId,
    ThreadVoteDirection direction,
  ) async {
    if (direction == ThreadVoteDirection.none) return null;
    final current = state.threadForId(threadId);
    if (current == null) return null;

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
      _putThread(current);
      ref.read(feedProvider.notifier).syncFromThread(
            threadId,
            score: current.score,
            userVote: current.userVote,
          );
      return error.message;
    } catch (_) {
      _putThread(current);
      ref.read(feedProvider.notifier).syncFromThread(
            threadId,
            score: current.score,
            userVote: current.userVote,
          );
      return 'Could not update vote.';
    }
  }

  /// Optimistic bookmark toggle via `POST`/`DELETE /posts/{threadId}/bookmark`.
  Future<String?> toggleBookmark(String threadId) async {
    final current = state.threadForId(threadId);
    if (current == null) return null;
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
      _putThread(current);
      ref.read(feedProvider.notifier).syncFromThread(
            threadId,
            isBookmarked: current.isBookmarked,
          );
      return error.message;
    } catch (_) {
      _putThread(current);
      ref.read(feedProvider.notifier).syncFromThread(
            threadId,
            isBookmarked: current.isBookmarked,
          );
      return 'Could not update bookmark.';
    }
  }

  /// Toggles muted notifications via `POST`/`DELETE /posts/{threadId}/mute`.
  Future<String?> toggleMute(String threadId) async {
    final current = state.threadForId(threadId);
    if (current == null) return null;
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
      _putThread(current);
      return error.message;
    } catch (_) {
      _putThread(current);
      return 'Could not update mute state.';
    }
  }

  /// Hides/unhides thread via `POST`/`DELETE /posts/{threadId}/hide`.
  Future<String?> hideThread(String threadId, {bool hidden = true}) async {
    final current = state.threadForId(threadId);
    if (current == null) return null;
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
      _putThread(current);
      return error.message;
    } catch (_) {
      _putThread(current);
      return 'Could not update thread visibility.';
    }
  }

  /// Reports thread via `POST /posts/{threadId}/report`.
  Future<String?> reportThread(
    String threadId, {
    String reason = 'other',
    String? details,
  }) async {
    final current = state.threadForId(threadId);
    if (current == null) return null;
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
      _putThread(current);
      return error.message;
    } catch (_) {
      _putThread(current);
      return 'Could not report thread.';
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

  /// Optimistic upvote toggle on a comment via `POST /comments/{commentId}/vote`.
  Future<String?> toggleCommentUpvote(String threadId, String commentId) async {
    final current = state.threadForId(threadId);
    if (current == null) return null;

    var targetWasUpvoted = false;
    final updatedComments = _toggleUpvoteRecursive(
      current.comments,
      commentId,
      onFound: (wasUpvoted) => targetWasUpvoted = wasUpvoted,
    );
    _putThread(current.copyWith(comments: updatedComments));

    try {
      await ref.read(apiClientProvider).postJson(
        '/comments/$commentId/vote',
        data: <String, dynamic>{
          'direction': targetWasUpvoted ? 'none' : 'up',
        },
      );
      return null;
    } on ApiException catch (error) {
      _putThread(current);
      return error.message;
    } catch (_) {
      _putThread(current);
      return 'Could not update comment vote.';
    }
  }

  /// Submits a reply via `POST /posts/{threadId}/comments`.
  /// Returns `null` on success, or an error string (e.g. `DOXX_BLOCKED`) on failure.
  Future<String?> submitReply(String threadId, String rawBody) async {
    final trimmed = rawBody.trim();
    if (trimmed.isEmpty) {
      return 'Enter a reply before sending.';
    }

    final current = state.threadForId(threadId);
    if (current == null) return 'Thread is still loading.';

    final targetId = state.replyingToCommentId;
    try {
      final response = await ref.read(apiClientProvider).postJson(
        '/posts/$threadId/comments',
        data: <String, dynamic>{
          'body': trimmed,
          'parent_comment_id': targetId,
        },
      );

      final commentJson = response['comment'] as Map<String, dynamic>?;
      final newReply = commentJson != null
          ? ThreadComment.fromJson(commentJson)
          : ThreadComment(
              id: 'tmp_${DateTime.now().microsecondsSinceEpoch}',
              authorHandle: state.currentUserHandle.isEmpty
                  ? '@anonymous'
                  : state.currentUserHandle,
              isOp: state.currentUserHandle == current.authorHandle,
              authorMeta: 'Just now',
              body: trimmed,
              score: 1,
              isUpvoted: true,
              timeAgo: 'now',
              ageMinutes: 0,
            );

      final totalResponses =
          (response['total_responses'] as num?)?.toInt() ??
              (current.totalResponses + 1);

      var insertedNested = false;
      List<ThreadComment> updatedComments;
      if (targetId != null) {
        updatedComments = _appendNestedReply(
          current.comments,
          targetId,
          newReply,
          onInserted: () => insertedNested = true,
        );
        if (!insertedNested) {
          updatedComments = <ThreadComment>[...current.comments, newReply];
        }
      } else {
        updatedComments = <ThreadComment>[...current.comments, newReply];
      }

      final updatedThread = current.copyWith(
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
    }
  }

  ThreadDetail _threadFromFeedPost(FeedPost post) {
    final meta = <String>[
      if (post.genderLabel != null && post.genderLabel!.isNotEmpty)
        post.genderLabel!,
      post.timeAgo,
    ].join(' · ');

    return ThreadDetail(
      id: post.id,
      authorHandle: post.authorHandle,
      authorMeta: meta,
      authorBadge: post.authorBadge,
      zoneLabel: post.locationLabel,
      title: post.title,
      body: post.body,
      imageUrl: post.imageUrl,
      imageUrls: post.imageUrls,
      imageCaption: post.locationLabel,
      tags: post.tags,
      score: post.score,
      userVote: _toThreadVote(post.userVote),
      totalResponses: post.commentCount,
      isBookmarked: post.isBookmarked,
      poll: post.poll,
      audioUrl: post.audioUrl,
      audioDurationLabel: post.audioDurationLabel,
      waveformBars: post.waveformBars,
    );
  }

  ThreadVoteDirection _toThreadVote(VoteDirection direction) {
    return switch (direction) {
      VoteDirection.none => ThreadVoteDirection.none,
      VoteDirection.up => ThreadVoteDirection.up,
      VoteDirection.down => ThreadVoteDirection.down,
    };
  }

  void _putThread(ThreadDetail updated) {
    final nextMap = Map<String, ThreadDetail>.from(state.threadsById);
    nextMap[updated.id] = updated;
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
