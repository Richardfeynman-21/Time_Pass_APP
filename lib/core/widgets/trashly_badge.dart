import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/app_radius.dart';
import '../theme/app_spacing.dart';

/// Semantic tone presets for [TrashlyBadge].
enum TrashlyBadgeTone {
  live,
  verified,
  purge,
  info,
  warning,
  purple,
  neutral,
}

/// Compact non-interactive status, zone, or category pill.
class TrashlyBadge extends StatelessWidget {
  const TrashlyBadge({
    super.key,
    required this.label,
    this.tone = TrashlyBadgeTone.neutral,
    this.icon,
    this.showDot = false,
    this.uppercase = false,
  });

  final String label;
  final TrashlyBadgeTone tone;
  final IconData? icon;
  final bool showDot;
  final bool uppercase;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;

    final (Color bg, Color fg, Color? borderColor) = switch (tone) {
      TrashlyBadgeTone.live => (
          colors.accentGreenTint,
          colors.accentGreen,
          colors.accentGreen.withValues(alpha: 0.3),
        ),
      TrashlyBadgeTone.verified => (
          colors.accentBlueTint,
          colors.accentBlue,
          null,
        ),
      TrashlyBadgeTone.purge => (
          colors.accentRedTint,
          colors.accentRed,
          colors.accentRedBorder,
        ),
      TrashlyBadgeTone.info => (
          colors.accentBlueTint,
          colors.accentBlue,
          null,
        ),
      TrashlyBadgeTone.warning => (
          colors.accentOrangeTint,
          colors.accentOrange,
          null,
        ),
      TrashlyBadgeTone.purple => (
          colors.accentPurpleTint,
          colors.accentPurple,
          null,
        ),
      TrashlyBadgeTone.neutral => (
          colors.surfaceControl,
          colors.inkMuted,
          colors.border,
        ),
    };

    final displayLabel = uppercase ? label.toUpperCase() : label;
    final textStyle = (Theme.of(context).textTheme.labelSmall ??
            const TextStyle(fontSize: 11, fontWeight: FontWeight.w600))
        .copyWith(color: fg);

    return DecoratedBox(
      decoration: BoxDecoration(
        color: bg,
        borderRadius: AppRadius.fullAll,
        border: borderColor == null
            ? null
            : Border.all(color: borderColor, width: 1),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.xs,
          vertical: AppSpacing.xxs,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            if (showDot) ...<Widget>[
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  color: fg,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: AppSpacing.xxs),
            ],
            if (icon != null) ...<Widget>[
              Icon(icon, size: 12, color: fg),
              const SizedBox(width: AppSpacing.xxs),
            ],
            Flexible(
              child: Text(
                displayLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textStyle,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
