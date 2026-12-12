import 'dart:async' show unawaited;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/app_radius.dart';
import '../theme/app_spacing.dart';

/// Planar surface container with a 1px hairline border, tactile press scale,
/// and zero drop shadows.
class TrashlyCard extends StatefulWidget {
  const TrashlyCard({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(AppSpacing.lg),
    this.borderRadius = AppRadius.card,
    this.backgroundColor,
    this.borderColor,
  });

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;
  final double borderRadius;
  final Color? backgroundColor;
  final Color? borderColor;

  @override
  State<TrashlyCard> createState() => _TrashlyCardState();
}

class _TrashlyCardState extends State<TrashlyCard> {
  bool _isPressed = false;

  void _setPressed(bool pressed) {
    if (_isPressed == pressed) return;
    setState(() => _isPressed = pressed);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final radius = BorderRadius.circular(widget.borderRadius);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final interactive = widget.onTap != null;

    final card = Material(
      color: widget.backgroundColor ?? colors.surface,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(
          color: widget.borderColor ?? colors.border,
          width: 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: !interactive
          ? Padding(padding: widget.padding, child: widget.child)
          : InkWell(
              onTap: () {
                _setPressed(false);
                unawaited(HapticFeedback.selectionClick());
                widget.onTap?.call();
              },
              onHighlightChanged: _setPressed,
              borderRadius: radius,
              highlightColor: colors.surfacePressed.withValues(alpha: 0.4),
              child: Padding(padding: widget.padding, child: widget.child),
            ),
    );

    if (!interactive) return card;

    return AnimatedScale(
      scale: _isPressed ? 0.985 : 1.0,
      duration:
          reduceMotion ? Duration.zero : const Duration(milliseconds: 110),
      curve: Curves.easeOutCubic,
      child: card,
    );
  }
}
