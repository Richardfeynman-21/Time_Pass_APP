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
import '../../../../core/widgets/trashly_action_sheet.dart';
import '../../../../core/widgets/trashly_avatar.dart';
import '../../../../core/widgets/trashly_button.dart';
import '../../../../core/widgets/trashly_card.dart';
import '../../../../core/widgets/trashly_chrome_visibility.dart';
import '../../../../core/widgets/trashly_icon_button.dart';
import '../../../../core/widgets/trashly_logo.dart';
import '../../../../core/widgets/trashly_post_media_preview.dart';
import '../../../../core/widgets/trashly_shell_scaffold.dart';
import '../../../../core/widgets/trashly_skeleton.dart';
import '../../../confessions/presentation/providers/confession_provider.dart';
import '../../../confessions/presentation/screens/guesses_screen.dart';
import '../../domain/models/feed_models.dart';
import '../providers/feed_provider.dart';
import '../widgets/feed_filter_strip.dart';
import '../widgets/feed_guess_who_card.dart';
import '../widgets/feed_post_card.dart';
import '../widgets/feed_trending_banner.dart';
import '../widgets/feed_whisper_audio_card.dart';
import 'new_post_screen.dart';

/// Main campus feed stream screen replicating Stitch `12` (Light) & `42` (Dark).
class CampusFeedScreen extends ConsumerStatefulWidget {
  const CampusFeedScreen({
    super.key,
    this.embeddedInShell = false,
  });

  final bool embeddedInShell;

  @override
  ConsumerState<CampusFeedScreen> createState() => _CampusFeedScreenState();
}

class _CampusFeedScreenState extends ConsumerState<CampusFeedScreen> {
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(ref.read(feedProvider.notifier).ensureLoaded());
    });
  }

  @override
  void dispose() {
    _scrollController
      ..removeListener(_onScroll)
      ..dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final position = _scrollController.position;
    if (position.pixels >= position.maxScrollExtent - 280) {
      unawaited(ref.read(feedProvider.notifier).loadMore());
    }
  }

  void _prewarmUpcomingMedia(
    BuildContext context,
    List<FeedPost> posts,
    int currentIndex,
  ) {
    final end = currentIndex + 4;
    for (var i = currentIndex + 1; i < end && i < posts.length; i++) {
      final post = posts[i];
      final urls = post.imageUrls.isNotEmpty
          ? post.imageUrls
          : (post.imageUrl != null && post.imageUrl!.trim().isNotEmpty
              ? <String>[post.imageUrl!]
              : const <String>[]);
      if (urls.isNotEmpty) {
        TrashlyPostMediaPreview.prewarmPostMedia(context, urls);
      }
    }
  }

  void _openSearch(BuildContext context) {
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      unawaited(router.push(AppRoutes.feedSearch));
    }
  }

  void _openThread(BuildContext context, String postId) {
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      unawaited(router.push(AppRoutes.threadDetailPath(postId)));
    }
  }

  void _openConfession(BuildContext context, String confessionId) {
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      unawaited(router.push(AppRoutes.confessionGuessesPath(confessionId)));
      return;
    }
    unawaited(
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => GuessesScreen(confessionId: confessionId),
        ),
      ),
    );
  }

  void _openConfessions(
    BuildContext context,
    WidgetRef ref, {
    String? confessionId,
  }) {
    if (confessionId != null) {
      ref.read(confessionsProvider.notifier).openGuessDrawer(confessionId);
    }
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      router.go(AppRoutes.confessions);
    }
  }

  void _openNewPost(
    BuildContext context, {
    bool initialWithPhotos = false,
    bool initialWithPoll = false,
    bool initialWithAudio = false,
  }) {
    if (ref.read(sessionProvider).isGenderMissing) {
      showStitchToast(
        context,
        'Account gender is required to post. View-only mode is active.',
        icon: Icons.visibility_outlined,
      );
      return;
    }
    unawaited(HapticFeedback.selectionClick());
    unawaited(
      Navigator.of(context, rootNavigator: true).push(
        MaterialPageRoute<void>(
          fullscreenDialog: true,
          builder: (_) => NewPostScreen(
            initialWithPhotos: initialWithPhotos,
            initialWithPoll: initialWithPoll,
            initialWithAudio: initialWithAudio,
          ),
        ),
      ),
    );
  }

  void _showShareFeedback(BuildContext context, FeedPost post) {
    final shareUrl =
        'https://trashly.app${AppRoutes.threadDetailPath(post.id)}';
    unawaited(Clipboard.setData(ClipboardData(text: shareUrl)));
    showStitchToast(
      context,
      'Post link copied to clipboard',
      icon: Icons.link,
    );
  }

  Future<void> _showReportDialog(
    BuildContext context,
    WidgetRef ref,
    FeedPost post,
  ) async {
    const reasons = <(String, String, String, IconData)>[
      (
        'harassment',
        'Harassment or bullying',
        'Targeted abuse, threats, or hate speech',
        Icons.gpp_maybe_outlined,
      ),
      (
        'doxxing',
        'Doxxing / personal information',
        'Real names, phone numbers, or roll IDs',
        Icons.visibility_off_outlined,
      ),
      (
        'spam',
        'Spam or misleading',
        'Scams, repetition, or promo links',
        Icons.report_gmailerrorred_outlined,
      ),
      (
        'other',
        'Other campus guideline violation',
        'Something else that needs review',
        Icons.flag_outlined,
      ),
    ];
    final selected = await showTrashlySheet<String>(
      context: context,
      title: 'Report Post',
      subtitle: 'Select why this post should be reviewed',
      builder: (sheetContext) {
        return TrashlyActionSheetContent(
          actions: <TrashlyActionItem>[
            for (final (code, label, subtitle, icon) in reasons)
              TrashlyActionItem(
                icon: icon,
                label: label,
                subtitle: subtitle,
                tone: TrashlyActionTone.destructive,
                showChevron: true,
                onTap: () => Navigator.of(sheetContext).pop(code),
              ),
          ],
        );
      },
    );
    if (selected == null || !context.mounted) return;
    final err = await ref
        .read(feedProvider.notifier)
        .reportPost(post.id, reason: selected);
    if (!context.mounted) return;
    showStitchToast(
      context,
      err ?? 'Report submitted for campus review',
      icon: err != null ? Icons.error_outline : Icons.flag_outlined,
      iconColor: err != null ? context.trashlyColors.error : null,
    );
  }

  void _showPostOptions(BuildContext context, WidgetRef ref, FeedPost post) {
    unawaited(
      showTrashlyActionSheet<void>(
        context: context,
        title: 'Post Options',
        subtitle: post.authorHandle,
        actions: <TrashlyActionItem>[
          TrashlyActionItem(
            icon: post.isBookmarked ? Icons.bookmark : Icons.bookmark_border,
            label:
                post.isBookmarked ? 'Remove Bookmark' : 'Save to Bookmarks',
            subtitle: post.isBookmarked
                ? 'Remove from your saved posts'
                : 'Quickly find this post later',
            tone: post.isBookmarked
                ? TrashlyActionTone.accent
                : TrashlyActionTone.neutral,
            onTap: () {
              Navigator.of(context, rootNavigator: true).pop();
              unawaited(
                ref.read(feedProvider.notifier).toggleBookmark(post.id),
              );
            },
          ),
          TrashlyActionItem(
            icon: Icons.link_rounded,
            label: 'Copy Post Link',
            subtitle: 'Copy shareable link to clipboard',
            onTap: () {
              Navigator.of(context, rootNavigator: true).pop();
              _showShareFeedback(context, post);
            },
          ),
        ],
        destructiveActions: <TrashlyActionItem>[
          TrashlyActionItem(
            icon: Icons.flag_outlined,
            label: 'Report Post',
            subtitle: 'Flag for campus moderation',
            tone: TrashlyActionTone.destructive,
            showChevron: true,
            onTap: () {
              Navigator.of(context, rootNavigator: true).pop();
              unawaited(_showReportDialog(context, ref, post));
            },
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textTheme = Theme.of(context).textTheme;
    final activeFilter = ref.watch(feedProvider.select((s) => s.activeFilter));
    final trendingHeadline = ref.watch(
      feedProvider.select((s) => s.trendingHeadline),
    );
    final hasInitialized = ref.watch(
      feedProvider.select((s) => s.hasInitialized),
    );
    final isLoading = ref.watch(feedProvider.select((s) => s.isLoading));
    final isLoadingMore = ref.watch(
      feedProvider.select((s) => s.isLoadingMore),
    );
    final hasMore = ref.watch(feedProvider.select((s) => s.hasMore));
    final errorMessage = ref.watch(feedProvider.select((s) => s.errorMessage));
    final posts = ref.watch(filteredFeedPostsProvider);
    final userInitials = ref.watch(
      sessionProvider.select((s) => s.avatarInitials),
    );
    final currentUserHandle = ref.watch(
      sessionProvider.select((s) => s.formattedHandle),
    );
    final currentUserEmoji = ref.watch(
      sessionProvider.select((s) => s.user.avatarEmoji),
    );
    final isGenderMissing = ref.watch(
      sessionProvider.select((s) => s.isGenderMissing),
    );

    final topInset = MediaQuery.paddingOf(context).top;
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final hasFloatingNav =
        widget.embeddedInShell && MediaQuery.sizeOf(context).width < 600.0;
    final bottomListPadding =
        (hasFloatingNav ? 172.0 : 96.0) + bottomInset;
    final fabBg = isDark ? AppColors.darkPrimaryAccent : AppColors.lightBrandRed;
    const double logoBarHeight = 52.0;
    const double filterBarHeight = AppSpacing.minTouchTarget + 1.0;

    final Widget scrollContent = Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: RefreshIndicator(
          edgeOffset: topInset + logoBarHeight + filterBarHeight,
          onRefresh: () =>
              ref.read(feedProvider.notifier).loadFeed(refresh: true),
          child: RepaintBoundary(
            child: CustomScrollView(
              controller: _scrollController,
              scrollCacheExtent: const ScrollCacheExtent.pixels(600),
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: <Widget>[
                // Static initial spacer matching expanded top chrome so downward
                // scroll moves 1:1 from pixel 0 without snapping on header hide.
                SliverToBoxAdapter(
                  child: SizedBox(
                    height: topInset + logoBarHeight + filterBarHeight,
                  ),
                ),

                    // Slim X-style Inline Compose Entry Row (or read-only banner)
                    SliverToBoxAdapter(
                      child: isGenderMissing
                          ? const Padding(
                              padding: EdgeInsets.fromLTRB(
                                AppSpacing.md,
                                AppSpacing.xs,
                                AppSpacing.md,
                                AppSpacing.xs,
                              ),
                              child: ReadOnlyGenderBanner(
                                message:
                                    'View-only mode · Account gender required to post',
                              ),
                            )
                          : _ComposeEntryRow(
                              initials: userInitials,
                              emoji: currentUserEmoji,
                              onTapCompose: () => _openNewPost(context),
                              onTapPhotos: () => _openNewPost(
                                context,
                                initialWithPhotos: true,
                              ),
                              onTapPoll: () => _openNewPost(
                                context,
                                initialWithPoll: true,
                              ),
                              onTapAudio: () => _openNewPost(
                                context,
                                initialWithAudio: true,
                              ),
                            ),
                    ),

                    // Slim Live Campus Pulse / Trending Strip
                    SliverToBoxAdapter(
                      child: FeedTrendingBanner(
                        headline: trendingHeadline,
                        onTap: () => _openSearch(context),
                      ),
                    ),

                    // Posts Stream
                    if ((!hasInitialized || isLoading) &&
                        posts.isEmpty &&
                        errorMessage == null)
                      const SliverToBoxAdapter(
                        child: TrashlyFeedSkeleton(
                          padding: EdgeInsets.all(AppSpacing.md),
                        ),
                      )
                    else if (errorMessage != null && posts.isEmpty)
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.all(AppSpacing.md),
                          child: TrashlyCard(
                            backgroundColor: colors.cardSurface,
                            child: Column(
                              children: <Widget>[
                                Icon(
                                  Icons.cloud_off_outlined,
                                  size: 28,
                                  color: colors.inkMuted,
                                ),
                                const SizedBox(height: AppSpacing.xs),
                                Text(
                                  errorMessage,
                                  textAlign: TextAlign.center,
                                  style: textTheme.bodySmall?.copyWith(
                                    color: colors.inkMuted,
                                  ),
                                ),
                                const SizedBox(height: AppSpacing.sm),
                                TrashlyButton(
                                  label: 'Retry',
                                  size: TrashlyButtonSize.compact,
                                  onPressed: () => unawaited(
                                    ref
                                        .read(feedProvider.notifier)
                                        .loadFeed(refresh: true),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      )
                    else if (posts.isEmpty)
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.all(AppSpacing.xl),
                          child: Column(
                            children: <Widget>[
                              Icon(
                                Icons.forum_outlined,
                                size: 28,
                                color: colors.inkMuted,
                              ),
                              const SizedBox(height: AppSpacing.xs),
                              Text(
                                'No posts in this category yet',
                                textAlign: TextAlign.center,
                                style: textTheme.titleSmall,
                              ),
                            ],
                          ),
                        ),
                      )
                    else
                      SliverList.separated(
                        itemCount: posts.length,
                        separatorBuilder: (_, _) => Divider(
                          height: 1,
                          thickness: 1,
                          color: colors.divider,
                        ),
                        itemBuilder: (context, index) {
                          _prewarmUpcomingMedia(context, posts, index);
                          final post = posts[index];
                          final notifier = ref.read(feedProvider.notifier);
                          final resolvedEmoji = post.resolvedAuthorEmoji(
                            currentUserHandle: currentUserHandle,
                            currentUserAvatarEmoji: currentUserEmoji,
                          );

                          return switch (post.kind) {
                            FeedPostKind.standard => FeedPostCard(
                                key: ValueKey<String>(post.id),
                                post: post,
                                authorAvatarEmojiOverride: resolvedEmoji,
                                onTap: () => _openThread(context, post.id),
                                onUpvote: () => unawaited(
                                  notifier.toggleVote(
                                      post.id, VoteDirection.up),
                                ),
                                onDownvote: () => unawaited(
                                  notifier.toggleVote(
                                      post.id, VoteDirection.down),
                                ),
                                onToggleBookmark: () => unawaited(
                                  notifier.toggleBookmark(post.id),
                                ),
                                onVotePoll: (optionId) => unawaited(
                                  notifier.votePoll(post.id, optionId),
                                ),
                                onShare: () =>
                                    _showShareFeedback(context, post),
                                onMoreOptions: () =>
                                    _showPostOptions(context, ref, post),
                              ),
                            FeedPostKind.guessWho => FeedGuessWhoCard(
                                key: ValueKey<String>(post.id),
                                post: post,
                                authorAvatarEmojiOverride: resolvedEmoji,
                                onTap: () => _openConfession(
                                  context,
                                  post.targetConfessionId ?? post.id,
                                ),
                                onSubmitGuess: () => _openConfessions(
                                  context,
                                  ref,
                                  confessionId:
                                      post.targetConfessionId ?? post.id,
                                ),
                                onUpvote: () => unawaited(
                                  notifier.toggleVote(
                                      post.id, VoteDirection.up),
                                ),
                                onDownvote: () => unawaited(
                                  notifier.toggleVote(
                                      post.id, VoteDirection.down),
                                ),
                                onToggleBookmark: () => unawaited(
                                  notifier.toggleBookmark(post.id),
                                ),
                                onShare: () =>
                                    _showShareFeedback(context, post),
                                onMoreOptions: () =>
                                    _showPostOptions(context, ref, post),
                              ),
                            FeedPostKind.whisperAudio => Consumer(
                                key: ValueKey<String>(post.id),
                                builder: (context, cardRef, _) {
                                  final isPlaying = cardRef.watch(
                                    feedProvider.select(
                                      (s) => s.activeWhisperPostId == post.id,
                                    ),
                                  );
                                  final progress = isPlaying
                                      ? cardRef.watch(
                                          feedProvider.select(
                                            (s) => s.activeWhisperProgress,
                                          ),
                                        )
                                      : 0.0;
                                  return FeedWhisperAudioCard(
                                    post: post,
                                    authorAvatarEmojiOverride: resolvedEmoji,
                                    isPlaying: isPlaying,
                                    progress: progress,
                                    onTap: () => _openThread(context, post.id),
                                    onTogglePlay: () => unawaited(() async {
                                      final err = await notifier
                                          .toggleWhisperPlayback(post.id);
                                      if (err != null && context.mounted) {
                                        showStitchToast(
                                          context,
                                          err,
                                          icon: Icons.error_outline,
                                        );
                                      }
                                    }()),
                                    onUpvote: () => unawaited(
                                      notifier.toggleVote(
                                          post.id, VoteDirection.up),
                                    ),
                                    onDownvote: () => unawaited(
                                      notifier.toggleVote(
                                          post.id, VoteDirection.down),
                                    ),
                                    onToggleBookmark: () => unawaited(
                                      notifier.toggleBookmark(post.id),
                                    ),
                                    onShare: () =>
                                        _showShareFeedback(context, post),
                                    onMoreOptions: () =>
                                        _showPostOptions(context, ref, post),
                                  );
                                },
                              ),
                          };
                        },
                      ),

                    SliverToBoxAdapter(
                      child: Container(
                        decoration: BoxDecoration(
                          border: Border(
                            top: BorderSide(color: colors.divider, width: 1),
                          ),
                        ),
                        padding: EdgeInsets.fromLTRB(
                          AppSpacing.md,
                          AppSpacing.lg,
                          AppSpacing.md,
                          bottomListPadding,
                        ),
                        child: Center(
                          child: isLoadingMore
                              ? const SizedBox.square(
                                  dimension: 22,
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2),
                                )
                              : (hasMore
                                  ? TrashlyButton(
                                      label: 'Load more',
                                      variant: TrashlyButtonVariant.subtle,
                                      size: TrashlyButtonSize.compact,
                                      onPressed: () => unawaited(
                                        ref
                                            .read(feedProvider.notifier)
                                            .loadMore(),
                                      ),
                                    )
                                  : Text(
                                      'Caught up on live chatter',
                                      style: textTheme.bodySmall?.copyWith(
                                        color: colors.inkMuted,
                                      ),
                                    )),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );

    final Widget topHeaderChild = SafeArea(
      bottom: false,
      child: RepaintBoundary(
        child: TrashlyAutoHideHeader(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Container(
                height: logoBarHeight,
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                ),
                decoration: BoxDecoration(
                  border: Border(
                    bottom: BorderSide(
                      color: colors.divider.withValues(alpha: 0.22),
                      width: 0.5,
                    ),
                  ),
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 640),
                    child: Row(
                      children: <Widget>[
                        Expanded(
                          child: Row(
                            children: <Widget>[
                              const TrashlyLogoMark(size: 32),
                              const SizedBox(width: AppSpacing.xs),
                              Flexible(
                                child: Text(
                                  'Campus Feed',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: textTheme.titleMedium?.copyWith(
                                    color: colors.inkPrimary,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: -0.3,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        TrashlyIconButton(
                          icon: Icons.search,
                          semanticLabel: 'Search campus feed',
                          backgroundColor:
                              isDark ? null : AppColors.lightBlueSoft,
                          borderColor: isDark
                              ? null
                              : AppColors.lightBlueAccent
                                  .withValues(alpha: 0.20),
                          visualSize: 36,
                          iconSize: 20,
                          iconColor: isDark
                              ? colors.inkPrimary
                              : AppColors.lightBlueAccent,
                          onPressed: () => _openSearch(context),
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        const StitchProfileHeaderButton(),
                      ],
                    ),
                  ),
                ),
              ),
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 640),
                  child: SizedBox(
                    height: filterBarHeight,
                    child: FeedFilterStrip(
                      activeFilter: activeFilter,
                      transparentBackground: true,
                      onSelected: (filter) =>
                          ref.read(feedProvider.notifier).setFilter(filter),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    final Widget composeFab = Semantics(
      button: true,
      label: 'Create post',
      child: SizedBox(
        width: 56,
        height: 56,
        child: FloatingActionButton(
          heroTag: 'feed_compose_fab',
          elevation: 2,
          focusElevation: 2,
          hoverElevation: 2,
          highlightElevation: 4,
          backgroundColor: fabBg,
          foregroundColor: Colors.white,
          tooltip: 'Create post',
          shape: const CircleBorder(),
          onPressed: () => _openNewPost(context),
          child: const Icon(Icons.add, size: 28),
        ),
      ),
    );

    // Chrome gradient & FAB listen privately to TrashlyChromeVisibilityScope
    // via compositor animations so toggling chrome causes zero screen rebuilds.
    final Widget stackedContent = TrashlyAutoHideChromeHost(
      child: Stack(
        children: <Widget>[
          Positioned.fill(child: scrollContent),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: _LiquidGradientTopChrome(
              canvasColor: colors.canvas,
              isDark: isDark,
              child: topHeaderChild,
            ),
          ),
          if (!isGenderMissing)
            Positioned(
              right: AppSpacing.md,
              bottom: (hasFloatingNav ? 94.0 : AppSpacing.lg) + bottomInset,
              child: hasFloatingNav
                  ? TrashlyAutoHideSlide(
                      hiddenOffset: const Offset(0, 1.3),
                      child: composeFab,
                    )
                  : composeFab,
            ),
        ],
      ),
    );

    if (widget.embeddedInShell) {
      return ColoredBox(color: colors.canvas, child: stackedContent);
    }

    return Scaffold(
      resizeToAvoidBottomInset: true,
      backgroundColor: colors.canvas,
      body: stackedContent,
    );
  }
}

class _ComposeEntryRow extends StatelessWidget {
  const _ComposeEntryRow({
    required this.initials,
    this.emoji,
    required this.onTapCompose,
    required this.onTapPhotos,
    required this.onTapPoll,
    required this.onTapAudio,
  });

  final String initials;
  final String? emoji;
  final VoidCallback onTapCompose;
  final VoidCallback onTapPhotos;
  final VoidCallback onTapPoll;
  final VoidCallback onTapAudio;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textTheme = Theme.of(context).textTheme;
    final actionColor = isDark ? AppColors.darkRose : AppColors.lightBlueAccent;

    return Material(
      color: colors.canvas,
      elevation: 0,
      child: InkWell(
        onTap: onTapCompose,
        child: Container(
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(color: colors.divider, width: 1),
            ),
          ),
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.xs,
            AppSpacing.xs,
            AppSpacing.xs,
          ),
          child: Row(
            children: <Widget>[
              TrashlyAvatar(
                size: 36,
                emoji: emoji,
                initials: initials,
                backgroundColor: colors.surfacePill,
                borderColor: colors.border,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  "What's on your mind?",
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodyMedium?.copyWith(
                    color: colors.inkMuted,
                  ),
                ),
              ),
              TrashlyIconButton(
                icon: Icons.photo_library_outlined,
                semanticLabel: 'Attach photos',
                visualSize: 34,
                iconSize: 19,
                iconColor: actionColor,
                onPressed: onTapPhotos,
              ),
              TrashlyIconButton(
                icon: Icons.poll_outlined,
                semanticLabel: 'Create poll',
                visualSize: 34,
                iconSize: 19,
                iconColor: actionColor,
                onPressed: onTapPoll,
              ),
              TrashlyIconButton(
                icon: Icons.graphic_eq,
                semanticLabel: 'Record audio',
                visualSize: 34,
                iconSize: 19,
                iconColor: actionColor,
                onPressed: onTapAudio,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Builds a smoothstep-eased multi-stop vertical fade gradient so transitions
/// into transparent canvas show zero banding and require zero GPU blur passes.
LinearGradient _buildSmoothTopGradient({
  required Color topColor,
  required Color midColor,
  required Color endColor,
  required double startAlpha,
  int steps = 16,
}) {
  final stops = <double>[];
  final colors = <Color>[];
  for (var i = 0; i <= steps; i++) {
    final t = i / steps;
    // Cubic smoothstep curve eliminates visible banding bands on OLED/LCD.
    final eased = t * t * (3.0 - 2.0 * t);
    final alpha = (startAlpha * (1.0 - eased)).clamp(0.0, 1.0);
    final base = t < 0.45
        ? Color.lerp(topColor, midColor, t / 0.45)!
        : Color.lerp(midColor, endColor, (t - 0.45) / 0.55)!;
    stops.add(t);
    colors.add(base.withValues(alpha: alpha));
  }
  return LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    stops: stops,
    colors: colors,
  );
}

/// Top chrome feathered gradient backdrop with ZERO [BackdropFilter] blur passes
/// and ZERO [saveLayer] allocations. Crossfades two cached [RepaintBoundary]
/// gradient layers on the compositor when header visibility toggles.
class _LiquidGradientTopChrome extends StatefulWidget {
  const _LiquidGradientTopChrome({
    required this.canvasColor,
    required this.isDark,
    required this.child,
  });

  final Color canvasColor;
  final bool isDark;
  final Widget child;

  @override
  State<_LiquidGradientTopChrome> createState() =>
      _LiquidGradientTopChromeState();
}

class _LiquidGradientTopChromeState extends State<_LiquidGradientTopChrome>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animController;
  late final CurvedAnimation _fadeCurve;
  late final Animation<double> _collapsedOpacity;
  TrashlyChromeVisibilityController? _chromeController;
  bool _reduceMotion = false;
  late LinearGradient _expandedGradient;
  late LinearGradient _collapsedGradient;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
      reverseDuration: const Duration(milliseconds: 180),
      value: 1.0,
    );
    _fadeCurve = CurvedAnimation(
      parent: _animController,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    _collapsedOpacity = ReverseAnimation(_fadeCurve);
    _rebuildGradients();
  }

  void _rebuildGradients() {
    final canvas = widget.canvasColor;
    final isDark = widget.isDark;
    final topTint = isDark
        ? canvas
        : Color.lerp(canvas, AppColors.lightRedTint, 0.72)!;
    final midTint = isDark
        ? canvas
        : Color.lerp(canvas, AppColors.lightOrangeTint, 0.32)!;
    _expandedGradient = _buildSmoothTopGradient(
      topColor: topTint,
      midColor: midTint,
      endColor: canvas,
      startAlpha: isDark ? 0.97 : 0.98,
    );
    _collapsedGradient = _buildSmoothTopGradient(
      topColor: canvas,
      midColor: canvas,
      endColor: canvas,
      startAlpha: isDark ? 0.86 : 0.88,
    );
  }

  @override
  void didUpdateWidget(covariant _LiquidGradientTopChrome oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.canvasColor != widget.canvasColor ||
        oldWidget.isDark != widget.isDark) {
      _rebuildGradients();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.disableAnimationsOf(context);
    final nextController =
        TrashlyChromeVisibilityScope.readControllerOf(context);
    if (!identical(_chromeController, nextController)) {
      _chromeController?.removeListener(_syncVisibility);
      _chromeController = nextController;
      _chromeController?.addListener(_syncVisibility);
      _syncVisibility(immediate: true);
    }
  }

  void _syncVisibility({bool immediate = false}) {
    final visible = _chromeController?.isVisible ?? true;
    final target = visible ? 1.0 : 0.0;
    if (immediate || _reduceMotion) {
      _animController.value = target;
    } else if (_animController.value != target) {
      if (visible) {
        _animController.forward();
      } else {
        _animController.reverse();
      }
    }
  }

  @override
  void dispose() {
    _chromeController?.removeListener(_syncVisibility);
    _fadeCurve.dispose();
    _animController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: <Widget>[
        Positioned.fill(
          child: IgnorePointer(
            child: Stack(
              fit: StackFit.expand,
              children: <Widget>[
                FadeTransition(
                  opacity: _fadeCurve,
                  child: RepaintBoundary(
                    child: DecoratedBox(
                      key: const ValueKey<String>('feed_top_gradient_expanded'),
                      decoration: BoxDecoration(gradient: _expandedGradient),
                    ),
                  ),
                ),
                FadeTransition(
                  opacity: _collapsedOpacity,
                  child: RepaintBoundary(
                    child: DecoratedBox(
                      key: const ValueKey<String>('feed_top_gradient_collapsed'),
                      decoration: BoxDecoration(gradient: _collapsedGradient),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        widget.child,
      ],
    );
  }
}
