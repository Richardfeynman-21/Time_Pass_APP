import 'dart:async' show unawaited;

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

    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final hasFloatingNav =
        widget.embeddedInShell && MediaQuery.sizeOf(context).width < 600.0;
    final isChromeVisible = TrashlyChromeVisibilityScope.isVisibleOf(context);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final bottomListPadding =
        (hasFloatingNav ? 172.0 : 96.0) + bottomInset;
    final fabBottom =
        (hasFloatingNav && isChromeVisible ? 94.0 : AppSpacing.lg) +
            bottomInset;
    final fabBg = isDark ? AppColors.darkRose : AppColors.lightInkPrimary;

    final Widget feedBody = Column(
      children: <Widget>[
        // Stitch Top Header (auto-hides smoothly on vertical scroll)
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
                    const TrashlyLogoMark(size: 30),
                    const SizedBox(width: AppSpacing.xs),
                    Expanded(
                      child: Text(
                        'Campus Feed',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.titleMedium?.copyWith(
                          color: colors.inkPrimary,
                          fontWeight: FontWeight.w600,
                          letterSpacing: -0.2,
                        ),
                      ),
                    ),
                    TrashlyIconButton(
                      icon: Icons.search,
                      semanticLabel: 'Search campus feed',
                      visualSize: 36,
                      iconSize: 19,
                      backgroundColor: colors.surfacePill,
                      iconColor: colors.inkPrimary,
                      onPressed: () => _openSearch(context),
                    ),
                    const SizedBox(width: AppSpacing.xxs),
                    const StitchProfileHeaderButton(),
                  ],
                ),
              ),
            ),
          ),
        ),

        // Scrollable Feed Stream
        Expanded(
          child: SafeArea(
            top: false,
            bottom: false,
            child: RefreshIndicator(
              onRefresh: () =>
                  ref.read(feedProvider.notifier).loadFeed(refresh: true),
              child: CustomScrollView(
              controller: _scrollController,
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: <Widget>[
              // Prominent Compose Entry Bar
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.feedMargin,
                    AppSpacing.sm,
                    AppSpacing.feedMargin,
                    0,
                  ),
                  child: _ComposeEntryCard(
                    initials: userInitials,
                    onTapCompose: () => _openNewPost(context),
                    onTapPhotos: () =>
                        _openNewPost(context, initialWithPhotos: true),
                    onTapPoll: () =>
                        _openNewPost(context, initialWithPoll: true),
                    onTapAudio: () =>
                        _openNewPost(context, initialWithAudio: true),
                  ),
                ),
              ),

              // Filter Pills Strip
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.sm),
                  child: FeedFilterStrip(
                    activeFilter: feedState.activeFilter,
                    onSelected: (filter) =>
                        ref.read(feedProvider.notifier).setFilter(filter),
                  ),
                ),
              ),

              // Live Campus Pulse / Trending Strip
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.feedMargin,
                    AppSpacing.sm,
                    AppSpacing.feedMargin,
                    AppSpacing.sm,
                  ),
                  child: FeedTrendingBanner(
                    headline: feedState.trendingHeadline,
                    onTap: () => _openSearch(context),
                  ),
                ),
              ),

              // Posts List
              if (feedState.isLoading && posts.isEmpty)
                const SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.symmetric(vertical: AppSpacing.xxl),
                    child: Center(child: CircularProgressIndicator()),
                  ),
                )
              else if (feedState.errorMessage != null && posts.isEmpty)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.feedMargin,
                      vertical: AppSpacing.xl,
                    ),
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
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.feedMargin,
                      vertical: AppSpacing.xl,
                    ),
                    child: TrashlyCard(
                      backgroundColor: colors.cardSurface,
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
                  ),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.feedMargin,
                  ),
                  sliver: SliverList.separated(
                    itemCount: posts.length,
                    separatorBuilder: (_, _) =>
                        const SizedBox(height: AppSpacing.sm),
                    itemBuilder: (context, index) {
                      final post = posts[index];
                      final notifier = ref.read(feedProvider.notifier);

                      return switch (post.kind) {
                        FeedPostKind.standard => FeedPostCard(
                            post: post,
                            onTap: () => _openThread(context, post.id),
                            onUpvote: () => unawaited(
                              notifier.toggleVote(post.id, VoteDirection.up),
                            ),
                            onDownvote: () => unawaited(
                              notifier.toggleVote(post.id, VoteDirection.down),
                            ),
                            onToggleBookmark: () => unawaited(
                              notifier.toggleBookmark(post.id),
                            ),
                            onVotePoll: (optionId) => unawaited(
                              notifier.votePoll(post.id, optionId),
                            ),
                            onShare: () => _showShareFeedback(context, post),
                            onMoreOptions: () =>
                                _showPostOptions(context, ref, post),
                          ),
                        FeedPostKind.guessWho => FeedGuessWhoCard(
                            post: post,
                            onTap: () => _openConfession(
                              context,
                              post.targetConfessionId ?? post.id,
                            ),
                            onSubmitGuess: () => _openConfessions(
                              context,
                              ref,
                              confessionId: post.targetConfessionId ?? post.id,
                            ),
                            onUpvote: () => unawaited(
                              notifier.toggleVote(post.id, VoteDirection.up),
                            ),
                            onDownvote: () => unawaited(
                              notifier.toggleVote(post.id, VoteDirection.down),
                            ),
                            onToggleBookmark: () => unawaited(
                              notifier.toggleBookmark(post.id),
                            ),
                            onShare: () => _showShareFeedback(context, post),
                            onMoreOptions: () =>
                                _showPostOptions(context, ref, post),
                          ),
                        FeedPostKind.whisperAudio => FeedWhisperAudioCard(
                            post: post,
                            isPlaying: feedState.activeWhisperPostId == post.id,
                            onTap: () => _openThread(context, post.id),
                            onTogglePlay: () => unawaited(
                              notifier.toggleWhisperPlayback(post.id),
                            ),
                            onUpvote: () => unawaited(
                              notifier.toggleVote(post.id, VoteDirection.up),
                            ),
                            onDownvote: () => unawaited(
                              notifier.toggleVote(post.id, VoteDirection.down),
                            ),
                            onToggleBookmark: () => unawaited(
                              notifier.toggleBookmark(post.id),
                            ),
                            onShare: () => _showShareFeedback(context, post),
                            onMoreOptions: () =>
                                _showPostOptions(context, ref, post),
                          ),
                      };
                    },
                  ),
                ),

              SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    AppSpacing.feedMargin,
                    AppSpacing.lg,
                    AppSpacing.feedMargin,
                    bottomListPadding,
                  ),
                  child: Center(
                    child: feedState.isLoadingMore
                        ? const SizedBox.square(
                            dimension: 22,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : (feedState.hasMore
                            ? TrashlyButton(
                                label: 'Load more',
                                variant: TrashlyButtonVariant.subtle,
                                size: TrashlyButtonSize.compact,
                                onPressed: () => unawaited(
                                  ref.read(feedProvider.notifier).loadMore(),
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
      child: Stack(
        children: <Widget>[
          Positioned.fill(child: feedBody),
          AnimatedPositioned(
            duration: reduceMotion
                ? Duration.zero
                : const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            right: AppSpacing.feedMargin,
            bottom: fabBottom,
            child: composeFab,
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

class _ComposeEntryCard extends StatelessWidget {
  const _ComposeEntryCard({
    required this.initials,
    required this.onTapCompose,
    required this.onTapPhotos,
    required this.onTapPoll,
    required this.onTapAudio,
  });

  final String initials;
  final VoidCallback onTapCompose;
  final VoidCallback onTapPhotos;
  final VoidCallback onTapPoll;
  final VoidCallback onTapAudio;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textTheme = Theme.of(context).textTheme;

    return Material(
      color: colors.cardSurface,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadius.cardAll,
        side: BorderSide(
          color: isDark
              ? colors.border
              : AppColors.lightBorderCard.withValues(alpha: 0.8),
          width: 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTapCompose,
        borderRadius: AppRadius.cardAll,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
          child: Row(
            children: <Widget>[
              TrashlyAvatar(
                size: 40,
                initials: initials,
                backgroundColor: colors.surfacePill,
                borderColor:
                    isDark ? colors.border : AppColors.lightBorderCard,
              ),
              const SizedBox(width: 12),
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
                visualSize: 36,
                iconSize: 19,
                backgroundColor: colors.surfacePill,
                iconColor: colors.inkPrimary,
                onPressed: onTapPhotos,
              ),
              TrashlyIconButton(
                icon: Icons.poll_outlined,
                semanticLabel: 'Create poll',
                visualSize: 36,
                iconSize: 19,
                backgroundColor: colors.surfacePill,
                iconColor: colors.inkPrimary,
                onPressed: onTapPoll,
              ),
              TrashlyIconButton(
                icon: Icons.graphic_eq,
                semanticLabel: 'Record audio',
                visualSize: 36,
                iconSize: 19,
                backgroundColor: colors.surfacePill,
                iconColor: colors.inkPrimary,
                onPressed: onTapAudio,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
