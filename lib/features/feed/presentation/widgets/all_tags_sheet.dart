import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/trashly_action_sheet.dart';

/// Modal bottom sheet displaying all campus search tags with >= 48dp hitboxes.
class AllTagsSheet extends StatelessWidget {
  const AllTagsSheet({
    super.key,
    required this.tags,
    required this.onSelectTag,
    this.embeddedInFrame = false,
  });

  final List<String> tags;
  final ValueChanged<String> onSelectTag;
  final bool embeddedInFrame;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final textTheme = Theme.of(context).textTheme;
    final chips = Wrap(
      spacing: AppSpacing.xs,
      runSpacing: AppSpacing.xs,
      children: tags
          .map(
            (tag) => Material(
              color: TrashlyMenuSurface.groupBackground(context),
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: AppRadius.pillAll,
                side: BorderSide(
                  color: TrashlyMenuSurface.groupBorder(context),
                  width: 1,
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () {
                  Navigator.of(context).pop();
                  onSelectTag(tag);
                },
                borderRadius: AppRadius.pillAll,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    minWidth: AppSpacing.minTouchTarget,
                    minHeight: AppSpacing.minTouchTarget,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                      vertical: AppSpacing.xs,
                    ),
                    child: Center(
                      widthFactor: 1.0,
                      child: Text(
                        tag,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.labelLarge?.copyWith(
                          color: colors.inkPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          )
          .toList(growable: false),
    );

    if (embeddedInFrame) {
      return Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.xs),
        child: chips,
      );
    }

    return TrashlySheetFrame(
      title: 'All Campus Tags',
      subtitle: 'Tap a tag to filter matching threads',
      showCloseButton: true,
      closeSemanticLabel: 'Close tags sheet',
      child: chips,
    );
  }
}
