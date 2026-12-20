import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trashly/features/feed/domain/models/feed_models.dart';
import 'package:trashly/features/feed/presentation/providers/feed_provider.dart';
import 'package:trashly/features/thread/domain/models/thread_models.dart';
import 'package:trashly/features/thread/presentation/providers/thread_provider.dart';

import '../../helpers/fake_api_client.dart';

void main() {
  group('ThreadDirectoryNotifier', () {
    Future<ProviderContainer> createLoadedContainer() async {
      final backend = TestBackendBundle();
      final container = ProviderContainer(overrides: backend.overrides);
      addTearDown(container.dispose);
      await container.read(threadDirectoryProvider.notifier).loadThread('1');
      return container;
    }

    test('loads threads 1 through 4 and dynamically loads custom thread id',
        () async {
      final container = await createLoadedContainer();
      final notifier = container.read(threadDirectoryProvider.notifier);

      for (final id in <String>['1', '2', '3', '4']) {
        await notifier.loadThread(id);
        final thread =
            container.read(threadDirectoryProvider).threadForId(id)!;
        expect(thread.id, id);
        expect(thread.title, isNotEmpty);
        expect(thread.body, isNotEmpty);
        expect(thread.comments, isNotEmpty);
      }

      await notifier.loadThread('custom-42');
      final custom =
          container.read(threadDirectoryProvider).threadForId('custom-42')!;
      expect(custom.id, 'custom-42');
      expect(custom.title, isNotEmpty);
      expect(custom.comments, isNotEmpty);
    });

    test('toggleThreadVote updates score and ThreadVoteDirection accurately',
        () async {
      final container = await createLoadedContainer();

      final notifier = container.read(threadDirectoryProvider.notifier);
      final initialScore =
          container.read(threadDirectoryProvider).threadForId('1')!.score;

      await notifier.toggleThreadVote('1', ThreadVoteDirection.up);
      var thread = container.read(threadDirectoryProvider).threadForId('1')!;
      expect(thread.userVote, ThreadVoteDirection.up);
      expect(thread.score, initialScore + 1);

      await notifier.toggleThreadVote('1', ThreadVoteDirection.up);
      thread = container.read(threadDirectoryProvider).threadForId('1')!;
      expect(thread.userVote, ThreadVoteDirection.none);
      expect(thread.score, initialScore);

      await notifier.toggleThreadVote('1', ThreadVoteDirection.down);
      thread = container.read(threadDirectoryProvider).threadForId('1')!;
      expect(thread.userVote, ThreadVoteDirection.down);
      expect(thread.score, initialScore - 1);

      await notifier.toggleThreadVote('1', ThreadVoteDirection.up);
      thread = container.read(threadDirectoryProvider).threadForId('1')!;
      expect(thread.userVote, ThreadVoteDirection.up);
      expect(thread.score, initialScore + 1);
    });

    test('bookmark, mute, hide, and report mutate target thread state',
        () async {
      final container = await createLoadedContainer();

      final notifier = container.read(threadDirectoryProvider.notifier);
      final initialBookmarked = container
          .read(threadDirectoryProvider)
          .threadForId('1')!
          .isBookmarked;

      await notifier.toggleBookmark('1');
      expect(
        container.read(threadDirectoryProvider).threadForId('1')!.isBookmarked,
        !initialBookmarked,
      );

      await notifier.toggleMute('1');
      expect(
        container.read(threadDirectoryProvider).threadForId('1')!.isMuted,
        isTrue,
      );

      await notifier.hideThread('1');
      expect(
        container.read(threadDirectoryProvider).threadForId('1')!.isHidden,
        isTrue,
      );

      await notifier.hideThread('1', hidden: false);
      expect(
        container.read(threadDirectoryProvider).threadForId('1')!.isHidden,
        isFalse,
      );

      await notifier.reportThread('1');
      expect(
        container.read(threadDirectoryProvider).threadForId('1')!.isReported,
        isTrue,
      );
    });

    test('setSortOrder reorders comments genuinely across best, topRated, newest',
        () async {
      final container = await createLoadedContainer();

      final notifier = container.read(threadDirectoryProvider.notifier);

      notifier.setSortOrder(CommentSortOrder.topRated);
      final topRated = container
          .read(threadDirectoryProvider)
          .sortedCommentsFor('1');
      for (var i = 0; i < topRated.length - 1; i++) {
        expect(topRated[i].score, greaterThanOrEqualTo(topRated[i + 1].score));
      }

      notifier.setSortOrder(CommentSortOrder.newest);
      final newest = container
          .read(threadDirectoryProvider)
          .sortedCommentsFor('1');
      for (var i = 0; i < newest.length - 1; i++) {
        expect(
          newest[i].ageMinutes,
          lessThanOrEqualTo(newest[i + 1].ageMinutes),
        );
      }

      notifier.setSortOrder(CommentSortOrder.best);
      final best = container
          .read(threadDirectoryProvider)
          .sortedCommentsFor('1');
      expect(
        container.read(threadDirectoryProvider).sortOrder,
        CommentSortOrder.best,
      );
      expect(best.first.id, 'c1');

      notifier.setReplyingTo(handle: '@silent_circuit', commentId: 'c1');
      expect(
        container.read(threadDirectoryProvider).replyingToHandle,
        '@silent_circuit',
      );
      notifier.clearReplyingTo();
      expect(container.read(threadDirectoryProvider).replyingToHandle, isNull);
      expect(
        container.read(threadDirectoryProvider).replyingToCommentId,
        isNull,
      );
    });

    test('toggleCommentUpvote toggles top-level and nested comment scores',
        () async {
      final container = await createLoadedContainer();

      final notifier = container.read(threadDirectoryProvider.notifier);
      final initialThread =
          container.read(threadDirectoryProvider).threadForId('1')!;
      final topComment = initialThread.comments.first;
      final nestedReply = topComment.replies.first;

      await notifier.toggleCommentUpvote('1', topComment.id);
      var updated =
          container.read(threadDirectoryProvider).threadForId('1')!;
      expect(updated.comments.first.isUpvoted, !topComment.isUpvoted);
      expect(
        updated.comments.first.score,
        topComment.isUpvoted ? topComment.score - 1 : topComment.score + 1,
      );

      await notifier.toggleCommentUpvote('1', nestedReply.id);
      updated = container.read(threadDirectoryProvider).threadForId('1')!;
      final updatedReply = updated.comments.first.replies.first;
      expect(updatedReply.isUpvoted, !nestedReply.isUpvoted);
      expect(
        updatedReply.score,
        nestedReply.isUpvoted ? nestedReply.score - 1 : nestedReply.score + 1,
      );
    });

    test('submitReply appends top-level and nested replies and ignores empty input',
        () async {
      final container = await createLoadedContainer();

      final notifier = container.read(threadDirectoryProvider.notifier);
      final initial =
          container.read(threadDirectoryProvider).threadForId('1')!;
      final initialCount = initial.totalResponses;

      expect(await notifier.submitReply('1', '   '), isNotNull);
      expect(
        container.read(threadDirectoryProvider).threadForId('1')!.totalResponses,
        initialCount,
      );

      // Top-level reply
      expect(
        await notifier.submitReply('1', 'Extra ghee on Mondays too.'),
        isNull,
      );
      var updated =
          container.read(threadDirectoryProvider).threadForId('1')!;
      expect(updated.totalResponses, initialCount + 1);
      expect(
        updated.comments.any(
          (c) => c.body == 'Extra ghee on Mondays too.',
        ),
        isTrue,
      );

      // Nested reply targeting first comment
      final targetComment = updated.comments.first;
      notifier.setReplyingTo(
        handle: targetComment.authorHandle,
        commentId: targetComment.id,
      );
      expect(
        container.read(threadDirectoryProvider).replyingToHandle,
        targetComment.authorHandle,
      );

      expect(
        await notifier.submitReply('1', 'See you at 8:05 AM!'),
        isNull,
      );
      final afterNested = container.read(threadDirectoryProvider);
      expect(afterNested.replyingToHandle, isNull);
      expect(afterNested.replyingToCommentId, isNull);
      final targetAfter = afterNested
          .threadForId('1')!
          .comments
          .firstWhere((c) => c.id == targetComment.id);
      expect(
        targetAfter.replies.any((r) => r.body == 'See you at 8:05 AM!'),
        isTrue,
      );
    });

    test('mutations work seamlessly on arbitrary thread id after load',
        () async {
      final container = await createLoadedContainer();

      final notifier = container.read(threadDirectoryProvider.notifier);
      await notifier.loadThread('unlisted-99');
      final before =
          container.read(threadDirectoryProvider).threadForId('unlisted-99')!;

      await notifier.toggleThreadVote('unlisted-99', ThreadVoteDirection.up);
      await notifier.toggleBookmark('unlisted-99');
      await notifier.submitReply('unlisted-99', 'Fallback thread reply works');

      final after =
          container.read(threadDirectoryProvider).threadForId('unlisted-99')!;
      expect(after.score, before.score + 1);
      expect(after.isBookmarked, !before.isBookmarked);
      expect(after.totalResponses, before.totalResponses + 1);
    });

    test('votePoll updates thread poll and synchronizes with feedProvider',
        () async {
      final container = await createLoadedContainer();
      await container.read(feedProvider.notifier).loadFeed();

      final notifier = container.read(threadDirectoryProvider.notifier);
      final initialThread =
          container.read(threadDirectoryProvider).threadForId('1')!;
      expect(initialThread.poll, isNotNull);
      expect(initialThread.poll!.totalVotes, 40);

      final err = await notifier.votePoll('1', 'o1');
      expect(err, isNull);

      final updatedThread =
          container.read(threadDirectoryProvider).threadForId('1')!;
      expect(updatedThread.poll!.userVotedOptionId, 'o1');
      expect(updatedThread.poll!.totalVotes, 41);

      final syncedFeedPost = container
          .read(feedProvider)
          .posts
          .firstWhere((p) => p.id == '1');
      expect(syncedFeedPost.poll?.userVotedOptionId, 'o1');
      expect(syncedFeedPost.poll?.totalVotes, 41);
    });

    test('loads whisper audio metadata and toggles playback on thread 3',
        () async {
      final container = await createLoadedContainer();
      final notifier = container.read(threadDirectoryProvider.notifier);

      await notifier.loadThread('3');
      final whisperThread =
          container.read(threadDirectoryProvider).threadForId('3')!;
      expect(whisperThread.kind, FeedPostKind.whisperAudio);
      expect(whisperThread.hasAudio, isTrue);
      expect(whisperThread.audioDurationLabel, '0:18');
      expect(whisperThread.voiceMask, 'deepShadow');
      expect(whisperThread.waveformBars, isNotEmpty);

      await notifier.toggleWhisperPlayback('3');
      expect(container.read(feedProvider).activeWhisperPostId, '3');

      await notifier.toggleWhisperPlayback('3');
      expect(container.read(feedProvider).activeWhisperPostId, isNull);
    });

    test('concurrent submitReply calls on the same thread post only once',
        () async {
      final container = await createLoadedContainer();
      final notifier = container.read(threadDirectoryProvider.notifier);

      final beforeCount =
          container.read(threadDirectoryProvider).threadForId('1')!.totalResponses;

      final results = await Future.wait<String?>(<Future<String?>>[
        notifier.submitReply('1', 'Single reply only'),
        notifier.submitReply('1', 'Single reply only'),
        notifier.submitReply('1', 'Single reply only'),
        notifier.submitReply('1', 'Single reply only'),
      ]);

      expect(results.every((err) => err == null), isTrue);
      final updated = container.read(threadDirectoryProvider).threadForId('1')!;
      expect(updated.totalResponses, beforeCount + 1);
      expect(
        updated.comments.where((c) => c.body == 'Single reply only').length,
        1,
      );
    });

    test('loadThread syncs totalResponses to feedProvider and syncFromFeedPost preserves existing totalResponses',
        () async {
      final backend = TestBackendBundle();
      final container = ProviderContainer(overrides: backend.overrides);
      addTearDown(container.dispose);

      await container.read(feedProvider.notifier).loadFeed();
      // Demo feed post '4' has comment_count 4 while thread '4' has total_responses 1.
      final beforeFeedPost =
          container.read(feedProvider).posts.firstWhere((p) => p.id == '4');
      expect(beforeFeedPost.commentCount, 4);

      await container.read(threadDirectoryProvider.notifier).loadThread('4');
      final afterLoadFeedPost =
          container.read(feedProvider).posts.firstWhere((p) => p.id == '4');
      expect(afterLoadFeedPost.commentCount, 1);

      // Simulate stale feed post metric sync from a vote/bookmark/poll action.
      container.read(threadDirectoryProvider.notifier).syncFromFeedPost(
            beforeFeedPost.copyWith(commentCount: 99, score: 500),
          );
      final threadAfterSync =
          container.read(threadDirectoryProvider).threadForId('4')!;
      expect(threadAfterSync.score, 500);
      expect(threadAfterSync.totalResponses, 1);
    });
  });
}
