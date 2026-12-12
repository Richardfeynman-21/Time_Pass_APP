import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/trashly_avatar.dart';
import '../../../../core/widgets/trashly_badge.dart';
import '../../../../core/widgets/trashly_button.dart';
import '../../../../core/widgets/trashly_card.dart';
import '../../../../core/widgets/trashly_icon_button.dart';
import '../../domain/models/feed_models.dart';
import 'feed_vote_bar.dart';

/// Guess Who clue card styled in Stitch `rounded-[20px]` Light & Dark tokens.
class FeedGuessWhoCard extends StatelessWidget {
  const FeedGuessWhoCard({
    super.key,
    required this.post,
    required this.onTap,
    required this.onSubmitGuess,
    required this.onUpvote,
    required this.onDownvote,
    required this.onToggleBookmark,
    required this.onShare,
    required this.onMoreOptions,
  });

  final FeedPost post;
  final VoidCallback onTap;
  final VoidCallback onSubmitGuess;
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
                      label: 'Guess Who',
                      tone: TrashlyBadgeTone.warning,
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
          if (post.clues.isNotEmpty) ...<Widget>[
            const SizedBox(height: 10),
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: post.clues
                  .map(
                    (clue) => TrashlyBadge(
                      label: clue,
                      tone: TrashlyBadgeTone.neutral,
                    ),
                  )
                  .toList(growable: false),
            ),
          ],
          const SizedBox(height: 10),
          DecoratedBox(
            decoration: BoxDecoration(
              color: colors.surfaceRecessed,
              borderRadius: AppRadius.mdAll,
              border: Border.all(color: colors.border, width: 1),
            ),
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.sm),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final textScale = MediaQuery.textScalerOf(context).scale(1.0);
                  final stackVertically =
                      constraints.maxWidth < 260 || textScale > 1.35;
                  final statusRow = Row(
                    mainAxisSize:
                        stackVertically ? MainAxisSize.max : MainAxisSize.min,
                    children: <Widget>[
                      Icon(
                        Icons.lock_open_outlined,
                        size: 16,
                        color: colors.inkMuted,
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      Flexible(
                        child: Text(
                          'Guess the identity (${post.guessesRemaining} left)',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.bodySmall?.copyWith(
                            color: colors.inkSecondary,
                          ),
                        ),
                      ),
                    ],
                  );

                  final cta = TrashlyButton(
                    label: 'Submit Guess',
                    variant: TrashlyButtonVariant.primary,
                    size: TrashlyButtonSize.compact,
                    isExpanded: stackVertically,
                    onPressed: onSubmitGuess,
                  );

                  if (stackVertically) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        statusRow,
                        const SizedBox(height: AppSpacing.xs),
                        cta,
                      ],
                    );
                  }

                  return Row(
                    children: <Widget>[
                      Expanded(child: statusRow),
                      const SizedBox(width: AppSpacing.xs),
                      cta,
                    ],
                  );
                },
              ),
            ),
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
    if (cleaned.isEmpty) return 'GW';
    final parts = cleaned.split('_').where((p) => p.isNotEmpty).toList();
    if (parts.length >= 2) {
      final first = String.fromCharCodes(parts[0].runes.take(1));
      final second = String.fromCharCodes(parts[1].runes.take(1));
      return '$first$second'.toUpperCase();
    }
    return String.fromCharCodes(cleaned.runes.take(2)).toUpperCase();
  }
}
