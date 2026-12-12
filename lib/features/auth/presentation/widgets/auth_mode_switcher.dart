import 'dart:async' show unawaited;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../domain/models/auth_models.dart';

/// Stitch floating segmented switcher toggling between Student Access and Alumni Portal.
class AuthModeSwitcher extends StatelessWidget {
  const AuthModeSwitcher({
    super.key,
    required this.selectedMode,
    required this.onModeSelected,
  });

  final AuthPortalMode selectedMode;
  final ValueChanged<AuthPortalMode> onModeSelected;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final containerBg =
        isDark ? AppColors.darkSurfaceControl : const Color(0xFFF1F3F6);
    final containerBorder =
        isDark ? AppColors.darkBorder : AppColors.lightSurfaceContainerHighest;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: containerBg,
        borderRadius: AppRadius.inputAll,
        border: Border.all(color: containerBorder, width: 1),
      ),
      child: Padding(
        padding: const EdgeInsets.all(6),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Expanded(
                child: _ModeTab(
                  title: 'Student Access',
                  subtitle: 'Anonymous Feed & Clubs',
                  isSelected: selectedMode == AuthPortalMode.student,
                  onTap: () => onModeSelected(AuthPortalMode.student),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: _ModeTab(
                  title: 'Alumni Portal',
                  subtitle: 'Mentorship & Career',
                  isSelected: selectedMode == AuthPortalMode.alumni,
                  onTap: () => onModeSelected(AuthPortalMode.alumni),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ModeTab extends StatelessWidget {
  const _ModeTab({
    required this.title,
    required this.subtitle,
    required this.isSelected,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final theme = Theme.of(context);

    final activeBg = isDark ? AppColors.darkSurface : AppColors.lightSurface;
    final activeBorder =
        isDark ? AppColors.darkBorder : const Color(0xFFE1E5ED);
    final inactiveTitleColor =
        isDark ? AppColors.darkInkMuted : const Color(0xFF5F666E);
    final activeSubtitleColor =
        isDark ? AppColors.darkInkSecondary : AppColors.lightInkCaption;
    final inactiveSubtitleColor =
        isDark ? AppColors.darkInkMuted : const Color(0xFF6A7077);

    return Semantics(
      button: true,
      selected: isSelected,
      label: '$title, $subtitle',
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
        decoration: BoxDecoration(
          color: isSelected ? activeBg : Colors.transparent,
          borderRadius: AppRadius.mdAll,
          border: Border.all(
            color: isSelected ? activeBorder : Colors.transparent,
            width: 1,
          ),
          boxShadow: isSelected
              ? <BoxShadow>[
                  BoxShadow(
                    color: Colors.black.withValues(alpha: isDark ? 0.50 : 0.06),
                    blurRadius: 10,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: AppRadius.mdAll,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () {
              unawaited(HapticFeedback.selectionClick());
              onTap();
            },
            borderRadius: AppRadius.mdAll,
            highlightColor: colors.surfacePressed.withValues(alpha: 0.35),
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minWidth: AppSpacing.minTouchTarget,
                minHeight: AppSpacing.minTouchTarget,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm,
                  vertical: AppSpacing.xs,
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    Text(
                      title,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelLarge?.copyWith(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        letterSpacing: -0.2,
                        height: 1.15,
                        color:
                            isSelected ? colors.inkPrimary : inactiveTitleColor,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xxs),
                    Text(
                      subtitle,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelSmall?.copyWith(
                        fontSize: 10,
                        fontWeight: FontWeight.w500,
                        letterSpacing: 0,
                        height: 1.2,
                        color: isSelected
                            ? activeSubtitleColor
                            : inactiveSubtitleColor,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
