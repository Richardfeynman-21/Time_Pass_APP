import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../../core/widgets/trashly_skeleton.dart';

/// Liquid Glass stacked deck skeleton matching the Campus Connect card stack
/// and dimmed pass/like dock shown while campus profiles are loading.
class ConnectDeckLoadingView extends StatelessWidget {
  const ConnectDeckLoadingView({
    super.key,
    this.showDimmedDock = true,
    this.forceAnimateInTest = false,
  });

  final bool showDimmedDock;

  @visibleForTesting
  final bool forceAnimateInTest;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final dividerColor = isDark
        ? Colors.white.withValues(alpha: 0.08)
        : const Color(0xFF0F172A).withValues(alpha: 0.08);
    final dockGlassBg = isDark
        ? Colors.white.withValues(alpha: 0.07)
        : Colors.white.withValues(alpha: 0.85);
    final dockGlassBorder = isDark
        ? Colors.white.withValues(alpha: 0.14)
        : const Color(0xFF0F172A).withValues(alpha: 0.10);

    return Semantics(
      label: 'Loading campus connect deck',
      child: TrashlyShimmerScope(
        forceAnimateInTest: forceAnimateInTest,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            SizedBox(
              height: 468,
              child: Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.center,
                children: <Widget>[
                  // Back Card 3
                  Positioned.fill(
                    child: IgnorePointer(
                      child: Transform.translate(
                        offset: const Offset(0, 24),
                        child: Transform.rotate(
                          angle: -2.0 * math.pi / 180,
                          child: Transform.scale(
                            scale: 0.90,
                            child: Opacity(
                              opacity: isDark ? 0.45 : 0.55,
                              child: _DeckSkeletonLayer(isDark: isDark),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  // Mid Card 2
                  Positioned.fill(
                    child: IgnorePointer(
                      child: Transform.translate(
                        offset: const Offset(0, 12),
                        child: Transform.rotate(
                          angle: 1.8 * math.pi / 180,
                          child: Transform.scale(
                            scale: 0.95,
                            child: Opacity(
                              opacity: isDark ? 0.72 : 0.80,
                              child: _DeckSkeletonLayer(isDark: isDark),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  // Front Card Skeleton
                  Positioned.fill(
                    child: _DeckSkeletonLayer(
                      isDark: isDark,
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: <Widget>[
                            // Identity Row
                            const Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: <Widget>[
                                Expanded(
                                  child: Row(
                                    children: <Widget>[
                                      SkeletonBone(
                                        width: 48,
                                        height: 48,
                                        isCircle: true,
                                      ),
                                      SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: <Widget>[
                                            FractionallySizedBox(
                                              widthFactor: 0.75,
                                              child: SkeletonBone(height: 16),
                                            ),
                                            SizedBox(height: 8),
                                            SkeletonBone(
                                              width: 64,
                                              height: 12,
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                SizedBox(width: 8),
                                SkeletonBone(
                                  width: 32,
                                  height: 32,
                                  isCircle: true,
                                ),
                              ],
                            ),

                            // Two Prompt Blocks
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                const _PromptBlockSkeleton(
                                  labelWidth: 128,
                                  line1Factor: 1.0,
                                  line2Factor: 0.75,
                                ),
                                Padding(
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 22),
                                  child: Divider(
                                    height: 1,
                                    thickness: 1,
                                    color: dividerColor,
                                  ),
                                ),
                                const _PromptBlockSkeleton(
                                  labelWidth: 144,
                                  line1Factor: 0.85,
                                  line2Factor: 0.65,
                                ),
                              ],
                            ),

                            // Footer Row
                            Container(
                              padding: const EdgeInsets.only(top: 12),
                              decoration: BoxDecoration(
                                border: Border(
                                  top: BorderSide(
                                    color: dividerColor,
                                    width: 1,
                                  ),
                                ),
                              ),
                              child: const Row(
                                children: <Widget>[
                                  SkeletonBone(
                                    width: 16,
                                    height: 16,
                                    isCircle: true,
                                  ),
                                  SizedBox(width: 8),
                                  Expanded(
                                    child: FractionallySizedBox(
                                      alignment: Alignment.centerLeft,
                                      widthFactor: 0.78,
                                      child: SkeletonBone(height: 12),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (showDimmedDock) ...<Widget>[
              const SizedBox(height: 36),
              IgnorePointer(
                child: ExcludeSemantics(
                  child: Opacity(
                    opacity: 0.45,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: <Widget>[
                        Container(
                          width: 64,
                          height: 64,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: dockGlassBg,
                            border: Border.all(
                              color: dockGlassBorder,
                              width: 1,
                            ),
                          ),
                          child: Icon(
                            Icons.close,
                            size: 28,
                            color: isDark
                                ? const Color(0xFFA9B2C5)
                                : const Color(0xFF475569),
                          ),
                        ),
                        const SizedBox(width: 32),
                        Container(
                          width: 80,
                          height: 80,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: dockGlassBg,
                            border: Border.all(
                              color: dockGlassBorder,
                              width: 1,
                            ),
                          ),
                          child: Icon(
                            Icons.favorite,
                            size: 34,
                            color: isDark
                                ? const Color(0xFFFF8A91)
                                : const Color(0xFFE5232F),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _DeckSkeletonLayer extends StatelessWidget {
  const _DeckSkeletonLayer({
    required this.isDark,
    this.child,
  });

  final bool isDark;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(32),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? const <Color>[Color(0xEB161926), Color(0xF20C0E16)]
              : const <Color>[Color(0xF2FFFFFF), Color(0xD8FFFFFF)],
        ),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.16)
              : const Color(0x1A0F172A),
          width: 1,
        ),
      ),
      child: child,
    );
  }
}

class _PromptBlockSkeleton extends StatelessWidget {
  const _PromptBlockSkeleton({
    required this.labelWidth,
    required this.line1Factor,
    required this.line2Factor,
  });

  final double labelWidth;
  final double line1Factor;
  final double line2Factor;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        SkeletonBone(width: labelWidth, height: 12),
        const SizedBox(height: 10),
        FractionallySizedBox(
          widthFactor: line1Factor,
          child: const SkeletonBone(height: 22, borderRadius: 10),
        ),
        const SizedBox(height: 10),
        FractionallySizedBox(
          widthFactor: line2Factor,
          child: const SkeletonBone(height: 22, borderRadius: 10),
        ),
      ],
    );
  }
}
