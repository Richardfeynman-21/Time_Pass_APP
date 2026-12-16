import 'dart:async' show unawaited;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/trashly_icon_button.dart';
import '../../domain/models/feed_models.dart';

/// X-style lightweight horizontal engagement rail (Reply, Like, Bookmark, Share)
/// with >= 48x48dp touch targets and tabular animated counters.
class FeedVoteBar extends StatelessWidget {
  const FeedVoteBar({
    super.key,
    required this.score,
    required this.userVote,
    required this.commentCount,
    required this.onUpvote,
    required this.onDownvote,
    required this.onOpenComments,
    required this.onShare,
    this.isBookmarked = false,
    this.onToggleBookmark,
  });

  final int score;
  final VoteDirection userVote;
  final int commentCount;
  final VoidCallback onUpvote;
  final VoidCallback onDownvote;
  final VoidCallback onOpenComments;
  final VoidCallback onShare;
  final bool isBookmarked;
  final VoidCallback? onToggleBookmark;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textTheme = Theme.of(context).textTheme;
    final isLiked = userVote == VoteDirection.up;
    final likeColor = isLiked
        ? (isDark ? AppColors.darkRose : AppColors.lightRose)
        : colors.inkMuted;
    final bookmarkColor = isBookmarked
        ? (isDark ? AppColors.darkRose : colors.accentBlue)
        : colors.inkMuted;

    return SizedBox(
      width: double.infinity,
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 2,
        runSpacing: 2,
        children: <Widget>[
          _XMetricAction(
            icon: Icons.chat_bubble_outline,
            countLabel: '$commentCount',
            color: colors.inkMuted,
            semanticLabel: 'Comments ($commentCount)',
            onTap: onOpenComments,
            textTheme: textTheme,
          ),
          _XLikeAction(
            score: score,
            isLiked: isLiked,
            color: likeColor,
            onTap: onUpvote,
            textTheme: textTheme,
          ),
          if (onToggleBookmark != null)
            TrashlyIconButton(
              icon: isBookmarked ? Icons.bookmark : Icons.bookmark_border,
              semanticLabel: isBookmarked ? 'Remove bookmark' : 'Bookmark post',
              iconSize: 18,
              visualSize: 36,
              iconColor: bookmarkColor,
              onPressed: onToggleBookmark,
            ),
          TrashlyIconButton(
            icon: Icons.share_outlined,
            semanticLabel: 'Share post',
            iconSize: 18,
            visualSize: 36,
            iconColor: colors.inkMuted,
            onPressed: onShare,
          ),
        ],
      ),
    );
  }
}

class _XMetricAction extends StatelessWidget {
  const _XMetricAction({
    required this.icon,
    required this.countLabel,
    required this.color,
    required this.semanticLabel,
    required this.onTap,
    required this.textTheme,
  });

  final IconData icon;
  final String countLabel;
  final Color color;
  final String semanticLabel;
  final VoidCallback onTap;
  final TextTheme textTheme;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: semanticLabel,
      child: Material(
        color: Colors.transparent,
        elevation: 0,
        borderRadius: AppRadius.fullAll,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () {
            unawaited(HapticFeedback.selectionClick());
            onTap();
          },
          borderRadius: AppRadius.fullAll,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minWidth: AppSpacing.minTouchTarget,
              minHeight: AppSpacing.minTouchTarget,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(icon, size: 17, color: color),
                  const SizedBox(width: 5),
                  Text(
                    countLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.tabular(
                      textTheme.labelMedium ??
                          const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w500,
                          ),
                    ).copyWith(color: color, fontWeight: FontWeight.w500),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _XLikeAction extends StatelessWidget {
  const _XLikeAction({
    required this.score,
    required this.isLiked,
    required this.color,
    required this.onTap,
    required this.textTheme,
  });

  final int score;
  final bool isLiked;
  final Color color;
  final VoidCallback onTap;
  final TextTheme textTheme;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: isLiked,
      label: 'Like post ($score)',
      child: Material(
        color: Colors.transparent,
        elevation: 0,
        borderRadius: AppRadius.fullAll,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () {
            unawaited(HapticFeedback.selectionClick());
            onTap();
          },
          borderRadius: AppRadius.fullAll,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minWidth: AppSpacing.minTouchTarget,
              minHeight: AppSpacing.minTouchTarget,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 220),
                    switchInCurve: Curves.easeOutBack,
                    switchOutCurve: Curves.easeIn,
                    transitionBuilder: (child, animation) {
                      return ScaleTransition(
                        scale: Tween<double>(begin: 0.72, end: 1.0)
                            .animate(animation),
                        child: FadeTransition(opacity: animation, child: child),
                      );
                    },
                    child: Icon(
                      isLiked ? Icons.favorite : Icons.favorite_border,
                      key: ValueKey<bool>(isLiked),
                      size: 17,
                      color: color,
                    ),
                  ),
                  const SizedBox(width: 5),
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 180),
                    switchInCurve: Curves.easeOutCubic,
                    switchOutCurve: Curves.easeInCubic,
                    transitionBuilder: (child, animation) {
                      return FadeTransition(
                        opacity: animation,
                        child: SlideTransition(
                          position: Tween<Offset>(
                            begin: const Offset(0, 0.25),
                            end: Offset.zero,
                          ).animate(animation),
                          child: child,
                        ),
                      );
                    },
                    child: Text(
                      '$score',
                      key: ValueKey<int>(score),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.tabular(
                        textTheme.labelMedium ??
                            const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                      ).copyWith(
                        color: color,
                        fontWeight: isLiked ? FontWeight.w600 : FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
