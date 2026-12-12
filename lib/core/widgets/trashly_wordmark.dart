import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/app_radius.dart';
import '../theme/app_spacing.dart';

/// Geometric Trashly monogram + editorial wordmark (zero external assets).
class TrashlyWordmark extends StatelessWidget {
  const TrashlyWordmark({
    super.key,
    this.markSize = 32.0,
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
    final resolvedAccent = accentColor ?? colors.primaryAction;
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
          SizedBox.square(
            dimension: markSize,
            child: CustomPaint(
              painter: _TrashlyMarkPainter(
                surfaceColor: colors.surface,
                borderColor: colors.borderSubtle,
                strokeColor: colors.inkPrimary,
                accentColor: resolvedAccent,
              ),
            ),
          ),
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

class _TrashlyMarkPainter extends CustomPainter {
  const _TrashlyMarkPainter({
    required this.surfaceColor,
    required this.borderColor,
    required this.strokeColor,
    required this.accentColor,
  });

  final Color surfaceColor;
  final Color borderColor;
  final Color strokeColor;
  final Color accentColor;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(
      rect.deflate(0.75),
      const Radius.circular(AppRadius.sm),
    );

    final fillPaint = Paint()
      ..color = surfaceColor
      ..style = PaintingStyle.fill;
    canvas.drawRRect(rrect, fillPaint);

    final borderPaint = Paint()
      ..color = borderColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.25;
    canvas.drawRRect(rrect, borderPaint);

    final letterPaint = Paint()
      ..color = strokeColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.width * 0.11
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    // Top bar of geometric T
    final topY = size.height * 0.30;
    canvas.drawLine(
      Offset(size.width * 0.24, topY),
      Offset(size.width * 0.76, topY),
      letterPaint,
    );

    // Stem of geometric T
    canvas.drawLine(
      Offset(size.width * 0.50, topY),
      Offset(size.width * 0.50, size.height * 0.75),
      letterPaint,
    );

    // Editorial accent slash dot at bottom-right
    final accentPaint = Paint()
      ..color = accentColor
      ..style = PaintingStyle.fill;
    canvas.drawCircle(
      Offset(size.width * 0.73, size.height * 0.71),
      size.width * 0.075,
      accentPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _TrashlyMarkPainter oldDelegate) {
    return surfaceColor != oldDelegate.surfaceColor ||
        borderColor != oldDelegate.borderColor ||
        strokeColor != oldDelegate.strokeColor ||
        accentColor != oldDelegate.accentColor;
  }
}
