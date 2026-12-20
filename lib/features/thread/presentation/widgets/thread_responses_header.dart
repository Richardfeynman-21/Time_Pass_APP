import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/trashly_action_sheet.dart';
import '../../../../core/widgets/trashly_badge.dart';
import '../../domain/models/thread_models.dart';

/// Compact X-style responses bar displaying total replies and sort menu.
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

  IconData _iconFor(CommentSortOrder option) {
    return switch (option) {
      CommentSortOrder.best => Icons.auto_awesome_outlined,
      CommentSortOrder.topRated => Icons.trending_up_rounded,
      CommentSortOrder.newest => Icons.schedule_rounded,
    };
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final textTheme = Theme.of(context).textTheme;

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: colors.canvas,
        border: Border(
          bottom: BorderSide(color: colors.divider, width: 1),
        ),
      ),
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        2,
        AppSpacing.sm,
        2,
      ),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: AppSpacing.xs,
        runSpacing: 2,
        children: <Widget>[
          Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                'Responses',
                style: textTheme.labelLarge?.copyWith(
                  color: colors.inkPrimary,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(width: 6),
              TrashlyBadge(
                label: '$totalResponses',
                tone: TrashlyBadgeTone.neutral,
              ),
            ],
          ),
          PopupMenuButton<CommentSortOrder>(
            initialValue: sortOrder,
            tooltip: 'Sort responses',
            color: TrashlyMenuSurface.background(context),
            surfaceTintColor: Colors.transparent,
            elevation: 0,
            menuPadding: const EdgeInsets.symmetric(vertical: 6),
            shape: RoundedRectangleBorder(
              borderRadius: const BorderRadius.all(Radius.circular(18)),
              side: BorderSide(
                color: TrashlyMenuSurface.outerBorder(context),
                width: 1,
              ),
            ),
            onSelected: onSortChanged,
            itemBuilder: (context) => <PopupMenuEntry<CommentSortOrder>>[
              for (final option in CommentSortOrder.values)
                PopupMenuItem<CommentSortOrder>(
                  value: option,
                  height: AppSpacing.minTouchTarget,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: TrashlyPopupMenuRow(
                    icon: _iconFor(option),
                    label: option.label,
                    isSelected: option == sortOrder,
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
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.xs,
                    vertical: AppSpacing.xxs,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(
                        'Sort: ${sortOrder.label}',
                        style: AppTypography.tabular(
                          textTheme.labelMedium ??
                              const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                              ),
                        ).copyWith(
                          color: colors.inkSecondary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(width: 2),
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
        ],
      ),
    );
  }
}
