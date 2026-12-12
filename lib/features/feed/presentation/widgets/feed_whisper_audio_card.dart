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

/// Inline voice whisper feed card styled in Stitch `rounded-[20px]` tokens.
class FeedWhisperAudioCard extends StatelessWidget {
  const FeedWhisperAudioCard({
    super.key,
    required this.post,
    required this.isPlaying,
    required this.onTap,
    required this.onTogglePlay,
    required this.onUpvote,
    required this.onDownvote,
    required this.onToggleBookmark,
    required this.onShare,
    required this.onMoreOptions,
  });

  final FeedPost post;
  final bool isPlaying;
  final VoidCallback onTap;
  final VoidCallback onTogglePlay;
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
    final durationLabel = post.audioDurationLabel ?? '0:22';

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
                    TrashlyBadge(
                      label: 'Whisper · $durationLabel',
                      icon: Icons.mic_none,
                      tone: TrashlyBadgeTone.purple,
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
          const SizedBox(height: 10),
          AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOutCubic,
            decoration: BoxDecoration(
              color: colors.surfaceRecessed,
              borderRadius: AppRadius.mdAll,
              border: Border.all(
                color: isPlaying ? colors.accentPurple : colors.border,
                width: 1,
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.sm,
                vertical: AppSpacing.xs,
              ),
              child: Row(
                children: <Widget>[
                  TrashlyIconButton(
                    icon: isPlaying ? Icons.pause : Icons.play_arrow,
                    semanticLabel: isPlaying
                        ? 'Pause whisper audio'
                        : 'Play whisper audio',
                    visualSize: 40,
                    iconSize: 22,
                    backgroundColor: isDark
                        ? AppColors.darkRose
                        : AppColors.lightInkPrimary,
                    iconColor: Colors.white,
                    onPressed: onTogglePlay,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: _WaveformBars(
                      bars: post.waveformBars,
                      isPlaying: isPlaying,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Text(
                    isPlaying ? 'Playing · $durationLabel' : durationLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.tabular(
                      textTheme.labelMedium ?? const TextStyle(fontSize: 12),
                    ).copyWith(
                      color: isPlaying
                          ? colors.accentPurple
                          : colors.inkSecondary,
                    ),
                  ),
                ],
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
    if (cleaned.isEmpty) return 'WH';
    final parts = cleaned.split('_').where((p) => p.isNotEmpty).toList();
    if (parts.length >= 2) {
      final first = String.fromCharCodes(parts[0].runes.take(1));
      final second = String.fromCharCodes(parts[1].runes.take(1));
      return '$first$second'.toUpperCase();
    }
    return String.fromCharCodes(cleaned.runes.take(2)).toUpperCase();
  }
}

class _WaveformBars extends StatelessWidget {
  const _WaveformBars({
    required this.bars,
    required this.isPlaying,
  });

  final List<double> bars;
  final bool isPlaying;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final samples = bars.isEmpty
        ? const <double>[0.4, 0.8, 0.6, 0.9, 0.5, 0.7, 0.45, 0.85, 0.55, 0.75]
        : bars;

    return LayoutBuilder(
      builder: (context, constraints) {
        const barWidth = 3.0;
        const barGap = AppSpacing.xxs;
        if (!constraints.hasBoundedWidth || constraints.maxWidth < barWidth) {
          return const SizedBox(height: 28);
        }
        final fitBars =
            ((constraints.maxWidth + barGap) / (barWidth + barGap)).floor();
        final maxBars = fitBars.clamp(1, samples.length);
        final activeSplit = isPlaying ? (maxBars * 0.55).round() : 0;

        return SizedBox(
          height: 28,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: List<Widget>.generate(maxBars, (index) {
              final sample = samples[index % samples.length].clamp(0.2, 1.0);
              final barColor = isPlaying && index < activeSplit
                  ? colors.accentPurple
                  : colors.inkMuted.withValues(alpha: 0.45);
              return AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                curve: Curves.easeOutCubic,
                width: barWidth,
                height: 24 * sample,
                decoration: BoxDecoration(
                  color: barColor,
                  borderRadius: AppRadius.fullAll,
                ),
              );
            }),
          ),
        );
      },
    );
  }
}
