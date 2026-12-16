import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import 'trashly_logo.dart';

/// Trashly logo mark + editorial wordmark using the bundled asset logo.
class TrashlyWordmark extends StatelessWidget {
  const TrashlyWordmark({
    super.key,
    this.markSize = 36.0,
    this.showLabel = true,
    this.fontSize,
    this.accentColor,
  });

  final double markSize;
  final bool showLabel;
  final double? fontSize;
  final Color? accentColor;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final textStyle = (Theme.of(context).textTheme.titleMedium ??
            const TextStyle(fontSize: 17, fontWeight: FontWeight.w700))
        .copyWith(
      fontSize: fontSize,
      fontWeight: FontWeight.w700,
      letterSpacing: -0.4,
      color: colors.inkPrimary,
    );

    return Semantics(
      label: 'Trashly',
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          TrashlyLogoMark(size: markSize),
          if (showLabel) ...<Widget>[
            const SizedBox(width: AppSpacing.xs),
            Flexible(
              child: Text(
                'Trashly',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textStyle,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
