import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/trashly_avatar.dart';
import '../../../../core/widgets/trashly_badge.dart';
import '../../../../core/widgets/trashly_card.dart';
import '../../../../core/widgets/trashly_icon_button.dart';
import '../../domain/models/feed_models.dart';
import 'feed_vote_bar.dart';

/// Ephemeral auto-purge card styled in Stitch `rounded-[20px]` tokens.
class FeedAutoPurgeCard extends StatelessWidget {
  const FeedAutoPurgeCard({
    super.key,
    required this.post,
    required this.onTap,
    required this.onUpvote,
    required this.onDownvote,
    required this.onToggleBookmark,
    required this.onShare,
    required this.onMoreOptions,
  });

  final FeedPost post;
  final VoidCallback onTap;
  final VoidCallback onUpvote;
  final VoidCallback onDownvote;
  final VoidCallback onToggleBookmark;
  final VoidCallback onShare;
  final VoidCallback onMoreOptions;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textTheme = Theme.of(context).textTheme;
    final expiresLabel = post.expiresInLabel ?? '2h 14m';

    return TrashlyCard(
      onTap: onTap,
      borderRadius: AppRadius.card,
      backgroundColor: colors.cardSurface,
      borderColor: isDark ? colors.border : AppColors.lightBorderCard,
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.xs,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              TrashlyAvatar(
                size: 36,
                initials: _initialsFromHandle(post.authorHandle),
                backgroundColor: colors.surfacePill,
                borderColor: colors.border,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: <Widget>[
                    Text(
                      post.authorHandle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: (textTheme.titleSmall ??
                              const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ))
                          .copyWith(color: colors.inkPrimary),
                    ),
                    Text(
                      '· ${post.timeAgo}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodySmall?.copyWith(
                        color: colors.inkMuted,
                      ),
                    ),
                    const TrashlyBadge(
                      label: 'Auto-Purge 00:00',
                      icon: Icons.timer_outlined,
                      tone: TrashlyBadgeTone.purge,
                    ),
                  ],
                ),
              ),
              TrashlyIconButton(
                icon: Icons.more_horiz,
                semanticLabel: 'Post actions',
                iconSize: 18,
                visualSize: 36,
                iconColor: colors.inkMuted,
                onPressed: onMoreOptions,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            post.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: textTheme.titleMedium?.copyWith(
              color: colors.inkPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            post.body,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: textTheme.bodySmall?.copyWith(
              color: colors.inkMuted,
              fontSize: 13.5,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Expires in $expiresLabel',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.tabular(
              textTheme.labelSmall ?? const TextStyle(fontSize: 11),
            ).copyWith(color: colors.accentRed),
          ),
          const SizedBox(height: 10),
          FeedVoteBar(
            score: post.score,
            userVote: post.userVote,
            commentCount: post.commentCount,
            onUpvote: onUpvote,
            onDownvote: onDownvote,
            onOpenComments: onTap,
            onShare: onShare,
          ),
        ],
      ),
    );
  }

  String _initialsFromHandle(String handle) {
    final cleaned = handle.replaceAll('@', '').trim();
    if (cleaned.isEmpty) return 'AP';
    return String.fromCharCodes(cleaned.runes.take(2)).toUpperCase();
  }
}
