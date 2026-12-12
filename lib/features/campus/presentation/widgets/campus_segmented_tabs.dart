import 'dart:async' show unawaited;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../domain/models/campus_models.dart';

/// Stitch 3-tab segmented pill control (`Events`, `Ask Alumni`, `Opportunities`)
/// with a sliding active pill indicator.
class CampusSegmentedTabs extends StatelessWidget {
  const CampusSegmentedTabs({
    super.key,
    required this.activeTab,
    required this.onTabSelected,
  });

  final CampusHubTab activeTab;
  final ValueChanged<CampusHubTab> onTabSelected;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textTheme = Theme.of(context).textTheme;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    final trackColor =
        isDark ? AppColors.darkCardSurface : AppColors.lightSurfaceSubtle;
    final activeBg =
        isDark ? AppColors.darkPrimaryAccent : AppColors.lightInkPrimary;
    final activeFg =
        isDark ? AppColors.darkInkPrimary : AppColors.lightSurface;

    const tabs = CampusHubTab.values;
    final activeIndex = tabs.indexOf(activeTab).clamp(0, tabs.length - 1);
    final alignX = tabs.length <= 1
        ? 0.0
        : -1.0 + (2.0 * activeIndex / (tabs.length - 1));

    return DecoratedBox(
      decoration: BoxDecoration(
        color: trackColor,
        borderRadius: AppRadius.fullAll,
        border: Border.all(color: colors.border, width: 1),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.xxs,
          vertical: AppSpacing.xxs,
        ),
        child: Stack(
          alignment: Alignment.center,
          children: <Widget>[
            Positioned.fill(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final segmentWidth = constraints.maxWidth / tabs.length;
                  return AnimatedAlign(
                    alignment: Alignment(alignX, 0),
                    duration: reduceMotion
                        ? Duration.zero
                        : const Duration(milliseconds: 220),
                    curve: Curves.easeOutCubic,
                    child: Container(
                      width: segmentWidth,
                      height: 40,
                      decoration: BoxDecoration(
                        color: activeBg,
                        borderRadius: AppRadius.fullAll,
                        boxShadow: <BoxShadow>[
                          BoxShadow(
                            color: isDark
                                ? AppColors.darkPrimaryAccent
                                    .withValues(alpha: 0.25)
                                : AppColors.lightInkPrimary
                                    .withValues(alpha: 0.08),
                            blurRadius: 4,
                            offset: const Offset(0, 1),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            Row(
              children: tabs.map((tab) {
                final isSelected = tab == activeTab;
                final labelStyle = (textTheme.labelMedium ??
                        const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ))
                    .copyWith(
                  color: isSelected ? activeFg : colors.inkMuted,
                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                );

                return Expanded(
                  child: Semantics(
                    button: true,
                    selected: isSelected,
                    label: tab.label,
                    child: Material(
                      color: Colors.transparent,
                      borderRadius: AppRadius.fullAll,
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () {
                          unawaited(HapticFeedback.selectionClick());
                          onTabSelected(tab);
                        },
                        borderRadius: AppRadius.fullAll,
                        highlightColor:
                            colors.surfacePressed.withValues(alpha: 0.25),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(
                            minWidth: AppSpacing.minTouchTarget,
                            minHeight: AppSpacing.minTouchTarget,
                          ),
                          child: Container(
                            height: 40,
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.xs,
                            ),
                            child: Center(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: AnimatedDefaultTextStyle(
                                  duration: reduceMotion
                                      ? Duration.zero
                                      : const Duration(milliseconds: 180),
                                  style: labelStyle,
                                  child: Text(
                                    tab.label,
                                    maxLines: 1,
                                    softWrap: false,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(growable: false),
            ),
          ],
        ),
      ),
    );
  }
}
