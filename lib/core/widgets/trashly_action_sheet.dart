import 'dart:async' show unawaited;
import 'dart:ui' show ImageFilter;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/app_radius.dart';
import '../theme/app_spacing.dart';
import 'trashly_icon_button.dart';

/// Visual tone for an item inside [TrashlyActionGroup] or [TrashlyPopupMenuItem].
enum TrashlyActionTone {
  neutral,
  accent,
  brand,
  warning,
  success,
  destructive,
}

/// Declarative item rendered inside [showTrashlyActionSheet] or [TrashlyActionGroup].
class TrashlyActionItem {
  const TrashlyActionItem({
    this.key,
    required this.icon,
    required this.label,
    this.subtitle,
    this.tone = TrashlyActionTone.neutral,
    this.isSelected = false,
    this.showChevron = false,
    this.trailing,
    this.onTap,
  });

  final Key? key;
  final IconData icon;
  final String label;
  final String? subtitle;
  final TrashlyActionTone tone;
  final bool isSelected;
  final bool showChevron;
  final Widget? trailing;
  final VoidCallback? onTap;
}

/// Palette helpers shared by all Trashly menus, bottom sheets, and popovers.
abstract final class TrashlyMenuSurface {
  static Color background(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return isDark ? const Color(0xFF131418) : AppColors.lightSurface;
  }

  static Color groupBackground(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return isDark ? const Color(0xFF1B1C22) : AppColors.lightSurfaceRecessed;
  }

  static Color outerBorder(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return isDark
        ? Colors.white.withValues(alpha: 0.10)
        : AppColors.lightBorderVibrant;
  }

  static Color groupBorder(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return isDark
        ? Colors.white.withValues(alpha: 0.07)
        : AppColors.lightBorderSubtleVibrant;
  }

  static Color divider(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return isDark
        ? Colors.white.withValues(alpha: 0.07)
        : AppColors.lightBorderVibrant.withValues(alpha: 0.8);
  }

  static Color handle(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return isDark
        ? Colors.white.withValues(alpha: 0.22)
        : AppColors.lightInkGhost.withValues(alpha: 0.72);
  }

  static ({Color iconBg, Color iconBorder, Color iconColor, Color textColor})
      colorsForTone(BuildContext context, TrashlyActionTone tone) {
    final colors = context.trashlyColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return switch (tone) {
      TrashlyActionTone.neutral => (
          iconBg: isDark
              ? Colors.white.withValues(alpha: 0.07)
              : colors.surface,
          iconBorder: isDark
              ? Colors.white.withValues(alpha: 0.09)
              : colors.border,
          iconColor: colors.inkPrimary,
          textColor: colors.inkPrimary,
        ),
      TrashlyActionTone.accent => (
          iconBg: isDark
              ? colors.accentBlue.withValues(alpha: 0.16)
              : colors.accentBlueTint,
          iconBorder: colors.accentBlue.withValues(alpha: isDark ? 0.24 : 0.18),
          iconColor: colors.accentBlue,
          textColor: colors.inkPrimary,
        ),
      TrashlyActionTone.brand => (
          iconBg: colors.roseAccent.withValues(alpha: isDark ? 0.18 : 0.10),
          iconBorder: colors.roseAccent.withValues(alpha: isDark ? 0.28 : 0.20),
          iconColor: colors.roseAccent,
          textColor: colors.inkPrimary,
        ),
      TrashlyActionTone.warning => (
          iconBg: isDark
              ? colors.accentOrange.withValues(alpha: 0.16)
              : colors.accentOrangeTint,
          iconBorder:
              colors.accentOrange.withValues(alpha: isDark ? 0.26 : 0.20),
          iconColor: colors.accentOrange,
          textColor: colors.inkPrimary,
        ),
      TrashlyActionTone.success => (
          iconBg: isDark
              ? colors.accentGreen.withValues(alpha: 0.16)
              : colors.accentGreenTint,
          iconBorder:
              colors.accentGreen.withValues(alpha: isDark ? 0.26 : 0.20),
          iconColor: colors.accentGreen,
          textColor: colors.inkPrimary,
        ),
      TrashlyActionTone.destructive => (
          iconBg: colors.error.withValues(alpha: isDark ? 0.18 : 0.11),
          iconBorder: colors.error.withValues(alpha: isDark ? 0.28 : 0.20),
          iconColor: colors.error,
          textColor: colors.error,
        ),
    };
  }
}

/// Opens a unified floating rounded modal bottom sheet matching Trashly's
/// planar tonal design system across Light and AMOLED Dark themes.
Future<T?> showTrashlySheet<T>({
  required BuildContext context,
  String? title,
  String? subtitle,
  bool showCloseButton = false,
  String closeSemanticLabel = 'Close',
  EdgeInsetsGeometry contentPadding = const EdgeInsets.fromLTRB(
    AppSpacing.md,
    AppSpacing.sm,
    AppSpacing.md,
    AppSpacing.md,
  ),
  bool scrollable = true,
  double maxWidth = 460,
  required Widget Function(BuildContext sheetContext) builder,
}) {
  final colors = context.trashlyColors;
  return showModalBottomSheet<T>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    barrierColor: colors.scrim,
    elevation: 0,
    builder: (sheetContext) {
      return TrashlySheetFrame(
        title: title,
        subtitle: subtitle,
        showCloseButton: showCloseButton,
        closeSemanticLabel: closeSemanticLabel,
        contentPadding: contentPadding,
        scrollable: scrollable,
        maxWidth: maxWidth,
        child: builder(sheetContext),
      );
    },
  );
}

/// Reusable floating rounded sheet container with drag handle, hairline border,
/// keyboard inset handling, and optional header.
class TrashlySheetFrame extends StatelessWidget {
  const TrashlySheetFrame({
    super.key,
    this.title,
    this.subtitle,
    this.showCloseButton = false,
    this.closeSemanticLabel = 'Close',
    this.contentPadding = const EdgeInsets.fromLTRB(
      AppSpacing.md,
      AppSpacing.sm,
      AppSpacing.md,
      AppSpacing.md,
    ),
    this.scrollable = true,
    this.maxWidth = 460,
    required this.child,
  });

  final String? title;
  final String? subtitle;
  final bool showCloseButton;
  final String closeSemanticLabel;
  final EdgeInsetsGeometry contentPadding;
  final bool scrollable;
  final double maxWidth;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final viewInsetsBottom = MediaQuery.viewInsetsOf(context).bottom;
    final maxHeight = MediaQuery.sizeOf(context).height * 0.88;
    final surfaceBg = TrashlyMenuSurface.background(context);
    final borderColor = TrashlyMenuSurface.outerBorder(context);

    final body = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const TrashlySheetHandle(),
        if (title != null || showCloseButton) ...<Widget>[
          const SizedBox(height: AppSpacing.sm),
          TrashlySheetHeader(
            title: title ?? '',
            subtitle: subtitle,
            showCloseButton: showCloseButton,
            closeSemanticLabel: closeSemanticLabel,
          ),
          const SizedBox(height: AppSpacing.sm),
        ] else
          const SizedBox(height: AppSpacing.sm),
        if (scrollable) Flexible(child: child) else child,
      ],
    );

    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.sm,
          AppSpacing.sm,
          AppSpacing.sm,
          AppSpacing.sm + viewInsetsBottom,
        ),
        child: Align(
          alignment: Alignment.bottomCenter,
          heightFactor: 1.0,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: maxWidth,
              maxHeight: maxHeight,
            ),
            child: ClipRRect(
              borderRadius: const BorderRadius.all(Radius.circular(26)),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
                child: Material(
                  color: surfaceBg.withValues(alpha: 0.96),
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: const BorderRadius.all(Radius.circular(26)),
                    side: BorderSide(color: borderColor, width: 1),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: scrollable
                      ? SingleChildScrollView(
                          padding: contentPadding,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: <Widget>[
                              const TrashlySheetHandle(),
                              if (title != null || showCloseButton) ...<Widget>[
                                const SizedBox(height: AppSpacing.sm),
                                TrashlySheetHeader(
                                  title: title ?? '',
                                  subtitle: subtitle,
                                  showCloseButton: showCloseButton,
                                  closeSemanticLabel: closeSemanticLabel,
                                ),
                                const SizedBox(height: AppSpacing.sm),
                              ] else
                                const SizedBox(height: AppSpacing.sm),
                              child,
                            ],
                          ),
                        )
                      : Padding(
                          padding: contentPadding,
                          child: body,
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

/// Centered top grab handle shared across all modal sheets.
class TrashlySheetHandle extends StatelessWidget {
  const TrashlySheetHandle({super.key});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: 38,
        height: 4,
        decoration: BoxDecoration(
          color: TrashlyMenuSurface.handle(context),
          borderRadius: AppRadius.fullAll,
        ),
      ),
    );
  }
}

/// Standard modal sheet header with crisp typography and optional close button.
class TrashlySheetHeader extends StatelessWidget {
  const TrashlySheetHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.showCloseButton = false,
    this.closeSemanticLabel = 'Close',
  });

  final String title;
  final String? subtitle;
  final bool showCloseButton;
  final String closeSemanticLabel;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final textTheme = Theme.of(context).textTheme;
    final trimmedSubtitle = subtitle?.trim();

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xxs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: (textTheme.titleMedium ??
                          const TextStyle(
                            fontSize: 17.5,
                            fontWeight: FontWeight.w700,
                          ))
                      .copyWith(
                    color: colors.inkPrimary,
                    fontSize: 17.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.35,
                  ),
                ),
                if (trimmedSubtitle != null &&
                    trimmedSubtitle.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 2),
                  Text(
                    trimmedSubtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.bodySmall?.copyWith(
                      color: colors.inkMuted,
                      fontSize: 12.5,
                      height: 1.32,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (showCloseButton) ...<Widget>[
            const SizedBox(width: AppSpacing.xs),
            TrashlyIconButton(
              icon: Icons.close_rounded,
              semanticLabel: closeSemanticLabel,
              backgroundColor: TrashlyMenuSurface.groupBackground(context),
              borderColor: TrashlyMenuSurface.groupBorder(context),
              iconColor: colors.inkMuted,
              visualSize: 32,
              iconSize: 18,
              onPressed: () {
                if (context.mounted) {
                  Navigator.of(context).pop();
                }
              },
            ),
          ],
        ],
      ),
    );
  }
}

/// Opens a unified grouped action sheet with safe actions, optional separate
/// destructive group, and a dedicated Cancel pill at the bottom.
Future<T?> showTrashlyActionSheet<T>({
  required BuildContext context,
  required String title,
  String? subtitle,
  List<TrashlyActionItem> actions = const <TrashlyActionItem>[],
  List<TrashlyActionItem> destructiveActions = const <TrashlyActionItem>[],
  String cancelLabel = 'Cancel',
}) {
  return showTrashlySheet<T>(
    context: context,
    title: title,
    subtitle: subtitle,
    builder: (sheetContext) {
      return TrashlyActionSheetContent(
        actions: actions,
        destructiveActions: destructiveActions,
        cancelLabel: cancelLabel,
      );
    },
  );
}

/// Reusable body for action sheets (can be used inside [showTrashlySheet] or
/// standalone sheet widgets like [ThreadOptionsSheet]).
class TrashlyActionSheetContent extends StatelessWidget {
  const TrashlyActionSheetContent({
    super.key,
    this.actions = const <TrashlyActionItem>[],
    this.destructiveActions = const <TrashlyActionItem>[],
    this.cancelLabel = 'Cancel',
    this.onCancel,
  });

  final List<TrashlyActionItem> actions;
  final List<TrashlyActionItem> destructiveActions;
  final String cancelLabel;
  final VoidCallback? onCancel;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (actions.isNotEmpty) TrashlyActionGroup(items: actions),
        if (actions.isNotEmpty && destructiveActions.isNotEmpty)
          const SizedBox(height: 10),
        if (destructiveActions.isNotEmpty)
          TrashlyActionGroup(
            items: destructiveActions,
            isDestructive: true,
          ),
        const SizedBox(height: 10),
        TrashlySheetCancelButton(
          label: cancelLabel,
          onPressed: onCancel ?? () => Navigator.of(context).pop(),
        ),
      ],
    );
  }
}

/// Grouped tonal card containing [TrashlyActionRow] entries with inset hairline dividers.
class TrashlyActionGroup extends StatelessWidget {
  const TrashlyActionGroup({
    super.key,
    required this.items,
    this.isDestructive = false,
  });

  final List<TrashlyActionItem> items;
  final bool isDestructive;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final bg = isDestructive
        ? colors.accentRedTint
        : TrashlyMenuSurface.groupBackground(context);
    final border = isDestructive
        ? colors.accentRedBorder
        : TrashlyMenuSurface.groupBorder(context);
    final dividerColor = isDestructive
        ? colors.error.withValues(alpha: 0.14)
        : TrashlyMenuSurface.divider(context);

    return Material(
      color: bg,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.all(Radius.circular(18)),
        side: BorderSide(color: border, width: 1),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          for (var i = 0; i < items.length; i++) ...<Widget>[
            TrashlyActionRow(
              key: items[i].key,
              item: items[i],
              forceDestructive: isDestructive,
            ),
            if (i < items.length - 1)
              Divider(
                height: 1,
                thickness: 0.75,
                indent: 58,
                endIndent: 14,
                color: dividerColor,
              ),
          ],
        ],
      ),
    );
  }
}

/// Single >= 48dp touch row with a 34×34dp tinted squircle icon badge.
class TrashlyActionRow extends StatelessWidget {
  const TrashlyActionRow({
    super.key,
    required this.item,
    this.forceDestructive = false,
  });

  final TrashlyActionItem item;
  final bool forceDestructive;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final textTheme = Theme.of(context).textTheme;
    final effectiveTone =
        forceDestructive ? TrashlyActionTone.destructive : item.tone;
    final palette = TrashlyMenuSurface.colorsForTone(context, effectiveTone);
    final subtitle = item.subtitle?.trim();

    Widget? trailing = item.trailing;
    if (trailing == null && item.isSelected) {
      trailing = Icon(
        Icons.check_circle_rounded,
        size: 20,
        color: colors.accentBlue,
      );
    } else if (trailing == null && item.showChevron) {
      trailing = Icon(
        Icons.chevron_right_rounded,
        size: 20,
        color: colors.inkGhost,
      );
    }

    return InkWell(
      onTap: item.onTap == null
          ? null
          : () {
              unawaited(
                effectiveTone == TrashlyActionTone.destructive
                    ? HapticFeedback.mediumImpact()
                    : HapticFeedback.selectionClick(),
              );
              item.onTap!();
            },
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          minHeight: 52,
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.sm,
            vertical: 10,
          ),
          child: Row(
            children: <Widget>[
              TrashlyMenuIconBadge(
                icon: item.icon,
                tone: effectiveTone,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      item.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: (textTheme.bodyMedium ??
                              const TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w600,
                              ))
                          .copyWith(
                        color: palette.textColor,
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                        letterSpacing: -0.1,
                      ),
                    ),
                    if (subtitle != null && subtitle.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 1),
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.bodySmall?.copyWith(
                          color: colors.inkMuted,
                          fontSize: 12,
                          height: 1.28,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (trailing != null) ...<Widget>[
                const SizedBox(width: AppSpacing.xs),
                trailing,
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// 34×34dp (or custom) squircle icon badge used inside sheets and popup menus.
class TrashlyMenuIconBadge extends StatelessWidget {
  const TrashlyMenuIconBadge({
    super.key,
    required this.icon,
    this.tone = TrashlyActionTone.neutral,
    this.size = 34,
    this.iconSize = 18,
  });

  final IconData icon;
  final TrashlyActionTone tone;
  final double size;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    final palette = TrashlyMenuSurface.colorsForTone(context, tone);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: palette.iconBg,
        borderRadius: BorderRadius.circular(size * 0.3),
        border: Border.all(color: palette.iconBorder, width: 1),
      ),
      alignment: Alignment.center,
      child: Icon(icon, size: iconSize, color: palette.iconColor),
    );
  }
}

/// Full-width tonal cancel pill button placed at the bottom of action sheets.
class TrashlySheetCancelButton extends StatelessWidget {
  const TrashlySheetCancelButton({
    super.key,
    this.label = 'Cancel',
    required this.onPressed,
  });

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final textTheme = Theme.of(context).textTheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Material(
      color: isDark
          ? Colors.white.withValues(alpha: 0.08)
          : colors.surfacePill,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.all(Radius.circular(16)),
        side: BorderSide(
          color: TrashlyMenuSurface.groupBorder(context),
          width: 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          unawaited(HapticFeedback.selectionClick());
          onPressed();
        },
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: AppSpacing.minTouchTarget,
          ),
          child: Center(
            widthFactor: 1.0,
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: (textTheme.labelLarge ??
                      const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                      ))
                  .copyWith(
                color: colors.inkPrimary,
                fontSize: 14.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Unified styled row for anchored [PopupMenuButton] popovers (e.g. sort menus).
class TrashlyPopupMenuRow extends StatelessWidget {
  const TrashlyPopupMenuRow({
    super.key,
    required this.icon,
    required this.label,
    this.isSelected = false,
    this.tone = TrashlyActionTone.neutral,
  });

  final IconData icon;
  final String label;
  final bool isSelected;
  final TrashlyActionTone tone;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final textTheme = Theme.of(context).textTheme;
    final effectiveTone = isSelected ? TrashlyActionTone.brand : tone;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        TrashlyMenuIconBadge(
          icon: icon,
          tone: effectiveTone,
          size: 30,
          iconSize: 16,
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: textTheme.bodyMedium?.copyWith(
              color: colors.inkPrimary,
              fontSize: 14,
              fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ),
        if (isSelected) ...<Widget>[
          const SizedBox(width: AppSpacing.xs),
          Icon(
            Icons.check_rounded,
            size: 18,
            color: colors.roseAccent,
          ),
        ],
      ],
    );
  }
}
