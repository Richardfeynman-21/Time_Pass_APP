import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';

/// Stitch Trashly mascot speech-bubble mark rendered via [CustomPainter].
class TrashlyLogoMark extends StatelessWidget {
  const TrashlyLogoMark({
    super.key,
    this.size = 28.0,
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
      child: CustomPaint(
        painter: _TrashlyLogoPainter(
          primaryColor: colors.brandRed,
          shadeColor: colors.brandRedShade,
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
    this.markSize = 28.0,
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

class _TrashlyLogoPainter extends CustomPainter {
  const _TrashlyLogoPainter({
    required this.primaryColor,
    required this.shadeColor,
  });

  final Color primaryColor;
  final Color shadeColor;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    // Map Stitch SVG viewBox="48 28 416 420"
    final sx = size.width / 416.0;
    final sy = size.height / 420.0;
    canvas.scale(sx, sy);
    canvas.translate(-48.0, -28.0);

    final primaryPaint = Paint()
      ..color = primaryColor
      ..style = PaintingStyle.fill;

    final shadePaint = Paint()
      ..color = shadeColor
      ..style = PaintingStyle.fill;

    // 1. Antenna stem
    final antennaPath = Path()
      ..moveTo(381.639, 60.9066)
      ..cubicTo(385.497, 59.0867, 390.188, 60.5635, 392.116, 64.2042)
      ..cubicTo(394.044, 67.845, 392.48, 72.2729, 388.623, 74.0932)
      ..cubicTo(362.187, 86.5697, 342.43, 111.823, 332.358, 153.65)
      ..cubicTo(331.402, 157.62, 327.217, 160.107, 323.012, 159.205)
      ..cubicTo(318.806, 158.303, 316.171, 154.353, 317.127, 150.383)
      ..cubicTo(327.879, 105.729, 349.769, 75.9475, 381.639, 60.9066)
      ..close();
    canvas.drawPath(antennaPath, primaryPaint);

    // 2. Antenna bulb
    canvas.drawOval(
      Rect.fromCenter(
        center: const Offset(389.296, 65.5344),
        width: 56.224,
        height: 53.0688,
      ),
      primaryPaint,
    );

    // 3. Speech bubble shell (even-odd cutout)
    final bubblePath = Path()..fillType = PathFillType.evenOdd;
    // Inner loop
    bubblePath
      ..moveTo(415.326, 258.154)
      ..cubicTo(415.326, 207.718, 371.931, 166.758, 318.496, 166.758)
      ..lineTo(193.505, 166.758)
      ..cubicTo(149.386, 166.645, 110.764, 194.697, 99.5766, 234.979)
      ..cubicTo(88.5641, 274.632, 106.878, 316.266, 144.181, 336.949)
      ..lineTo(145.97, 337.919)
      ..lineTo(146.438, 338.174)
      ..cubicTo(151.223, 340.884, 154.385, 345.575, 154.942, 350.836)
      ..cubicTo(155.972, 360.551, 155.676, 370.852, 154.164, 381.561)
      ..cubicTo(162.469, 374.035, 171.221, 365.178, 180.114, 355.386)
      ..lineTo(180.763, 354.71)
      ..cubicTo(184.092, 351.424, 188.709, 349.55, 193.554, 349.55)
      ..lineTo(318.496, 349.55)
      ..cubicTo(371.931, 349.55, 415.326, 308.591, 415.326, 258.154)
      ..close();

    // Outer loop
    bubblePath
      ..moveTo(450.726, 258.154)
      ..cubicTo(450.726, 327.045, 391.482, 382.964, 318.496, 382.964)
      ..lineTo(201.611, 382.964)
      ..cubicTo(190.501, 394.827, 179.275, 405.647, 168.443, 414.508)
      ..cubicTo(156.169, 424.549, 143.126, 433.149, 130.432, 437.142)
      ..cubicTo(123.934, 439.186, 116.77, 437.509, 112.038, 432.835)
      ..cubicTo(107.306, 428.161, 105.856, 421.329, 108.315, 415.295)
      ..cubicTo(116.534, 395.125, 120.228, 377.098, 120.146, 362.155)
      ..cubicTo(73.3344, 332.874, 50.9082, 278.448, 65.3334, 226.506)
      ..cubicTo(80.6066, 171.512, 133.325, 133.212, 193.554, 133.346)
      ..lineTo(193.554, 133.344)
      ..lineTo(318.496, 133.344)
      ..cubicTo(391.482, 133.344, 450.726, 189.264, 450.726, 258.154)
      ..close();

    canvas.drawPath(bubblePath, primaryPaint);

    // 4. Top-left shading arc
    final topShade = Path()
      ..moveTo(62.3639, 242.43)
      ..cubicTo(64.4462, 217.861, 78.889, 188.709, 99.2834, 170.576)
      ..cubicTo(129, 144.155, 156.07, 134.327, 187.306, 133.344)
      ..lineTo(231.036, 133.344)
      ..cubicTo(145.659, 148.086, 97.7641, 195.258, 62.3639, 242.43)
      ..close();
    canvas.drawPath(topShade, shadePaint);

    // 5. Bottom-right shading arc
    final bottomShade = Path()
      ..moveTo(450.726, 252.258)
      ..cubicTo(451.767, 289.603, 445.015, 310.664, 420.531, 337.758)
      ..cubicTo(390.337, 371.171, 352.854, 382.965, 321.942, 382.965)
      ..lineTo(248.736, 382.965)
      ..cubicTo(356.966, 379.258, 408.037, 333.827, 450.726, 252.258)
      ..close();
    canvas.drawPath(bottomShade, shadePaint);

    // 6. Three speech dots
    for (final cx in const <double>[183.141, 256.024, 328.907]) {
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(cx, 259.137),
          width: 39.565,
          height: 37.345,
        ),
        primaryPaint,
      );
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _TrashlyLogoPainter oldDelegate) {
    return primaryColor != oldDelegate.primaryColor ||
        shadeColor != oldDelegate.shadeColor;
  }
}
