import 'dart:async' show unawaited;
import 'dart:ui' show ImageFilter;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/router/app_routes.dart';
import '../../../../core/session/session_provider.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/stitch_toast.dart';
import '../../../../core/widgets/trashly_avatar.dart';
import '../../../../core/widgets/trashly_button.dart';
import '../../../../core/widgets/trashly_card.dart';
import '../../../../core/widgets/trashly_chrome_visibility.dart';
import '../../../../core/widgets/trashly_icon_button.dart';
import '../../../../core/widgets/trashly_logo.dart';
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
    const reasons = <(String, String)>[
      ('harassment', 'Harassment or bullying'),
      ('doxxing', 'Doxxing / personal information'),
      ('spam', 'Spam or misleading'),
      ('other', 'Other campus guideline violation'),
    ];
    final selected = await showModalBottomSheet<String>(
      context: context,
      useRootNavigator: true,
      useSafeArea: true,
      builder: (sheetContext) {
        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.screenMargin,
              AppSpacing.md,
              AppSpacing.screenMargin,
              AppSpacing.lg,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(
                  'Report Post',
                  style: Theme.of(sheetContext).textTheme.headlineSmall,
                ),
                const SizedBox(height: AppSpacing.xs),
                for (final (code, label) in reasons)
                  ListTile(
                    title: Text(label),
                    onTap: () => Navigator.of(sheetContext).pop(code),
                  ),
              ],
            ),
          ),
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
    final colors = context.trashlyColors;
    final textTheme = Theme.of(context).textTheme;

    unawaited(
      showModalBottomSheet<void>(
        context: context,
        useRootNavigator: true,
        useSafeArea: true,
        builder: (sheetContext) {
          return SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.screenMargin,
                AppSpacing.sm,
                AppSpacing.screenMargin,
                AppSpacing.lg,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Center(
                    child: Container(
                      width: 36,
                      height: AppSpacing.xxs,
                      decoration: BoxDecoration(
                        color: colors.inkGhost,
                        borderRadius: AppRadius.fullAll,
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    'Post Options',
                    style: textTheme.headlineSmall,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  ListTile(
                    leading: Icon(
                      post.isBookmarked
                          ? Icons.bookmark
                          : Icons.bookmark_border,
                    ),
                    title: Text(
                      post.isBookmarked
                          ? 'Remove Bookmark'
                          : 'Save to Bookmarks',
                    ),
                    onTap: () {
                      Navigator.of(sheetContext).pop();
                      unawaited(
                        ref.read(feedProvider.notifier).toggleBookmark(post.id),
                      );
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.ios_share),
                    title: const Text('Copy Post Link'),
                    onTap: () {
                      Navigator.of(sheetContext).pop();
                      _showShareFeedback(context, post);
                    },
                  ),
                  ListTile(
                    leading: Icon(Icons.flag_outlined, color: colors.error),
                    title: Text(
                      'Report Post',
                      style: TextStyle(color: colors.error),
                    ),
                    onTap: () {
                      Navigator.of(sheetContext).pop();
                      unawaited(_showReportDialog(context, ref, post));
                    },
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  TrashlyButton(
                    label: 'Cancel',
                    variant: TrashlyButtonVariant.subtle,
                    isExpanded: true,
                    onPressed: () => Navigator.of(sheetContext).pop(),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textTheme = Theme.of(context).textTheme;
    final feedState = ref.watch(feedProvider);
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

    final topInset = MediaQuery.paddingOf(context).top;
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final hasFloatingNav =
        widget.embeddedInShell && MediaQuery.sizeOf(context).width < 600.0;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final bottomListPadding =
        (hasFloatingNav ? 172.0 : 96.0) + bottomInset;
    final fabBg = isDark ? AppColors.darkPrimaryAccent : AppColors.lightBrandRed;
    const double logoBarHeight = 52.0;
    const double filterBarHeight = AppSpacing.minTouchTarget + 1.0;

    Widget buildFeedBody(double pinnedMinHeight, {required bool isHeaderVisible}) =>
        Stack(
      children: <Widget>[
        Positioned.fill(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: RefreshIndicator(
                edgeOffset: topInset + logoBarHeight + filterBarHeight,
                onRefresh: () =>
                    ref.read(feedProvider.notifier).loadFeed(refresh: true),
                child: CustomScrollView(
                  controller: _scrollController,
                  physics: const AlwaysScrollableScrollPhysics(),
                  slivers: <Widget>[
                    // Pinned layout/scroll-reveal reservation synced with frosted auto-hide header.
                    SliverPersistentHeader(
                      pinned: true,
                      delegate: _PinnedObstructionHeaderDelegate(
                        minHeight: pinnedMinHeight,
                        maxHeight: topInset + logoBarHeight + filterBarHeight,
                      ),
                    ),

                    // Slim X-style Inline Compose Entry Row
                    SliverToBoxAdapter(
                      child: _ComposeEntryRow(
                        initials: userInitials,
                        emoji: currentUserEmoji,
                        onTapCompose: () => _openNewPost(context),
                        onTapPhotos: () =>
                            _openNewPost(context, initialWithPhotos: true),
                        onTapPoll: () =>
                            _openNewPost(context, initialWithPoll: true),
                        onTapAudio: () =>
                            _openNewPost(context, initialWithAudio: true),
                      ),
                    ),

                    // Slim Live Campus Pulse / Trending Strip
                    SliverToBoxAdapter(
                      child: FeedTrendingBanner(
                        headline: feedState.trendingHeadline,
                        onTap: () => _openSearch(context),
                      ),
                    ),

                    // Posts Stream
                    if ((!feedState.hasInitialized || feedState.isLoading) &&
                        posts.isEmpty &&
                        feedState.errorMessage == null)
                      const SliverToBoxAdapter(
                        child: TrashlyFeedSkeleton(
                          padding: EdgeInsets.all(AppSpacing.md),
                        ),
                      )
                    else if (feedState.errorMessage != null && posts.isEmpty)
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
                                  feedState.errorMessage!,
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
                          final post = posts[index];
                          final notifier = ref.read(feedProvider.notifier);
                          final resolvedEmoji = post.resolvedAuthorEmoji(
                            currentUserHandle: currentUserHandle,
                            currentUserAvatarEmoji: currentUserEmoji,
                          );

                          return switch (post.kind) {
                            FeedPostKind.standard => FeedPostCard(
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
                            FeedPostKind.whisperAudio => FeedWhisperAudioCard(
                                post: post,
                                authorAvatarEmojiOverride: resolvedEmoji,
                                isPlaying:
                                    feedState.activeWhisperPostId == post.id,
                                progress:
                                    feedState.activeWhisperPostId == post.id
                                        ? feedState.activeWhisperProgress
                                        : 0.0,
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
                          child: feedState.isLoadingMore
                              ? const SizedBox.square(
                                  dimension: 22,
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2),
                                )
                              : (feedState.hasMore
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
        ),

        // Liquid Progressive Gradient Blur Top Bar + Filter Strip
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: _LiquidGradientTopChrome(
            canvasColor: colors.canvas,
            isDark: isDark,
            isHeaderVisible: isHeaderVisible,
            child: SafeArea(
              bottom: false,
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
                                backgroundColor: isDark
                                    ? null
                                    : AppColors.lightBlueSoft,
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
                            activeFilter: feedState.activeFilter,
                            transparentBackground: true,
                            onSelected: (filter) => ref
                                .read(feedProvider.notifier)
                                .setFilter(filter),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );

    final Widget composeFab = Semantics(
      button: true,
      label: 'Create post',
      child: SizedBox(
        width: 56,
        height: 56,
        child: FloatingActionButton(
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

    final Widget stackedContent = TrashlyAutoHideChromeHost(
      child: Builder(
        builder: (chromeContext) {
          final isChromeVisible =
              TrashlyChromeVisibilityScope.isVisibleOf(chromeContext);
          final pinnedMinHeight = isChromeVisible
              ? topInset + logoBarHeight + filterBarHeight
              : topInset;
          final fabBottom =
              (hasFloatingNav && isChromeVisible ? 94.0 : AppSpacing.lg) +
                  bottomInset;
          return Stack(
            children: <Widget>[
              Positioned.fill(
                child: buildFeedBody(
                  pinnedMinHeight,
                  isHeaderVisible: isChromeVisible,
                ),
              ),
              AnimatedPositioned(
                duration: reduceMotion
                    ? Duration.zero
                    : const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                right: AppSpacing.md,
                bottom: fabBottom,
                child: composeFab,
              ),
            ],
          );
        },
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

class _PinnedObstructionHeaderDelegate extends SliverPersistentHeaderDelegate {
  const _PinnedObstructionHeaderDelegate({
    required this.minHeight,
    required this.maxHeight,
  });

  final double minHeight;
  final double maxHeight;

  @override
  double get minExtent => minHeight;

  @override
  double get maxExtent => maxHeight;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return const IgnorePointer(child: SizedBox.expand());
  }

  @override
  bool shouldRebuild(covariant _PinnedObstructionHeaderDelegate oldDelegate) {
    return minHeight != oldDelegate.minHeight ||
        maxHeight != oldDelegate.maxHeight;
  }
}

/// Top chrome glass backdrop:
/// - When the headers are expanded (`isHeaderVisible == true`), preserves the
///   crisp 4-band frosted header gradient for maximum title/pill legibility.
/// - In full-screen scroll mode (`isHeaderVisible == false`), renders an
///   ultra-subtle 10-step micro-increment progressive blur constrained strictly
///   to the status-bar/notch height (`topInset`).
class _LiquidGradientTopChrome extends StatelessWidget {
  const _LiquidGradientTopChrome({
    required this.canvasColor,
    required this.isDark,
    required this.isHeaderVisible,
    required this.child,
  });

  static const List<({double heightFactor, double sigma})> _headerBlurBands =
      <({double heightFactor, double sigma})>[
    (heightFactor: 1.00, sigma: 2.0),
    (heightFactor: 0.84, sigma: 4.5),
    (heightFactor: 0.64, sigma: 8.5),
    (heightFactor: 0.42, sigma: 14.0),
  ];

  static const List<({double heightFactor, double sigma})> _notchBlurBands =
      <({double heightFactor, double sigma})>[
    (heightFactor: 1.00, sigma: 0.25),
    (heightFactor: 0.90, sigma: 0.50),
    (heightFactor: 0.80, sigma: 0.75),
    (heightFactor: 0.70, sigma: 1.00),
    (heightFactor: 0.60, sigma: 1.25),
    (heightFactor: 0.50, sigma: 1.50),
    (heightFactor: 0.40, sigma: 1.75),
    (heightFactor: 0.30, sigma: 2.00),
    (heightFactor: 0.20, sigma: 2.25),
    (heightFactor: 0.10, sigma: 2.50),
  ];

  final Color canvasColor;
  final bool isDark;
  final bool isHeaderVisible;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final blurBands = isHeaderVisible ? _headerBlurBands : _notchBlurBands;
    final topTintColor = isDark
        ? canvasColor
        : Color.lerp(canvasColor, AppColors.lightRedTint, 0.72)!;
    final midTintColor = isDark
        ? canvasColor
        : Color.lerp(canvasColor, AppColors.lightOrangeTint, 0.35)!;
    final gradient = isHeaderVisible
        ? LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            stops: const <double>[0.0, 0.34, 0.64, 0.86, 1.0],
            colors: <Color>[
              topTintColor.withValues(alpha: isDark ? 0.90 : 0.96),
              midTintColor.withValues(alpha: isDark ? 0.72 : 0.84),
              canvasColor.withValues(alpha: isDark ? 0.40 : 0.52),
              canvasColor.withValues(alpha: isDark ? 0.12 : 0.18),
              canvasColor.withValues(alpha: 0.0),
            ],
          )
        : LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            stops: const <double>[
              0.00,
              0.11,
              0.22,
              0.33,
              0.44,
              0.55,
              0.66,
              0.77,
              0.88,
              1.00,
            ],
            colors: <Color>[
              canvasColor.withValues(alpha: isDark ? 0.12 : 0.14),
              canvasColor.withValues(alpha: isDark ? 0.105 : 0.12),
              canvasColor.withValues(alpha: isDark ? 0.088 : 0.10),
              canvasColor.withValues(alpha: isDark ? 0.072 : 0.08),
              canvasColor.withValues(alpha: isDark ? 0.056 : 0.062),
              canvasColor.withValues(alpha: isDark ? 0.042 : 0.046),
              canvasColor.withValues(alpha: isDark ? 0.028 : 0.031),
              canvasColor.withValues(alpha: isDark ? 0.016 : 0.018),
              canvasColor.withValues(alpha: isDark ? 0.006 : 0.007),
              canvasColor.withValues(alpha: 0.0),
            ],
          );

    return Stack(
      children: <Widget>[
        Positioned.fill(
          child: IgnorePointer(
            child: Stack(
              fit: StackFit.expand,
              children: <Widget>[
                for (final band in blurBands)
                  FractionallySizedBox(
                    alignment: Alignment.topCenter,
                    widthFactor: 1.0,
                    heightFactor: band.heightFactor,
                    child: ClipRect(
                      child: BackdropFilter(
                        filter: ImageFilter.blur(
                          sigmaX: band.sigma,
                          sigmaY: band.sigma,
                        ),
                        child: const SizedBox.expand(),
                      ),
                    ),
                  ),
                DecoratedBox(decoration: BoxDecoration(gradient: gradient)),
              ],
            ),
          ),
        ),
        child,
      ],
    );
  }
}
