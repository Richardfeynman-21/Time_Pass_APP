import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/trashly_avatar.dart';
import '../../../../core/widgets/trashly_card.dart';
import '../../../../core/widgets/trashly_icon_button.dart';
import '../../domain/models/feed_models.dart';
import 'feed_poll_section.dart';
import 'feed_vote_bar.dart';

/// Standard / photo campus post card matching Stitch `12` & `42`.
class FeedPostCard extends StatelessWidget {
  const FeedPostCard({
    super.key,
    required this.post,
    required this.onTap,
    required this.onUpvote,
    required this.onDownvote,
    required this.onToggleBookmark,
    required this.onShare,
    required this.onMoreOptions,
    this.onVotePoll,
  });

  final FeedPost post;
  final VoidCallback onTap;
  final VoidCallback onUpvote;
  final VoidCallback onDownvote;
  final VoidCallback onToggleBookmark;
  final VoidCallback onShare;
  final VoidCallback onMoreOptions;
  final ValueChanged<String>? onVotePoll;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textTheme = Theme.of(context).textTheme;
    final initials = _initialsFromHandle(post.authorHandle);
    final hasImage =
        post.imageUrl != null && post.imageUrl!.trim().isNotEmpty;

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
                initials: initials,
                backgroundColor: colors.surfacePill,
                borderColor: colors.border,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Row(
                  children: <Widget>[
                    Flexible(
                      child: Text(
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
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '· ${post.timeAgo}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodySmall?.copyWith(
                        color: colors.inkMuted,
                      ),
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
          if (post.title.trim().isNotEmpty) ...<Widget>[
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
          ],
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
          if (hasImage) ...<Widget>[
            const SizedBox(height: 12),
            _FeedMediaPreview(
              imageUrl: post.imageUrl!,
              locationLabel: post.locationLabel,
            ),
          ],
          if (post.poll != null) ...<Widget>[
            const SizedBox(height: 12),
            FeedPollSection(
              poll: post.poll!,
              onVoteOption: onVotePoll,
            ),
          ],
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
    if (cleaned.isEmpty) return 'UN';
    final parts = cleaned.split('_').where((p) => p.isNotEmpty).toList();
    if (parts.length >= 2) {
      final first = String.fromCharCodes(parts[0].runes.take(1));
      final second = String.fromCharCodes(parts[1].runes.take(1));
      return '$first$second'.toUpperCase();
    }
    return String.fromCharCodes(cleaned.runes.take(2)).toUpperCase();
  }
}

class _FeedMediaPreview extends StatelessWidget {
  const _FeedMediaPreview({
    required this.imageUrl,
    this.locationLabel,
  });

  final String imageUrl;
  final String? locationLabel;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final textTheme = Theme.of(context).textTheme;

    return ClipRRect(
      borderRadius: AppRadius.mdAll,
      child: SizedBox(
        height: 160,
        width: double.infinity,
        child: Image.network(
          imageUrl,
          fit: BoxFit.cover,
          cacheWidth: 640,
          cacheHeight: 320,
          errorBuilder: (_, _, _) => Container(
            decoration: BoxDecoration(
              color: colors.surfacePill,
              borderRadius: AppRadius.mdAll,
              border: Border.all(color: colors.border, width: 1),
            ),
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(
                    Icons.image_outlined,
                    size: 28,
                    color: colors.inkMuted,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    locationLabel ?? 'Campus snapshot',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.bodySmall?.copyWith(
                      color: colors.inkMuted,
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
