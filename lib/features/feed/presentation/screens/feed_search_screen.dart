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
import '../../../../core/widgets/trashly_button.dart';
import '../../../../core/widgets/trashly_card.dart';
import '../../../../core/widgets/trashly_icon_button.dart';
import '../../../../core/widgets/trashly_skeleton.dart';
import '../../../../core/widgets/trashly_text_field.dart';
import '../../../confessions/presentation/providers/confession_provider.dart';
import '../../../confessions/presentation/screens/guesses_screen.dart';
import '../../domain/models/feed_models.dart';
import '../providers/feed_provider.dart';
import '../widgets/all_tags_sheet.dart';
import '../widgets/feed_guess_who_card.dart';
import '../widgets/feed_post_card.dart';
import '../widgets/feed_whisper_audio_card.dart';
import '../widgets/search_channels_card.dart';
import '../widgets/search_recent_chips.dart';
import '../widgets/search_trending_carousel.dart';
import '../widgets/search_visual_whispers_carousel.dart';

/// Dedicated feed search, recent searches, trending, and campus discovery screen.
class FeedSearchScreen extends ConsumerStatefulWidget {
  const FeedSearchScreen({super.key});

  @override
  ConsumerState<FeedSearchScreen> createState() => _FeedSearchScreenState();
}

class _FeedSearchScreenState extends ConsumerState<FeedSearchScreen> {
  late final TextEditingController _searchController;

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController(
      text: ref.read(feedSearchProvider).query,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(ref.read(feedSearchProvider.notifier).ensureDiscoveryLoaded());
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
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

  void _clearQuery() {
    _searchController.clear();
    ref.read(feedSearchProvider.notifier).setQuery('');
  }

  void _openThread(String id) {
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      unawaited(router.push(AppRoutes.threadDetailPath(id)));
    }
  }

  void _openConfession(String confessionId) {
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

  void _openConfessionsTab(String confessionId) {
    ref.read(confessionsProvider.notifier).openGuessDrawer(confessionId);
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      router.go(AppRoutes.confessions);
    }
  }

  void _handleChannelTap(CampusChannel channel) {
    if (channel.targetFilter != null) {
      ref.read(feedProvider.notifier).setFilter(channel.targetFilter!);
      final router = GoRouter.maybeOf(context);
      if (router != null) {
        router.go(AppRoutes.feed);
      } else {
        _handleBack();
      }
      return;
    }

    if (channel.targetRoute != null) {
      final router = GoRouter.maybeOf(context);
      if (router != null) {
        router.go(channel.targetRoute!);
      } else {
        ref
            .read(feedSearchProvider.notifier)
            .selectRecentOrTrending(channel.title);
      }
    }
  }

  void _showAllTagsSheet(List<String> tags) {
    unawaited(
      showModalBottomSheet<void>(
        context: context,
        useRootNavigator: true,
        isScrollControlled: true,
        useSafeArea: true,
        builder: (_) {
          return AllTagsSheet(
            tags: tags,
            onSelectTag: (tag) {
              ref.read(feedSearchProvider.notifier).selectRecentOrTrending(tag);
            },
          );
        },
      ),
    );
  }

  void _showSearchOptions() {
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
                  Text('Search Options', style: textTheme.headlineSmall),
                  const SizedBox(height: AppSpacing.sm),
                  ListTile(
                    leading: const Icon(Icons.clear_all),
                    title: const Text('Reset Search Query'),
                    onTap: () {
                      _clearQuery();
                      Navigator.of(sheetContext).pop();
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.delete_sweep_outlined),
                    title: const Text('Clear Recent Searches'),
                    onTap: () {
                      Navigator.of(sheetContext).pop();
                      unawaited(
                        ref
                            .read(feedSearchProvider.notifier)
                            .clearAllRecentSearches(),
                      );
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

  void _showShareFeedback(FeedPost post) {
    final shareUrl =
        'https://trashly.app${AppRoutes.threadDetailPath(post.id)}';
    unawaited(Clipboard.setData(ClipboardData(text: shareUrl)));
    showStitchToast(
      context,
      'Post link copied to clipboard',
      icon: Icons.link,
    );
  }

  void _showPostOptions(FeedPost post) {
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
                  Text('Post Options', style: textTheme.headlineSmall),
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
                      _showShareFeedback(post);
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
                      unawaited(() async {
                        final err = await ref
                            .read(feedProvider.notifier)
                            .reportPost(post.id, reason: 'other');
                        if (!mounted) return;
                        showStitchToast(
                          context,
                          err ?? 'Report submitted for campus review',
                          icon: Icons.flag_outlined,
                        );
                      }());
                    },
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
    final textTheme = Theme.of(context).textTheme;
    final searchState = ref.watch(feedSearchProvider);
    final results = ref.watch(searchResultsProvider);

    ref.listen<String>(
      feedSearchProvider.select((s) => s.query),
      (_, nextQuery) {
        if (_searchController.text != nextQuery) {
          _searchController.value = TextEditingValue(
            text: nextQuery,
            selection: TextSelection.collapsed(offset: nextQuery.length),
          );
        }
      },
    );

    final hasQuery = searchState.query.trim().isNotEmpty;

    return Scaffold(
      resizeToAvoidBottomInset: true,
      backgroundColor: colors.canvas,
      body: SafeArea(
        child: Column(
          children: <Widget>[
            // Stitch Header
            Container(
              height: 56,
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.sm,
              ),
              decoration: BoxDecoration(
                color: colors.canvas.withValues(alpha: 0.92),
                border: Border(
                  bottom: BorderSide(color: colors.border, width: 1),
                ),
              ),
              child: Row(
                children: <Widget>[
                  TrashlyIconButton(
                    icon: Icons.arrow_back,
                    semanticLabel: 'Back',
                    iconColor: colors.inkPrimary,
                    onPressed: _handleBack,
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: Text(
                      'Search Campus',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.titleMedium?.copyWith(
                        color: colors.inkPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  TrashlyIconButton(
                    icon: Icons.more_horiz,
                    semanticLabel: 'Search options',
                    backgroundColor: colors.surfacePill,
                    iconColor: colors.inkPrimary,
                    visualSize: 36,
                    iconSize: 18,
                    onPressed: _showSearchOptions,
                  ),
                ],
              ),
            ),

            // Stitch Search Bar
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.screenMargin,
                AppSpacing.md,
                AppSpacing.screenMargin,
                AppSpacing.sm,
              ),
              child: TrashlyTextField(
                controller: _searchController,
                hintText: 'Search threads, polls, topics…',
                prefixIcon: Icon(Icons.search, color: colors.inkMuted),
                showClearButton: true,
                textInputAction: TextInputAction.search,
                onChanged: (value) =>
                    ref.read(feedSearchProvider.notifier).setQuery(value),
                onSubmitted: (value) => unawaited(
                  ref
                      .read(feedSearchProvider.notifier)
                      .selectRecentOrTrending(value),
                ),
              ),
            ),

            Expanded(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 180),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeInCubic,
                child: hasQuery
                    ? _SearchResultsView(
                        key: const ValueKey<String>('search_results'),
                        query: searchState.query.trim(),
                        results: results,
                        isLoading: searchState.isLoading,
                        isLoadingMore: searchState.isLoadingMore,
                        hasMore: searchState.hasMore,
                        errorMessage: searchState.errorMessage,
                        onClearSearch: _clearQuery,
                        onLoadMore: () => unawaited(
                          ref
                              .read(feedSearchProvider.notifier)
                              .loadMoreResults(),
                        ),
                        onOpenThread: _openThread,
                        onOpenConfession: _openConfession,
                        onOpenConfessionsTab: _openConfessionsTab,
                        onShare: _showShareFeedback,
                        onMoreOptions: _showPostOptions,
                      )
                    : SingleChildScrollView(
                        key: const ValueKey<String>('search_discovery'),
                      padding: const EdgeInsets.only(
                        top: AppSpacing.xs,
                        bottom: AppSpacing.xl,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          if (searchState.recentSearches.isNotEmpty) ...<Widget>[
                            SearchRecentChips(
                              recentSearches: searchState.recentSearches,
                              onSelectTerm: (term) => unawaited(
                                ref
                                    .read(feedSearchProvider.notifier)
                                    .selectRecentOrTrending(term),
                              ),
                              onRemoveTerm: (term) => unawaited(
                                ref
                                    .read(feedSearchProvider.notifier)
                                    .removeRecentSearch(term),
                              ),
                              onClearAll: () => unawaited(
                                ref
                                    .read(feedSearchProvider.notifier)
                                    .clearAllRecentSearches(),
                              ),
                            ),
                            const SizedBox(height: AppSpacing.lg),
                          ],
                          SearchTrendingCarousel(
                            topics: searchState.trendingTopics,
                            onSelectTopic: (topic) => unawaited(
                              ref
                                  .read(feedSearchProvider.notifier)
                                  .selectRecentOrTrending(topic.hashtag),
                            ),
                          ),
                          const SizedBox(height: AppSpacing.lg),
                          SearchVisualWhispersCarousel(
                            items: searchState.visualWhispers,
                            onTapItem: (item) =>
                                _openThread(item.targetThreadId),
                          ),
                          const SizedBox(height: AppSpacing.lg),
                          SearchChannelsCard(
                            channels: searchState.channels,
                            onTapChannel: _handleChannelTap,
                            onViewAllTags: () =>
                                _showAllTagsSheet(searchState.allTags),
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
}

class _SearchResultsView extends ConsumerWidget {
  const _SearchResultsView({
    super.key,
    required this.query,
    required this.results,
    required this.isLoading,
    required this.isLoadingMore,
    required this.hasMore,
    this.errorMessage,
    required this.onClearSearch,
    required this.onLoadMore,
    required this.onOpenThread,
    required this.onOpenConfession,
    required this.onOpenConfessionsTab,
    required this.onShare,
    required this.onMoreOptions,
  });

  final String query;
  final List<FeedPost> results;
  final bool isLoading;
  final bool isLoadingMore;
  final bool hasMore;
  final String? errorMessage;
  final VoidCallback onClearSearch;
  final VoidCallback onLoadMore;
  final ValueChanged<String> onOpenThread;
  final ValueChanged<String> onOpenConfession;
  final ValueChanged<String> onOpenConfessionsTab;
  final ValueChanged<FeedPost> onShare;
  final ValueChanged<FeedPost> onMoreOptions;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.trashlyColors;
    final textTheme = Theme.of(context).textTheme;

    if (isLoading && results.isEmpty) {
      return const SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.screenMargin,
          AppSpacing.xs,
          AppSpacing.screenMargin,
          AppSpacing.xl,
        ),
        child: TrashlyFeedSkeleton(compact: true),
      );
    }

    if (results.isEmpty) {
      return SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.screenMargin),
        child: TrashlyCard(
          borderRadius: AppRadius.card,
          backgroundColor: colors.cardSurface,
          child: Column(
            children: <Widget>[
              Icon(Icons.search_off, size: 32, color: colors.inkMuted),
              const SizedBox(height: AppSpacing.sm),
              Text(
                errorMessage ?? 'No threads match "$query"',
                textAlign: TextAlign.center,
                style: textTheme.titleMedium,
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Try another keyword, handle, or campus hashtag.',
                textAlign: TextAlign.center,
                style: textTheme.bodySmall?.copyWith(color: colors.inkMuted),
              ),
              const SizedBox(height: AppSpacing.md),
              TrashlyButton(
                label: 'Clear Search',
                variant: TrashlyButtonVariant.subtle,
                size: TrashlyButtonSize.compact,
                onPressed: onClearSearch,
              ),
            ],
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screenMargin,
        AppSpacing.xs,
        AppSpacing.screenMargin,
        AppSpacing.xl,
      ),
      itemCount: results.length + 1 + (hasMore || isLoadingMore ? 1 : 0),
      separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
      itemBuilder: (context, index) {
        if (index == 0) {
          return Text(
            '${results.length} matching thread${results.length == 1 ? '' : 's'}',
            style: textTheme.labelMedium?.copyWith(color: colors.inkMuted),
          );
        }
        if (index == results.length + 1) {
          return Center(
            child: isLoadingMore
                ? const CircularProgressIndicator(strokeWidth: 2)
                : TrashlyButton(
                    label: 'Load more',
                    variant: TrashlyButtonVariant.subtle,
                    size: TrashlyButtonSize.compact,
                    onPressed: onLoadMore,
                  ),
          );
        }
        final post = results[index - 1];
        final notifier = ref.read(feedProvider.notifier);
        final currentUserHandle = ref.watch(
          sessionProvider.select((s) => s.formattedHandle),
        );
        final currentUserEmoji = ref.watch(
          sessionProvider.select((s) => s.user.avatarEmoji),
        );
        final resolvedEmoji = post.resolvedAuthorEmoji(
          currentUserHandle: currentUserHandle,
          currentUserAvatarEmoji: currentUserEmoji,
        );
        final activeWhisperPostId = ref.watch(
          feedProvider.select((s) => s.activeWhisperPostId),
        );
        final activeWhisperProgress = ref.watch(
          feedProvider.select((s) => s.activeWhisperProgress),
        );
        return switch (post.kind) {
          FeedPostKind.standard => FeedPostCard(
              post: post,
              authorAvatarEmojiOverride: resolvedEmoji,
              onTap: () => onOpenThread(post.id),
              onUpvote: () =>
                  unawaited(notifier.toggleVote(post.id, VoteDirection.up)),
              onDownvote: () =>
                  unawaited(notifier.toggleVote(post.id, VoteDirection.down)),
              onToggleBookmark: () =>
                  unawaited(notifier.toggleBookmark(post.id)),
              onVotePoll: (optionId) =>
                  unawaited(notifier.votePoll(post.id, optionId)),
              onShare: () => onShare(post),
              onMoreOptions: () => onMoreOptions(post),
            ),
          FeedPostKind.guessWho => FeedGuessWhoCard(
              post: post,
              authorAvatarEmojiOverride: resolvedEmoji,
              onTap: () => onOpenConfession(
                post.targetConfessionId ?? post.id,
              ),
              onSubmitGuess: () => onOpenConfessionsTab(
                post.targetConfessionId ?? post.id,
              ),
              onUpvote: () =>
                  unawaited(notifier.toggleVote(post.id, VoteDirection.up)),
              onDownvote: () =>
                  unawaited(notifier.toggleVote(post.id, VoteDirection.down)),
              onToggleBookmark: () =>
                  unawaited(notifier.toggleBookmark(post.id)),
              onShare: () => onShare(post),
              onMoreOptions: () => onMoreOptions(post),
            ),
          FeedPostKind.whisperAudio => FeedWhisperAudioCard(
              post: post,
              authorAvatarEmojiOverride: resolvedEmoji,
              isPlaying: activeWhisperPostId == post.id,
              progress:
                  activeWhisperPostId == post.id ? activeWhisperProgress : 0.0,
              onTap: () => onOpenThread(post.id),
              onTogglePlay: () => unawaited(() async {
                final err = await notifier.toggleWhisperPlayback(post.id);
                if (err != null && context.mounted) {
                  showStitchToast(context, err, icon: Icons.error_outline);
                }
              }()),
              onUpvote: () =>
                  unawaited(notifier.toggleVote(post.id, VoteDirection.up)),
              onDownvote: () =>
                  unawaited(notifier.toggleVote(post.id, VoteDirection.down)),
              onToggleBookmark: () =>
                  unawaited(notifier.toggleBookmark(post.id)),
              onShare: () => onShare(post),
              onMoreOptions: () => onMoreOptions(post),
            ),
        };
      },
    );
  }
}
