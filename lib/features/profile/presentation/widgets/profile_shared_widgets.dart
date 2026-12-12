import 'dart:async' show unawaited;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';

/// Shared Stitch color mappings for the Profile & Settings module across
/// Editorial Light and Obsidian AMOLED Dark modes.
abstract final class ProfileStyleTokens {
  static Color subtleSurface(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return isDark
        ? AppColors.darkSurfaceElevated
        : AppColors.lightSurfaceSubtle;
  }

  static Color accentSolid(BuildContext context) =>
      context.trashlyColors.roseAccent;

  static Color accentText(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final colors = context.trashlyColors;
    return isDark ? colors.accentRed : colors.roseAccent;
  }

  static Color accentSoftFill(BuildContext context) =>
      context.trashlyColors.accentRedTint;

  static Color onAccentSolid() => AppColors.darkInkPrimary;
}

/// Uppercase Stitch section header (`PROFILE & SAFETY`, `PREFERENCES`, etc.).
class ProfileSectionLabel extends StatelessWidget {
  const ProfileSectionLabel({
    super.key,
    required this.label,
  });

  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
      child: Text(
        label.toUpperCase(),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: textTheme.labelSmall?.copyWith(
          color: colors.inkMuted,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.7,
        ),
      ),
    );
  }
}

/// Full-width Stitch primary CTA button (`rounded-2xl`, >= 48dp touch target).
class ProfileCtaButton extends StatelessWidget {
  const ProfileCtaButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.backgroundColor,
    this.foregroundColor,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final Color? backgroundColor;
  final Color? foregroundColor;

  @override
  Widget build(BuildContext context) {
    final bg = backgroundColor ?? ProfileStyleTokens.accentSolid(context);
    final fg = foregroundColor ?? ProfileStyleTokens.onAccentSolid();
    final textTheme = Theme.of(context).textTheme;

    void handleTap() {
      unawaited(HapticFeedback.lightImpact());
      onPressed?.call();
    }

    return Semantics(
      button: true,
      enabled: onPressed != null,
      label: label,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 50),
        child: Material(
          color: bg,
          elevation: 0,
          borderRadius: AppRadius.inputAll,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onPressed != null ? handleTap : null,
            borderRadius: AppRadius.inputAll,
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: AppSpacing.sm,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  if (icon != null) ...<Widget>[
                    Icon(icon, size: 18, color: fg),
                    const SizedBox(width: AppSpacing.xs),
                  ],
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: textTheme.labelLarge?.copyWith(
                        color: fg,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Tappable selectable chip with >= 48dp touch height and Stitch active styling.
class ProfileSelectableChip extends StatelessWidget {
  const ProfileSelectableChip({
    super.key,
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final textTheme = Theme.of(context).textTheme;
    final bg = isSelected
        ? ProfileStyleTokens.accentSoftFill(context)
        : ProfileStyleTokens.subtleSurface(context);
    final borderColor =
        isSelected ? ProfileStyleTokens.accentSolid(context) : colors.border;
    final textColor = isSelected
        ? ProfileStyleTokens.accentText(context)
        : colors.inkMuted;

    return Semantics(
      button: true,
      selected: isSelected,
      label: label,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {
            unawaited(HapticFeedback.selectionClick());
            onTap();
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
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: AppSpacing.xs,
                ),
                decoration: BoxDecoration(
                  color: bg,
                  borderRadius: AppRadius.fullAll,
                  border: Border.all(color: borderColor, width: 1),
                ),
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.labelMedium?.copyWith(
                    color: textColor,
                    fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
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

/// Stitch-styled radio selection row inside a grouped rounded-3xl card.
class ProfileRadioOptionTile extends StatelessWidget {
  const ProfileRadioOptionTile({
    super.key,
    required this.title,
    this.subtitle,
    required this.isSelected,
    required this.onTap,
  });

  final String title;
  final String? subtitle;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final textTheme = Theme.of(context).textTheme;
    final accent = ProfileStyleTokens.accentSolid(context);

    return Semantics(
      inMutuallyExclusiveGroup: true,
      selected: isSelected,
      label: title,
      child: Material(
        color: ProfileStyleTokens.subtleSurface(context),
        borderRadius: AppRadius.inputAll,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () {
            unawaited(HapticFeedback.selectionClick());
            onTap();
          },
          borderRadius: AppRadius.inputAll,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: AppSpacing.minTouchTarget + 8,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.sm,
                vertical: AppSpacing.sm,
              ),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Text(
                          title,
                          style: textTheme.bodyMedium?.copyWith(
                            color: colors.inkPrimary,
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                          ),
                        ),
                        if (subtitle != null) ...<Widget>[
                          const SizedBox(height: 2),
                          Text(
                            subtitle!,
                            style: textTheme.labelMedium?.copyWith(
                              color: colors.inkMuted,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  _StitchRadioCircle(
                    isSelected: isSelected,
                    activeColor: accent,
                    borderColor: colors.inkMuted,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _StitchRadioCircle extends StatelessWidget {
  const _StitchRadioCircle({
    required this.isSelected,
    required this.activeColor,
    required this.borderColor,
  });

  final bool isSelected;
  final Color activeColor;
  final Color borderColor;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      width: 22,
      height: 22,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: isSelected ? activeColor : borderColor,
          width: isSelected ? 6.5 : 1.75,
        ),
      ),
    );
  }
}

/// Stitch-styled toggle switch row inside a grouped rounded-3xl card.
class ProfileSwitchRow extends StatelessWidget {
  const ProfileSwitchRow({
    super.key,
    required this.title,
    this.subtitle,
    required this.value,
    required this.onChanged,
    this.padding = const EdgeInsets.all(AppSpacing.md),
  });

  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final textTheme = Theme.of(context).textTheme;
    final accent = ProfileStyleTokens.accentSolid(context);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          unawaited(HapticFeedback.selectionClick());
          onChanged(!value);
        },
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: AppSpacing.minTouchTarget),
          child: Padding(
            padding: padding,
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(
                        title,
                        style: textTheme.bodyMedium?.copyWith(
                          color: colors.inkPrimary,
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                        ),
                      ),
                      if (subtitle != null) ...<Widget>[
                        const SizedBox(height: 2),
                        Text(
                          subtitle!,
                          style: textTheme.labelMedium?.copyWith(
                            color: colors.inkMuted,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Switch(
                  value: value,
                  onChanged: (next) {
                    unawaited(HapticFeedback.selectionClick());
                    onChanged(next);
                  },
                  activeThumbColor: AppColors.darkInkPrimary,
                  activeTrackColor: accent,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
