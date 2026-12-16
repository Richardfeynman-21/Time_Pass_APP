import 'dart:async' show unawaited;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/trashly_pulse_dot.dart';

/// Compact X-style live trending ticker row navigating into feed search.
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
    final textTheme = Theme.of(context).textTheme;

    return Material(
      color: colors.canvas,
      elevation: 0,
      child: InkWell(
        onTap: () {
          unawaited(HapticFeedback.selectionClick());
          onTap();
        },
        child: Container(
          constraints: const BoxConstraints(
            minHeight: AppSpacing.minTouchTarget,
          ),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(color: colors.divider, width: 1),
            ),
          ),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.xs,
          ),
          child: Row(
            children: <Widget>[
              const TrashlyPulseDot(
                color: AppColors.lightOrange,
                size: 8,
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
    );
  }
}
