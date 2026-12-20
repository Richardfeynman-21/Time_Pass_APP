import 'dart:async' show unawaited;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/app_radius.dart';
import '../theme/app_spacing.dart';

/// Visual variant for [TrashlyButton].
enum TrashlyButtonVariant { primary, subtle, ghost, destructive }

/// Vertical sizing preset for [TrashlyButton] (both enforce >= 48dp hitbox).
enum TrashlyButtonSize { regular, compact }

/// Planar pill button with >= 48dp touch target, tactile press scale,
/// haptic feedback, and zero drop shadows.
class TrashlyButton extends StatefulWidget {
  const TrashlyButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.variant = TrashlyButtonVariant.primary,
    this.size = TrashlyButtonSize.regular,
    this.leadingIcon,
    this.trailingIcon,
    this.isLoading = false,
    this.isExpanded = false,
    this.gradient,
    this.backgroundColor,
    this.foregroundColor,
    this.borderColor,
  });

  final String label;
  final VoidCallback? onPressed;
  final TrashlyButtonVariant variant;
  final TrashlyButtonSize size;
  final IconData? leadingIcon;
  final IconData? trailingIcon;
  final bool isLoading;
  final bool isExpanded;
  final Gradient? gradient;
  final Color? backgroundColor;
  final Color? foregroundColor;
  final Color? borderColor;

  @override
  State<TrashlyButton> createState() => _TrashlyButtonState();
}

class _TrashlyButtonState extends State<TrashlyButton> {
  bool _isPressed = false;

  void _setPressed(bool pressed) {
    if (_isPressed == pressed) return;
    setState(() => _isPressed = pressed);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final enabled = widget.onPressed != null && !widget.isLoading;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final minHeight = widget.size == TrashlyButtonSize.regular
        ? 52.0
        : AppSpacing.minTouchTarget;
    final horizontalPadding = widget.size == TrashlyButtonSize.regular
        ? AppSpacing.lg
        : AppSpacing.md;

    final (Color resolvedBg, Color resolvedFg, Color? resolvedBorder) =
        switch (widget.variant) {
      TrashlyButtonVariant.primary => (
          colors.primaryAction,
          colors.onPrimaryAction,
          null,
        ),
      TrashlyButtonVariant.subtle => (
          colors.surfaceControl,
          colors.inkPrimary,
          colors.border,
        ),
      TrashlyButtonVariant.ghost => (
          Colors.transparent,
          colors.inkPrimary,
          colors.border,
        ),
      TrashlyButtonVariant.destructive => (
          colors.accentRedTint,
          colors.accentRed,
          colors.accentRedBorder,
        ),
    };

    final bg = widget.backgroundColor ?? resolvedBg;
    final fg = widget.foregroundColor ?? resolvedFg;
    final borderColor = widget.borderColor ?? resolvedBorder;
    final activeGradient = enabled ? widget.gradient : null;

    final effectiveBg = activeGradient != null
        ? Colors.transparent
        : (enabled || bg == Colors.transparent ? bg : bg.withValues(alpha: 0.45));
    final effectiveFg = enabled ? fg : fg.withValues(alpha: 0.45);
    final effectiveBorder = borderColor == null
        ? BorderSide.none
        : BorderSide(
            color: enabled
                ? borderColor
                : borderColor.withValues(alpha: 0.45),
            width: 1,
          );

    final textStyle = (Theme.of(context).textTheme.labelLarge ??
            const TextStyle(fontSize: 14, fontWeight: FontWeight.w600))
        .copyWith(color: effectiveFg);

    final Widget leadingSlot = AnimatedSwitcher(
      duration: reduceMotion
          ? Duration.zero
          : const Duration(milliseconds: 180),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      child: widget.isLoading
          ? Padding(
              key: const ValueKey<String>('loading'),
              padding: const EdgeInsets.only(right: AppSpacing.xs),
              child: RepaintBoundary(
                child: SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: effectiveFg,
                  ),
                ),
              ),
            )
          : (widget.leadingIcon != null
              ? Padding(
                  key: ValueKey<IconData>(widget.leadingIcon!),
                  padding: const EdgeInsets.only(right: AppSpacing.xs),
                  child: Icon(
                    widget.leadingIcon,
                    size: 18,
                    color: effectiveFg,
                  ),
                )
              : const SizedBox.shrink(key: ValueKey<String>('none'))),
    );

    final Widget content = Padding(
      padding: EdgeInsets.symmetric(
        horizontal: horizontalPadding,
        vertical: AppSpacing.xs,
      ),
      child: Row(
        mainAxisSize: widget.isExpanded ? MainAxisSize.max : MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          leadingSlot,
          Flexible(
            child: Text(
              widget.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: textStyle,
            ),
          ),
          if (widget.trailingIcon != null && !widget.isLoading) ...<Widget>[
            const SizedBox(width: AppSpacing.xs),
            Icon(widget.trailingIcon, size: 18, color: effectiveFg),
          ],
        ],
      ),
    );

    void handleTap() {
      _setPressed(false);
      unawaited(HapticFeedback.lightImpact());
      widget.onPressed?.call();
    }

    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.label,
      excludeSemantics: true,
      onTap: enabled ? handleTap : null,
      child: AnimatedScale(
        scale: (_isPressed && enabled) ? 0.965 : 1.0,
        duration: reduceMotion
            ? Duration.zero
            : const Duration(milliseconds: 110),
        curve: Curves.easeOutCubic,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minWidth:
                widget.isExpanded ? double.infinity : AppSpacing.minTouchTarget,
            minHeight: minHeight,
          ),
          child: Material(
            color: Colors.transparent,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: AppRadius.pillAll,
              side: effectiveBorder,
            ),
            clipBehavior: Clip.antiAlias,
            child: Ink(
              decoration: BoxDecoration(
                color: activeGradient == null ? effectiveBg : null,
                gradient: activeGradient,
                borderRadius: AppRadius.pillAll,
              ),
              child: InkWell(
                onTap: enabled ? handleTap : null,
                onHighlightChanged: enabled ? _setPressed : null,
                borderRadius: AppRadius.pillAll,
                highlightColor: colors.surfacePressed.withValues(alpha: 0.35),
                child: Center(
                  widthFactor: widget.isExpanded ? null : 1.0,
                  child: content,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
