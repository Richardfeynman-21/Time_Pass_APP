import 'dart:async' show unawaited;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/trashly_icon_button.dart';

/// Recent searches section styled with Stitch Light/Dark pill tokens.
class SearchRecentChips extends StatelessWidget {
  const SearchRecentChips({
    super.key,
    required this.recentSearches,
    required this.onSelectTerm,
    required this.onRemoveTerm,
    required this.onClearAll,
  });

  final List<String> recentSearches;
  final ValueChanged<String> onSelectTerm;
  final ValueChanged<String> onRemoveTerm;
  final VoidCallback onClearAll;

  @override
  Widget build(BuildContext context) {
    if (recentSearches.isEmpty) {
      return const SizedBox.shrink();
    }

    final colors = context.trashlyColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textTheme = Theme.of(context).textTheme;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0).clamp(1.0, 2.0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.screenMargin,
          ),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  'RECENT SEARCHES',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.labelSmall?.copyWith(
                    color: colors.inkMuted,
                    letterSpacing: 0.6,
                  ),
                ),
              ),
              TextButton(
                style: TextButton.styleFrom(
                  minimumSize: const Size(
                    AppSpacing.minTouchTarget,
                    AppSpacing.minTouchTarget,
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                  ),
                ),
                onPressed: () {
                  unawaited(HapticFeedback.selectionClick());
                  onClearAll();
                },
                child: Text(
                  'Clear All',
                  style: textTheme.labelLarge?.copyWith(
                    color: isDark ? AppColors.darkRose : colors.accentBlue,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.xxs),
        SizedBox(
          height: AppSpacing.minTouchTarget * textScale.clamp(1.0, 1.35),
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.screenMargin,
            ),
            itemCount: recentSearches.length,
            separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.xs),
            itemBuilder: (context, index) {
              final term = recentSearches[index];
              return Center(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: colors.surfacePill,
                    borderRadius: AppRadius.pillAll,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Material(
                        color: Colors.transparent,
                        elevation: 0,
                        borderRadius: AppRadius.pillAll,
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: () {
                            unawaited(HapticFeedback.selectionClick());
                            onSelectTerm(term);
                          },
                          borderRadius: AppRadius.pillAll,
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(
                              minWidth: AppSpacing.minTouchTarget,
                              minHeight: AppSpacing.minTouchTarget,
                            ),
                            child: Padding(
                              padding: const EdgeInsets.only(
                                left: AppSpacing.md,
                                right: AppSpacing.xxs,
                              ),
                              child: Center(
                                widthFactor: 1.0,
                                child: Text(
                                  term,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: textTheme.labelLarge?.copyWith(
                                    color: colors.inkPrimary,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      TrashlyIconButton(
                        icon: Icons.close,
                        semanticLabel: 'Remove $term',
                        iconSize: 16,
                        visualSize: 28,
                        iconColor: colors.inkMuted,
                        onPressed: () => onRemoveTerm(term),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
