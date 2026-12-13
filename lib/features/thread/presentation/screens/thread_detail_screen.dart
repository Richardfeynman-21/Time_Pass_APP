import 'dart:async' show unawaited;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/router/app_routes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/stitch_toast.dart';
import '../../../../core/widgets/trashly_button.dart';
import '../../../../core/widgets/trashly_card.dart';
import '../../../../core/widgets/trashly_chrome_visibility.dart';
import '../../../../core/widgets/trashly_icon_button.dart';
import '../../../../core/widgets/trashly_logo.dart';
import '../../../../core/widgets/trashly_shell_scaffold.dart';
import '../../domain/models/thread_models.dart';
import '../providers/thread_provider.dart';
import '../widgets/thread_comment_tile.dart';
import '../widgets/thread_op_card.dart';
import '../widgets/thread_options_sheet.dart';
import '../widgets/thread_responses_header.dart';
import '../widgets/thread_sticky_reply_bar.dart';

/// Thread Detail & Nested Comments screen (`/thread/:id`) replicating
/// Stitch `02` (Light) & `43` (Dark).
class ThreadDetailScreen extends ConsumerStatefulWidget {
  const ThreadDetailScreen({
    super.key,
    required this.threadId,
  });

  final String threadId;

  @override
  ConsumerState<ThreadDetailScreen> createState() => _ThreadDetailScreenState();
}

class _ThreadDetailScreenState extends ConsumerState<ThreadDetailScreen> {
  final TextEditingController _replyController = TextEditingController();
  final FocusNode _replyFocusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(ref.read(threadDirectoryProvider.notifier).loadThread(widget.threadId));
    });
  }

  @override
  void didUpdateWidget(covariant ThreadDetailScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.threadId != widget.threadId) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        unawaited(
          ref.read(threadDirectoryProvider.notifier).loadThread(widget.threadId),
        );
      });
    }
  }

  @override
  void dispose() {
    _replyController.dispose();
    _replyFocusNode.dispose();
    super.dispose();
  }

  void _handleBack() {
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      if (router.canPop()) {
        router.pop();
      } else {
        router.go(AppRoutes.feed);
      }
      return;
    }
    unawaited(Navigator.maybeOf(context)?.maybePop());
  }

  void _showFeedback(String message) {
    showStitchToast(context, message);
  }

  void _handleShare(ThreadDetail thread) {
    unawaited(
      Clipboard.setData(
        ClipboardData(
          text: 'https://trashly.app${AppRoutes.threadDetailPath(thread.id)}',
        ),
      ).then((_) {}, onError: (_) {}),
    );
    _showFeedback('Link copied to clipboard');
  }

  Future<void> _handleSendReply() async {
    final err = await ref
        .read(threadDirectoryProvider.notifier)
        .submitReply(widget.threadId, _replyController.text);
    if (!mounted) return;
    if (err != null) {
      _showFeedback(err);
      return;
    }
    _replyController.clear();
    _replyFocusNode.unfocus();
    _showFeedback('Reply posted');
  }

  void _openOptionsSheet(ThreadDetail thread) {
    final notifier = ref.read(threadDirectoryProvider.notifier);
    unawaited(
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        builder: (_) => ThreadOptionsSheet(
          thread: thread,
          onToggleArchive: () {
            final willBookmark = !thread.isBookmarked;
            unawaited(notifier.toggleBookmark(thread.id));
            _showFeedback(
              willBookmark
                  ? 'Saved thread to archives'
                  : 'Removed thread from archives',
            );
          },
          onToggleMute: () {
            final willMute = !thread.isMuted;
            unawaited(notifier.toggleMute(thread.id));
            _showFeedback(
              willMute
                  ? 'Author muted for this thread'
                  : 'Author unmuted for this thread',
            );
          },
          onReport: () {
            unawaited(notifier.reportThread(thread.id));
            _showFeedback('Whisper reported for review');
          },
          onHideFromFeed: () {
            final willHide = !thread.isHidden;
            unawaited(notifier.hideThread(thread.id, hidden: willHide));
            _showFeedback(
              willHide ? 'Thread hidden from feed' : 'Thread restored to feed',
            );
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final textTheme = Theme.of(context).textTheme;
    final state = ref.watch(threadDirectoryProvider);
    final notifier = ref.read(threadDirectoryProvider.notifier);
    final thread = state.threadForId(widget.threadId);
    final isLoading = state.isLoading(widget.threadId);
    final loadError = state.errorFor(widget.threadId);
    final comments = state.sortedCommentsFor(widget.threadId);

    if (thread == null) {
      return Scaffold(
        resizeToAvoidBottomInset: true,
        backgroundColor: colors.canvas,
        body: SafeArea(
          child: Column(
            children: <Widget>[
              Container(
                height: 56,
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.screenMargin,
                ),
                decoration: BoxDecoration(
                  border: Border(
                    bottom: BorderSide(
                      color: colors.border.withValues(alpha: 0.7),
                      width: 1,
                    ),
                  ),
                ),
                child: Row(
                  children: <Widget>[
                    TrashlyIconButton(
                      icon: Icons.arrow_back_ios_new,
                      semanticLabel: 'Back',
                      iconSize: 20,
                      visualSize: 40,
                      iconColor: colors.inkPrimary,
                      onPressed: _handleBack,
                    ),
                    Expanded(
                      child: Center(
                        child: Text(
                          'Thread View',
                          style: textTheme.titleMedium?.copyWith(
                            color: colors.inkPrimary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                    const StitchProfileHeaderButton(),
                  ],
                ),
              ),
              Expanded(
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.xl),
                    child: isLoading
                        ? const CircularProgressIndicator()
                        : Column(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              Text(
                                loadError ?? 'Thread unavailable.',
                                textAlign: TextAlign.center,
                                style: textTheme.bodyMedium?.copyWith(
                                  color: colors.inkMuted,
                                ),
                              ),
                              const SizedBox(height: AppSpacing.md),
                              TrashlyButton(
                                label: 'Retry',
                                size: TrashlyButtonSize.compact,
                                onPressed: () => unawaited(
                                  notifier.loadThread(
                                    widget.threadId,
                                    force: true,
                                  ),
                                ),
                              ),
                            ],
                          ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      resizeToAvoidBottomInset: true,
      backgroundColor: colors.canvas,
      body: TrashlyAutoHideChromeHost(
        child: Column(
          children: <Widget>[
            // Stitch Header (auto-hides smoothly on vertical scroll)
            Container(
              color: colors.canvas.withValues(alpha: 0.92),
              child: SafeArea(
                bottom: false,
                child: TrashlyAutoHideHeader(
                  child: Container(
                    height: 56,
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.screenMargin,
                    ),
                    decoration: BoxDecoration(
                      border: Border(
                        bottom: BorderSide(
                          color: colors.border.withValues(alpha: 0.7),
                          width: 1,
                        ),
                      ),
                    ),
                    child: Row(
                      children: <Widget>[
                        TrashlyIconButton(
                          icon: Icons.arrow_back_ios_new,
                          semanticLabel: 'Back',
                          iconSize: 20,
                          visualSize: 40,
                          iconColor: colors.inkPrimary,
                          onPressed: _handleBack,
                        ),
                        Expanded(
                          child: Center(
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                const TrashlyLogoMark(size: 24),
                                const SizedBox(width: AppSpacing.xs),
                                Flexible(
                                  child: Text(
                                    'Thread View',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: textTheme.titleMedium?.copyWith(
                                      color: colors.inkPrimary,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const StitchProfileHeaderButton(),
                      ],
                    ),
                  ),
                ),
              ),
            ),

          // Scrollable Thread & Comments
          Expanded(
            child: CustomScrollView(
              slivers: <Widget>[
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.screenMargin,
                    AppSpacing.md,
                    AppSpacing.screenMargin,
                    AppSpacing.sm,
                  ),
                  sliver: SliverToBoxAdapter(
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 720),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            if (thread.isHidden)
                              Padding(
                                padding: const EdgeInsets.only(
                                  bottom: AppSpacing.md,
                                ),
                                child: TrashlyCard(
                                  borderRadius: AppRadius.card,
                                  backgroundColor: colors.cardSurface,
                                  padding: const EdgeInsets.all(AppSpacing.md),
                                  child: Row(
                                    children: <Widget>[
                                      Expanded(
                                        child: Text(
                                          'Thread hidden from your feed.',
                                          style: textTheme.bodySmall?.copyWith(
                                            color: colors.inkMuted,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: AppSpacing.xs),
                                      TrashlyButton(
                                        label: 'Unhide',
                                        variant: TrashlyButtonVariant.ghost,
                                        size: TrashlyButtonSize.compact,
                                        onPressed: () => unawaited(
                                          notifier.hideThread(
                                            thread.id,
                                            hidden: false,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ThreadOpCard(
                              thread: thread,
                              onUpvote: () => unawaited(
                                notifier.toggleThreadVote(
                                  thread.id,
                                  ThreadVoteDirection.up,
                                ),
                              ),
                              onDownvote: () => unawaited(
                                notifier.toggleThreadVote(
                                  thread.id,
                                  ThreadVoteDirection.down,
                                ),
                              ),
                              onShare: () => _handleShare(thread),
                              onBookmark: () => unawaited(
                                notifier.toggleBookmark(thread.id),
                              ),
                              onMoreOptions: () => _openOptionsSheet(thread),
                            ),
                            const SizedBox(height: AppSpacing.md),
                            ThreadResponsesHeader(
                              totalResponses: thread.totalResponses,
                              sortOrder: state.sortOrder,
                              onSortChanged: (order) => notifier.setSortOrder(
                                order,
                                threadId: thread.id,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                if (comments.isEmpty)
                  SliverPadding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.screenMargin,
                      vertical: AppSpacing.xl,
                    ),
                    sliver: SliverToBoxAdapter(
                      child: Center(
                        child: Text(
                          'No responses yet. Start the conversation below.',
                          textAlign: TextAlign.center,
                          style: textTheme.bodySmall?.copyWith(
                            color: colors.inkMuted,
                          ),
                        ),
                      ),
                    ),
                  )
                else
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.screenMargin,
                      0,
                      AppSpacing.screenMargin,
                      AppSpacing.xl,
                    ),
                    sliver: SliverList.separated(
                      itemCount: comments.length,
                      separatorBuilder: (_, _) =>
                          const SizedBox(height: AppSpacing.sm),
                      itemBuilder: (context, index) {
                        final comment = comments[index];
                        return Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 720),
                            child: ThreadCommentTile(
                              key: ValueKey<String>(comment.id),
                              comment: comment,
                              onUpvoteComment: (commentId) => unawaited(
                                notifier.toggleCommentUpvote(
                                  thread.id,
                                  commentId,
                                ),
                              ),
                              onReplyToComment: (commentId, handle) {
                                notifier.setReplyingTo(
                                  handle: handle,
                                  commentId: commentId,
                                );
                                _replyFocusNode.requestFocus();
                              },
                            ),
                          ),
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),

          // Sticky Floating Capsule Reply Dock
          ThreadStickyReplyBar(
            controller: _replyController,
            focusNode: _replyFocusNode,
            currentUserHandle: state.currentUserHandle,
            replyingToHandle: state.replyingToHandle,
            onCancelReplyTarget: notifier.clearReplyingTo,
            onSend: () => unawaited(_handleSendReply()),
          ),
        ],
        ),
      ),
    );
  }
}
