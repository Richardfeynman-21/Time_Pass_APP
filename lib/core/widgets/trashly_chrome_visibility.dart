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

/// Builds a smooth, banding-free X-style status-bar scrim gradient that holds
/// crisp legibility across `0..topInset` and feathers smoothly to `0.0` across
/// the trailing [featherHeight] pixels below the status bar (no hard block,
/// no divider line, zero GPU blur passes).
LinearGradient buildTrashlyXStatusBarGradient({
  required Color baseColor,
  required bool isDark,
  required double topInset,
  double featherHeight = 28.0,
}) {
  final totalHeight = topInset + featherHeight;
  if (totalHeight <= 0) {
    return LinearGradient(
      colors: <Color>[
        baseColor.withValues(alpha: 0.0),
        baseColor.withValues(alpha: 0.0),
      ],
    );
  }

  final topAlpha = isDark ? 0.88 : 0.90;
  final edgeAlpha = isDark ? 0.68 : 0.72;
  final topRatio = (topInset / totalHeight).clamp(0.0, 0.95);

  final stops = <double>[];
  final colors = <Color>[];

  // Subtle ease across the status-bar icon zone so system icons stay sharp.
  if (topRatio > 0.01) {
    const iconSteps = 4;
    for (var i = 0; i < iconSteps; i++) {
      final u = i / iconSteps;
      final t = topRatio * u;
      final alpha = topAlpha + (edgeAlpha - topAlpha) * (u * u);
      stops.add(t);
      colors.add(baseColor.withValues(alpha: alpha));
    }
  }

  // Long cubic smoothstep feather below the status bar into the scrolling feed.
  const featherSteps = 12;
  for (var i = 0; i <= featherSteps; i++) {
    final u = i / featherSteps;
    final t = topRatio + (1.0 - topRatio) * u;
    final eased = u * u * (3.0 - 2.0 * u);
    final alpha = (edgeAlpha * (1.0 - eased)).clamp(0.0, 1.0);
    stops.add(t);
    colors.add(baseColor.withValues(alpha: alpha));
  }

  return LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    stops: stops,
    colors: colors,
  );
}

/// Builds a smooth expanded header backdrop that stays crisp behind titles,
/// icons, and pills, then gently feathers over the bottom [featherHeight]
/// pixels so there is no harsh divider or abrupt edge.
LinearGradient buildTrashlyExpandedHeaderGradient({
  required Color topColor,
  required Color baseColor,
  required bool isDark,
  required double featherFraction,
}) {
  final solidStop = (1.0 - featherFraction).clamp(0.55, 0.96);
  final peakAlpha = isDark ? 0.93 : 0.94;
  final midAlpha = isDark ? 0.90 : 0.92;

  final stops = <double>[0.0, solidStop * 0.55, solidStop];
  final colors = <Color>[
    topColor.withValues(alpha: peakAlpha),
    Color.lerp(topColor, baseColor, 0.65)!.withValues(alpha: midAlpha),
    baseColor.withValues(alpha: midAlpha),
  ];

  const featherSteps = 8;
  for (var i = 1; i <= featherSteps; i++) {
    final u = i / featherSteps;
    final t = solidStop + (1.0 - solidStop) * u;
    final eased = u * u * (3.0 - 2.0 * u);
    stops.add(t);
    colors.add(baseColor.withValues(alpha: (midAlpha * (1.0 - eased)).clamp(0.0, 1.0)));
  }

  return LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    stops: stops,
    colors: colors,
  );
}

/// Universal X-style collapsible top chrome overlay shared across all primary
/// and detail screens.
///
/// - When **expanded**: crisp translucent header fading softly at its bottom
///   edge (zero hard divider line, zero `BackdropFilter`).
/// - When **hidden (full-screen)**: collapses [child] smoothly upward while
///   leaving a compact, feathered translucent status-bar scrim (45% of the
///   previous `topInset + 28dp` height, e.g. ~32dp at a 44dp top inset) so
///   scrolled content fades cleanly beneath the top edge without a thick band.
/// - **Performance**: zero screen rebuilds, zero `BackdropFilter`, zero
///   `saveLayer`, pure compositor `FadeTransition` + `SizeTransition`.
class TrashlyXHeaderOverlay extends StatefulWidget {
  const TrashlyXHeaderOverlay({
    super.key,
    required this.canvasColor,
    required this.isDark,
    required this.child,
    this.topTintColor,
    this.pinnedChild,
    this.expandedFeatherHeight = 14.0,
    this.collapsedFeatherHeight = 28.0,
    this.collapsedHeightFactor = 0.45,
  });

  /// Surface color matching the screen canvas (e.g. `colors.canvas`).
  final Color canvasColor;

  /// Optional subtle tint blended into the top edge when expanded.
  final Color? topTintColor;

  /// Whether dark mode is active.
  final bool isDark;

  /// Collapsible header content (logo bar, title row, optional filter strip).
  final Widget child;

  /// Optional bar kept pinned directly beneath the status bar (e.g. Campus Hub
  /// segmented tabs).
  final Widget? pinnedChild;

  /// Soft feather height beneath the expanded header.
  final double expandedFeatherHeight;

  /// Baseline feather tail added to `topInset` before [collapsedHeightFactor].
  final double collapsedFeatherHeight;

  /// Scale factor applied to the collapsed status-bar scrim height
  /// (`(topInset + collapsedFeatherHeight) * collapsedHeightFactor`).
  /// Defaults to `0.45` (less than half of the previous `topInset + 28dp` height).
  final double collapsedHeightFactor;

  @override
  State<TrashlyXHeaderOverlay> createState() => _TrashlyXHeaderOverlayState();
}

class _TrashlyXHeaderOverlayState extends State<TrashlyXHeaderOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animController;
  late final CurvedAnimation _fadeCurve;
  late final Animation<double> _collapsedOpacity;
  TrashlyChromeVisibilityController? _chromeController;
  bool _reduceMotion = false;
  double _lastTopInset = -1.0;
  late LinearGradient _collapsedGradient;
  late LinearGradient _expandedGradient;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
      reverseDuration: const Duration(milliseconds: 180),
      value: 1.0,
    );
    _fadeCurve = CurvedAnimation(
      parent: _animController,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    _collapsedOpacity = ReverseAnimation(_fadeCurve);
    _expandedGradient = buildTrashlyExpandedHeaderGradient(
      topColor: widget.topTintColor ?? widget.canvasColor,
      baseColor: widget.canvasColor,
      isDark: widget.isDark,
      featherFraction: 0.14,
    );
    _collapsedGradient = buildTrashlyXStatusBarGradient(
      baseColor: widget.canvasColor,
      isDark: widget.isDark,
      topInset: 0,
      featherHeight: widget.collapsedFeatherHeight,
    );
  }

  double _computeCollapsedHeight(double topInset) {
    if (topInset <= 0) return 0.0;
    return (topInset + widget.collapsedFeatherHeight) *
        widget.collapsedHeightFactor.clamp(0.0, 1.0);
  }

  void _rebuildGradients(double topInset) {
    final topColor = widget.topTintColor ?? widget.canvasColor;
    final approxExpandedTotal =
        topInset + 56.0 + (widget.pinnedChild != null ? 52.0 : 0.0) + widget.expandedFeatherHeight;
    final featherFraction =
        (widget.expandedFeatherHeight / approxExpandedTotal).clamp(0.08, 0.24);
    _expandedGradient = buildTrashlyExpandedHeaderGradient(
      topColor: topColor,
      baseColor: widget.canvasColor,
      isDark: widget.isDark,
      featherFraction: featherFraction,
    );
    final collapsedHeight = _computeCollapsedHeight(topInset);
    final holdHeight = collapsedHeight * 0.25;
    _collapsedGradient = buildTrashlyXStatusBarGradient(
      baseColor: widget.canvasColor,
      isDark: widget.isDark,
      topInset: holdHeight,
      featherHeight: collapsedHeight - holdHeight,
    );
  }

  @override
  void didUpdateWidget(covariant TrashlyXHeaderOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.canvasColor != widget.canvasColor ||
        oldWidget.topTintColor != widget.topTintColor ||
        oldWidget.isDark != widget.isDark ||
        oldWidget.expandedFeatherHeight != widget.expandedFeatherHeight ||
        oldWidget.collapsedFeatherHeight != widget.collapsedFeatherHeight ||
        oldWidget.collapsedHeightFactor != widget.collapsedHeightFactor ||
        (oldWidget.pinnedChild == null) != (widget.pinnedChild == null)) {
      _rebuildGradients(_lastTopInset < 0 ? 0.0 : _lastTopInset);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.disableAnimationsOf(context);
    final topInset = MediaQuery.paddingOf(context).top;
    if (topInset != _lastTopInset) {
      _lastTopInset = topInset;
      _rebuildGradients(topInset);
    }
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
    _fadeCurve.dispose();
    _animController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top;
    final collapsedHeight = _computeCollapsedHeight(topInset);
    final hasPinned = widget.pinnedChild != null;

    return Stack(
      clipBehavior: Clip.none,
      children: <Widget>[
        // Collapsed X-style feathered status-bar scrim (when header is hidden
        // and no pinned sub-bar is shown).
        if (!hasPinned)
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: collapsedHeight,
            child: IgnorePointer(
              child: FadeTransition(
                opacity: _collapsedOpacity,
                child: RepaintBoundary(
                  child: DecoratedBox(
                    key: const ValueKey<String>('trashly_x_status_scrim'),
                    decoration: BoxDecoration(gradient: _collapsedGradient),
                  ),
                ),
              ),
            ),
          ),

        // Expanded smooth translucent header backdrop (fades softly beneath
        // header content with no divider line). When a pinned sub-bar exists,
        // this backdrop stays active behind the pinned bar as well.
        Positioned.fill(
          child: IgnorePointer(
            child: hasPinned
                ? RepaintBoundary(
                    child: DecoratedBox(
                      key: const ValueKey<String>('trashly_x_expanded_backdrop'),
                      decoration: BoxDecoration(gradient: _expandedGradient),
                    ),
                  )
                : FadeTransition(
                    opacity: _fadeCurve,
                    child: RepaintBoundary(
                      child: DecoratedBox(
                        key: const ValueKey<String>(
                          'trashly_x_expanded_backdrop',
                        ),
                        decoration: BoxDecoration(gradient: _expandedGradient),
                      ),
                    ),
                  ),
          ),
        ),

        // Foreground interactive header + optional pinned sub-bar + soft tail.
        Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            SafeArea(
              bottom: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  TrashlyAutoHideHeader(child: widget.child),
                  if (widget.pinnedChild != null)
                    RepaintBoundary(child: widget.pinnedChild!),
                ],
              ),
            ),
            if (hasPinned)
              IgnorePointer(
                child: SizedBox(height: widget.expandedFeatherHeight),
              )
            else
              IgnorePointer(
                child: SizeTransition(
                  sizeFactor: _fadeCurve,
                  alignment: Alignment.topCenter,
                  child: SizedBox(height: widget.expandedFeatherHeight),
                ),
              ),
          ],
        ),
      ],
    );
  }
}
