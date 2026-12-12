import 'dart:async' show unawaited;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';

/// Stitch 3-button Campus Connect action dock:
/// Pass (56dp), Wave (48dp), and glowing Like (64dp).
class ConnectActionDock extends StatelessWidget {
  const ConnectActionDock({
    super.key,
    required this.onPass,
    required this.onWave,
    required this.onLike,
    this.hasWaved = false,
  });

  final VoidCallback onPass;
  final VoidCallback onWave;
  final VoidCallback onLike;
  final bool hasWaved;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        _DockCircleButton(
          key: const ValueKey<String>('connect_pass_button'),
          size: 56,
          semanticLabel: 'Pass',
          backgroundColor:
              isDark ? AppColors.darkSurfaceRecessed : AppColors.lightSurface,
          borderColor:
              isDark ? AppColors.darkBorder : const Color(0xCCE7E5E4),
          boxShadow: isDark
              ? null
              : const <BoxShadow>[
                  BoxShadow(
                    color: Color(0x14000000),
                    blurRadius: 10,
                    offset: Offset(0, 4),
                  ),
                ],
          onPressed: () {
            unawaited(HapticFeedback.lightImpact());
            onPass();
          },
          child: Icon(
            Icons.close,
            size: 24,
            color:
                isDark ? AppColors.darkInkPrimary : const Color(0xFF78716C),
          ),
        ),
        const SizedBox(width: AppSpacing.lg),
        _DockCircleButton(
          key: const ValueKey<String>('connect_wave_button'),
          size: 48,
          semanticLabel: 'Wave',
          backgroundColor: hasWaved
              ? (isDark ? AppColors.darkRedTint : const Color(0xFFDBEAFE))
              : (isDark
                  ? AppColors.darkSurfaceRecessed
                  : AppColors.lightBlueSoft),
          borderColor: hasWaved
              ? (isDark
                  ? AppColors.darkRedTintBorder
                  : AppColors.lightBlueAccent)
              : (isDark ? AppColors.darkBorder : const Color(0xFFBFDBFE)),
          boxShadow: isDark
              ? null
              : const <BoxShadow>[
                  BoxShadow(
                    color: Color(0x0D000000),
                    blurRadius: 6,
                    offset: Offset(0, 2),
                  ),
                ],
          onPressed: onWave,
          child: Icon(
            hasWaved ? Icons.waving_hand : Icons.waving_hand_outlined,
            size: 21,
            color: isDark
                ? (hasWaved
                    ? AppColors.darkPrimaryAccent
                    : AppColors.darkInkPrimary)
                : AppColors.lightBlueAccent,
          ),
        ),
        const SizedBox(width: AppSpacing.lg),
        _DockCircleButton(
          key: const ValueKey<String>('connect_like_button'),
          size: 64,
          semanticLabel: 'Like',
          gradient: isDark
              ? null
              : const LinearGradient(
                  begin: Alignment.bottomLeft,
                  end: Alignment.topRight,
                  colors: <Color>[
                    Color(0xFF2563EB),
                    Color(0xFF1D4ED8),
                  ],
                ),
          backgroundColor: isDark ? AppColors.darkPrimaryAccent : null,
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: isDark
                  ? AppColors.darkPrimaryAccent.withValues(alpha: 0.40)
                  : AppColors.lightBlueAccent.withValues(alpha: 0.45),
              blurRadius: 24,
              spreadRadius: -2,
              offset: const Offset(0, 8),
            ),
          ],
          onPressed: () {
            unawaited(HapticFeedback.mediumImpact());
            onLike();
          },
          child: const Icon(
            Icons.favorite,
            size: 30,
            color: Colors.white,
          ),
        ),
      ],
    );
  }
}

class _DockCircleButton extends StatefulWidget {
  const _DockCircleButton({
    super.key,
    required this.size,
    required this.semanticLabel,
    required this.onPressed,
    required this.child,
    this.backgroundColor,
    this.gradient,
    this.borderColor,
    this.boxShadow,
  });

  final double size;
  final String semanticLabel;
  final VoidCallback onPressed;
  final Widget child;
  final Color? backgroundColor;
  final Gradient? gradient;
  final Color? borderColor;
  final List<BoxShadow>? boxShadow;

  @override
  State<_DockCircleButton> createState() => _DockCircleButtonState();
}

class _DockCircleButtonState extends State<_DockCircleButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: widget.semanticLabel,
      child: Semantics(
        button: true,
        label: widget.semanticLabel,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: widget.onPressed,
            onHighlightChanged: (value) {
              if (_pressed != value) {
                setState(() => _pressed = value);
              }
            },
            borderRadius: AppRadius.fullAll,
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minWidth: AppSpacing.minTouchTarget,
                minHeight: AppSpacing.minTouchTarget,
              ),
              child: Center(
                widthFactor: 1.0,
                heightFactor: 1.0,
                child: AnimatedScale(
                  scale: _pressed ? 0.92 : 1.0,
                  duration: const Duration(milliseconds: 120),
                  curve: Curves.easeOut,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    curve: Curves.easeOutCubic,
                    width: widget.size,
                    height: widget.size,
                    decoration: BoxDecoration(
                      color: widget.backgroundColor,
                      gradient: widget.gradient,
                      shape: BoxShape.circle,
                      border: widget.borderColor == null
                          ? null
                          : Border.all(color: widget.borderColor!, width: 1),
                      boxShadow: widget.boxShadow,
                    ),
                    alignment: Alignment.center,
                    child: widget.child,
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
