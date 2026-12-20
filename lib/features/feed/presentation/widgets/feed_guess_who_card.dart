import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/trashly_avatar.dart';
import '../../../../core/widgets/trashly_badge.dart';
import '../../../../core/widgets/trashly_button.dart';
import '../../../../core/widgets/trashly_icon_button.dart';
import '../../domain/models/feed_models.dart';
import 'feed_vote_bar.dart';

/// X-style timeline row for Guess Who anonymous confession posts.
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
    this.authorAvatarEmojiOverride,
  });

  final FeedPost post;
  final VoidCallback onTap;
  final VoidCallback onSubmitGuess;
  final VoidCallback onUpvote;
  final VoidCallback onDownvote;
  final VoidCallback onToggleBookmark;
  final VoidCallback onShare;
  final VoidCallback onMoreOptions;
  final String? authorAvatarEmojiOverride;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final textTheme = Theme.of(context).textTheme;

    return Material(
      color: colors.canvas,
      elevation: 0,
      child: InkWell(
        onTap: onTap,
        highlightColor: colors.surfacePressed.withValues(alpha: 0.35),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.sm,
            AppSpacing.sm,
            4,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: TrashlyAvatar(
                  size: 40,
                  imageUrl: post.authorAvatarUrl,
                  assetPath: TrashlyAnonAvatars.assetForPost(
                    itemId: 'post:${post.id}',
                    authorHandle: post.authorHandle,
                    isAnon: post.isAnon,
                  ),
                  emoji: authorAvatarEmojiOverride ?? post.authorAvatarEmoji,
                  initials: _initialsFromHandle(post.authorHandle),
                  backgroundColor: colors.surfacePill,
                  borderColor: colors.border,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: <Widget>[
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
                                          fontSize: 14.5,
                                          fontWeight: FontWeight.w700,
                                        ))
                                    .copyWith(
                                  color: colors.inkPrimary,
                                  fontWeight: FontWeight.w700,
                                ),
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
                          visualSize: 32,
                          iconColor: colors.inkMuted,
                          onPressed: onMoreOptions,
                        ),
                      ],
                    ),
                    Builder(
                      builder: (context) {
                        final display =
                            resolvePostDisplayContent(post.title, post.body);
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            if (display.title.isNotEmpty) ...<Widget>[
                              Text(
                                display.title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: textTheme.titleSmall?.copyWith(
                                  color: colors.inkPrimary,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  height: 1.28,
                                ),
                              ),
                              const SizedBox(height: 3),
                            ],
                            if (display.body.isNotEmpty)
                              Text(
                                display.body,
                                maxLines: 3,
                                overflow: TextOverflow.ellipsis,
                                style: textTheme.bodyMedium?.copyWith(
                                  color: colors.inkSecondary,
                                  fontSize: 14.5,
                                  height: 1.38,
                                ),
                              ),
                          ],
                        );
                      },
                    ),
                    if (post.clues.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: AppSpacing.xs,
                        runSpacing: AppSpacing.xxs,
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
                    const SizedBox(height: 8),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: colors.surfaceRecessed,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: colors.border, width: 1),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.sm,
                          vertical: AppSpacing.xs,
                        ),
                        child: LayoutBuilder(
                          builder: (context, constraints) {
                            final textScale =
                                MediaQuery.textScalerOf(context).scale(1.0);
                            final stackVertically =
                                constraints.maxWidth < 240 || textScale > 1.35;
                            final statusRow = Row(
                              mainAxisSize: stackVertically
                                  ? MainAxisSize.max
                                  : MainAxisSize.min,
                              children: <Widget>[
                                Icon(
                                  Icons.lock_open_outlined,
                                  size: 15,
                                  color: colors.inkMuted,
                                ),
                                const SizedBox(width: 6),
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
                    const SizedBox(height: 4),
                    FeedVoteBar(
                      score: post.score,
                      userVote: post.userVote,
                      commentCount: post.commentCount,
                      isBookmarked: post.isBookmarked,
                      onUpvote: onUpvote,
                      onDownvote: onDownvote,
                      onOpenComments: onTap,
                      onToggleBookmark: onToggleBookmark,
                      onShare: onShare,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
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
