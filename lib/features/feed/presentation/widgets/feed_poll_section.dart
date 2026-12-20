import 'dart:async' show unawaited;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../domain/models/feed_models.dart';

/// Interactive X-style structured poll section rendered inside feed and thread views.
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
    final hasVoted = poll.hasVoted;
    final selectedCount = poll.selectedOptionIds.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (poll.question != null && poll.question!.trim().isNotEmpty) ...<Widget>[
          Text(
            poll.question!,
            style: textTheme.labelLarge?.copyWith(
              color: colors.inkPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
        ],
        for (var i = 0; i < poll.options.length; i++) ...<Widget>[
          _PollOptionRow(
            option: poll.options[i],
            totalVotes: total,
            isSelected: poll.isOptionSelected(poll.options[i].id),
            showResults: hasVoted,
            allowMultiple: poll.allowMultiple,
            accent: accent,
            onTap: onVoteOption == null
                ? null
                : () {
                    unawaited(HapticFeedback.selectionClick());
                    onVoteOption!(poll.options[i].id);
                  },
          ),
          if (i < poll.options.length - 1) const SizedBox(height: 4),
        ],
        const SizedBox(height: 4),
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          children: <Widget>[
            Text(
              '$total ${total == 1 ? 'vote' : 'votes'}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.tabular(
                textTheme.labelSmall ?? const TextStyle(fontSize: 12),
              ).copyWith(color: colors.inkMuted),
            ),
            if (poll.allowMultiple) ...<Widget>[
              Text(
                ' · Multiple choice',
                style: textTheme.labelSmall?.copyWith(
                  color: colors.inkMuted,
                ),
              ),
            ],
            if (hasVoted) ...<Widget>[
              Text(
                poll.allowMultiple
                    ? ' · $selectedCount selected'
                    : ' · Voted',
                style: textTheme.labelSmall?.copyWith(
                  color: accent,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }
}

class _PollOptionRow extends StatelessWidget {
  const _PollOptionRow({
    required this.option,
    required this.totalVotes,
    required this.isSelected,
    required this.showResults,
    required this.allowMultiple,
    required this.accent,
    this.onTap,
  });

  final PollOption option;
  final int totalVotes;
  final bool isSelected;
  final bool showResults;
  final bool allowMultiple;
  final Color accent;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final textTheme = Theme.of(context).textTheme;
    final ratio =
        totalVotes > 0 ? (option.votes / totalVotes).clamp(0.0, 1.0) : 0.0;
    final percentLabel = '${(ratio * 100).round()}%';
    final radius = BorderRadius.circular(10);

    return Material(
      color: showResults ? colors.surfaceRecessed : Colors.transparent,
      elevation: 0,
      borderRadius: radius,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        borderRadius: radius,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: AppSpacing.minTouchTarget,
          ),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: radius,
              border: Border.all(
                color: isSelected
                    ? accent
                    : (showResults ? colors.border : accent.withValues(alpha: 0.45)),
                width: isSelected ? 1.5 : 1,
              ),
            ),
            child: Stack(
              alignment: Alignment.centerLeft,
              children: <Widget>[
                if (showResults)
                  Positioned.fill(
                    child: TweenAnimationBuilder<double>(
                      duration: const Duration(milliseconds: 280),
                      curve: Curves.easeOutCubic,
                      tween: Tween<double>(begin: 0, end: ratio),
                      builder: (context, value, _) {
                        return FractionallySizedBox(
                          alignment: Alignment.centerLeft,
                          widthFactor: value,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: accent.withValues(
                                alpha: isSelected ? 0.22 : 0.09,
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                    vertical: 11,
                  ),
                  child: Row(
                    children: <Widget>[
                      if (allowMultiple) ...<Widget>[
                        Icon(
                          isSelected
                              ? Icons.check_box_rounded
                              : Icons.check_box_outline_blank_rounded,
                          size: 18,
                          color: isSelected ? accent : colors.inkMuted,
                        ),
                        const SizedBox(width: 8),
                      ],
                      Expanded(
                        child: Row(
                          children: <Widget>[
                            Flexible(
                              child: Text(
                                option.text,
                                style: textTheme.bodySmall?.copyWith(
                                  color: colors.inkPrimary,
                                  fontSize: 13.5,
                                  fontWeight: isSelected || !showResults
                                      ? FontWeight.w600
                                      : FontWeight.w500,
                                ),
                              ),
                            ),
                            if (isSelected && !allowMultiple) ...<Widget>[
                              const SizedBox(width: 6),
                              Icon(
                                Icons.check_circle,
                                size: 15,
                                color: accent,
                              ),
                            ],
                          ],
                        ),
                      ),
                      if (showResults) ...<Widget>[
                        const SizedBox(width: AppSpacing.xs),
                        Text(
                          percentLabel,
                          style: AppTypography.tabular(
                            textTheme.labelMedium ??
                                const TextStyle(fontSize: 12),
                          ).copyWith(
                            color: isSelected ? accent : colors.inkPrimary,
                            fontWeight: FontWeight.w700,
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
      ),
    );
  }
}
