import 'dart:async' show unawaited;

import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/router/app_routes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/trashly_chrome_visibility.dart';
import '../../../../core/widgets/trashly_logo.dart';
import '../../../../core/widgets/trashly_shell_scaffold.dart';

/// Fixed-style Stitch contextual top bar for Profile & Settings screens.
class ProfileHeader extends StatelessWidget {
  const ProfileHeader({
    super.key,
    required this.title,
    required this.backLabel,
    this.isBrandBackLabel = false,
    this.showProfileAction = false,
    this.fallbackRoute = AppRoutes.profile,
    this.overlayMode = false,
  });

  final String title;
  final String backLabel;
  final bool isBrandBackLabel;
  final bool showProfileAction;
  final String fallbackRoute;
  final bool overlayMode;

  void _handleBack(BuildContext context) {
    unawaited(HapticFeedback.selectionClick());
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      if (router.canPop()) {
        router.pop();
      } else {
        router.go(fallbackRoute);
      }
      return;
    }
    unawaited(Navigator.of(context).maybePop());
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textTheme = Theme.of(context).textTheme;

    final Widget barContent = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 56),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
        child: Stack(
                alignment: Alignment.center,
                children: <Widget>[
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Semantics(
                      button: true,
                      label: 'Back to $backLabel',
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          onTap: () => _handleBack(context),
                          borderRadius: AppRadius.fullAll,
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(
                              minWidth: AppSpacing.minTouchTarget,
                              minHeight: AppSpacing.minTouchTarget,
                            ),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.xs,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: <Widget>[
                                  Icon(
                                    Icons.chevron_left,
                                    size: 22,
                                    color: colors.inkPrimary,
                                  ),
                                  if (isBrandBackLabel) ...<Widget>[
                                    const TrashlyLogoMark(size: 28),
                                    const SizedBox(width: 4),
                                  ] else
                                    const SizedBox(width: AppSpacing.xxs),
                                  Text(
                                    backLabel,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: isBrandBackLabel
                                        ? AppTypography.nunitoWordmark(
                                            fontSize: 15,
                                            color: colors.inkPrimary,
                                          )
                                        : textTheme.labelLarge?.copyWith(
                                            color: colors.inkPrimary,
                                            fontWeight: FontWeight.w600,
                                          ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: showProfileAction ? 108 : 84,
                  ),
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: textTheme.titleMedium?.copyWith(
                      color: colors.inkPrimary,
                      letterSpacing: -0.2,
                    ),
                  ),
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      const TrashlyThemeToggleButton(),
                      if (showProfileAction) ...<Widget>[
                        const SizedBox(width: AppSpacing.xxs),
                        StitchProfileHeaderButton(
                          isActive: true,
                          onPressed: () {},
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        );

    if (overlayMode) {
      return TrashlyXHeaderOverlay(
        canvasColor: colors.canvas,
        isDark: isDark,
        child: barContent,
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: isDark ? colors.canvas.withValues(alpha: 0.95) : null,
        gradient: isDark
            ? null
            : LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: <Color>[
                  AppColors.lightPurpleTint.withValues(alpha: 0.7),
                  colors.surface,
                ],
              ),
        border: Border(
          bottom: BorderSide(color: colors.border, width: 1),
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: TrashlyAutoHideHeader(child: barContent),
      ),
    );
  }
}
