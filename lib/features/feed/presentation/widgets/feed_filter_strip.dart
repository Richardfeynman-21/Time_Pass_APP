import 'dart:async' show unawaited;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../domain/models/feed_models.dart';

/// Horizontal filter pill strip for switching campus feed streams.
class FeedFilterStrip extends StatelessWidget {
  const FeedFilterStrip({
    super.key,
    required this.activeFilter,
    required this.onSelected,
  });

  final FeedFilter activeFilter;
  final ValueChanged<FeedFilter> onSelected;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textTheme = Theme.of(context).textTheme;

    return SizedBox(
      height: AppSpacing.minTouchTarget,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.only(
          left: AppSpacing.feedMargin,
          right: AppSpacing.md,
        ),
        itemCount: FeedFilter.values.length,
        separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.xs),
        itemBuilder: (context, index) {
          final filter = FeedFilter.values[index];
          final selected = filter == activeFilter;
          final activeBg =
              isDark ? AppColors.darkRose : AppColors.lightInkPrimary;
          final bg = selected ? activeBg : colors.surfacePill;
          final fg = selected ? Colors.white : colors.inkMuted;

          return Semantics(
            button: true,
            selected: selected,
            label: '${filter.label} filter',
            child: Material(
              color: Colors.transparent,
              elevation: 0,
              borderRadius: AppRadius.fullAll,
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () {
                  unawaited(HapticFeedback.selectionClick());
                  onSelected(filter);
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
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      curve: Curves.easeOut,
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.md,
                        vertical: AppSpacing.xs,
                      ),
                      decoration: BoxDecoration(
                        color: bg,
                        borderRadius: AppRadius.fullAll,
                      ),
                      child: Text(
                        filter.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: (textTheme.labelLarge ??
                                const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ))
                            .copyWith(
                          color: fg,
                          fontWeight:
                              selected ? FontWeight.w600 : FontWeight.w500,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
