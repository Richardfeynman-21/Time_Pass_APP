import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';

/// Canonical asset path for the Trashly mascot logo in light mode.
const String kTrashlyLogoAssetPath = 'assets/images/Trashly.png';

/// Canonical SVG asset path for the Trashly mascot logo in dark mode.
const String kTrashlyDarkLogoAssetPath = 'assets/images/Trashly_dark.svg';

/// Trashly mascot logo rendered from the light PNG or dark SVG asset.
class TrashlyLogoMark extends StatelessWidget {
  const TrashlyLogoMark({
    super.key,
    this.size = 34.0,
    this.showGlow = false,
  });

  final double size;
  final bool showGlow;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    Widget mark = SizedBox.square(
      dimension: size,
      child: isDark
          ? ClipRRect(
              borderRadius: BorderRadius.circular(size * 0.22),
              child: SvgPicture.asset(
                kTrashlyDarkLogoAssetPath,
                width: size,
                height: size,
                fit: BoxFit.contain,
                placeholderBuilder: (_) => Icon(
                  Icons.chat_bubble_rounded,
                  size: size * 0.82,
                  color: colors.brandRed,
                ),
              ),
            )
          : Image.asset(
              kTrashlyLogoAssetPath,
              width: size,
              height: size,
              fit: BoxFit.contain,
              filterQuality: FilterQuality.medium,
              errorBuilder: (_, _, _) => Icon(
                Icons.chat_bubble_rounded,
                size: size * 0.82,
                color: colors.brandRed,
              ),
            ),
    );

    if (showGlow) {
      mark = DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: colors.brandRed.withValues(alpha: isDark ? 0.32 : 0.18),
              blurRadius: isDark ? 20 : 14,
              offset: isDark ? Offset.zero : const Offset(0, 6),
            ),
          ],
        ),
        child: mark,
      );
    }

    return Semantics(
      label: 'Trashly logo',
      image: true,
      child: mark,
    );
  }
}

/// Stitch Trashly logo + ExtraBold `Nunito` wordmark.
class TrashlyBrandWordmark extends StatelessWidget {
  const TrashlyBrandWordmark({
    super.key,
    this.markSize = 34.0,
    this.fontSize = 18.0,
    this.title,
    this.showLogo = true,
  });

  final double markSize;
  final double fontSize;
  final String? title;
  final bool showLogo;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final labelText = title ?? 'Trashly';
    final style = title == null
        ? AppTypography.nunitoWordmark(
            fontSize: fontSize,
            color: colors.inkPrimary,
          )
        : (Theme.of(context).textTheme.titleMedium ??
                TextStyle(fontSize: fontSize, fontWeight: FontWeight.w600))
            .copyWith(
            fontSize: fontSize,
            color: colors.inkPrimary,
            fontWeight: FontWeight.w600,
          );

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (showLogo) ...<Widget>[
          TrashlyLogoMark(size: markSize),
          const SizedBox(width: AppSpacing.xs),
        ],
        Flexible(
          child: Text(
            labelText,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: style,
          ),
        ),
      ],
    );
  }
}
