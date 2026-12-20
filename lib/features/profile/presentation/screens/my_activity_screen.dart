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
import '../../../../core/widgets/gender_required_notice.dart';
import '../../../../core/widgets/trashly_button.dart';
import '../../../../core/widgets/trashly_cached_image.dart';
import '../../../../core/widgets/trashly_icon_button.dart';
import '../../../confessions/presentation/screens/guesses_screen.dart';
import '../../../confessions/presentation/screens/new_confession_screen.dart';
import '../../../feed/presentation/screens/new_post_screen.dart';
import '../../../thread/presentation/screens/thread_detail_screen.dart';
import '../../domain/models/my_activity_models.dart';
import '../../domain/models/profile_models.dart';
import '../providers/my_activity_provider.dart';
import '../providers/profile_provider.dart';
import '../widgets/profile_header.dart';

/// My Posts & Confessions ("My Activity") screen supporting Light and AMOLED Dark modes.
class MyActivityScreen extends ConsumerStatefulWidget {
  const MyActivityScreen({
    super.key,
    this.initialFilter = ActivityFilter.all,
  });

  final ActivityFilter initialFilter;

  @override
  ConsumerState<MyActivityScreen> createState() => _MyActivityScreenState();
}

class _MyActivityScreenState extends ConsumerState<MyActivityScreen> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      if (!mounted) return;
      unawaited(
        ref.read(myActivityProvider.notifier).loadActivity(
              initialFilter: widget.initialFilter,
            ),
      );
    });
  }

  @override
  void didUpdateWidget(covariant MyActivityScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialFilter != widget.initialFilter) {
      Future.microtask(() {
        if (!mounted) return;
        ref.read(myActivityProvider.notifier).setFilter(widget.initialFilter);
      });
    }
  }

  void _navigateOrPush(String route, WidgetBuilder fallbackBuilder) {
    unawaited(HapticFeedback.selectionClick());
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      unawaited(router.push(route));
      return;
    }
    unawaited(Navigator.of(context).push(MaterialPageRoute(builder: fallbackBuilder)));
  }

  Future<void> _handleDeletePost(MyActivityItem item) async {
    unawaited(HapticFeedback.mediumImpact());
    final error = await ref.read(myActivityProvider.notifier).deletePost(item);
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(error ?? 'Post deleted'),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final accent = _activityAccent(context);
    final profile = ref.watch(profileProvider);
    final activity = ref.watch(myActivityProvider);

    final postsCount = activity.items.isNotEmpty || !activity.isLoading
        ? activity.postsCount
        : profile.postsCount;
    final confessionsCount = activity.items.isNotEmpty || !activity.isLoading
        ? activity.confessionsCount
        : profile.confessionsCount;
    final visibleItems = activity.visibleItems;

    return Scaffold(
      backgroundColor: colors.canvas,
      body: Column(
        children: <Widget>[
          const ProfileHeader(
            title: 'My Activity',
            backLabel: 'Profile',
            fallbackRoute: AppRoutes.profile,
          ),
          Expanded(
            child: RefreshIndicator(
              color: accent,
              onRefresh: () => ref.read(myActivityProvider.notifier).loadActivity(
                    force: true,
                  ),
              child: ListView(
                padding: EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  AppSpacing.md,
                  AppSpacing.md,
                  AppSpacing.xl + MediaQuery.paddingOf(context).bottom,
                ),
                children: <Widget>[
                  _IdentitySummaryCard(
                    profile: profile,
                    postsCount: postsCount,
                    confessionsCount: confessionsCount,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  _SegmentedFilterTabs(
                    activeFilter: activity.activeFilter,
                    allCount: postsCount + confessionsCount,
                    postsCount: postsCount,
                    confessionsCount: confessionsCount,
                    onSelected: (filter) {
                      unawaited(HapticFeedback.selectionClick());
                      ref.read(myActivityProvider.notifier).setFilter(filter);
                    },
                  ),
                  const SizedBox(height: AppSpacing.md),
                  if (activity.isLoading && activity.items.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: AppSpacing.xl),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (activity.errorMessage != null &&
                      activity.items.isEmpty)
                    _EmptyOrErrorCard(
                      icon: Icons.cloud_off_outlined,
                      title: 'Could not load activity',
                      subtitle: activity.errorMessage!,
                      actionLabel: 'Retry',
                      onAction: () => ref
                          .read(myActivityProvider.notifier)
                          .loadActivity(force: true),
                    )
                  else if (visibleItems.isEmpty)
                    _EmptyOrErrorCard(
                      icon: activity.activeFilter == ActivityFilter.confessions
                          ? Icons.visibility_off_outlined
                          : Icons.forum_outlined,
                      title: _emptyTitleFor(activity.activeFilter),
                      subtitle: _emptySubtitleFor(activity.activeFilter),
                    )
                  else
                    for (var i = 0; i < visibleItems.length; i++) ...<Widget>[
                      _ActivityCard(
                        key: ValueKey<String>('activity_${visibleItems[i].id}'),
                        item: visibleItems[i],
                        onDelete: visibleItems[i].isPost
                            ? () => _handleDeletePost(visibleItems[i])
                            : null,
                        onOpenTarget: () {
                          final item = visibleItems[i];
                          if (item.isConfession) {
                            final targetId =
                                item.targetConfessionId ?? item.id;
                            _navigateOrPush(
                              AppRoutes.confessionGuessesPath(targetId),
                              (_) => GuessesScreen(confessionId: targetId),
                            );
                          } else {
                            final targetId = item.targetThreadId ?? item.id;
                            _navigateOrPush(
                              AppRoutes.threadDetailPath(targetId),
                              (_) => ThreadDetailScreen(threadId: targetId),
                            );
                          }
                        },
                      ),
                      if (i < visibleItems.length - 1)
                        const SizedBox(height: AppSpacing.md),
                    ],
                  const SizedBox(height: AppSpacing.md),
                  if (ref.watch(sessionProvider.select((s) => s.isGenderMissing)))
                    const ReadOnlyGenderBanner(
                      message:
                          'View-only mode · Account gender required to post or confess',
                    )
                  else
                    _QuickComposeActions(
                      onNewPost: () => _navigateOrPush(
                        AppRoutes.createPost,
                        (_) => const NewPostScreen(),
                      ),
                      onNewConfession: () => _navigateOrPush(
                        AppRoutes.confessionNew,
                        (_) => const NewConfessionScreen(),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _emptyTitleFor(ActivityFilter filter) {
    return switch (filter) {
      ActivityFilter.all => 'Nothing posted yet',
      ActivityFilter.posts => 'No posts yet',
      ActivityFilter.confessions => 'No confessions yet',
    };
  }

  String _emptySubtitleFor(ActivityFilter filter) {
    return switch (filter) {
      ActivityFilter.all =>
        'Share a campus post or drop an anonymous Guess Who confession below.',
      ActivityFilter.posts =>
        'Your campus feed posts will appear here with reply counts and quick delete.',
      ActivityFilter.confessions =>
        'Your anonymous Guess Who confessions and live guess counts appear here.',
    };
  }
}

Color _activityAccent(BuildContext context) {
  final colors = context.trashlyColors;
  return Theme.of(context).brightness == Brightness.dark
      ? colors.brandRed
      : colors.accentBlue;
}

Color _activityAccentSoft(BuildContext context) {
  final colors = context.trashlyColors;
  return Theme.of(context).brightness == Brightness.dark
      ? colors.accentRedTint
      : colors.accentBlueTint;
}

class _IdentitySummaryCard extends StatelessWidget {
  const _IdentitySummaryCard({
    required this.profile,
    required this.postsCount,
    required this.confessionsCount,
  });

  final UserProfileState profile;
  final int postsCount;
  final int confessionsCount;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final accent = _activityAccent(context);
    final accentSoft = _activityAccentSoft(context);
    final textTheme = Theme.of(context).textTheme;
    final batchLabel = _extractBatchTag(profile.campusTag);
    final displayHandle = profile.formattedHandle.isEmpty
        ? '@anonymous'
        : profile.formattedHandle;

    return Container(
      decoration: BoxDecoration(
        color: colors.cardSurface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: colors.border, width: 1),
      ),
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Row(
        children: <Widget>[
          Container(
            width: 48,
            height: 48,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: colors.surfaceRecessed,
              shape: BoxShape.circle,
              border: Border.all(color: colors.border, width: 1),
            ),
            child: Text(
              profile.avatarEmoji,
              style: const TextStyle(fontSize: 24),
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Flexible(
                      child: Text(
                        displayHandle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.titleMedium?.copyWith(
                          color: colors.inkPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.xs,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: accentSoft,
                        borderRadius: AppRadius.fullAll,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Icon(
                            Icons.verified,
                            size: 12,
                            color: accent,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            batchLabel,
                            style: textTheme.labelSmall?.copyWith(
                              color: accent,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  '$postsCount Posts · $confessionsCount Confessions · Real name hidden',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodySmall?.copyWith(
                    color: colors.inkSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _extractBatchTag(String campusTag) {
    final match = RegExp(r"'\d{2}").firstMatch(campusTag);
    return match?.group(0) ?? "'26";
  }
}

class _SegmentedFilterTabs extends StatelessWidget {
  const _SegmentedFilterTabs({
    required this.activeFilter,
    required this.allCount,
    required this.postsCount,
    required this.confessionsCount,
    required this.onSelected,
  });

  final ActivityFilter activeFilter;
  final int allCount;
  final int postsCount;
  final int confessionsCount;
  final ValueChanged<ActivityFilter> onSelected;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final textTheme = Theme.of(context).textTheme;

    final entries = <(ActivityFilter, int)>[
      (ActivityFilter.all, allCount),
      (ActivityFilter.posts, postsCount),
      (ActivityFilter.confessions, confessionsCount),
    ];

    return Container(
      decoration: BoxDecoration(
        color: colors.cardSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.border, width: 1),
      ),
      padding: const EdgeInsets.all(4),
      child: Row(
        children: <Widget>[
          for (var i = 0; i < entries.length; i++) ...<Widget>[
            Expanded(
              child: Semantics(
                button: true,
                selected: activeFilter == entries[i].$1,
                label: '${entries[i].$1.label} (${entries[i].$2})',
                child: Material(
                  color: activeFilter == entries[i].$1
                      ? colors.inkPrimary
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                  child: InkWell(
                    key: ValueKey<String>(
                      'activity_tab_${entries[i].$1.name}',
                    ),
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => onSelected(entries[i].$1),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        minHeight: AppSpacing.minTouchTarget,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: <Widget>[
                              Text(
                                entries[i].$1.label,
                                style: textTheme.labelMedium?.copyWith(
                                  color: activeFilter == entries[i].$1
                                      ? colors.cardSurface
                                      : colors.inkSecondary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(width: 4),
                              Text(
                                '${entries[i].$2}',
                                style: textTheme.labelMedium?.copyWith(
                                  color: activeFilter == entries[i].$1
                                      ? colors.cardSurface.withValues(alpha: 0.78)
                                      : colors.inkSecondary.withValues(alpha: 0.78),
                                  fontWeight: FontWeight.w600,
                                  fontFeatures: const <FontFeature>[
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            if (i < entries.length - 1) const SizedBox(width: 4),
          ],
        ],
      ),
    );
  }
}

class _ActivityCard extends StatelessWidget {
  const _ActivityCard({
    super.key,
    required this.item,
    required this.onOpenTarget,
    this.onDelete,
  });

  final MyActivityItem item;
  final VoidCallback onOpenTarget;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final accent = _activityAccent(context);
    final accentSoft = _activityAccentSoft(context);
    final textTheme = Theme.of(context).textTheme;
    final isConfession = item.isConfession;
    final borderColor =
        isConfession ? accent.withValues(alpha: 0.35) : colors.border;

    return Container(
      decoration: BoxDecoration(
        color: colors.cardSurface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: borderColor, width: 1),
      ),
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Wrap(
                  spacing: AppSpacing.xs,
                  runSpacing: AppSpacing.xxs,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: <Widget>[
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.xs,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: isConfession
                            ? accentSoft
                            : colors.surfaceRecessed,
                        borderRadius: AppRadius.fullAll,
                        border: isConfession
                            ? null
                            : Border.all(color: colors.border, width: 1),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Icon(
                            isConfession
                                ? Icons.visibility_off
                                : Icons.forum_outlined,
                            size: 13,
                            color: isConfession
                                ? accent
                                : colors.inkPrimary,
                          ),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              item.categoryLabel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: textTheme.labelSmall?.copyWith(
                                color: isConfession
                                    ? accent
                                    : colors.inkPrimary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      item.timeAgo,
                      style: textTheme.labelSmall?.copyWith(
                        color: colors.inkSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              if (onDelete != null)
                TrashlyIconButton(
                  key: ValueKey<String>('delete_activity_${item.id}'),
                  icon: Icons.delete_outline,
                  semanticLabel: 'Delete post',
                  iconColor: colors.inkSecondary,
                  visualSize: 34,
                  iconSize: 18,
                  onPressed: onDelete,
                ),
            ],
          ),
          if (item.title.isNotEmpty) ...<Widget>[
            SizedBox(height: onDelete != null ? AppSpacing.xxs : AppSpacing.sm),
            Text(
              item.title,
              style: textTheme.titleMedium?.copyWith(
                color: colors.inkPrimary,
                height: 1.3,
              ),
            ),
          ],
          if (item.body.isNotEmpty) ...<Widget>[
            SizedBox(
              height: item.title.isNotEmpty
                  ? AppSpacing.xs
                  : (onDelete != null ? AppSpacing.xxs : AppSpacing.sm),
            ),
            Text(
              isConfession ? '“${item.body}”' : item.body,
              style: (isConfession
                      ? textTheme.bodyLarge?.copyWith(
                          color: colors.inkPrimary,
                          fontWeight: FontWeight.w500,
                        )
                      : textTheme.bodyMedium?.copyWith(
                          color: colors.inkSecondary,
                        ))
                  ?.copyWith(height: 1.45),
            ),
          ],
          if (item.imageUrl != null) ...<Widget>[
            const SizedBox(height: AppSpacing.sm),
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Container(
                height: 176,
                width: double.infinity,
                decoration: BoxDecoration(
                  color: colors.surfaceRecessed,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: colors.border, width: 1),
                ),
                child: TrashlyCachedImage(
                  url: item.imageUrl!,
                  fit: BoxFit.cover,
                  cacheWidth: 800,
                  errorBuilder: (_, _, _) => Center(
                    child: Icon(
                      Icons.image_outlined,
                      size: 28,
                      color: colors.inkSecondary,
                    ),
                  ),
                ),
              ),
            ),
          ],
          if (item.clues.isNotEmpty) ...<Widget>[
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xxs,
              children: item.clues
                  .map(
                    (clue) => Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.xs,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: colors.surfaceRecessed,
                        borderRadius: AppRadius.fullAll,
                        border: Border.all(color: colors.border, width: 1),
                      ),
                      child: Text(
                        clue,
                        style: textTheme.labelSmall?.copyWith(
                          color: colors.inkSecondary,
                        ),
                      ),
                    ),
                  )
                  .toList(growable: false),
            ),
          ],
          const SizedBox(height: AppSpacing.sm),
          Divider(height: 1, thickness: 1, color: colors.border),
          const SizedBox(height: AppSpacing.xxs),
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.xxs,
              children: <Widget>[
                if (isConfession)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Icon(
                        Icons.psychology,
                        size: 16,
                        color: accent,
                      ),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          '${item.guessesCount} guesses · ${item.statusLabel}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.labelSmall?.copyWith(
                            color: item.statusLabel
                                    .toLowerCase()
                                    .contains('close')
                                ? colors.accentGreen
                                : colors.inkSecondary,
                            fontWeight: FontWeight.w500,
                            fontFeatures: const <FontFeature>[
                              FontFeature.tabularFigures(),
                            ],
                          ),
                        ),
                      ),
                    ],
                  )
                else
                  Wrap(
                    spacing: AppSpacing.md,
                    runSpacing: 4,
                    children: <Widget>[
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Icon(
                            Icons.arrow_upward,
                            size: 16,
                            color: accent,
                          ),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              '${item.score}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: textTheme.labelSmall?.copyWith(
                                color: colors.inkPrimary,
                                fontFeatures: const <FontFeature>[
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Icon(
                            Icons.chat_bubble_outline,
                            size: 16,
                            color: colors.inkSecondary,
                          ),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              '${item.repliesCount} replies',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: textTheme.labelSmall?.copyWith(
                                color: colors.inkSecondary,
                                fontFeatures: const <FontFeature>[
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                Semantics(
                  button: true,
                  label: isConfession ? 'View guesses' : 'View thread',
                  child: InkWell(
                    onTap: onOpenTarget,
                    borderRadius: AppRadius.fullAll,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        minWidth: AppSpacing.minTouchTarget,
                        minHeight: AppSpacing.minTouchTarget,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.xs,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Flexible(
                              child: Text(
                                isConfession ? 'View guesses' : 'View thread',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: textTheme.labelSmall?.copyWith(
                                  color: accent,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            const SizedBox(width: 2),
                            Icon(
                              Icons.chevron_right,
                              size: 16,
                              color: accent,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickComposeActions extends StatelessWidget {
  const _QuickComposeActions({
    required this.onNewPost,
    required this.onNewConfession,
  });

  final VoidCallback onNewPost;
  final VoidCallback onNewConfession;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final accent = _activityAccent(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textTheme = Theme.of(context).textTheme;
    final confessionFg = isDark ? colors.canvas : colors.cardSurface;

    return Row(
      children: <Widget>[
        Expanded(
          child: Semantics(
            button: true,
            label: 'New post',
            child: Material(
              color: colors.cardSurface,
              borderRadius: BorderRadius.circular(16),
              child: InkWell(
                onTap: onNewPost,
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  constraints: const BoxConstraints(
                    minHeight: AppSpacing.minTouchTarget,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: colors.border, width: 1),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                    vertical: 12,
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: <Widget>[
                        Icon(
                          Icons.add_circle_outline,
                          size: 18,
                          color: colors.inkPrimary,
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        Text(
                          'New post',
                          style: textTheme.labelLarge?.copyWith(
                            color: colors.inkPrimary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Semantics(
            button: true,
            label: 'New confession',
            child: Material(
              color: accent,
              borderRadius: BorderRadius.circular(16),
              child: InkWell(
                onTap: onNewConfession,
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  constraints: const BoxConstraints(
                    minHeight: AppSpacing.minTouchTarget,
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                    vertical: 12,
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: <Widget>[
                        Icon(
                          Icons.visibility_off,
                          size: 18,
                          color: confessionFg,
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        Text(
                          'New confession',
                          style: textTheme.labelLarge?.copyWith(
                            color: confessionFg,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _EmptyOrErrorCard extends StatelessWidget {
  const _EmptyOrErrorCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final textTheme = Theme.of(context).textTheme;

    return Container(
      decoration: BoxDecoration(
        color: colors.cardSurface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: colors.border, width: 1),
      ),
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: Column(
        children: <Widget>[
          Icon(icon, size: 32, color: colors.inkSecondary),
          const SizedBox(height: AppSpacing.sm),
          Text(
            title,
            textAlign: TextAlign.center,
            style: textTheme.titleMedium?.copyWith(color: colors.inkPrimary),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: textTheme.bodySmall?.copyWith(color: colors.inkSecondary),
          ),
          if (actionLabel != null && onAction != null) ...<Widget>[
            const SizedBox(height: AppSpacing.md),
            TrashlyButton(
              label: actionLabel!,
              onPressed: onAction,
            ),
          ],
        ],
      ),
    );
  }
}
