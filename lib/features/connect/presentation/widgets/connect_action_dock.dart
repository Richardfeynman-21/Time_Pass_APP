import 'dart:async' show unawaited;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';

/// Stitch Liquid Glass 2-button Campus Connect action dock:
/// Frosted Pass (60dp) and Crimson Gradient Like (74dp).
class ConnectActionDock extends StatelessWidget {
  const ConnectActionDock({
    super.key,
    required this.onPass,
    required this.onLike,
  });

  final VoidCallback onPass;
  final VoidCallback onLike;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        _DockCircleButton(
          key: const ValueKey<String>('connect_pass_button'),
          size: 60,
          semanticLabel: 'Pass',
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: isDark
                ? <Color>[
                    Colors.white.withValues(alpha: 0.09),
                    Colors.white.withValues(alpha: 0.03),
                  ]
                : <Color>[
                    Colors.white.withValues(alpha: 0.88),
                    Colors.white.withValues(alpha: 0.68),
                  ],
          ),
          borderColor: isDark
              ? Colors.white.withValues(alpha: 0.14)
              : const Color(0x140F172A),
          boxShadow: isDark
              ? null
              : const <BoxShadow>[
                  BoxShadow(
                    color: Color(0x120F172A),
                    blurRadius: 20,
                    offset: Offset(0, 8),
                  ),
                ],
          onPressed: () {
            unawaited(HapticFeedback.lightImpact());
            onPass();
          },
          child: Icon(
            Icons.close,
            size: 26,
            color:
                isDark ? const Color(0xFFDCE2EE) : const Color(0xFF3D4556),
          ),
        ),
        const SizedBox(width: AppSpacing.xl),
        _DockCircleButton(
          key: const ValueKey<String>('connect_like_button'),
          size: 74,
          semanticLabel: 'Like',
          backgroundColor: isDark ? AppColors.darkPrimaryAccent : null,
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: <Color>[
              Color(0xFFD91E2A),
              Color(0xFFB91C1C),
            ],
          ),
          borderColor: Colors.white.withValues(alpha: isDark ? 0.34 : 0.40),
          boxShadow: isDark
              ? null
              : <BoxShadow>[
                  BoxShadow(
                    color: const Color(0xFFE5232F).withValues(alpha: 0.36),
                    blurRadius: 26,
                    spreadRadius: -2,
                    offset: const Offset(0, 10),
                  ),
                ],
          onPressed: () {
            unawaited(HapticFeedback.mediumImpact());
            onLike();
          },
          child: const Icon(
            Icons.favorite,
            size: 32,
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
                  scale: _pressed ? 0.90 : 1.0,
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
