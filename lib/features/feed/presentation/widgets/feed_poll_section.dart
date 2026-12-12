import 'dart:async' show unawaited;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../domain/models/feed_models.dart';

/// Interactive structured poll section rendered inside feed/thread cards.
class FeedPollSection extends StatelessWidget {
  const FeedPollSection({
    super.key,
    required this.poll,
    this.onVoteOption,
  });

  final PollSummary poll;
  final ValueChanged<String>? onVoteOption;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textTheme = Theme.of(context).textTheme;
    final accent = isDark ? AppColors.darkRose : AppColors.lightBlueAccent;
    final total = poll.totalVotes;
    final hasVoted = poll.userVotedOptionId != null &&
        poll.userVotedOptionId!.isNotEmpty;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: colors.surfaceRecessed,
        borderRadius: AppRadius.mdAll,
        border: Border.all(color: colors.border, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (poll.question != null && poll.question!.trim().isNotEmpty) ...<Widget>[
            Text(
              poll.question!,
              style: textTheme.labelLarge?.copyWith(color: colors.inkPrimary),
            ),
            const SizedBox(height: AppSpacing.xs),
          ],
          for (var i = 0; i < poll.options.length; i++) ...<Widget>[
            _PollOptionRow(
              option: poll.options[i],
              totalVotes: total,
              isSelected: poll.userVotedOptionId == poll.options[i].id,
              showResults: hasVoted,
              accent: accent,
              onTap: onVoteOption == null
                  ? null
                  : () {
                      unawaited(HapticFeedback.selectionClick());
                      onVoteOption!(poll.options[i].id);
                    },
            ),
            if (i < poll.options.length - 1)
              const SizedBox(height: AppSpacing.xxs),
          ],
          const SizedBox(height: AppSpacing.xs),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              Text(
                '$total ${total == 1 ? 'vote' : 'votes'}',
                style: AppTypography.tabular(
                  textTheme.labelSmall ?? const TextStyle(fontSize: 11),
                ).copyWith(color: colors.inkMuted),
              ),
              if (poll.expiresAt != null && poll.expiresAt!.isNotEmpty)
                Text(
                  poll.expiresAt!,
                  style: textTheme.labelSmall?.copyWith(color: colors.inkMuted),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PollOptionRow extends StatelessWidget {
  const _PollOptionRow({
    required this.option,
    required this.totalVotes,
    required this.isSelected,
    required this.showResults,
    required this.accent,
    this.onTap,
  });

  final PollOption option;
  final int totalVotes;
  final bool isSelected;
  final bool showResults;
  final Color accent;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final textTheme = Theme.of(context).textTheme;
    final ratio = totalVotes > 0 ? (option.votes / totalVotes).clamp(0.0, 1.0) : 0.0;
    final percentLabel = '${(ratio * 100).round()}%';

    return Material(
      color: colors.cardSurface,
      borderRadius: AppRadius.smAll,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadius.smAll,
        child: Container(
          constraints: const BoxConstraints(minHeight: 40),
          decoration: BoxDecoration(
            borderRadius: AppRadius.smAll,
            border: Border.all(
              color: isSelected ? accent : colors.border,
              width: isSelected ? 1.5 : 1,
            ),
          ),
          child: Stack(
            children: <Widget>[
              if (showResults)
                Positioned.fill(
                  child: FractionallySizedBox(
                    alignment: Alignment.centerLeft,
                    widthFactor: ratio,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: isSelected ? 0.18 : 0.08),
                      ),
                    ),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm,
                  vertical: 9,
                ),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        option.text,
                        style: textTheme.bodySmall?.copyWith(
                          color: colors.inkPrimary,
                          fontWeight:
                              isSelected ? FontWeight.w600 : FontWeight.w500,
                        ),
                      ),
                    ),
                    if (showResults) ...<Widget>[
                      const SizedBox(width: AppSpacing.xs),
                      Text(
                        percentLabel,
                        style: AppTypography.tabular(
                          textTheme.labelSmall ?? const TextStyle(fontSize: 11),
                        ).copyWith(
                          color: isSelected ? accent : colors.inkMuted,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
