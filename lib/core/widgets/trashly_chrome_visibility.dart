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

  /// Subscribes the caller to visibility changes. Prefer [readControllerOf]
  /// or [TrashlyAutoHideHeader] / [TrashlyAutoHideSlide] to avoid full-screen
  /// rebuilds.
  static TrashlyChromeVisibilityController? maybeOf(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<TrashlyChromeVisibilityScope>()
        ?.notifier;
  }

  /// Reads the nearest controller WITHOUT registering a rebuild dependency.
  static TrashlyChromeVisibilityController? readControllerOf(
    BuildContext context,
  ) {
    return context
        .getInheritedWidgetOfExactType<TrashlyChromeVisibilityScope>()
        ?.notifier;
  }

  static bool isVisibleOf(BuildContext context) {
    return maybeOf(context)?.isVisible ?? true;
  }

  /// Reads current chrome visibility WITHOUT registering a rebuild dependency.
  static bool readIsVisibleOf(BuildContext context) {
    return readControllerOf(context)?.isVisible ?? true;
  }
}

/// Ensures standalone screens (outside `TrashlyShellScaffold`) also provide a
/// vertical scroll-driven [TrashlyChromeVisibilityScope] for their headers.
///
/// Uses [TrashlyChromeVisibilityScope.readControllerOf] so toggling chrome
/// visibility never triggers a rebuild of the entire wrapped screen subtree.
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
    if (TrashlyChromeVisibilityScope.readControllerOf(context) != null) {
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
///
/// Drives height collapse strictly through a private [AnimationController] +
/// [SizeTransition] with a [RepaintBoundary]-cached static [child] — zero
/// widget rebuilds of [child], zero [Opacity]/[saveLayer] offscreen allocations.
class TrashlyAutoHideHeader extends StatefulWidget {
  const TrashlyAutoHideHeader({
    super.key,
    required this.child,
  });

  final Widget child;

  @override
  State<TrashlyAutoHideHeader> createState() => _TrashlyAutoHideHeaderState();
}

class _TrashlyAutoHideHeaderState extends State<TrashlyAutoHideHeader>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animController;
  late final Animation<double> _sizeFactor;
  late final ValueNotifier<bool> _isVisibleNotifier;
  TrashlyChromeVisibilityController? _chromeController;
  bool _reduceMotion = false;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
      reverseDuration: const Duration(milliseconds: 180),
      value: 1.0,
    );
    _sizeFactor = CurvedAnimation(
      parent: _animController,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    _isVisibleNotifier = ValueNotifier<bool>(true);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.disableAnimationsOf(context);
    final nextController =
        TrashlyChromeVisibilityScope.readControllerOf(context);
    if (!identical(_chromeController, nextController)) {
      _chromeController?.removeListener(_syncVisibility);
      _chromeController = nextController;
      _chromeController?.addListener(_syncVisibility);
      _syncVisibility(immediate: true);
    }
  }

  void _syncVisibility({bool immediate = false}) {
    final visible = _chromeController?.isVisible ?? true;
    _isVisibleNotifier.value = visible;
    final target = visible ? 1.0 : 0.0;
    if (immediate || _reduceMotion) {
      _animController.value = target;
    } else if (_animController.value != target) {
      if (visible) {
        _animController.forward();
      } else {
        _animController.reverse();
      }
    }
  }

  @override
  void dispose() {
    _chromeController?.removeListener(_syncVisibility);
    _isVisibleNotifier.dispose();
    _animController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cachedChild = RepaintBoundary(child: widget.child);
    return ValueListenableBuilder<bool>(
      valueListenable: _isVisibleNotifier,
      builder: (context, isVisible, child) {
        return IgnorePointer(
          ignoring: !isVisible,
          child: child,
        );
      },
      child: RepaintBoundary(
        child: SizeTransition(
          sizeFactor: _sizeFactor,
          alignment: Alignment.bottomCenter,
          child: cachedChild,
        ),
      ),
    );
  }
}

/// GPU-composited slide wrapper synced with [TrashlyChromeVisibilityScope].
///
/// Slides [child] by [hiddenOffset] (in fractional child heights) when chrome
/// hides, with zero layout passes, zero [saveLayer], and zero rebuilds of
/// [child]. Useful for floating action buttons and bottom chrome.
class TrashlyAutoHideSlide extends StatefulWidget {
  const TrashlyAutoHideSlide({
    super.key,
    required this.hiddenOffset,
    required this.child,
    this.controller,
    this.offstageWhenHidden = false,
  });

  final Offset hiddenOffset;
  final Widget child;
  final TrashlyChromeVisibilityController? controller;
  final bool offstageWhenHidden;

  @override
  State<TrashlyAutoHideSlide> createState() => _TrashlyAutoHideSlideState();
}

class _TrashlyAutoHideSlideState extends State<TrashlyAutoHideSlide>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animController;
  late final CurvedAnimation _curved;
  late Animation<Offset> _slideAnimation;
  late final ValueNotifier<bool> _isFullyHidden;
  TrashlyChromeVisibilityController? _chromeController;
  bool _reduceMotion = false;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
      reverseDuration: const Duration(milliseconds: 180),
      value: 1.0,
    );
    _curved = CurvedAnimation(
      parent: _animController,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    _slideAnimation = Tween<Offset>(
      begin: widget.hiddenOffset,
      end: Offset.zero,
    ).animate(_curved);
    _isFullyHidden = ValueNotifier<bool>(false);
    _animController.addStatusListener(_handleStatus);
  }

  void _handleStatus(AnimationStatus status) {
    final hidden = status == AnimationStatus.dismissed;
    if (_isFullyHidden.value != hidden) {
      _isFullyHidden.value = hidden;
    }
  }

  @override
  void didUpdateWidget(covariant TrashlyAutoHideSlide oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.hiddenOffset != oldWidget.hiddenOffset) {
      _slideAnimation = Tween<Offset>(
        begin: widget.hiddenOffset,
        end: Offset.zero,
      ).animate(_curved);
    }
    if (!identical(widget.controller, oldWidget.controller)) {
      _attachController(widget.controller ??
          TrashlyChromeVisibilityScope.readControllerOf(context));
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.disableAnimationsOf(context);
    _attachController(widget.controller ??
        TrashlyChromeVisibilityScope.readControllerOf(context));
  }

  void _attachController(TrashlyChromeVisibilityController? nextController) {
    if (identical(_chromeController, nextController)) return;
    _chromeController?.removeListener(_syncVisibility);
    _chromeController = nextController;
    _chromeController?.addListener(_syncVisibility);
    _syncVisibility(immediate: true);
  }

  void _syncVisibility({bool immediate = false}) {
    final visible = _chromeController?.isVisible ?? true;
    final target = visible ? 1.0 : 0.0;
    if (immediate || _reduceMotion) {
      _animController.value = target;
      _isFullyHidden.value = !visible;
    } else if (_animController.value != target) {
      if (visible) {
        _isFullyHidden.value = false;
        _animController.forward();
      } else {
        _animController.reverse();
      }
    }
  }

  @override
  void dispose() {
    _animController.removeStatusListener(_handleStatus);
    _chromeController?.removeListener(_syncVisibility);
    _isFullyHidden.dispose();
    _curved.dispose();
    _animController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sliding = RepaintBoundary(
      child: SlideTransition(
        position: _slideAnimation,
        child: RepaintBoundary(child: widget.child),
      ),
    );
    if (!widget.offstageWhenHidden) {
      return sliding;
    }
    return ValueListenableBuilder<bool>(
      valueListenable: _isFullyHidden,
      builder: (context, hidden, child) {
        return Offstage(
          offstage: hidden,
          child: IgnorePointer(
            ignoring: hidden,
            child: child,
          ),
        );
      },
      child: sliding,
    );
  }
}
