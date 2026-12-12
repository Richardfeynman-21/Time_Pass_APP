import 'dart:async' show unawaited;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/app_radius.dart';
import '../theme/app_spacing.dart';

/// Circular icon button guaranteeing a >= 48x48dp interactive hitbox,
/// with tactile press scale and animated icon morphing.
class TrashlyIconButton extends StatefulWidget {
  const TrashlyIconButton({
    super.key,
    required this.icon,
    required this.semanticLabel,
    required this.onPressed,
    this.iconColor,
    this.backgroundColor,
    this.borderColor,
    this.iconSize = 20.0,
    this.visualSize = 40.0,
  });

  final IconData icon;
  final String semanticLabel;
  final VoidCallback? onPressed;
  final Color? iconColor;
  final Color? backgroundColor;
  final Color? borderColor;
  final double iconSize;
  final double visualSize;

  @override
  State<TrashlyIconButton> createState() => _TrashlyIconButtonState();
}

class _TrashlyIconButtonState extends State<TrashlyIconButton> {
  bool _isPressed = false;

  void _setPressed(bool pressed) {
    if (_isPressed == pressed) return;
    setState(() => _isPressed = pressed);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final enabled = widget.onPressed != null;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final resolvedIconColor = widget.iconColor ?? colors.inkPrimary;
    final effectiveIconColor = enabled
        ? resolvedIconColor
        : resolvedIconColor.withValues(alpha: 0.45);

    return Tooltip(
      message: widget.semanticLabel,
      child: Semantics(
        button: true,
        enabled: enabled,
        label: widget.semanticLabel,
        child: AnimatedScale(
          scale: (_isPressed && enabled) ? 0.90 : 1.0,
          duration: reduceMotion
              ? Duration.zero
              : const Duration(milliseconds: 100),
          curve: Curves.easeOutCubic,
          child: Material(
            color: Colors.transparent,
            elevation: 0,
            shape: const CircleBorder(),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: enabled
                  ? () {
                      _setPressed(false);
                      unawaited(HapticFeedback.selectionClick());
                      widget.onPressed?.call();
                    }
                  : null,
              onHighlightChanged: enabled ? _setPressed : null,
              borderRadius: AppRadius.fullAll,
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  minWidth: AppSpacing.minTouchTarget,
                  minHeight: AppSpacing.minTouchTarget,
                ),
                child: Center(
                  widthFactor: 1.0,
                  heightFactor: 1.0,
                  child: AnimatedContainer(
                    duration: reduceMotion
                        ? Duration.zero
                        : const Duration(milliseconds: 160),
                    curve: Curves.easeOutCubic,
                    width: widget.visualSize,
                    height: widget.visualSize,
                    decoration: BoxDecoration(
                      color: widget.backgroundColor,
                      shape: BoxShape.circle,
                      border: widget.borderColor == null
                          ? null
                          : Border.all(color: widget.borderColor!, width: 1),
                    ),
                    child: AnimatedSwitcher(
                      duration: reduceMotion
                          ? Duration.zero
                          : const Duration(milliseconds: 180),
                      switchInCurve: Curves.easeOutBack,
                      switchOutCurve: Curves.easeIn,
                      transitionBuilder: (child, animation) {
                        return ScaleTransition(
                          scale: Tween<double>(begin: 0.78, end: 1.0)
                              .animate(animation),
                          child: FadeTransition(opacity: animation, child: child),
                        );
                      },
                      child: Icon(
                        widget.icon,
                        key: ValueKey<IconData>(widget.icon),
                        size: widget.iconSize,
                        color: effectiveIconColor,
                      ),
                    ),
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
