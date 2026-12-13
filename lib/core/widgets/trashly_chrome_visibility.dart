import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

/// Tracks scroll direction to auto-hide the top header bar and bottom
/// navigation bar while reading, and reveal them on upward scroll or at edges.
class TrashlyChromeVisibilityController extends ChangeNotifier {
  static const double _hideThreshold = 18.0;
  static const double _showThreshold = 12.0;

  bool _visible = true;
  double _accumulatedDelta = 0.0;

  bool get isVisible => _visible;

  void show() {
    _accumulatedDelta = 0.0;
    if (_visible) return;
    _visible = true;
    notifyListeners();
  }

  void hide() {
    _accumulatedDelta = 0.0;
    if (!_visible) return;
    _visible = false;
    notifyListeners();
  }

  /// Processes main vertical scroll updates (`depth == 0`) cleanly without
  /// reacting to horizontal carousels or edge overscroll bounces.
  bool handleScrollNotification(ScrollNotification notification) {
    if (notification.depth != 0 ||
        notification.metrics.axis != Axis.vertical) {
      return false;
    }

    final pixels = notification.metrics.pixels;
    final maxExtent = notification.metrics.maxScrollExtent;

    if (pixels <= 16.0 || maxExtent <= 24.0) {
      show();
      return false;
    }

    if (notification is ScrollEndNotification &&
        pixels >= maxExtent - 8.0 &&
        maxExtent > 24.0) {
      show();
      return false;
    }

    if (pixels >= maxExtent - 4.0) {
      return false;
    }

    if (notification is ScrollUpdateNotification) {
      final delta = notification.scrollDelta;
      if (delta == null || delta == 0.0) return false;

      if ((_accumulatedDelta > 0 && delta < 0) ||
          (_accumulatedDelta < 0 && delta > 0)) {
        _accumulatedDelta = 0.0;
      }
      _accumulatedDelta += delta;

      if (_accumulatedDelta >= _hideThreshold && _visible) {
        _visible = false;
        _accumulatedDelta = 0.0;
        notifyListeners();
      } else if (_accumulatedDelta <= -_showThreshold && !_visible) {
        _visible = true;
        _accumulatedDelta = 0.0;
        notifyListeners();
      }
    } else if (notification is UserScrollNotification) {
      if (notification.direction == ScrollDirection.forward && !_visible) {
        show();
      }
    }

    return false;
  }
}

/// Exposes [TrashlyChromeVisibilityController] to descendant headers & FABs.
class TrashlyChromeVisibilityScope
    extends InheritedNotifier<TrashlyChromeVisibilityController> {
  const TrashlyChromeVisibilityScope({
    super.key,
    required TrashlyChromeVisibilityController controller,
    required super.child,
  }) : super(notifier: controller);

  static TrashlyChromeVisibilityController? maybeOf(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<TrashlyChromeVisibilityScope>()
        ?.notifier;
  }

  static bool isVisibleOf(BuildContext context) {
    return maybeOf(context)?.isVisible ?? true;
  }
}

/// Ensures standalone screens (outside `TrashlyShellScaffold`) also provide a
/// vertical scroll-driven [TrashlyChromeVisibilityScope] for their headers.
class TrashlyAutoHideChromeHost extends StatefulWidget {
  const TrashlyAutoHideChromeHost({
    super.key,
    required this.child,
  });

  final Widget child;

  @override
  State<TrashlyAutoHideChromeHost> createState() =>
      _TrashlyAutoHideChromeHostState();
}

class _TrashlyAutoHideChromeHostState extends State<TrashlyAutoHideChromeHost> {
  final TrashlyChromeVisibilityController _controller =
      TrashlyChromeVisibilityController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (TrashlyChromeVisibilityScope.maybeOf(context) != null) {
      return widget.child;
    }

    return TrashlyChromeVisibilityScope(
      controller: _controller,
      child: NotificationListener<ScrollNotification>(
        onNotification: _controller.handleScrollNotification,
        child: widget.child,
      ),
    );
  }
}

/// Collapsible top header bar wrapper synced with [TrashlyChromeVisibilityScope].
class TrashlyAutoHideHeader extends StatelessWidget {
  const TrashlyAutoHideHeader({
    super.key,
    required this.child,
  });

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final isVisible = TrashlyChromeVisibilityScope.isVisibleOf(context);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    return IgnorePointer(
      ignoring: !isVisible,
      child: ClipRect(
        child: AnimatedAlign(
          alignment: Alignment.bottomCenter,
          heightFactor: isVisible ? 1.0 : 0.0,
          duration: reduceMotion
              ? Duration.zero
              : const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          child: AnimatedOpacity(
            opacity: isVisible ? 1.0 : 0.0,
            duration: reduceMotion
                ? Duration.zero
                : const Duration(milliseconds: 160),
            curve: Curves.easeOut,
            child: child,
          ),
        ),
      ),
    );
  }
}
