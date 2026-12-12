import 'dart:async' show unawaited;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/trashly_icon_button.dart';
import '../../domain/models/feed_models.dart';

/// Bottom action rail matching Stitch `12_campus_feed_home` & `42_campus_feed_home_dark`:
/// Like pill, Comment pill, and Share icon with >= 48x48dp touch targets.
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
  });

  final int score;
  final VoteDirection userVote;
  final int commentCount;
  final VoidCallback onUpvote;
  final VoidCallback onDownvote;
  final VoidCallback onOpenComments;
  final VoidCallback onShare;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textTheme = Theme.of(context).textTheme;
    final isLiked = userVote == VoteDirection.up;

    final likeBg = isLiked
        ? (isDark ? AppColors.darkRose : AppColors.lightInkPrimary)
        : colors.surfacePill;
    final likeFg = isLiked ? Colors.white : colors.inkPrimary;

    final commentBg = isDark
        ? const Color(0xFF16171A)
        : AppColors.lightSurfaceContainerLow;

    final likePill = Semantics(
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
            onUpvote();
          },
          borderRadius: AppRadius.fullAll,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minWidth: AppSpacing.minTouchTarget,
              minHeight: AppSpacing.minTouchTarget,
            ),
            child: Center(
              widthFactor: 1.0,
              heightFactor: 1.0,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                curve: Curves.easeOut,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: likeBg,
                  borderRadius: AppRadius.fullAll,
                ),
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
                        size: 16,
                        color: likeFg,
                      ),
                    ),
                    const SizedBox(width: 6),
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
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                        ).copyWith(
                          color: likeFg,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );

    final commentPill = Semantics(
      button: true,
      label: 'Comments ($commentCount)',
      child: Material(
        color: Colors.transparent,
        elevation: 0,
        borderRadius: AppRadius.fullAll,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () {
            unawaited(HapticFeedback.selectionClick());
            onOpenComments();
          },
          borderRadius: AppRadius.fullAll,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minWidth: AppSpacing.minTouchTarget,
              minHeight: AppSpacing.minTouchTarget,
            ),
            child: Center(
              widthFactor: 1.0,
              heightFactor: 1.0,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: commentBg,
                  borderRadius: AppRadius.fullAll,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Icon(
                      Icons.chat_bubble_outline,
                      size: 16,
                      color: colors.inkMuted,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '$commentCount',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.tabular(
                        textTheme.labelMedium ??
                            const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                            ),
                      ).copyWith(color: colors.inkMuted),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );

    final shareButton = TrashlyIconButton(
      icon: Icons.ios_share,
      semanticLabel: 'Share post',
      iconSize: 18,
      visualSize: 36,
      iconColor: colors.inkMuted,
      onPressed: onShare,
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Divider(
          height: 1,
          thickness: 1,
          color: isDark ? colors.divider : AppColors.lightSurfaceContainer,
        ),
        const SizedBox(height: 6),
        Row(
          children: <Widget>[
            Expanded(
              child: Wrap(
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xxs,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: <Widget>[
                  likePill,
                  commentPill,
                ],
              ),
            ),
            shareButton,
          ],
        ),
      ],
    );
  }
}
