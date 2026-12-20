import 'dart:async' show unawaited;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/router/app_routes.dart';
import '../../../../core/session/session_provider.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/gender_required_notice.dart';
import '../../../../core/widgets/stitch_toast.dart';
import '../../../../core/widgets/trashly_button.dart';
import '../../../../core/widgets/trashly_chrome_visibility.dart';
import '../../../../core/widgets/trashly_icon_button.dart';
import '../../../../core/widgets/trashly_logo.dart';
import '../../../../core/widgets/trashly_shell_scaffold.dart';
import '../../../../core/widgets/trashly_skeleton.dart';
import '../../../feed/presentation/providers/feed_provider.dart';
import '../../domain/models/thread_models.dart';
import '../providers/thread_provider.dart';
import '../widgets/thread_comment_tile.dart';
import '../widgets/thread_op_card.dart';
import '../widgets/thread_options_sheet.dart';
import '../widgets/thread_responses_header.dart';
import '../widgets/thread_sticky_reply_bar.dart';

/// X-style Thread Detail & Connected Replies screen (`/thread/:id`).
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
  bool _isSendingReply = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(
        ref.read(threadDirectoryProvider.notifier).loadThread(widget.threadId),
      );
    });
  }

  @override
  void didUpdateWidget(covariant ThreadDetailScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.threadId != widget.threadId) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        unawaited(
          ref
              .read(threadDirectoryProvider.notifier)
              .loadThread(widget.threadId),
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
    if (_isSendingReply) return;
    final body = _replyController.text;
    setState(() => _isSendingReply = true);
    try {
      final err = await ref
          .read(threadDirectoryProvider.notifier)
          .submitReply(widget.threadId, body);
      if (!mounted) return;
      if (err != null) {
        _showFeedback(err);
        return;
      }
      _replyController.clear();
      _replyFocusNode.unfocus();
      _showFeedback('Reply posted');
    } finally {
      if (mounted) {
        setState(() => _isSendingReply = false);
      }
    }
  }

  void _openOptionsSheet(ThreadDetail thread) {
    final notifier = ref.read(threadDirectoryProvider.notifier);
    unawaited(
      showModalBottomSheet<void>(
        context: context,
        useRootNavigator: true,
        isScrollControlled: true,
        useSafeArea: true,
        backgroundColor: Colors.transparent,
        barrierColor: context.trashlyColors.scrim,
        elevation: 0,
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

    final isGenderMissing = ref.watch(
      sessionProvider.select((s) => s.isGenderMissing),
    );
    final activeWhisperPostId = ref.watch(
      feedProvider.select((s) => s.activeWhisperPostId),
    );
    final activeWhisperProgress = ref.watch(
      feedProvider.select((s) => s.activeWhisperProgress),
    );

    if (thread == null) {
      return Scaffold(
        resizeToAvoidBottomInset: true,
        backgroundColor: colors.canvas,
        body: SafeArea(
          child: Column(
            children: <Widget>[
              _ThreadHeaderBar(
                onBack: _handleBack,
                showLogo: false,
              ),
              Expanded(
                child: isLoading
                    ? const TrashlyThreadSkeleton()
                    : Center(
                        child: Padding(
                          padding: const EdgeInsets.all(AppSpacing.xl),
                          child: Column(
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

    final topInset = MediaQuery.paddingOf(context).top;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    const double headerBarHeight = 52.0;
    final headerTotalHeight = topInset + headerBarHeight;

    return Scaffold(
      resizeToAvoidBottomInset: true,
      backgroundColor: colors.canvas,
      body: TrashlyAutoHideChromeHost(
        child: Column(
          children: <Widget>[
            // Scrollable Focal Post & Connected Replies beneath universal X header.
            Expanded(
              child: Stack(
                children: <Widget>[
                  Positioned.fill(
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 640),
                        child: CustomScrollView(
                          scrollCacheExtent:
                              const ScrollCacheExtent.pixels(600),
                          slivers: <Widget>[
                            SliverToBoxAdapter(
                              child: SizedBox(height: headerTotalHeight),
                            ),
                      if (thread.isHidden)
                        SliverToBoxAdapter(
                          child: Container(
                            decoration: BoxDecoration(
                              color: colors.surfaceRecessed,
                              border: Border(
                                bottom: BorderSide(
                                  color: colors.divider,
                                  width: 1,
                                ),
                              ),
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.md,
                              vertical: AppSpacing.xs,
                            ),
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

                      SliverToBoxAdapter(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            Builder(
                              builder: (context) {
                                final currentUserHandle = ref.watch(
                                  sessionProvider
                                      .select((s) => s.formattedHandle),
                                );
                                final currentUserEmoji = ref.watch(
                                  sessionProvider
                                      .select((s) => s.user.avatarEmoji),
                                );
                                final explicit =
                                    thread.authorAvatarEmoji?.trim();
                                final resolvedEmoji = thread.authorHandle ==
                                        '@anonymous'
                                    ? null
                                    : ((explicit != null && explicit.isNotEmpty)
                                        ? explicit
                                        : (currentUserHandle.isNotEmpty &&
                                                thread.authorHandle
                                                        .toLowerCase() ==
                                                    currentUserHandle
                                                        .toLowerCase() &&
                                                currentUserEmoji
                                                    .trim()
                                                    .isNotEmpty
                                            ? currentUserEmoji
                                            : null));
                                return ThreadOpCard(
                                  thread: thread,
                                  authorAvatarEmojiOverride: resolvedEmoji,
                                  isAudioPlaying:
                                      activeWhisperPostId == thread.id,
                              audioProgress: activeWhisperPostId == thread.id
                                  ? activeWhisperProgress
                                  : 0.0,
                              onToggleAudioPlay: () => unawaited(() async {
                                final err = await notifier
                                    .toggleWhisperPlayback(thread.id);
                                if (err != null && context.mounted) {
                                  showStitchToast(
                                    context,
                                    err,
                                    icon: Icons.error_outline,
                                  );
                                }
                              }()),
                              onVotePoll: (optionId) => unawaited(
                                notifier.votePoll(thread.id, optionId),
                              ),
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
                                );
                              },
                            ),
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

                      if (comments.isEmpty)
                        SliverPadding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.md,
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
                          padding: const EdgeInsets.only(bottom: AppSpacing.lg),
                          sliver: SliverList.separated(
                            itemCount: comments.length,
                            separatorBuilder: (_, _) => Divider(
                              height: 1,
                              thickness: 1,
                              color: colors.divider,
                            ),
                            itemBuilder: (context, index) {
                              final comment = comments[index];
                              return ThreadCommentTile(
                                key: ValueKey<String>(comment.id),
                                comment: comment,
                                onUpvoteComment: (commentId) => unawaited(
                                  notifier.toggleCommentUpvote(
                                    thread.id,
                                    commentId,
                                  ),
                                ),
                                onReplyToComment: (commentId, handle) {
                                  if (isGenderMissing) {
                                    showStitchToast(
                                      context,
                                      'Account gender is required to reply. View-only mode is active.',
                                      icon: Icons.visibility_outlined,
                                    );
                                    return;
                                  }
                                  notifier.setReplyingTo(
                                    handle: handle,
                                    commentId: commentId,
                                  );
                                  _replyFocusNode.requestFocus();
                                },
                              );
                            },
                          ),
                        ),
                    ],
                  ),
                ),
              ),
                  ),
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    child: TrashlyXHeaderOverlay(
                      canvasColor: colors.canvas,
                      isDark: isDark,
                      child: _ThreadHeaderBar(
                        onBack: _handleBack,
                        showLogo: true,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Flush X-style Sticky Reply Bar (or read-only banner)
            if (isGenderMissing)
              const SafeArea(
                top: false,
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    AppSpacing.xs,
                    AppSpacing.md,
                    AppSpacing.sm,
                  ),
                  child: ReadOnlyGenderBanner(
                    message: 'View-only mode · Account gender required to reply',
                  ),
                ),
              )
            else
              ThreadStickyReplyBar(
                controller: _replyController,
                focusNode: _replyFocusNode,
                currentUserHandle: state.currentUserHandle,
                isSending: _isSendingReply,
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

class _ThreadHeaderBar extends StatelessWidget {
  const _ThreadHeaderBar({
    required this.onBack,
    required this.showLogo,
  });

  final VoidCallback onBack;
  final bool showLogo;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final textTheme = Theme.of(context).textTheme;

    return SizedBox(
      height: 52,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
        child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Row(
            children: <Widget>[
              TrashlyIconButton(
                icon: Icons.arrow_back_ios_new,
                semanticLabel: 'Back',
                iconSize: 19,
                visualSize: 40,
                iconColor: colors.inkPrimary,
                onPressed: onBack,
              ),
              Expanded(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    if (showLogo) ...<Widget>[
                      const TrashlyLogoMark(size: 28),
                      const SizedBox(width: AppSpacing.xs),
                    ],
                    Flexible(
                      child: Text(
                        'Thread View',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.titleMedium?.copyWith(
                          color: colors.inkPrimary,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.2,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const StitchProfileHeaderButton(),
            ],
          ),
        ),
      ),
      ),
    );
  }
}
