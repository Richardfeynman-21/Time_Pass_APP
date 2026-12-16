import 'dart:async' show unawaited;
import 'dart:io' show Platform;
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_typography.dart';

bool get _isFlutterTest =>
    !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');

/// Choreographed Trashly splash overlay synchronized with backend startup.
///
/// Replicates the Light & Dark Origami Graduation-Cap + Speech-Bubble splash
/// choreography:
/// 1. Entrance: origami bubble scales/rises in, graduation cap drops onto it,
///    and the `Trashly` wordmark + `"Made for NIT Warangal"` footer rise in.
/// 2. Holding (while backend bootstrap runs): gentle breathing motion on the
///    mascot.
/// 3. Exit (when [isExiting] flips true): cap lifts, bubble expands, and the
///    splash fades/scales out to reveal the underlying app or skeleton feed.
class TrashlySplashOverlay extends StatefulWidget {
  const TrashlySplashOverlay({
    super.key,
    required this.isExiting,
    required this.onExited,
    this.onEntranceCompleted,
    this.forceAnimateInTest = false,
  });

  final bool isExiting;
  final VoidCallback onExited;
  final VoidCallback? onEntranceCompleted;

  /// Allows animation unit tests to exercise the full Ticker choreography even
  /// under `FLUTTER_TEST`.
  @visibleForTesting
  final bool forceAnimateInTest;

  @override
  State<TrashlySplashOverlay> createState() => _TrashlySplashOverlayState();
}

class _TrashlySplashOverlayState extends State<TrashlySplashOverlay>
    with TickerProviderStateMixin {
  late final AnimationController _entranceController;
  late final AnimationController _exitController;
  AnimationController? _breatheController;
  bool _exitStarted = false;
  bool _entranceNotified = false;

  bool get _shouldPauseInfiniteLoop =>
      _isFlutterTest && !widget.forceAnimateInTest;

  @override
  void initState() {
    super.initState();
    _entranceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    _exitController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 480),
    );

    if (!_shouldPauseInfiniteLoop) {
      _breatheController = AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 3200),
      );
    }

    _entranceController.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        _notifyEntranceCompleted();
        final breathe = _breatheController;
        if (breathe != null &&
            mounted &&
            !_exitStarted &&
            !MediaQuery.disableAnimationsOf(context)) {
          unawaited(breathe.repeat());
        }
      }
    });

    _exitController.addStatusListener((status) {
      if (status == AnimationStatus.completed && mounted) {
        widget.onExited();
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (reduceMotion) {
      _entranceController.value = 1.0;
      _breatheController?.stop();
      _notifyEntranceCompleted();
    } else if (!_entranceController.isAnimating &&
        _entranceController.status != AnimationStatus.completed) {
      unawaited(_entranceController.forward());
    }

    if (widget.isExiting && !_exitStarted) {
      _startExit();
    }
  }

  @override
  void didUpdateWidget(covariant TrashlySplashOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isExiting && !_exitStarted) {
      _startExit();
    }
  }

  void _notifyEntranceCompleted() {
    if (_entranceNotified) return;
    _entranceNotified = true;
    widget.onEntranceCompleted?.call();
  }

  void _startExit() {
    _exitStarted = true;
    _breatheController?.stop();
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    _exitController.duration = Duration(
      milliseconds: reduceMotion ? 180 : 480,
    );
    unawaited(_exitController.forward());
  }

  @override
  void dispose() {
    _entranceController.dispose();
    _breatheController?.dispose();
    _exitController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    final bgColor =
        isDark ? const Color(0xFF07080D) : const Color(0xFFF5F6FA);
    final wordmarkPrimaryColor =
        isDark ? const Color(0xFFFFFFFF) : const Color(0xFF131D36);
    const capColor = Color(0xFF131D36);
    final capStrokeColor =
        isDark ? Colors.white.withValues(alpha: 0.28) : null;
    final tasselColor =
        isDark ? const Color(0xFF9AA2B5) : const Color(0xFF131D36);
    final footerColor =
        isDark ? const Color(0xFF9AA2B5) : const Color(0xFF4B5366);
    const roseAccent = Color(0xFFFF4783);

    final entrance = _entranceController;
    final exit = _exitController;
    final breathe = _breatheController ?? const AlwaysStoppedAnimation<double>(0);

    return Semantics(
      label: 'Loading Trashly',
      liveRegion: true,
      child: AnimatedBuilder(
        animation: Listenable.merge(<Listenable>[entrance, breathe, exit]),
        builder: (context, _) {
          final exitT = Curves.easeInOutCubic.transform(exit.value);
          final overlayOpacity = (1.0 - exitT).clamp(0.0, 1.0);
          final overlayScale = reduceMotion ? 1.0 : (1.0 + (0.12 * exitT));

          // Bubble entrance: 0.0 -> 0.72
          final bubbleT = reduceMotion
              ? 1.0
              : _intervalProgress(entrance.value, 0.0, 0.72);
          final bubbleScaleIn = reduceMotion
              ? 1.0
              : _threePointValue(
                  bubbleT,
                  start: 0.72,
                  midTime: 0.65,
                  midValue: 1.04,
                  end: 1.0,
                );
          final bubbleDyIn = reduceMotion
              ? 0.0
              : _threePointValue(
                  bubbleT,
                  start: 18.0,
                  midTime: 0.65,
                  midValue: -2.0,
                  end: 0.0,
                );
          final bubbleOpacity = reduceMotion
              ? 1.0
              : (bubbleT / 0.5).clamp(0.0, 1.0);

          // Cap drop: 0.15 -> 0.95
          final capT = reduceMotion
              ? 1.0
              : _intervalProgress(entrance.value, 0.15, 0.95);
          final capDyIn = reduceMotion
              ? 0.0
              : _fourPointTween(
                  capT,
                  -42.0,
                  0.55,
                  4.0,
                  0.80,
                  -2.0,
                  0.0,
                );
          final capAngleDeg = reduceMotion
              ? 0.0
              : _fourPointTween(
                  capT,
                  -8.0,
                  0.55,
                  2.0,
                  0.80,
                  -0.8,
                  0.0,
                );
          final capScaleIn = reduceMotion
              ? 1.0
              : _fourPointTween(
                  capT,
                  0.92,
                  0.55,
                  1.02,
                  0.80,
                  1.0,
                  1.0,
                );
          final capOpacity = reduceMotion
              ? 1.0
              : (capT / 0.45).clamp(0.0, 1.0);

          // Wordmark rise: 0.35 -> 0.96
          final wordmarkT = reduceMotion
              ? 1.0
              : Curves.easeOutCubic.transform(
                  _intervalProgress(entrance.value, 0.35, 0.96),
                );
          final wordmarkDy = reduceMotion ? 0.0 : 12.0 * (1.0 - wordmarkT);

          // Footer rise: 0.48 -> 1.0
          final footerT = reduceMotion
              ? 1.0
              : Curves.easeOutCubic.transform(
                  _intervalProgress(entrance.value, 0.48, 1.0),
                );
          final footerDy = reduceMotion ? 0.0 : 12.0 * (1.0 - footerT);

          // Gentle breathing after entrance settles
          final breatheWave = (0.5 - 0.5 * math.cos(breathe.value * 2 * math.pi));
          final breatheScale =
              reduceMotion ? 1.0 : (1.0 + 0.04 * breatheWave);

          // Exit deltas on individual mascot layers
          final exitCapDy = reduceMotion ? 0.0 : -22.0 * exitT;
          final exitCapScale = reduceMotion ? 1.0 : (1.0 - 0.05 * exitT);
          final exitBubbleScale = reduceMotion ? 1.0 : (1.0 + 0.18 * exitT);

          return IgnorePointer(
            ignoring: widget.isExiting,
            child: Opacity(
              opacity: overlayOpacity,
              child: Transform.scale(
                scale: overlayScale,
                child: Material(
                  type: MaterialType.canvas,
                  color: bgColor,
                  child: Stack(
                    fit: StackFit.expand,
                    children: <Widget>[
                      // Ambient Rose & Midnight Indigo Glows
                      _SplashAmbientGlows(isDark: isDark),

                      SafeArea(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(24, 48, 24, 40),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: <Widget>[
                              const SizedBox(height: 24),

                              // Centerpiece: Origami Cap Mascot + Wordmark
                              Column(
                                mainAxisSize: MainAxisSize.min,
                                children: <Widget>[
                                  Transform.scale(
                                    scale: breatheScale,
                                    child: Stack(
                                      alignment: Alignment.center,
                                      clipBehavior: Clip.none,
                                      children: <Widget>[
                                        // Soft radial backlight behind mascot
                                        if (isDark) ...<Widget>[
                                          Positioned(
                                            top: -16,
                                            child: Container(
                                              width: 176,
                                              height: 176,
                                              decoration: BoxDecoration(
                                                shape: BoxShape.circle,
                                                gradient: RadialGradient(
                                                  colors: <Color>[
                                                    const Color(0xFF4F5FD9)
                                                        .withValues(alpha: 0.30),
                                                    const Color(0xFF4F5FD9)
                                                        .withValues(alpha: 0.10),
                                                    const Color(0xFF4F5FD9)
                                                        .withValues(alpha: 0),
                                                  ],
                                                  stops: const <double>[
                                                    0.0,
                                                    0.45,
                                                    1.0,
                                                  ],
                                                ),
                                              ),
                                            ),
                                          ),
                                          Positioned(
                                            top: 22,
                                            child: Container(
                                              width: 184,
                                              height: 184,
                                              decoration: BoxDecoration(
                                                shape: BoxShape.circle,
                                                gradient: RadialGradient(
                                                  colors: <Color>[
                                                    roseAccent.withValues(
                                                      alpha: 0.32,
                                                    ),
                                                    roseAccent.withValues(
                                                      alpha: 0.11,
                                                    ),
                                                    roseAccent.withValues(
                                                      alpha: 0,
                                                    ),
                                                  ],
                                                  stops: const <double>[
                                                    0.0,
                                                    0.45,
                                                    1.0,
                                                  ],
                                                ),
                                              ),
                                            ),
                                          ),
                                        ] else
                                          Container(
                                            width: 176,
                                            height: 176,
                                            decoration: BoxDecoration(
                                              shape: BoxShape.circle,
                                              gradient: RadialGradient(
                                                colors: <Color>[
                                                  roseAccent.withValues(
                                                    alpha: 0.22,
                                                  ),
                                                  roseAccent.withValues(
                                                    alpha: 0.07,
                                                  ),
                                                  roseAccent.withValues(
                                                    alpha: 0,
                                                  ),
                                                ],
                                                stops: const <double>[
                                                  0.0,
                                                  0.45,
                                                  1.0,
                                                ],
                                              ),
                                            ),
                                          ),

                                        // Mascot 152x152 (split cap & bubble)
                                        SizedBox.square(
                                          dimension: 152,
                                          child: Stack(
                                            clipBehavior: Clip.none,
                                            children: <Widget>[
                                              // Origami Speech Bubble
                                              Positioned.fill(
                                                child: Opacity(
                                                  opacity: bubbleOpacity,
                                                  child: Transform.translate(
                                                    offset: Offset(0, bubbleDyIn),
                                                    child: Transform.scale(
                                                      scale: bubbleScaleIn *
                                                          exitBubbleScale,
                                                      alignment:
                                                          const Alignment(
                                                        0,
                                                        0.25,
                                                      ),
                                                      child: const RepaintBoundary(
                                                        child: CustomPaint(
                                                          painter:
                                                              _OrigamiBubblePainter(),
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                              ),

                                              // Graduation Cap
                                              Positioned.fill(
                                                child: Opacity(
                                                  opacity: capOpacity,
                                                  child: Transform.translate(
                                                    offset: Offset(
                                                      0,
                                                      capDyIn + exitCapDy,
                                                    ),
                                                    child: Transform.rotate(
                                                      angle: capAngleDeg *
                                                          math.pi /
                                                          180.0,
                                                      alignment:
                                                          const Alignment(
                                                        0,
                                                        -0.55,
                                                      ),
                                                      child: Transform.scale(
                                                        scale: capScaleIn *
                                                            exitCapScale,
                                                        alignment:
                                                            const Alignment(
                                                          0,
                                                          -0.55,
                                                        ),
                                                        child: RepaintBoundary(
                                                          child: CustomPaint(
                                                            painter:
                                                                _GraduationCapPainter(
                                                              capColor:
                                                                  capColor,
                                                              capStrokeColor:
                                                                  capStrokeColor,
                                                              tasselColor:
                                                                  tasselColor,
                                                            ),
                                                          ),
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),

                                        // Soft reflection pool beneath bubble
                                        Positioned(
                                          bottom: -10,
                                          child: Container(
                                            width: 112,
                                            height: 15,
                                            decoration: BoxDecoration(
                                              borderRadius:
                                                  BorderRadius.circular(999),
                                              gradient: RadialGradient(
                                                colors: <Color>[
                                                  roseAccent.withValues(
                                                    alpha: isDark ? 0.35 : 0.20,
                                                  ),
                                                  Colors.transparent,
                                                ],
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 20),

                                  // Wordmark: Trash + ly
                                  Opacity(
                                    opacity: wordmarkT,
                                    child: Transform.translate(
                                      offset: Offset(0, wordmarkDy),
                                      child: Text.rich(
                                        TextSpan(
                                          children: <InlineSpan>[
                                            TextSpan(
                                              text: 'Trash',
                                              style: TextStyle(
                                                color: wordmarkPrimaryColor,
                                                decoration: TextDecoration.none,
                                              ),
                                            ),
                                            const TextSpan(
                                              text: 'ly',
                                              style: TextStyle(
                                                color: roseAccent,
                                                decoration: TextDecoration.none,
                                              ),
                                            ),
                                          ],
                                        ),
                                        style: AppTypography.nunitoWordmark(
                                          fontSize: 36,
                                        ).copyWith(
                                          fontWeight: FontWeight.w900,
                                          height: 1.05,
                                          letterSpacing: -1.08,
                                          decoration: TextDecoration.none,
                                          shadows: isDark
                                              ? const <Shadow>[
                                                  Shadow(
                                                    color: Color(0x47FF4783),
                                                    blurRadius: 24,
                                                    offset: Offset(0, 4),
                                                  ),
                                                ]
                                              : null,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),

                              // Bottom Origin Line
                              Opacity(
                                opacity: footerT,
                                child: Transform.translate(
                                  offset: Offset(0, footerDy),
                                  child: Text(
                                    'Made for NIT Warangal',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                      letterSpacing: 0.12,
                                      color: footerColor,
                                      decoration: TextDecoration.none,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

double _intervalProgress(double value, double begin, double end) {
  if (value <= begin) return 0.0;
  if (value >= end) return 1.0;
  return (value - begin) / (end - begin);
}

double _threePointValue(
  double t, {
  required double start,
  required double midTime,
  required double midValue,
  required double end,
}) {
  if (t <= midTime) {
    final local = Curves.easeOutCubic.transform((t / midTime).clamp(0.0, 1.0));
    return start + (midValue - start) * local;
  }
  final local = Curves.easeInOutCubic.transform(
    ((t - midTime) / (1.0 - midTime)).clamp(0.0, 1.0),
  );
  return midValue + (end - midValue) * local;
}

double _fourPointTween(
  double t,
  double v0,
  double t1,
  double v1,
  double t2,
  double v2,
  double v3,
) {
  if (t <= t1) {
    final local = Curves.easeOutCubic.transform((t / t1).clamp(0.0, 1.0));
    return v0 + (v1 - v0) * local;
  }
  if (t <= t2) {
    final local = Curves.easeInOut.transform(
      ((t - t1) / (t2 - t1)).clamp(0.0, 1.0),
    );
    return v1 + (v2 - v1) * local;
  }
  final local = Curves.easeOut.transform(
    ((t - t2) / (1.0 - t2)).clamp(0.0, 1.0),
  );
  return v2 + (v3 - v2) * local;
}

class _SplashAmbientGlows extends StatelessWidget {
  const _SplashAmbientGlows({required this.isDark});

  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    return IgnorePointer(
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          Positioned(
            top: size.height * 0.24,
            left: (size.width - 360) / 2,
            child: Container(
              width: 360,
              height: 360,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: <Color>[
                    const Color(0xFFFF4783).withValues(
                      alpha: isDark ? 0.20 : 0.13,
                    ),
                    const Color(0xFFFF4783).withValues(
                      alpha: isDark ? 0.07 : 0.04,
                    ),
                    Colors.transparent,
                  ],
                  stops: const <double>[0.0, 0.48, 1.0],
                ),
              ),
            ),
          ),
          Positioned(
            top: size.height * 0.12,
            right: -96,
            child: Container(
              width: 280,
              height: 280,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: <Color>[
                    (isDark
                            ? const Color(0xFF242C6E)
                            : const Color(0xFF4F5FD9))
                        .withValues(alpha: isDark ? 0.35 : 0.12),
                    (isDark
                            ? const Color(0xFF242C6E)
                            : const Color(0xFF4F5FD9))
                        .withValues(alpha: isDark ? 0.12 : 0.03),
                    Colors.transparent,
                  ],
                  stops: const <double>[0.0, 0.5, 1.0],
                ),
              ),
            ),
          ),
          if (isDark)
            Positioned(
              bottom: size.height * 0.06,
              left: -80,
              child: Container(
                width: 260,
                height: 260,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: <Color>[
                      const Color(0xFF1B2252).withValues(alpha: 0.32),
                      const Color(0xFF1B2252).withValues(alpha: 0.10),
                      Colors.transparent,
                    ],
                    stops: const <double>[0.0, 0.5, 1.0],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _GraduationCapPainter extends CustomPainter {
  const _GraduationCapPainter({
    required this.capColor,
    required this.tasselColor,
    this.capStrokeColor,
  });

  final Color capColor;
  final Color tasselColor;
  final Color? capStrokeColor;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    final scale = math.min(size.width / 336.0, size.height / 392.0);
    final dx = (size.width - (336.0 * scale)) / 2.0;
    final dy = (size.height - (392.0 * scale)) / 2.0;
    canvas.translate(dx, dy);
    canvas.scale(scale, scale);
    canvas.translate(-88.0, -70.0);

    final fillPaint = Paint()
      ..color = capColor
      ..style = PaintingStyle.fill;

    // Mortarboard crown & base
    final capPath = Path()
      ..moveTo(254, 76)
      ..lineTo(103, 141)
      ..lineTo(146, 160)
      ..cubicTo(160, 153, 175, 147, 192, 142)
      ..cubicTo(223, 133, 255, 131, 286, 135)
      ..cubicTo(255, 137, 224, 143, 195, 154)
      ..cubicTo(185, 158, 178, 162, 174, 166)
      ..lineTo(174, 207)
      ..cubicTo(200, 198, 227, 194, 256, 194)
      ..cubicTo(285, 194, 312, 198, 338, 207)
      ..lineTo(338, 167)
      ..lineTo(364, 159)
      ..lineTo(408, 141)
      ..lineTo(254, 76)
      ..close();
    canvas.drawPath(capPath, fillPaint);

    if (capStrokeColor != null) {
      canvas.drawPath(
        capPath,
        Paint()
          ..color = capStrokeColor!
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..strokeJoin = StrokeJoin.round,
      );
    }

    final tasselPaint = Paint()
      ..color = tasselColor
      ..style = PaintingStyle.fill;

    // Tassel cord
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(130, 147, 6, 33),
        const Radius.circular(3),
      ),
      tasselPaint,
    );

    // Tassel knot
    canvas.drawCircle(const Offset(133, 181), 5, tasselPaint);

    // Tassel drape
    final tasselPath = Path()
      ..moveTo(129, 184)
      ..lineTo(137, 184)
      ..lineTo(144, 221)
      ..cubicTo(144, 223, 142, 224, 140, 224)
      ..lineTo(126, 224)
      ..cubicTo(124, 224, 122, 223, 122, 221)
      ..lineTo(129, 184)
      ..close();
    canvas.drawPath(tasselPath, tasselPaint);

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _GraduationCapPainter oldDelegate) =>
      oldDelegate.capColor != capColor ||
      oldDelegate.tasselColor != tasselColor ||
      oldDelegate.capStrokeColor != capStrokeColor;
}

class _OrigamiBubblePainter extends CustomPainter {
  const _OrigamiBubblePainter();

  Path _polygonPath(List<Offset> points) {
    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (var i = 1; i < points.length; i++) {
      path.lineTo(points[i].dx, points[i].dy);
    }
    return path..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    final scale = math.min(size.width / 336.0, size.height / 392.0);
    final dx = (size.width - (336.0 * scale)) / 2.0;
    final dy = (size.height - (392.0 * scale)) / 2.0;
    canvas.translate(dx, dy);
    canvas.scale(scale, scale);
    canvas.translate(-88.0, -70.0);

    // Base origami bubble
    canvas.drawPath(
      _polygonPath(const <Offset>[
        Offset(104, 227),
        Offset(407, 210),
        Offset(378, 381),
        Offset(254, 383),
        Offset(190, 457),
        Offset(190, 391),
        Offset(126, 379),
      ]),
      Paint()..color = const Color(0xFFFF4783),
    );

    // Left origami facets
    canvas.drawPath(
      _polygonPath(const <Offset>[
        Offset(104, 227),
        Offset(202, 334),
        Offset(126, 379),
      ]),
      Paint()..color = const Color(0xFFE33676),
    );
    canvas.drawPath(
      _polygonPath(const <Offset>[
        Offset(126, 379),
        Offset(202, 334),
        Offset(254, 383),
        Offset(190, 391),
      ]),
      Paint()..color = const Color(0xFFF43A79),
    );
    canvas.drawPath(
      _polygonPath(const <Offset>[
        Offset(190, 391),
        Offset(254, 383),
        Offset(190, 457),
      ]),
      Paint()..color = const Color(0xFFFB437F),
    );

    // Right origami facets
    canvas.drawPath(
      _polygonPath(const <Offset>[
        Offset(407, 210),
        Offset(308, 329),
        Offset(378, 381),
      ]),
      Paint()..color = const Color(0xFFD4266D),
    );
    canvas.drawPath(
      _polygonPath(const <Offset>[
        Offset(308, 329),
        Offset(378, 381),
        Offset(254, 383),
      ]),
      Paint()..color = const Color(0xFFEC2E71),
    );

    // Expressive speech-bubble eyes
    final eyePaint = Paint()..color = Colors.white;
    canvas.drawPath(_eyeBubblePath(cx: 225, tailX: 210, notchX: 212.2), eyePaint);
    canvas.drawPath(_eyeBubblePath(cx: 289, tailX: 274, notchX: 276.2), eyePaint);

    // Smile arc
    final smilePath = Path()
      ..moveTo(217, 327)
      ..cubicTo(234, 344, 278, 344, 295, 327);
    canvas.drawPath(
      smilePath,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 10.5
        ..strokeCap = StrokeCap.round,
    );

    canvas.restore();
  }

  Path _eyeBubblePath({
    required double cx,
    required double tailX,
    required double notchX,
  }) {
    final left = cx - 16;
    final right = cx + 16;
    return Path()
      ..moveTo(cx, 270)
      ..cubicTo(cx + 8.837, 270, right, 277.163, right, 286)
      ..cubicTo(right, 294.837, cx + 8.837, 302, cx, 302)
      ..cubicTo(cx - 3.0, 302, cx - 5.8, 301.15, cx - 8.2, 299.75)
      ..lineTo(tailX, 304)
      ..lineTo(notchX, 296.2)
      ..cubicTo(cx - 14.8, 293.3, left, 289.8, left, 286)
      ..cubicTo(left, 277.163, cx - 8.837, 270, cx, 270)
      ..close();
  }

  @override
  bool shouldRepaint(covariant _OrigamiBubblePainter oldDelegate) => false;
}
