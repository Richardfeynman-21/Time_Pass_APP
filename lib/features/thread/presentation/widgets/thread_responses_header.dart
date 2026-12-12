import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/trashly_badge.dart';
import '../../domain/models/thread_models.dart';

/// Header above the thread comment stream displaying response count and
/// >= 48x48dp comment sort selector.
class ThreadResponsesHeader extends StatelessWidget {
  const ThreadResponsesHeader({
    super.key,
    required this.totalResponses,
    required this.sortOrder,
    required this.onSortChanged,
  });

  final int totalResponses;
  final CommentSortOrder sortOrder;
  final ValueChanged<CommentSortOrder> onSortChanged;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textTheme = Theme.of(context).textTheme;

    return SizedBox(
      width: double.infinity,
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: AppSpacing.xs,
        runSpacing: AppSpacing.xs,
        children: <Widget>[
          Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                'Responses',
                style: textTheme.labelLarge?.copyWith(
                  color: colors.inkSecondary,
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              TrashlyBadge(
                label: '$totalResponses',
                tone: TrashlyBadgeTone.neutral,
              ),
            ],
          ),
          PopupMenuButton<CommentSortOrder>(
            initialValue: sortOrder,
            tooltip: 'Sort responses',
            color: colors.cardSurface,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: AppRadius.mdAll,
              side: BorderSide(color: colors.border, width: 1),
            ),
            onSelected: onSortChanged,
            itemBuilder: (context) => <PopupMenuEntry<CommentSortOrder>>[
              for (final option in CommentSortOrder.values)
                PopupMenuItem<CommentSortOrder>(
                  value: option,
                  height: AppSpacing.minTouchTarget,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Icon(
                        option == sortOrder ? Icons.check : Icons.sort,
                        size: 16,
                        color: option == sortOrder
                            ? (isDark ? AppColors.darkRose : colors.primaryAction)
                            : colors.inkMuted,
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      Text(
                        option.label,
                        style: textTheme.bodyMedium?.copyWith(
                          color: colors.inkPrimary,
                          fontWeight: option == sortOrder
                              ? FontWeight.w600
                              : FontWeight.w400,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
            child: ConstrainedBox(
              key: const ValueKey<String>('thread_sort_button'),
              constraints: const BoxConstraints(
                minWidth: AppSpacing.minTouchTarget,
                minHeight: AppSpacing.minTouchTarget,
              ),
              child: Center(
                widthFactor: 1.0,
                heightFactor: 1.0,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: colors.surfacePill,
                    borderRadius: AppRadius.fullAll,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.sm,
                      vertical: AppSpacing.xs,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Text(
                          'Sort: ${sortOrder.label}',
                          style: AppTypography.tabular(
                            textTheme.labelMedium ??
                                const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                ),
                          ).copyWith(color: colors.inkPrimary),
                        ),
                        const SizedBox(width: AppSpacing.xxs),
                        Icon(
                          Icons.expand_more,
                          size: 16,
                          color: colors.inkMuted,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
