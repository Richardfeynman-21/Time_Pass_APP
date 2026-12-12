import 'dart:async' show unawaited;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/trashly_pulse_dot.dart';

/// Stitch Live Campus Pulse / Trending banner navigating into feed search.
class FeedTrendingBanner extends StatelessWidget {
  const FeedTrendingBanner({
    super.key,
    required this.headline,
    required this.onTap,
  });

  final String headline;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textTheme = Theme.of(context).textTheme;

    return Material(
      color: colors.cardSurface,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: isDark ? colors.border : AppColors.lightBorderCard,
          width: 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          unawaited(HapticFeedback.selectionClick());
          onTap();
        },
        borderRadius: BorderRadius.circular(18),
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: AppSpacing.minTouchTarget,
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 14,
            ),
            child: Row(
              children: <Widget>[
                const TrashlyPulseDot(
                  color: AppColors.lightOrange,
                  size: 10,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Trending · $headline',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: (textTheme.bodySmall ??
                            const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ))
                        .copyWith(
                      color: colors.inkPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                Icon(
                  Icons.chevron_right,
                  size: 18,
                  color: colors.inkMuted,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
