import 'dart:async' show unawaited;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/trashly_avatar.dart';
import '../../../../core/widgets/trashly_badge.dart';
import '../../../../core/widgets/trashly_card.dart';
import '../../../../core/widgets/trashly_icon_button.dart';
import '../../../feed/presentation/widgets/feed_poll_section.dart';
import '../../domain/models/thread_models.dart';

/// Original post article card replicating Stitch `02` (Light) & `43` (Dark).
class ThreadOpCard extends StatelessWidget {
  const ThreadOpCard({
    super.key,
    required this.thread,
    required this.onUpvote,
    required this.onDownvote,
    required this.onShare,
    required this.onBookmark,
    this.onMoreOptions,
    this.onVotePoll,
  });

  final ThreadDetail thread;
  final VoidCallback onUpvote;
  final VoidCallback onDownvote;
  final VoidCallback onShare;
  final VoidCallback onBookmark;
  final VoidCallback? onMoreOptions;
  final ValueChanged<String>? onVotePoll;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textTheme = Theme.of(context).textTheme;
    final hasImage =
        thread.imageUrl != null && thread.imageUrl!.trim().isNotEmpty;

    final pillBg = isDark
        ? const Color(0xFF16171A)
        : AppColors.lightSurfaceContainerLow;
    final avatarBg = isDark
        ? const Color(0xFF222328)
        : AppColors.lightSurfaceContainerHigh;

    return TrashlyCard(
      borderRadius: AppRadius.card,
      backgroundColor: colors.cardSurface,
      borderColor: isDark ? colors.border : AppColors.lightBorderCard,
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          if (thread.isReported || thread.isMuted) ...<Widget>[
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: <Widget>[
                if (thread.isReported)
                  const TrashlyBadge(
                    label: 'Reported',
                    tone: TrashlyBadgeTone.warning,
                    icon: Icons.flag_outlined,
                  ),
                if (thread.isMuted)
                  const TrashlyBadge(
                    label: 'Muted',
                    tone: TrashlyBadgeTone.neutral,
                    icon: Icons.notifications_off_outlined,
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
          ],

          // OP Metadata Line
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: <Widget>[
              TrashlyAvatar(
                initials: _initialsFromHandle(thread.authorHandle),
                size: 28,
                backgroundColor: avatarBg,
                borderColor: colors.border,
                semanticLabel: '${thread.authorHandle} avatar',
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: <Widget>[
                    Text(
                      thread.authorHandle,
                      style: textTheme.titleSmall?.copyWith(
                        color: colors.inkPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      '· ${thread.authorMeta}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.labelSmall?.copyWith(
                        color: colors.inkMuted,
                      ),
                    ),
                    if (thread.authorBadge != null)
                      TrashlyBadge(
                        label: thread.authorBadge!,
                        icon: Icons.bedtime_outlined,
                        tone: TrashlyBadgeTone.purple,
                      ),
                  ],
                ),
              ),
              if (onMoreOptions != null)
                TrashlyIconButton(
                  icon: Icons.more_horiz,
                  semanticLabel: 'Thread options',
                  backgroundColor: pillBg,
                  iconColor: colors.inkPrimary,
                  visualSize: 32,
                  iconSize: 18,
                  onPressed: onMoreOptions,
                ),
            ],
          ),

          const SizedBox(height: AppSpacing.sm),

          // Post Headline
          Text(
            thread.title,
            style: textTheme.headlineSmall?.copyWith(
              color: colors.inkPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),

          const SizedBox(height: AppSpacing.xs),

          // Post Body Copy
          Text(
            thread.body,
            style: textTheme.bodyMedium?.copyWith(
              color: colors.inkPrimary,
              height: 1.5,
            ),
          ),

          // Attached Snapshot
          if (hasImage) ...<Widget>[
            const SizedBox(height: AppSpacing.md),
            _ThreadMediaPreview(
              imageUrl: thread.imageUrl!.trim(),
              caption: thread.imageCaption,
            ),
          ],

          if (thread.poll != null) ...<Widget>[
            const SizedBox(height: AppSpacing.md),
            FeedPollSection(
              poll: thread.poll!,
              onVoteOption: onVotePoll,
            ),
          ],

          if (thread.tags.isNotEmpty) ...<Widget>[
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: <Widget>[
                for (final tag in thread.tags)
                  TrashlyBadge(
                    label: tag,
                    tone: TrashlyBadgeTone.neutral,
                  ),
              ],
            ),
          ],

          const SizedBox(height: AppSpacing.md),

          // Interactive Engagement Telemetry Bar
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: <Widget>[
                _ThreadVoteStepper(
                  score: thread.score,
                  userVote: thread.userVote,
                  pillBg: pillBg,
                  onUpvote: onUpvote,
                  onDownvote: onDownvote,
                ),
                Wrap(
                  spacing: AppSpacing.xs,
                  runSpacing: AppSpacing.xxs,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: <Widget>[
                    _ResponseCountPill(
                      count: thread.totalResponses,
                      pillBg: pillBg,
                    ),
                    _SharePillButton(
                      pillBg: pillBg,
                      onPressed: onShare,
                    ),
                    TrashlyIconButton(
                      icon: thread.isBookmarked
                          ? Icons.bookmark
                          : Icons.bookmark_border,
                      semanticLabel: 'Bookmark thread',
                      backgroundColor: pillBg,
                      iconColor: thread.isBookmarked
                          ? (isDark ? AppColors.darkRose : colors.primaryAction)
                          : colors.inkMuted,
                      iconSize: 18,
                      visualSize: 34,
                      onPressed: onBookmark,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static String _initialsFromHandle(String handle) {
    final cleaned = handle.replaceFirst('@', '').trim();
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

class _ThreadMediaPreview extends StatelessWidget {
  const _ThreadMediaPreview({
    required this.imageUrl,
    this.caption,
  });

  final String imageUrl;
  final String? caption;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final textTheme = Theme.of(context).textTheme;

    return ClipRRect(
      borderRadius: AppRadius.mdAll,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.surfacePill,
          borderRadius: AppRadius.mdAll,
          border: Border.all(color: colors.border, width: 1),
        ),
        child: SizedBox(
          height: 176,
          width: double.infinity,
          child: Stack(
            fit: StackFit.expand,
            children: <Widget>[
              Image.network(
                imageUrl,
                fit: BoxFit.cover,
                cacheWidth: 800,
                errorBuilder: (_, _, _) => Center(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Icon(
                          Icons.image_outlined,
                          size: 32,
                          color: colors.inkMuted,
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          caption ?? 'Campus snapshot unavailable offline',
                          textAlign: TextAlign.center,
                          maxLines: 2,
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
              if (caption != null && caption!.trim().isNotEmpty)
                Positioned(
                  left: AppSpacing.sm,
                  right: AppSpacing.sm,
                  bottom: AppSpacing.sm,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: TrashlyBadge(
                      label: caption!,
                      icon: Icons.location_on_outlined,
                      tone: TrashlyBadgeTone.neutral,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ThreadVoteStepper extends StatelessWidget {
  const _ThreadVoteStepper({
    required this.score,
    required this.userVote,
    required this.pillBg,
    required this.onUpvote,
    required this.onDownvote,
  });

  final int score;
  final ThreadVoteDirection userVote;
  final Color pillBg;
  final VoidCallback onUpvote;
  final VoidCallback onDownvote;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textTheme = Theme.of(context).textTheme;
    final isUp = userVote == ThreadVoteDirection.up;
    final isDown = userVote == ThreadVoteDirection.down;

    final activeUpBg = isDark
        ? AppColors.darkRose.withValues(alpha: 0.22)
        : colors.accentBlueTint;
    final activeUpColor = isDark ? AppColors.darkRose : colors.accentBlue;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: pillBg,
        borderRadius: AppRadius.fullAll,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          TrashlyIconButton(
            icon: Icons.north,
            semanticLabel: 'Upvote thread',
            visualSize: 32,
            iconSize: 18,
            iconColor: isUp ? activeUpColor : colors.inkPrimary,
            backgroundColor: isUp ? activeUpBg : null,
            onPressed: onUpvote,
          ),
          ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 28),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 160),
                child: Text(
                  '$score',
                  key: ValueKey<int>(score),
                  textAlign: TextAlign.center,
                  style: AppTypography.tabular(
                    textTheme.labelLarge ??
                        const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                  ).copyWith(color: colors.inkPrimary),
                ),
              ),
            ),
          ),
          TrashlyIconButton(
            icon: Icons.south,
            semanticLabel: 'Downvote thread',
            visualSize: 32,
            iconSize: 18,
            iconColor: isDown ? colors.accentRed : colors.inkMuted,
            backgroundColor: isDown ? colors.accentRedTint : null,
            onPressed: onDownvote,
          ),
        ],
      ),
    );
  }
}

class _ResponseCountPill extends StatelessWidget {
  const _ResponseCountPill({
    required this.count,
    required this.pillBg,
  });

  final int count;
  final Color pillBg;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final textTheme = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: pillBg,
        borderRadius: AppRadius.fullAll,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(
            Icons.chat_bubble,
            size: 16,
            color: colors.inkPrimary,
          ),
          const SizedBox(width: 6),
          Text(
            '$count',
            style: AppTypography.tabular(
              textTheme.labelMedium ??
                  const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
            ).copyWith(color: colors.inkPrimary),
          ),
        ],
      ),
    );
  }
}

class _SharePillButton extends StatelessWidget {
  const _SharePillButton({
    required this.pillBg,
    required this.onPressed,
  });

  final Color pillBg;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final textTheme = Theme.of(context).textTheme;

    return Tooltip(
      message: 'Share thread',
      child: Semantics(
        button: true,
        label: 'Share thread',
        child: Material(
          color: Colors.transparent,
          elevation: 0,
          borderRadius: AppRadius.fullAll,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () {
              unawaited(HapticFeedback.selectionClick());
              onPressed();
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
                    color: pillBg,
                    borderRadius: AppRadius.fullAll,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Icon(
                        Icons.share,
                        size: 16,
                        color: colors.inkPrimary,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'Share',
                        style: (textTheme.labelMedium ??
                                const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                ))
                            .copyWith(color: colors.inkPrimary),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
