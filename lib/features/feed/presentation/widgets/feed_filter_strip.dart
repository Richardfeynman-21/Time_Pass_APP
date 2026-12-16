import 'dart:async' show unawaited;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../domain/models/feed_models.dart';

/// X-style underline tab strip for switching campus feed streams.
class FeedFilterStrip extends StatelessWidget {
  const FeedFilterStrip({
    super.key,
    required this.activeFilter,
    required this.onSelected,
    this.transparentBackground = false,
  });

  final FeedFilter activeFilter;
  final ValueChanged<FeedFilter> onSelected;
  final bool transparentBackground;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textTheme = Theme.of(context).textTheme;
    final indicatorColor =
        isDark ? AppColors.darkRose : AppColors.lightRose;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: transparentBackground ? Colors.transparent : colors.canvas,
        border: Border(
          bottom: BorderSide(color: colors.divider, width: 1),
        ),
      ),
      child: SizedBox(
        height: AppSpacing.minTouchTarget,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
          itemCount: FeedFilter.values.length,
          separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.xs),
          itemBuilder: (context, index) {
            final filter = FeedFilter.values[index];
            final selected = filter == activeFilter;

            return Semantics(
              button: true,
              selected: selected,
              label: '${filter.label} filter',
              child: Material(
                color: Colors.transparent,
                elevation: 0,
                child: InkWell(
                  onTap: () {
                    unawaited(HapticFeedback.selectionClick());
                    onSelected(filter);
                  },
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      minWidth: AppSpacing.minTouchTarget,
                      minHeight: AppSpacing.minTouchTarget,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.sm,
                      ),
                      child: Stack(
                        alignment: Alignment.center,
                        children: <Widget>[
                          Text(
                            filter.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: (textTheme.labelLarge ??
                                    const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                    ))
                                .copyWith(
                                color: selected
                                  ? (isDark
                                      ? colors.inkPrimary
                                      : AppColors.lightRose)
                                  : colors.inkMuted,
                              fontWeight:
                                  selected ? FontWeight.w700 : FontWeight.w500,
                            ),
                          ),
                          Positioned(
                            left: 0,
                            right: 0,
                            bottom: 0,
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 180),
                              curve: Curves.easeOutCubic,
                              height: 3,
                              decoration: BoxDecoration(
                                color: selected
                                    ? indicatorColor
                                    : Colors.transparent,
                                borderRadius: const BorderRadius.vertical(
                                  top: Radius.circular(3),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
