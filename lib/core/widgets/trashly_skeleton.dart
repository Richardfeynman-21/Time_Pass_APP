import 'dart:async' show unawaited;
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

bool get _isFlutterTest =>
    !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');

/// Coordinates a single 1.75s shimmer sweep across all descendant [SkeletonBone]s.
class TrashlyShimmerScope extends StatefulWidget {
  const TrashlyShimmerScope({
    super.key,
    required this.child,
    this.forceAnimateInTest = false,
  });

  final Widget child;

  @visibleForTesting
  final bool forceAnimateInTest;

  static Animation<double>? maybeOf(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<_ShimmerScopeInherited>()
        ?.animation;
  }

  @override
  State<TrashlyShimmerScope> createState() => _TrashlyShimmerScopeState();
}

class _TrashlyShimmerScopeState extends State<TrashlyShimmerScope>
    with SingleTickerProviderStateMixin {
  AnimationController? _controller;

  bool get _shouldPause => _isFlutterTest && !widget.forceAnimateInTest;

  @override
  void initState() {
    super.initState();
    if (!_shouldPause) {
      _controller = AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 1750),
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
    return _ShimmerScopeInherited(
      animation: _controller,
      child: widget.child,
    );
  }
}

class _ShimmerScopeInherited extends InheritedWidget {
  const _ShimmerScopeInherited({
    required this.animation,
    required super.child,
  });

  final Animation<double>? animation;

  @override
  bool updateShouldNotify(covariant _ShimmerScopeInherited oldWidget) =>
      oldWidget.animation != animation;
}

/// A single shimmering bone primitive supporting pill, rounded rect, and circle shapes.
class SkeletonBone extends StatelessWidget {
  const SkeletonBone({
    super.key,
    this.width,
    required this.height,
    this.borderRadius = 999,
    this.isCircle = false,
  });

  final double? width;
  final double height;
  final double borderRadius;
  final bool isCircle;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final animation = TrashlyShimmerScope.maybeOf(context);

    final baseColor = isDark
        ? Colors.white.withValues(alpha: 0.065)
        : const Color(0xFF0F172A).withValues(alpha: 0.065);
    final highlightColor = isDark
        ? Colors.white.withValues(alpha: 0.14)
        : Colors.white.withValues(alpha: 0.85);

    final shapeRadius =
        isCircle ? BorderRadius.circular(height) : BorderRadius.circular(borderRadius);

    final baseBox = Container(
      width: isCircle ? height : width,
      height: height,
      decoration: BoxDecoration(
        color: baseColor,
        borderRadius: shapeRadius,
      ),
    );

    if (animation == null || reduceMotion) {
      return baseBox;
    }

    return RepaintBoundary(
      child: ClipRRect(
        borderRadius: shapeRadius,
        child: SizedBox(
          width: isCircle ? height : width,
          height: height,
          child: Stack(
            fit: StackFit.expand,
            children: <Widget>[
              ColoredBox(color: baseColor),
              AnimatedBuilder(
                animation: animation,
                builder: (context, _) {
                  final t = Curves.easeInOut.transform(animation.value);
                  final beginX = -1.8 + (3.6 * t);
                  return DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment(beginX - 0.8, 0),
                        end: Alignment(beginX + 0.8, 0),
                        colors: <Color>[
                          Colors.transparent,
                          highlightColor,
                          Colors.transparent,
                        ],
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Liquid-glass surface card matching `liquid-glass-light` & dark glass tokens.
class LiquidGlassSkeletonCard extends StatelessWidget {
  const LiquidGlassSkeletonCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.borderRadius = 20,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      padding: padding,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(borderRadius),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: isDark
              ? <Color>[
                  const Color(0xFF18191D).withValues(alpha: 0.90),
                  const Color(0xFF111214).withValues(alpha: 0.78),
                ]
              : <Color>[
                  Colors.white.withValues(alpha: 0.88),
                  Colors.white.withValues(alpha: 0.66),
                ],
        ),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.08)
              : Colors.white.withValues(alpha: 0.92),
          width: 1,
        ),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: isDark
                ? Colors.black.withValues(alpha: 0.32)
                : const Color(0xFF0F172A).withValues(alpha: 0.06),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: child,
    );
  }
}

/// Fractional-width bone helper for responsive card layouts.
class _FractionBone extends StatelessWidget {
  const _FractionBone({
    required this.widthFactor,
    required this.height,
  });

  final double widthFactor;
  final double height;

  @override
  Widget build(BuildContext context) {
    return FractionallySizedBox(
      alignment: Alignment.centerLeft,
      widthFactor: widthFactor,
      child: SkeletonBone(
        width: double.infinity,
        height: height,
      ),
    );
  }
}

class _SkeletonPostHeader extends StatelessWidget {
  const _SkeletonPostHeader({this.handleWidth = 96});

  final double handleWidth;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: <Widget>[
        Row(
          children: <Widget>[
            const SkeletonBone(height: 36, isCircle: true),
            const SizedBox(width: 10),
            SkeletonBone(width: handleWidth, height: 12),
            const SizedBox(width: 6),
            const SkeletonBone(width: 30, height: 10),
          ],
        ),
        const SkeletonBone(width: 24, height: 12),
      ],
    );
  }
}

class _SkeletonPostFooterRail extends StatelessWidget {
  const _SkeletonPostFooterRail({this.firstPillWidth = 64});

  final double firstPillWidth;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.only(top: 10),
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(
            color: isDark
                ? Colors.white.withValues(alpha: 0.07)
                : Colors.black.withValues(alpha: 0.06),
          ),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: <Widget>[
          Row(
            children: <Widget>[
              SkeletonBone(width: firstPillWidth, height: 28),
              const SizedBox(width: 8),
              const SkeletonBone(width: 56, height: 28),
            ],
          ),
          const SkeletonBone(height: 32, isCircle: true),
        ],
      ),
    );
  }
}

/// Campus Feed Skeleton Home matching the HTML prototype:
/// Card 1 (headline + body + image + footer rail), Card 2 (text), Card 3 (text).
class TrashlyFeedSkeleton extends StatelessWidget {
  const TrashlyFeedSkeleton({
    super.key,
    this.compact = false,
    this.padding = EdgeInsets.zero,
    this.forceAnimateInTest = false,
  });

  final bool compact;
  final EdgeInsetsGeometry padding;

  @visibleForTesting
  final bool forceAnimateInTest;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Loading campus feed',
      child: TrashlyShimmerScope(
        forceAnimateInTest: forceAnimateInTest,
        child: Padding(
          padding: padding,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              // Card 1: Headline + Body + Image + Footer Rail
              LiquidGlassSkeletonCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const _SkeletonPostHeader(handleWidth: 96),
                    const SizedBox(height: 10),
                    const _FractionBone(widthFactor: 0.92, height: 16),
                    const SizedBox(height: 6),
                    const _FractionBone(widthFactor: 0.60, height: 16),
                    const SizedBox(height: 8),
                    const _FractionBone(widthFactor: 1.0, height: 12),
                    const SizedBox(height: 6),
                    const _FractionBone(widthFactor: 0.80, height: 12),
                    if (!compact) ...<Widget>[
                      const SizedBox(height: 12),
                      const SkeletonBone(
                        width: double.infinity,
                        height: 160,
                        borderRadius: 12,
                      ),
                    ],
                    const _SkeletonPostFooterRail(firstPillWidth: 64),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              // Card 2: Text Post + Footer Rail
              const LiquidGlassSkeletonCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    _SkeletonPostHeader(handleWidth: 112),
                    SizedBox(height: 10),
                    _FractionBone(widthFactor: 1.0, height: 14),
                    SizedBox(height: 6),
                    _FractionBone(widthFactor: 0.80, height: 14),
                    _SkeletonPostFooterRail(firstPillWidth: 56),
                  ],
                ),
              ),
              if (!compact) ...<Widget>[
                const SizedBox(height: 12),

                // Card 3: Longer Text Post + Footer Rail
                const LiquidGlassSkeletonCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      _SkeletonPostHeader(handleWidth: 96),
                      SizedBox(height: 10),
                      _FractionBone(widthFactor: 1.0, height: 14),
                      SizedBox(height: 6),
                      _FractionBone(widthFactor: 0.92, height: 14),
                      SizedBox(height: 6),
                      _FractionBone(widthFactor: 0.66, height: 14),
                      _SkeletonPostFooterRail(firstPillWidth: 56),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Skeleton loader for Guess Who Confessions stream & confession detail.
class TrashlyConfessionsSkeleton extends StatelessWidget {
  const TrashlyConfessionsSkeleton({
    super.key,
    this.itemCount = 3,
    this.forceAnimateInTest = false,
  });

  final int itemCount;

  @visibleForTesting
  final bool forceAnimateInTest;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Loading confessions',
      child: TrashlyShimmerScope(
        forceAnimateInTest: forceAnimateInTest,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            for (var i = 0; i < itemCount; i++) ...<Widget>[
              const LiquidGlassSkeletonCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: <Widget>[
                        SkeletonBone(width: 96, height: 22),
                        SkeletonBone(width: 44, height: 12),
                      ],
                    ),
                    SizedBox(height: 12),
                    _FractionBone(widthFactor: 1.0, height: 15),
                    SizedBox(height: 6),
                    _FractionBone(widthFactor: 0.88, height: 15),
                    SizedBox(height: 6),
                    _FractionBone(widthFactor: 0.52, height: 15),
                    SizedBox(height: 12),
                    Row(
                      children: <Widget>[
                        SkeletonBone(width: 92, height: 26),
                        SizedBox(width: 8),
                        SkeletonBone(width: 108, height: 26),
                      ],
                    ),
                    _SkeletonPostFooterRail(firstPillWidth: 88),
                  ],
                ),
              ),
              if (i < itemCount - 1) const SizedBox(height: 12),
            ],
          ],
        ),
      ),
    );
  }
}

/// Skeleton loader for Official Campus Hub Events & Opportunities tabs.
class TrashlyCampusHubSkeleton extends StatelessWidget {
  const TrashlyCampusHubSkeleton({
    super.key,
    this.itemCount = 3,
    this.forceAnimateInTest = false,
  });

  final int itemCount;

  @visibleForTesting
  final bool forceAnimateInTest;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Loading campus updates',
      child: TrashlyShimmerScope(
        forceAnimateInTest: forceAnimateInTest,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            for (var i = 0; i < itemCount; i++) ...<Widget>[
              const LiquidGlassSkeletonCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: <Widget>[
                        SkeletonBone(width: 84, height: 22),
                        SkeletonBone(width: 68, height: 14),
                      ],
                    ),
                    SizedBox(height: 12),
                    _FractionBone(widthFactor: 0.85, height: 18),
                    SizedBox(height: 8),
                    _FractionBone(widthFactor: 1.0, height: 13),
                    SizedBox(height: 6),
                    _FractionBone(widthFactor: 0.72, height: 13),
                    SizedBox(height: 14),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: <Widget>[
                        SkeletonBone(width: 110, height: 28),
                        SkeletonBone(width: 86, height: 32),
                      ],
                    ),
                  ],
                ),
              ),
              if (i < itemCount - 1) const SizedBox(height: 12),
            ],
          ],
        ),
      ),
    );
  }
}

/// Skeleton loader for Messages inbox (Sparks carousel + conversation rows).
class TrashlyMessagesSkeleton extends StatelessWidget {
  const TrashlyMessagesSkeleton({
    super.key,
    this.forceAnimateInTest = false,
  });

  @visibleForTesting
  final bool forceAnimateInTest;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Loading messages',
      child: TrashlyShimmerScope(
        forceAnimateInTest: forceAnimateInTest,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const SkeletonBone(width: 96, height: 12),
              const SizedBox(height: 12),
              const Row(
                children: <Widget>[
                  Column(
                    children: <Widget>[
                      SkeletonBone(height: 56, isCircle: true),
                      SizedBox(height: 6),
                      SkeletonBone(width: 48, height: 10),
                    ],
                  ),
                  SizedBox(width: 14),
                  Column(
                    children: <Widget>[
                      SkeletonBone(height: 56, isCircle: true),
                      SizedBox(height: 6),
                      SkeletonBone(width: 48, height: 10),
                    ],
                  ),
                  SizedBox(width: 14),
                  Column(
                    children: <Widget>[
                      SkeletonBone(height: 56, isCircle: true),
                      SizedBox(height: 6),
                      SkeletonBone(width: 48, height: 10),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 20),
              for (var i = 0; i < 4; i++) ...<Widget>[
                const LiquidGlassSkeletonCard(
                  padding: EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  borderRadius: 18,
                  child: Row(
                    children: <Widget>[
                      SkeletonBone(height: 48, isCircle: true),
                      SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: <Widget>[
                                SkeletonBone(width: 110, height: 13),
                                SkeletonBone(width: 34, height: 10),
                              ],
                            ),
                            SizedBox(height: 8),
                            _FractionBone(widthFactor: 0.85, height: 12),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                if (i < 3) const SizedBox(height: 10),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Skeleton loader for Thread detail screen (OP card + nested comment bones).
class TrashlyThreadSkeleton extends StatelessWidget {
  const TrashlyThreadSkeleton({
    super.key,
    this.forceAnimateInTest = false,
  });

  @visibleForTesting
  final bool forceAnimateInTest;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Loading thread',
      child: TrashlyShimmerScope(
        forceAnimateInTest: forceAnimateInTest,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: const <Widget>[
            LiquidGlassSkeletonCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  _SkeletonPostHeader(handleWidth: 104),
                  SizedBox(height: 12),
                  _FractionBone(widthFactor: 0.90, height: 18),
                  SizedBox(height: 8),
                  _FractionBone(widthFactor: 1.0, height: 13),
                  SizedBox(height: 6),
                  _FractionBone(widthFactor: 0.94, height: 13),
                  SizedBox(height: 6),
                  _FractionBone(widthFactor: 0.70, height: 13),
                  _SkeletonPostFooterRail(firstPillWidth: 64),
                ],
              ),
            ),
            SizedBox(height: 16),
            SkeletonBone(width: 120, height: 14),
            SizedBox(height: 12),
            LiquidGlassSkeletonCard(
              padding: EdgeInsets.all(14),
              borderRadius: 16,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  _SkeletonPostHeader(handleWidth: 84),
                  SizedBox(height: 10),
                  _FractionBone(widthFactor: 0.96, height: 13),
                  SizedBox(height: 6),
                  _FractionBone(widthFactor: 0.65, height: 13),
                ],
              ),
            ),
            SizedBox(height: 10),
            LiquidGlassSkeletonCard(
              padding: EdgeInsets.all(14),
              borderRadius: 16,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  _SkeletonPostHeader(handleWidth: 96),
                  SizedBox(height: 10),
                  _FractionBone(widthFactor: 0.84, height: 13),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Skeleton loader for Campus Connect match deck card.
class TrashlyConnectSkeleton extends StatelessWidget {
  const TrashlyConnectSkeleton({
    super.key,
    this.forceAnimateInTest = false,
  });

  @visibleForTesting
  final bool forceAnimateInTest;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Loading campus connect deck',
      child: TrashlyShimmerScope(
        forceAnimateInTest: forceAnimateInTest,
        child: const LiquidGlassSkeletonCard(
          padding: EdgeInsets.all(20),
          borderRadius: 28,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  SkeletonBone(width: 96, height: 24),
                  SkeletonBone(width: 68, height: 24),
                ],
              ),
              SizedBox(height: 22),
              Center(child: SkeletonBone(height: 76, isCircle: true)),
              SizedBox(height: 16),
              Center(child: SkeletonBone(width: 148, height: 18)),
              SizedBox(height: 22),
              _FractionBone(widthFactor: 1.0, height: 16),
              SizedBox(height: 8),
              _FractionBone(widthFactor: 0.88, height: 16),
              SizedBox(height: 8),
              _FractionBone(widthFactor: 0.62, height: 16),
              SizedBox(height: 20),
              Row(
                children: <Widget>[
                  SkeletonBone(width: 82, height: 28),
                  SizedBox(width: 8),
                  SkeletonBone(width: 96, height: 28),
                  SizedBox(width: 8),
                  SkeletonBone(width: 74, height: 28),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Skeleton loader for Chat Reveal conversation screen.
class TrashlyChatSkeleton extends StatelessWidget {
  const TrashlyChatSkeleton({
    super.key,
    this.forceAnimateInTest = false,
  });

  @visibleForTesting
  final bool forceAnimateInTest;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Loading conversation',
      child: TrashlyShimmerScope(
        forceAnimateInTest: forceAnimateInTest,
        child: const SafeArea(
          child: Padding(
            padding: EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    SkeletonBone(height: 36, isCircle: true),
                    SizedBox(width: 12),
                    SkeletonBone(height: 38, isCircle: true),
                    SizedBox(width: 10),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        SkeletonBone(width: 112, height: 14),
                        SizedBox(height: 6),
                        SkeletonBone(width: 72, height: 10),
                      ],
                    ),
                  ],
                ),
                SizedBox(height: 28),
                Align(
                  alignment: Alignment.centerLeft,
                  child: SkeletonBone(width: 210, height: 46, borderRadius: 18),
                ),
                SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerRight,
                  child: SkeletonBone(width: 185, height: 42, borderRadius: 18),
                ),
                SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerLeft,
                  child: SkeletonBone(width: 240, height: 60, borderRadius: 18),
                ),
                SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerRight,
                  child: SkeletonBone(width: 150, height: 40, borderRadius: 18),
                ),
                Spacer(),
                LiquidGlassSkeletonCard(
                  padding: EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  borderRadius: 24,
                  child: Row(
                    children: <Widget>[
                      Expanded(child: SkeletonBone(width: double.infinity, height: 18)),
                      SizedBox(width: 12),
                      SkeletonBone(height: 32, isCircle: true),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
