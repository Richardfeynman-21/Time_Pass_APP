import 'dart:async' show unawaited;
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

bool get _isFlutterTest =>
    !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');

/// Ambient pulsing dot indicator that safely pauses in test environments
/// and respects `MediaQuery.disableAnimationsOf`.
class TrashlyPulseDot extends StatefulWidget {
  const TrashlyPulseDot({
    super.key,
    required this.color,
    this.size = 8.0,
    this.ringBorderColor,
    this.ringBorderWidth = 0.0,
    this.maxScale = 1.9,
    this.duration = const Duration(milliseconds: 1400),
  });

  final Color color;
  final double size;
  final Color? ringBorderColor;
  final double ringBorderWidth;
  final double maxScale;
  final Duration duration;

  @override
  State<TrashlyPulseDot> createState() => _TrashlyPulseDotState();
}

class _TrashlyPulseDotState extends State<TrashlyPulseDot>
    with SingleTickerProviderStateMixin {
  AnimationController? _controller;

  @override
  void initState() {
    super.initState();
    if (!_isFlutterTest) {
      _controller = AnimationController(
        vsync: this,
        duration: widget.duration,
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
    final coreDot = Container(
      width: widget.size,
      height: widget.size,
      decoration: BoxDecoration(
        color: widget.color,
        shape: BoxShape.circle,
        border: widget.ringBorderColor != null && widget.ringBorderWidth > 0
            ? Border.all(
                color: widget.ringBorderColor!,
                width: widget.ringBorderWidth,
              )
            : null,
      ),
    );

    final controller = _controller;
    if (controller == null || MediaQuery.disableAnimationsOf(context)) {
      return coreDot;
    }

    return RepaintBoundary(
      child: SizedBox(
        width: widget.size,
        height: widget.size,
        child: Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
          children: <Widget>[
            AnimatedBuilder(
              animation: controller,
              builder: (context, _) {
                final t = Curves.easeOut.transform(controller.value);
                final scale = 1.0 + ((widget.maxScale - 1.0) * t);
                final alpha = (1.0 - t) * 0.45;
                return Transform.scale(
                  scale: scale,
                  child: Container(
                    width: widget.size,
                    height: widget.size,
                    decoration: BoxDecoration(
                      color: widget.color.withValues(alpha: alpha),
                      shape: BoxShape.circle,
                    ),
                  ),
                );
              },
            ),
            coreDot,
          ],
        ),
      ),
    );
  }
}
