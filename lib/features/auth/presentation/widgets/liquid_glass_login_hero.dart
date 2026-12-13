import 'dart:async' show unawaited;
import 'dart:io' show Platform;
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

bool get _isFlutterTest =>
    !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');

/// 3D frosted-glass Trashly speech-bubble mascot framed by drifting
/// blurred anonymous campus whispers, matching the Light & Dark HTML specs.
class LiquidGlassLoginHero extends StatefulWidget {
  const LiquidGlassLoginHero({
    super.key,
    this.compact = false,
  });

  final bool compact;

  @override
  State<LiquidGlassLoginHero> createState() => _LiquidGlassLoginHeroState();
}

class _LiquidGlassLoginHeroState extends State<LiquidGlassLoginHero>
    with SingleTickerProviderStateMixin {
  AnimationController? _controller;

  @override
  void initState() {
    super.initState();
    if (!_isFlutterTest) {
      _controller = AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 6400),
      );
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final controller = _controller;
    if (controller == null) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      controller.stop();
    } else if (!controller.isAnimating) {
      unawaited(controller.repeat());
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final disableAnimations =
        _controller == null || MediaQuery.disableAnimationsOf(context);
    final animation = _controller ?? const AlwaysStoppedAnimation<double>(0);

    final heroHeight = widget.compact ? 88.0 : 232.0;
    final mascotSize = widget.compact
        ? (isDark ? 60.0 : 62.0)
        : (isDark ? 150.0 : 158.0);

    return SizedBox(
      width: double.infinity,
      height: heroHeight,
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: <Widget>[
          // Drifting blurred campus whispers at varying depths.
          Positioned.fill(
            child: IgnorePointer(
              child: AnimatedBuilder(
                animation: animation,
                builder: (context, _) {
                  final phase = disableAnimations
                      ? 0.0
                      : animation.value * 2 * math.pi;
                  final offsetA = -3.5 * (1 - math.cos(phase)) / 2;
                  final offsetB = 3.5 * (1 - math.cos(phase + 0.8)) / 2;

                  return Stack(
                    clipBehavior: Clip.none,
                    children: <Widget>[
                      _WhisperChip(
                        text: 'Who ate my maggi from 1.8k??',
                        top: 6,
                        left: -4,
                        angleDeg: -3,
                        blurSigma: 0.7,
                        dx: isDark ? -offsetA * 0.4 : 0,
                        dy: offsetA,
                        opacity: isDark ? 0.72 : 0.82,
                        fontSize: 11,
                        isDark: isDark,
                      ),
                      _WhisperChip(
                        text: 'Prof said “not in exam”...',
                        top: 22,
                        right: -4,
                        angleDeg: 2,
                        blurSigma: 1.0,
                        dx: isDark ? offsetB * 0.4 : 0,
                        dy: offsetB,
                        opacity: isDark ? 0.58 : 0.70,
                        fontSize: 11,
                        isDark: isDark,
                      ),
                      _WhisperChip(
                        text: '10/10 at Nescafe ;)',
                        top: heroHeight * 0.43,
                        left: -8,
                        angleDeg: 1,
                        blurSigma: 0.4,
                        dx: isDark ? offsetB * 0.3 : 0,
                        dy: offsetB,
                        opacity: isDark ? 0.76 : 0.86,
                        fontSize: 11,
                        isDark: isDark,
                      ),
                      _WhisperChip(
                        text: 'Hostel Wi-Fi died again',
                        top: heroHeight * 0.47,
                        right: -8,
                        angleDeg: -2,
                        blurSigma: 0.85,
                        dx: isDark ? -offsetA * 0.3 : 0,
                        dy: offsetA,
                        opacity: isDark ? 0.60 : 0.70,
                        fontSize: 11,
                        isDark: isDark,
                      ),
                      _WhisperChip(
                        text: '2 AM guitar in Mega >',
                        bottom: 12,
                        left: 4,
                        angleDeg: 2,
                        blurSigma: 1.1,
                        dx: isDark ? -offsetA * 0.2 : 0,
                        dy: offsetA,
                        opacity: isDark ? 0.54 : 0.65,
                        fontSize: 10.5,
                        isDark: isDark,
                      ),
                      _WhisperChip(
                        text: 'CGPA is just a number',
                        bottom: 10,
                        right: 0,
                        angleDeg: -1,
                        blurSigma: 0.75,
                        dx: isDark ? offsetB * 0.25 : 0,
                        dy: offsetB,
                        opacity: isDark ? 0.64 : 0.74,
                        fontSize: 10.5,
                        isDark: isDark,
                      ),
                    ],
                  );
                },
              ),
            ),
          ),

          // Centered 3D Frosted-Glass Bubble + Caustic Shadow.
          AnimatedBuilder(
            animation: animation,
            builder: (context, child) {
              final dy = disableAnimations
                  ? 0.0
                  : -4.0 * math.sin(animation.value * 2 * math.pi);
              return Transform.translate(
                offset: Offset(0, dy),
                child: child,
              );
            },
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Stack(
                  alignment: Alignment.center,
                  children: <Widget>[
                    // Soft crimson & caustic aura behind the glass body.
                    Container(
                      width: mascotSize * 0.82,
                      height: mascotSize * 0.82,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        boxShadow: <BoxShadow>[
                          BoxShadow(
                            color: const Color(0xFFE5232F).withValues(
                              alpha: isDark ? 0.42 : 0.28,
                            ),
                            blurRadius: 38,
                            spreadRadius: isDark ? 2 : 0,
                          ),
                          if (!isDark)
                            BoxShadow(
                              color: Colors.white.withValues(alpha: 0.65),
                              blurRadius: 22,
                            ),
                        ],
                      ),
                    ),
                    SizedBox.square(
                      dimension: mascotSize,
                      child: RepaintBoundary(
                        child: CustomPaint(
                          painter: _FrostedGlassMascotPainter(isDark: isDark),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                // Caustic crimson & soft highlight reflection beneath mascot.
                if (!widget.compact) ...<Widget>[
                  Container(
                    width: 118,
                    height: 12,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(999),
                      gradient: RadialGradient(
                        colors: <Color>[
                          const Color(0xFFE5232F).withValues(
                            alpha: isDark ? 0.34 : 0.24,
                          ),
                          Colors.transparent,
                        ],
                      ),
                    ),
                  ),
                  Transform.translate(
                    offset: const Offset(0, -8),
                    child: Container(
                      width: 68,
                      height: 5,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(999),
                        color: isDark
                            ? Colors.white.withValues(alpha: 0.16)
                            : const Color(0xFFE5232F).withValues(alpha: 0.14),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _WhisperChip extends StatelessWidget {
  const _WhisperChip({
    required this.text,
    this.top,
    this.bottom,
    this.left,
    this.right,
    required this.angleDeg,
    required this.blurSigma,
    required this.dx,
    required this.dy,
    required this.opacity,
    required this.fontSize,
    required this.isDark,
  });

  final String text;
  final double? top;
  final double? bottom;
  final double? left;
  final double? right;
  final double angleDeg;
  final double blurSigma;
  final double dx;
  final double dy;
  final double opacity;
  final double fontSize;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return Positioned(
      top: top,
      bottom: bottom,
      left: left,
      right: right,
      child: Transform.translate(
        offset: Offset(dx, dy),
        child: Transform.rotate(
          angle: angleDeg * math.pi / 180.0,
          child: Opacity(
            opacity: opacity,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: BackdropFilter(
                filter: ui.ImageFilter.blur(sigmaX: 8, sigmaY: 8),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.045)
                        : Colors.white.withValues(alpha: 0.68),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: isDark
                          ? Colors.white.withValues(alpha: 0.10)
                          : Colors.white.withValues(alpha: 0.88),
                    ),
                    boxShadow: <BoxShadow>[
                      BoxShadow(
                        color: isDark
                            ? Colors.black.withValues(alpha: 0.35)
                            : const Color(0xFF0F172A).withValues(alpha: 0.05),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: ImageFiltered(
                    imageFilter: ui.ImageFilter.blur(
                      sigmaX: blurSigma * 0.45,
                      sigmaY: blurSigma * 0.45,
                    ),
                    child: Text(
                      text,
                      style: TextStyle(
                        fontSize: fontSize,
                        fontWeight: FontWeight.w500,
                        height: 1.25,
                        color: isDark
                            ? Colors.white.withValues(alpha: 0.72)
                            : const Color(0xFF333B4D).withValues(alpha: 0.78),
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
  }
}

class _FrostedGlassMascotPainter extends CustomPainter {
  const _FrostedGlassMascotPainter({required this.isDark});

  final bool isDark;

  Path _buildBubblePath({double dy = 0}) {
    return Path()
      ..moveTo(56, 56 + dy)
      ..lineTo(144, 56 + dy)
      ..cubicTo(161.673, 56 + dy, 176, 70.3269 + dy, 176, 88 + dy)
      ..lineTo(176, 126 + dy)
      ..cubicTo(176, 143.673 + dy, 161.673, 158 + dy, 144, 158 + dy)
      ..lineTo(83, 158 + dy)
      ..lineTo(52, 178 + dy)
      ..cubicTo(49.5, 179.6 + dy, 46.3, 177.3 + dy, 47, 174.4 + dy)
      ..lineTo(53.5, 151.5 + dy)
      ..cubicTo(37.8, 145.6 + dy, 24, 134 + dy, 24, 114 + dy)
      ..lineTo(24, 88 + dy)
      ..cubicTo(24, 70.3269 + dy, 38.3269, 56 + dy, 56, 56 + dy)
      ..close();
  }

  Path _buildInnerRimPath() {
    return Path()
      ..moveTo(58, 61.5)
      ..lineTo(142, 61.5)
      ..cubicTo(157.188, 61.5, 169.5, 73.812, 169.5, 89)
      ..lineTo(169.5, 124)
      ..cubicTo(169.5, 139.188, 157.188, 151.5, 142, 151.5)
      ..lineTo(81.5, 151.5)
      ..lineTo(55.5, 168.5)
      ..lineTo(59.8, 147.5)
      ..cubicTo(43.5, 142.5, 30.5, 131.5, 30.5, 113)
      ..lineTo(30.5, 89)
      ..cubicTo(30.5, 73.812, 42.812, 61.5, 58, 61.5)
      ..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 200.0, size.height / 200.0);

    // 1. 3D Antenna stem
    final rimGradient = ui.Gradient.linear(
      const Offset(25, 25),
      const Offset(175, 175),
      isDark
          ? <Color>[
              Colors.white.withValues(alpha: 0.92),
              const Color(0xFFFFB3B8).withValues(alpha: 0.45),
              Colors.white.withValues(alpha: 0.12),
              const Color(0xFFFF5A65).withValues(alpha: 0.58),
            ]
          : <Color>[
              Colors.white,
              const Color(0xFFFFE3E5).withValues(alpha: 0.85),
              const Color(0xFFFF8C94).withValues(alpha: 0.45),
              Colors.white.withValues(alpha: 0.72),
            ],
      const <double>[0.0, 0.30, 0.68, 1.0],
    );

    canvas.drawLine(
      const Offset(100, 56),
      const Offset(100, 29),
      Paint()
        ..color = isDark ? Colors.white.withValues(alpha: 0.82) : Colors.white.withValues(alpha: 0.85)
        ..shader = isDark ? rimGradient : null
        ..strokeWidth = isDark ? 7.0 : 8.5
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawLine(
      const Offset(100, 56),
      const Offset(100, 29),
      Paint()
        ..color = const Color(0xFFE5232F).withValues(alpha: isDark ? 0.55 : 1.0)
        ..strokeWidth = isDark ? 3.5 : 4.5
        ..strokeCap = StrokeCap.round,
    );
    if (!isDark) {
      canvas.drawLine(
        const Offset(98.5, 52),
        const Offset(98.5, 31),
        Paint()
          ..color = Colors.white.withValues(alpha: 0.55)
          ..strokeWidth = 1.4
          ..strokeCap = StrokeCap.round,
      );
    }

    // 2. Antenna tip orb + halo
    final orbCenter = isDark ? const Offset(100, 24) : const Offset(100, 23);
    canvas.drawCircle(
      orbCenter,
      isDark ? 11.0 : 11.5,
      Paint()
        ..color = const Color(0xFFE5232F).withValues(
          alpha: isDark ? 0.28 : 0.16,
        ),
    );
    final orbRadius = isDark ? 7.5 : 8.0;
    canvas.drawCircle(
      orbCenter,
      orbRadius,
      Paint()
        ..shader = ui.Gradient.radial(
          orbCenter + const Offset(-2.4, -2.8),
          orbRadius * 1.45,
          isDark
              ? const <Color>[
                  Colors.white,
                  Color(0xFFFF5A65),
                  Color(0xFFA80E1A),
                ]
              : const <Color>[
                  Colors.white,
                  Color(0xFFFF7A83),
                  Color(0xFFE5232F),
                  Color(0xFF9E0B15),
                ],
          isDark
              ? const <double>[0.0, 0.38, 1.0]
              : const <double>[0.0, 0.32, 0.78, 1.0],
        ),
    );
    canvas.drawCircle(
      orbCenter,
      orbRadius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = isDark ? 1.2 : 1.6
        ..color = Colors.white.withValues(alpha: isDark ? 0.7 : 1.0),
    );
    if (!isDark) {
      canvas.drawCircle(
        const Offset(97.2, 20.2),
        2.2,
        Paint()..color = Colors.white.withValues(alpha: 0.95),
      );
    }

    // 3. Extruded back glass thickness layer (light mode).
    if (!isDark) {
      canvas.drawPath(
        _buildBubblePath(dy: 4),
        Paint()..color = const Color(0xFF8C0B14).withValues(alpha: 0.32),
      );
    }

    // 4. Main frosted glass bubble body.
    final bubblePath = _buildBubblePath();
    final bodyShader = ui.Gradient.radial(
      const Offset(72, 92),
      118,
      isDark
          ? <Color>[
              const Color(0xFFFF6B74).withValues(alpha: 0.72),
              const Color(0xFFE5232F).withValues(alpha: 0.52),
              const Color(0xFF7A0B14).withValues(alpha: 0.68),
              const Color(0xFF2D070C).withValues(alpha: 0.82),
            ]
          : <Color>[
              const Color(0xFFFF9AA0).withValues(alpha: 0.92),
              const Color(0xFFF0323E).withValues(alpha: 0.86),
              const Color(0xFFC81420).withValues(alpha: 0.92),
              const Color(0xFF8A0913).withValues(alpha: 0.96),
            ],
      isDark
          ? const <double>[0.0, 0.45, 0.85, 1.0]
          : const <double>[0.0, 0.35, 0.78, 1.0],
    );
    canvas.drawPath(bubblePath, Paint()..shader = bodyShader);

    // 5. Volumetric ruby inner core glow.
    canvas.save();
    canvas.clipPath(bubblePath);
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(102, 112), width: 112, height: 72),
      Paint()
        ..shader = ui.Gradient.radial(
          const Offset(102, 112),
          56,
          <Color>[
            (isDark ? const Color(0xFFFF4754) : const Color(0xFFFF5E68))
                .withValues(alpha: isDark ? 0.88 : 0.85),
            const Color(0xFFE5232F).withValues(alpha: 0.35),
            const Color(0xFFE5232F).withValues(alpha: 0.0),
          ],
          const <double>[0.0, 0.62, 1.0],
        ),
    );

    // 6. Glossy curved top-left specular dome.
    final sheenPath = Path()
      ..moveTo(37, 86)
      ..cubicTo(37, 70, 49, 61, 65, 61)
      ..lineTo(133, 61)
      ..cubicTo(145, 61, 154, 66, 158, 74)
      ..cubicTo(143, 82, 115, 86, 84, 88)
      ..cubicTo(61, 90, 46, 97, 37, 107)
      ..close();
    canvas.drawPath(
      sheenPath,
      Paint()
        ..shader = ui.Gradient.linear(
          const Offset(48, 54),
          const Offset(132, 108),
          <Color>[
            Colors.white.withValues(alpha: isDark ? 0.62 : 0.78),
            Colors.white.withValues(alpha: isDark ? 0.14 : 0.22),
            Colors.white.withValues(alpha: 0.0),
          ],
          const <double>[0.0, 0.48, 1.0],
        ),
    );

    // Subtle lower bounce light + top-right edge glint.
    if (!isDark) {
      final bouncePath = Path()
        ..moveTo(72, 149)
        ..lineTo(141, 149)
        ..cubicTo(150, 149, 158, 145, 163, 139)
        ..cubicTo(159, 148, 149, 153, 137, 153)
        ..lineTo(78, 153)
        ..close();
      canvas.drawPath(
        bouncePath,
        Paint()
          ..shader = ui.Gradient.linear(
            const Offset(100, 138),
            const Offset(100, 160),
            <Color>[
              Colors.white.withValues(alpha: 0),
              const Color(0xFFFFD1D4).withValues(alpha: 0.42),
            ],
          ),
      );
      canvas.drawPath(
        Path()
          ..moveTo(150, 65)
          ..quadraticBezierTo(164, 70, 169, 89),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = 2.0
          ..color = Colors.white.withValues(alpha: 0.72),
      );
    }
    canvas.restore();

    // 7. Outer bevel rim highlight & inner recessed thickness rim.
    canvas.drawPath(
      bubblePath,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = isDark ? 2.6 : 3.0
        ..strokeJoin = StrokeJoin.round
        ..shader = rimGradient,
    );
    canvas.drawPath(
      _buildInnerRimPath(),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = isDark ? 1.0 : 1.2
        ..color = Colors.white.withValues(alpha: isDark ? 0.16 : 0.36),
    );

    // 8. Sculpted expressive eyes & cheeky smile.
    final eyeShadowPaint = Paint()
      ..color = const Color(0xFF7A060E).withValues(alpha: 0.25)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.5);
    final leftEye = RRect.fromRectAndRadius(
      const Rect.fromLTWH(72, 95, 13.5, 20),
      const Radius.circular(6.75),
    );
    final rightEye = RRect.fromRectAndRadius(
      const Rect.fromLTWH(114.5, 95, 13.5, 20),
      const Radius.circular(6.75),
    );
    final smilePath = Path()
      ..moveTo(87, 125.5)
      ..quadraticBezierTo(100, 132, 113, 125.5);

    if (!isDark) {
      canvas.drawRRect(leftEye.shift(const Offset(0, 2)), eyeShadowPaint);
      canvas.drawRRect(rightEye.shift(const Offset(0, 2)), eyeShadowPaint);
      canvas.drawPath(
        smilePath.shift(const Offset(0, 2)),
        eyeShadowPaint
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4.6
          ..strokeCap = StrokeCap.round,
      );
    }

    final eyeFill = Paint()
      ..color = Colors.white.withValues(alpha: isDark ? 0.95 : 1.0);
    canvas.drawRRect(leftEye, eyeFill);
    canvas.drawRRect(rightEye, eyeFill);
    canvas.drawPath(
      smilePath,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4.6
        ..strokeCap = StrokeCap.round
        ..color = Colors.white.withValues(alpha: isDark ? 0.92 : 1.0),
    );

    final glintPaint = Paint()
      ..color = isDark ? const Color(0xFFFFE0E2) : const Color(0xFFFFE8EA);
    canvas.drawCircle(const Offset(76, 100), 2.1, glintPaint);
    canvas.drawCircle(const Offset(118.5, 100), 2.1, glintPaint);

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _FrostedGlassMascotPainter oldDelegate) =>
      oldDelegate.isDark != isDark;
}
