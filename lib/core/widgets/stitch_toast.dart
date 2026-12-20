import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/app_radius.dart';
import '../theme/app_spacing.dart';
import 'trashly_chrome_visibility.dart';
import 'trashly_shell_scaffold.dart';

/// Displays the Stitch floating dark/light pill toast at the bottom center.
void showStitchToast(
  BuildContext context,
  String message, {
  IconData? icon,
  Color? iconColor,
  Duration duration = const Duration(milliseconds: 2200),
}) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;
  final colors = context.trashlyColors;
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final textTheme = Theme.of(context).textTheme;
  final inCompactShell =
      context.findAncestorWidgetOfExactType<TrashlyShellScaffold>() != null &&
          MediaQuery.sizeOf(context).width < 600.0;
  final hasFloatingNavAbove =
      inCompactShell && TrashlyChromeVisibilityScope.readIsVisibleOf(context);
  final bottomMargin = hasFloatingNavAbove ? 92.0 : AppSpacing.lg;

  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(
    SnackBar(
      duration: duration,
      behavior: SnackBarBehavior.floating,
      elevation: 4,
      backgroundColor: isDark ? colors.surfacePressed : colors.inkPrimary,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadius.fullAll,
        side: isDark
            ? BorderSide(color: colors.border, width: 1)
            : BorderSide.none,
      ),
      margin: EdgeInsets.fromLTRB(
        AppSpacing.xl,
        AppSpacing.lg,
        AppSpacing.xl,
        bottomMargin,
      ),
      content: Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          if (icon != null) ...<Widget>[
            Icon(
              icon,
              size: 16,
              color: iconColor ?? (isDark ? colors.primaryAction : colors.accentGreen),
            ),
            const SizedBox(width: AppSpacing.xs),
          ],
          Flexible(
            child: Text(
              message,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: textTheme.labelMedium?.copyWith(
                color: isDark ? colors.inkPrimary : colors.surface,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
