import 'dart:async' show unawaited;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../domain/models/auth_models.dart';
import '../providers/auth_provider.dart';

/// Editable @handle studio with Regenerate shuffle, availability badge, and quick-pick chips.
class HandlePickerSection extends StatelessWidget {
  const HandlePickerSection({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.currentHandle,
    required this.availability,
    required this.quickPickHandles,
    required this.onHandleChanged,
    required this.onRegenerate,
    required this.onQuickPickSelected,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final String currentHandle;
  final HandleAvailability availability;
  final List<String> quickPickHandles;
  final ValueChanged<String> onHandleChanged;
  final VoidCallback onRegenerate;
  final ValueChanged<String> onQuickPickSelected;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final hasError = availability != HandleAvailability.available;

    final (String badgeLabel, IconData badgeIcon) = switch (availability) {
      HandleAvailability.available => ('Available', Icons.check_circle),
      HandleAvailability.tooShort => ('Too short', Icons.close),
      HandleAvailability.taken => ('Taken', Icons.block),
      HandleAvailability.invalid => ('Invalid', Icons.error_outline),
    };

    final Color badgeBg;
    final Color? badgeBorder;
    final Color badgeFg;
    if (!hasError) {
      badgeBg = isDark ? AppColors.darkRedTint : AppColors.lightGreenTint;
      badgeBorder = isDark ? AppColors.darkRedTintBorder : null;
      badgeFg = isDark ? AppColors.darkRedText : AppColors.lightGreen;
    } else {
      badgeBg = isDark
          ? AppColors.darkRedTint.withValues(alpha: 0.80)
          : colors.accentRedTint;
      badgeBorder = isDark
          ? AppColors.darkRedTintBorder
          : colors.accentRedBorder;
      badgeFg = isDark ? AppColors.darkRedText : colors.error;
    }

    final String? validationMessage = switch (availability) {
      HandleAvailability.available => null,
      HandleAvailability.tooShort =>
        'Use at least ${AuthNotifier.minHandleLength} letters, numbers, or underscores.',
      HandleAvailability.taken =>
        'That handle is already reserved. Try another or tap Regenerate.',
      HandleAvailability.invalid =>
        'Use ${AuthNotifier.minHandleLength}–${AuthNotifier.maxHandleLength} letters, numbers, or underscores.',
    };

    final regenerateColor =
        isDark ? AppColors.darkPrimaryAccent : colors.accentBlue;
    final consoleBg = isDark ? AppColors.darkSurfaceRecessed : AppColors.lightSurface;
    final consoleBaseBorder = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final consoleFocusRing =
        isDark ? AppColors.darkPrimaryAccent : AppColors.lightInkPrimary;
    final hintColor =
        isDark ? AppColors.darkInkMuted : colors.inkPlaceholder;
    final historyColor = isDark ? AppColors.darkInkMuted : colors.inkMuted;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                'Choose a display handle',
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                  color: isDark ? colors.inkPrimary : colors.inkSecondary,
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            Material(
              color: Colors.transparent,
              elevation: 0,
              borderRadius: AppRadius.fullAll,
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () {
                  unawaited(HapticFeedback.selectionClick());
                  onRegenerate();
                },
                borderRadius: AppRadius.fullAll,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    minWidth: AppSpacing.minTouchTarget,
                    minHeight: AppSpacing.minTouchTarget,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.xs,
                      vertical: AppSpacing.xs,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Icon(Icons.shuffle, size: 14, color: regenerateColor),
                        const SizedBox(width: AppSpacing.xxs),
                        Text(
                          'Regenerate',
                          style: theme.textTheme.labelMedium?.copyWith(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: regenerateColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xxs),
        AnimatedBuilder(
          animation: focusNode,
          builder: (context, child) {
            final isFocused = focusNode.hasFocus;
            final borderColor = hasError
                ? (isDark ? AppColors.darkRedText : colors.error)
                : (isFocused ? consoleFocusRing : consoleBaseBorder);
            final borderWidth = (isFocused || hasError) ? 1.8 : 1.0;

            return AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              curve: Curves.easeOutCubic,
              decoration: BoxDecoration(
                color: consoleBg,
                borderRadius: AppRadius.inputAll,
                border: Border.all(
                  color: borderColor,
                  width: borderWidth,
                ),
                boxShadow: isDark
                    ? null
                    : <BoxShadow>[
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.03),
                          blurRadius: 6,
                          offset: const Offset(0, 2),
                        ),
                      ],
              ),
              child: child,
            );
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.lg,
              vertical: 14,
            ),
            child: Row(
              children: <Widget>[
                Text(
                  '@',
                  style: theme.textTheme.headlineMedium?.copyWith(
                    fontSize: 22,
                    fontWeight: FontWeight.w600,
                    letterSpacing: -0.4,
                    color: colors.inkPrimary,
                  ),
                ),
                const SizedBox(width: 2),
                Expanded(
                  child: TextField(
                    controller: controller,
                    focusNode: focusNode,
                    maxLines: 1,
                    autocorrect: false,
                    enableSuggestions: false,
                    textInputAction: TextInputAction.done,
                    style: theme.textTheme.headlineMedium?.copyWith(
                      fontSize: 22,
                      fontWeight: FontWeight.w600,
                      letterSpacing: -0.4,
                      color: colors.inkPrimary,
                    ),
                    decoration: InputDecoration(
                      isDense: true,
                      filled: false,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      errorBorder: InputBorder.none,
                      focusedErrorBorder: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(
                        vertical: AppSpacing.xxs,
                      ),
                      hintText: 'campus_handle',
                      hintStyle: theme.textTheme.headlineMedium?.copyWith(
                        fontSize: 22,
                        fontWeight: FontWeight.w600,
                        letterSpacing: -0.4,
                        color: hintColor,
                      ),
                      counterText: '',
                    ),
                    inputFormatters: <TextInputFormatter>[
                      FilteringTextInputFormatter.allow(
                        RegExp(r'[a-zA-Z0-9_]'),
                      ),
                      LengthLimitingTextInputFormatter(
                        AuthNotifier.maxHandleLength,
                      ),
                    ],
                    onChanged: onHandleChanged,
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                Flexible(
                  flex: 0,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: badgeBg,
                      borderRadius: AppRadius.fullAll,
                      border: badgeBorder != null
                          ? Border.all(color: badgeBorder, width: 1)
                          : null,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Icon(badgeIcon, size: 15, color: badgeFg),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              badgeLabel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.labelSmall?.copyWith(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                letterSpacing: 0.2,
                                color: badgeFg,
                              ),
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
        ),
        if (validationMessage != null) ...<Widget>[
          const SizedBox(height: AppSpacing.xs),
          Text(
            validationMessage,
            style: theme.textTheme.bodySmall?.copyWith(
              color: isDark ? AppColors.darkRedText : colors.error,
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.sm),
        Wrap(
          spacing: AppSpacing.xs,
          runSpacing: AppSpacing.xxs,
          children: quickPickHandles
              .map(
                (chipHandle) => _HandleQuickPickChip(
                  handle: chipHandle,
                  isSelected: currentHandle == chipHandle,
                  onTap: () => onQuickPickSelected(chipHandle),
                ),
              )
              .toList(growable: false),
        ),
        const SizedBox(height: 6),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Icon(Icons.history, size: 14, color: historyColor),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                'Change your display username unlimited times later without losing clout.',
                style: theme.textTheme.bodySmall?.copyWith(
                  fontSize: 13,
                  height: 18 / 13,
                  color: historyColor,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _HandleQuickPickChip extends StatelessWidget {
  const _HandleQuickPickChip({
    required this.handle,
    required this.isSelected,
    required this.onTap,
  });

  final String handle;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final chipBg = isDark ? AppColors.darkSurfaceControl : AppColors.lightSurface;
    final chipBorder = isSelected
        ? (isDark ? AppColors.darkPrimaryAccent : AppColors.lightInkPrimary)
        : (isDark ? AppColors.darkBorder : AppColors.lightBorderSubtle);
    final chipTextColor = isSelected
        ? colors.inkPrimary
        : (isDark ? AppColors.darkInkSecondary : AppColors.lightInkPrimary);

    return Semantics(
      button: true,
      selected: isSelected,
      label: 'Select handle @$handle',
      child: Material(
        color: Colors.transparent,
        borderRadius: AppRadius.fullAll,
        clipBehavior: Clip.antiAlias,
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
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: chipBg,
                  borderRadius: AppRadius.fullAll,
                  border: Border.all(
                    color: chipBorder,
                    width: isSelected ? 1.5 : 1.0,
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 7,
                  ),
                  child: Text(
                    '@$handle',
                    style: theme.textTheme.labelMedium?.copyWith(
                      fontSize: 12,
                      letterSpacing: 0,
                      color: chipTextColor,
                      fontWeight:
                          isSelected ? FontWeight.w600 : FontWeight.w500,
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
