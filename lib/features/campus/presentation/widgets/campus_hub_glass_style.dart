import 'dart:async' show unawaited;
import 'dart:ui' show ImageFilter;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/trashly_pulse_dot.dart';

/// Shared Liquid Glass surface tokens, ambient glows, Playfair editorial
/// typography helper, badges, and spring-pop bookmark toggle for the
/// Official Campus Hub (Events, Opportunities, and Event Detail).
abstract final class CampusHubGlassStyle {
  // Core canvas & ink tokens matching the Official Hub HTML designs.
  static Color canvasColor(bool isDark) =>
      isDark ? const Color(0xFF07080D) : const Color(0xFFF6F7FB);

  static Color inkPrimary(bool isDark) =>
      isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);

  static Color inkBody(bool isDark) =>
      isDark ? const Color(0xFFCBD5E1) : const Color(0xFF334155);

  static Color inkMuted(bool isDark) =>
      isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

  static Color subtleInk(bool isDark) =>
      isDark ? const Color(0xFFE2E8F0) : const Color(0xFF475569);

  // Accent tokens.
  static const Color crimson = Color(0xFFE5232F);
  static const Color crimsonSoftDark = Color(0xFFFCA5A5);
  static const Color crimsonSoftLight = Color(0xFFB91C1C);

  static const Color tealDark = Color(0xFF5EEAD4);
  static const Color tealIconDark = Color(0xFF2DD4BF);
  static const Color tealLight = Color(0xFF0F766E);
  static const Color tealIconLight = Color(0xFF0D9488);

  static const Color amberDark = Color(0xFFFBBF24);
  static const Color amberRingDark = Color(0xFFF59E0B);
  static const Color amberLight = Color(0xFFB45309);
  static const Color amberRingLight = Color(0xFFD97706);

  static const Color violetDark = Color(0xFFC4B5FD);
  static const Color violetLight = Color(0xFF6D28D9);

  static const Color skyDark = Color(0xFF38BDF8);
  static const Color skyLight = Color(0xFF0284C7);

  static const Color indigo = Color(0xFF6366F1);

  static Color crimsonText(bool isDark) =>
      isDark ? crimsonSoftDark : crimsonSoftLight;

  static Color tealText(bool isDark) => isDark ? tealDark : tealLight;

  static Color tealIcon(bool isDark) => isDark ? tealIconDark : tealIconLight;

  static Color amberText(bool isDark) => isDark ? amberDark : amberLight;

  static Color amberRing(bool isDark) =>
      isDark ? amberRingDark : amberRingLight;

  static Color violetText(bool isDark) => isDark ? violetDark : violetLight;

  static Color skyIcon(bool isDark) => isDark ? skyDark : skyLight;

  /// Bold `Playfair Display` editorial typography safe for offline widget tests.
  static TextStyle editorial({
    required double fontSize,
    required Color color,
    FontWeight fontWeight = FontWeight.w700,
    double height = 1.2,
    double letterSpacing = -0.2,
    bool tabular = false,
  }) {
    return AppTypography.playfairEditorial(
      fontSize: fontSize,
      color: color,
      fontWeight: fontWeight,
      height: height,
      letterSpacing: letterSpacing,
      tabular: tabular,
    );
  }

  /// Glass card decoration (`liquid-glass` / `liquid-glass-light`).
  static BoxDecoration glassCardDecoration({
    required bool isDark,
    double radius = 28.0,
    bool urgentAmber = false,
    bool elevated = false,
  }) {
    final borderRadius = BorderRadius.circular(radius);
    if (isDark) {
      return BoxDecoration(
        color: elevated
            ? const Color(0xFF0E1018).withValues(alpha: 0.85)
            : Colors.white.withValues(alpha: 0.06),
        borderRadius: borderRadius,
        border: Border.all(
          color: urgentAmber
              ? amberRingDark.withValues(alpha: 0.34)
              : Colors.white.withValues(alpha: 0.12),
          width: 1,
        ),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.45),
            blurRadius: 32,
            offset: const Offset(0, 14),
          ),
          if (urgentAmber)
            BoxShadow(
              color: amberRingDark.withValues(alpha: 0.14),
              blurRadius: 22,
              spreadRadius: 0,
            ),
        ],
      );
    }

    return BoxDecoration(
      color: Colors.white.withValues(alpha: elevated ? 0.90 : 0.82),
      borderRadius: borderRadius,
      border: Border.all(
        color: urgentAmber
            ? amberRingDark.withValues(alpha: 0.38)
            : Colors.white.withValues(alpha: 0.94),
        width: 1,
      ),
      boxShadow: <BoxShadow>[
        BoxShadow(
          color: urgentAmber
              ? amberRingDark.withValues(alpha: 0.12)
              : const Color(0xFF0F172A).withValues(alpha: 0.06),
          blurRadius: 28,
          offset: const Offset(0, 12),
        ),
      ],
    );
  }

  /// Active crimson pill glow shadow.
  static List<BoxShadow> activeCrimsonShadow(bool isDark) => <BoxShadow>[
        BoxShadow(
          color: crimson.withValues(alpha: isDark ? 0.45 : 0.30),
          blurRadius: 18,
          offset: const Offset(0, 6),
        ),
      ];
}

/// Non-interactive ambient indigo, crimson, and amber radial glows matching
/// the Official Hub HTML canvases in both Dark and Light themes.
class CampusHubAmbientBackdrop extends StatelessWidget {
  const CampusHubAmbientBackdrop({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return IgnorePointer(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: CampusHubGlassStyle.canvasColor(isDark),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            Positioned(
              top: -90,
              left: -80,
              child: Container(
                width: 300,
                height: 300,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: <Color>[
                      const Color(0xFF4338CA)
                          .withValues(alpha: isDark ? 0.20 : 0.10),
                      const Color(0xFF4338CA).withValues(alpha: 0.0),
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              top: 140,
              right: -96,
              child: Container(
                width: 280,
                height: 280,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: <Color>[
                      CampusHubGlassStyle.crimson
                          .withValues(alpha: isDark ? 0.15 : 0.09),
                      CampusHubGlassStyle.crimson.withValues(alpha: 0.0),
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              bottom: 120,
              left: -70,
              child: Container(
                width: 250,
                height: 250,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: <Color>[
                      CampusHubGlassStyle.amberRingDark
                          .withValues(alpha: isDark ? 0.10 : 0.07),
                      CampusHubGlassStyle.amberRingDark.withValues(alpha: 0.0),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Optional frosted blur container for floating overlays and cards.
class CampusGlassSurface extends StatelessWidget {
  const CampusGlassSurface({
    super.key,
    required this.child,
    this.radius = 28.0,
    this.padding = EdgeInsets.zero,
    this.urgentAmber = false,
    this.elevated = false,
    this.blurSigma = 12.0,
  });

  final Widget child;
  final double radius;
  final EdgeInsetsGeometry padding;
  final bool urgentAmber;
  final bool elevated;
  final double blurSigma;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final borderRadius = BorderRadius.circular(radius);
    final decoration = CampusHubGlassStyle.glassCardDecoration(
      isDark: isDark,
      radius: radius,
      urgentAmber: urgentAmber,
      elevated: elevated,
    );

    if (blurSigma <= 0) {
      return Container(
        decoration: decoration,
        padding: padding,
        child: child,
      );
    }

    return ClipRRect(
      borderRadius: borderRadius,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
        child: Container(
          decoration: decoration,
          padding: padding,
          child: child,
        ),
      ),
    );
  }
}

/// Verified department / official organizer pill with high-contrast styling.
///
/// Set [onOverlay] to `true` whenever placed on top of a photo/poster scrim
/// so the badge uses an opaque frosted dark surface and crisp white text.
class CampusVerifiedBadge extends StatelessWidget {
  const CampusVerifiedBadge({
    super.key,
    required this.label,
    this.isOfficial = true,
    this.isVerified = true,
    this.compact = false,
    this.onOverlay = false,
  });

  final String label;
  final bool isOfficial;
  final bool isVerified;
  final bool compact;
  final bool onOverlay;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final fontSize = compact ? 10.5 : 11.0;
    final iconSize = compact ? 11.5 : 13.0;
    final hPad = compact ? 8.5 : 10.5;
    final vPad = compact ? 3.0 : 4.0;

    if (onOverlay) {
      final accentIcon = !isVerified
          ? const Color(0xFFCBD5E1)
          : (isOfficial
              ? const Color(0xFF5EEAD4)
              : const Color(0xFF7DD3FC));
      final borderColor = !isVerified
          ? Colors.white.withValues(alpha: 0.34)
          : (isOfficial
              ? const Color(0xFF2DD4BF).withValues(alpha: 0.65)
              : const Color(0xFF38BDF8).withValues(alpha: 0.60));
      return DecoratedBox(
        decoration: BoxDecoration(
          color: const Color(0xFF07080D).withValues(alpha: 0.80),
          borderRadius: AppRadius.fullAll,
          border: Border.all(color: borderColor, width: 1.1),
          boxShadow: const <BoxShadow>[
            BoxShadow(
              color: Color(0x55000000),
              blurRadius: 10,
              offset: Offset(0, 2),
            ),
          ],
        ),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: hPad, vertical: vPad),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (isVerified) ...<Widget>[
                Icon(Icons.verified, size: iconSize, color: accentIcon),
                const SizedBox(width: 4),
              ],
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: fontSize,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.1,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (!isVerified) {
      return DecoratedBox(
        decoration: BoxDecoration(
          color: isDark
              ? Colors.white.withValues(alpha: 0.11)
              : const Color(0xFF0F172A).withValues(alpha: 0.08),
          borderRadius: AppRadius.fullAll,
          border: Border.all(
            color: isDark
                ? Colors.white.withValues(alpha: 0.22)
                : const Color(0xFF0F172A).withValues(alpha: 0.18),
            width: 1,
          ),
        ),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: hPad, vertical: vPad),
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: fontSize,
              fontWeight: FontWeight.w700,
              color: CampusHubGlassStyle.inkBody(isDark),
            ),
          ),
        ),
      );
    }

    if (isOfficial) {
      return DecoratedBox(
        decoration: BoxDecoration(
          color: isDark
              ? const Color(0xFF0D9488).withValues(alpha: 0.24)
              : const Color(0xFFCCFBF1),
          borderRadius: AppRadius.fullAll,
          border: Border.all(
            color: isDark
                ? const Color(0xFF2DD4BF).withValues(alpha: 0.55)
                : const Color(0xFF0D9488).withValues(alpha: 0.45),
            width: 1,
          ),
          boxShadow: isDark
              ? <BoxShadow>[
                  BoxShadow(
                    color: const Color(0xFF14B8A6).withValues(alpha: 0.18),
                    blurRadius: 10,
                  ),
                ]
              : null,
        ),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: hPad, vertical: vPad),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(
                Icons.verified,
                size: iconSize,
                color: CampusHubGlassStyle.tealIcon(isDark),
              ),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: fontSize,
                    fontWeight: FontWeight.w700,
                    color: CampusHubGlassStyle.tealText(isDark),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return DecoratedBox(
      decoration: BoxDecoration(
        color: isDark
            ? const Color(0xFF0284C7).withValues(alpha: 0.22)
            : const Color(0xFFE0F2FE),
        borderRadius: AppRadius.fullAll,
        border: Border.all(
          color: isDark
              ? const Color(0xFF38BDF8).withValues(alpha: 0.48)
              : const Color(0xFF0284C7).withValues(alpha: 0.36),
          width: 1,
        ),
      ),
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: hPad, vertical: vPad),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
              Icons.verified,
              size: iconSize,
              color: CampusHubGlassStyle.skyIcon(isDark),
            ),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: fontSize,
                  fontWeight: FontWeight.w700,
                  color: isDark
                      ? const Color(0xFFBAE6FD)
                      : const Color(0xFF0369A1),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Interactive bookmark button with spring-pop scale animation and >= 48dp hit target.
class CampusBookmarkButton extends StatefulWidget {
  const CampusBookmarkButton({
    super.key,
    required this.isSaved,
    required this.onTap,
    required this.semanticLabel,
    this.frostedBackground = false,
  });

  final bool isSaved;
  final VoidCallback onTap;
  final String semanticLabel;
  final bool frostedBackground;

  @override
  State<CampusBookmarkButton> createState() => _CampusBookmarkButtonState();
}

class _CampusBookmarkButtonState extends State<CampusBookmarkButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );
    _scale = TweenSequence<double>(<TweenSequenceItem<double>>[
      TweenSequenceItem<double>(
        tween: Tween<double>(begin: 1.0, end: 1.28)
            .chain(CurveTween(curve: Curves.easeOut)),
        weight: 45,
      ),
      TweenSequenceItem<double>(
        tween: Tween<double>(begin: 1.28, end: 1.0)
            .chain(CurveTween(curve: Curves.easeInOut)),
        weight: 55,
      ),
    ]).animate(_controller);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final iconColor = widget.isSaved
        ? CampusHubGlassStyle.crimson
        : (widget.frostedBackground
            ? Colors.white
            : CampusHubGlassStyle.inkMuted(isDark));

    return Semantics(
      button: true,
      toggled: widget.isSaved,
      label: widget.semanticLabel,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: AppRadius.fullAll,
          onTap: () {
            unawaited(HapticFeedback.selectionClick());
            if (!reduceMotion) {
              unawaited(_controller.forward(from: 0.0));
            }
            widget.onTap();
          },
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minWidth: AppSpacing.minTouchTarget,
              minHeight: AppSpacing.minTouchTarget,
            ),
            child: Center(
              widthFactor: 1.0,
              heightFactor: 1.0,
              child: Container(
                width: widget.frostedBackground ? 40 : 36,
                height: widget.frostedBackground ? 40 : 36,
                decoration: widget.frostedBackground
                    ? BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.45),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.16),
                          width: 1,
                        ),
                      )
                    : null,
                alignment: Alignment.center,
                child: ScaleTransition(
                  scale: _scale,
                  child: Icon(
                    widget.isSaved ? Icons.bookmark : Icons.bookmark_border,
                    size: widget.frostedBackground ? 20 : 22,
                    color: iconColor,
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

/// Horizontal scrolling filter chip bar styled with liquid-glass inactive pills
/// and crimson active pills, maintaining >= 48dp touch targets.
class CampusFilterChipBar extends StatelessWidget {
  const CampusFilterChipBar({
    super.key,
    required this.labels,
    required this.selectedIndex,
    required this.onSelected,
    this.padding = EdgeInsets.zero,
  });

  final List<String> labels;
  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    return SizedBox(
      height: AppSpacing.minTouchTarget,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: padding,
        itemCount: labels.length,
        separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.xs),
        itemBuilder: (context, index) {
          final isSelected = index == selectedIndex;
          final label = labels[index];
          final textColor = isSelected
              ? Colors.white
              : CampusHubGlassStyle.subtleInk(isDark);

          return Semantics(
            button: true,
            selected: isSelected,
            label: '$label filter',
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: AppRadius.fullAll,
                onTap: () {
                  unawaited(HapticFeedback.selectionClick());
                  onSelected(index);
                },
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    minWidth: AppSpacing.minTouchTarget,
                    minHeight: AppSpacing.minTouchTarget,
                  ),
                  child: Center(
                    widthFactor: 1.0,
                    child: AnimatedContainer(
                      duration: reduceMotion
                          ? Duration.zero
                          : const Duration(milliseconds: 200),
                      curve: Curves.easeOutCubic,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? CampusHubGlassStyle.crimson
                            : (isDark
                                ? Colors.white.withValues(alpha: 0.06)
                                : Colors.white.withValues(alpha: 0.82)),
                        borderRadius: AppRadius.fullAll,
                        border: Border.all(
                          color: isSelected
                              ? Colors.white.withValues(alpha: 0.22)
                              : (isDark
                                  ? Colors.white.withValues(alpha: 0.12)
                                  : Colors.white.withValues(alpha: 0.94)),
                          width: 1,
                        ),
                        boxShadow: isSelected
                            ? CampusHubGlassStyle.activeCrimsonShadow(isDark)
                            : (isDark
                                ? null
                                : <BoxShadow>[
                                    BoxShadow(
                                      color: const Color(0xFF0F172A)
                                          .withValues(alpha: 0.05),
                                      blurRadius: 12,
                                      offset: const Offset(0, 4),
                                    ),
                                  ]),
                      ),
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight:
                              isSelected ? FontWeight.w600 : FontWeight.w500,
                          color: textColor,
                        ),
                      ),
                    ),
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

/// Stacked mini avatar group used beside attendee counts (`312 going`).
class CampusAvatarStack extends StatelessWidget {
  const CampusAvatarStack({
    super.key,
    required this.seed,
    this.count = 3,
  });

  final String seed;
  final int count;

  static const List<Color> _palette = <Color>[
    Color(0xFF4338CA),
    Color(0xFF0F766E),
    Color(0xFFE5232F),
    Color(0xFF0284C7),
    Color(0xFFD97706),
    Color(0xFF7C3AED),
  ];

  static const List<String> _initials = <String>[
    'AK',
    'SR',
    'NV',
    'PM',
    'RK',
    'DT',
    'VS',
    'MK',
  ];

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ringColor =
        isDark ? const Color(0xFF0E1018) : const Color(0xFFFFFFFF);
    final baseHash = seed.hashCode.abs();
    final itemCount = count.clamp(1, 3);
    final totalWidth = 24.0 + (itemCount - 1) * 16.0;

    return SizedBox(
      width: totalWidth,
      height: 24,
      child: Stack(
        children: <Widget>[
          for (var i = 0; i < itemCount; i++)
            Positioned(
              left: i * 16.0,
              child: Container(
                width: 24,
                height: 24,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: _palette[(baseHash + i * 2) % _palette.length],
                  shape: BoxShape.circle,
                  border: Border.all(color: ringColor, width: 2),
                ),
                child: Text(
                  _initials[(baseHash + i) % _initials.length],
                  style: const TextStyle(
                    fontSize: 9,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                    height: 1.0,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Subtle crimson LIVE badge with pulsing dot (safely pauses in widget tests).
class CampusLiveBadge extends StatelessWidget {
  const CampusLiveBadge({super.key, this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: CampusHubGlassStyle.crimson,
        borderRadius: AppRadius.fullAll,
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.30),
          width: 1,
        ),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: CampusHubGlassStyle.crimson.withValues(alpha: 0.65),
            blurRadius: 16,
          ),
        ],
      ),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: widgetPadding(compact),
          vertical: compact ? 3 : 4,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const TrashlyPulseDot(
              color: Colors.white,
              size: 6,
              duration: Duration(milliseconds: 1800),
            ),
            const SizedBox(width: 5),
            Text(
              'LIVE',
              style: TextStyle(
                fontSize: compact ? 10 : 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.6,
                color: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }

  static double widgetPadding(bool compact) => compact ? 8 : 10;
}

/// Pulsing live indicator dot for "N happening now" strip.
class CampusLiveDot extends StatelessWidget {
  const CampusLiveDot({super.key, this.color = CampusHubGlassStyle.crimson});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return TrashlyPulseDot(
      color: color,
      size: 8,
      duration: const Duration(milliseconds: 2000),
    );
  }
}
