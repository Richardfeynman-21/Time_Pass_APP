import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/app_radius.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import 'trashly_button.dart';

/// Full-card gate shown when a feature (such as Match Deck or composers) is
/// unavailable because the user's account does not specify a gender.
class GenderRequiredGateView extends StatelessWidget {
  const GenderRequiredGateView({
    super.key,
    required this.featureTitle,
    this.description =
        'Your account does not have a gender specified. Without a gender on your account, Match Deck access and posting are disabled — you can still view posts, confessions, and campus updates.',
    this.actionLabel,
    this.onAction,
  });

  final String featureTitle;
  final String description;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final colors = context.trashlyColors;
    final accentColor =
        isDark ? AppColors.darkPrimaryAccent : AppColors.lightBlueAccent;

    return Container(
      key: const ValueKey<String>('gender_required_gate_view'),
      padding: const EdgeInsets.all(AppSpacing.xl),
      decoration: BoxDecoration(
        color: colors.cardSurface,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: colors.border, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Center(
            child: Container(
              width: 60,
              height: 60,
              decoration: BoxDecoration(
                color: isDark
                    ? AppColors.darkSurfaceRecessed
                    : AppColors.lightBlueSoft,
                shape: BoxShape.circle,
                border: Border.all(
                  color: isDark
                      ? AppColors.darkBorder
                      : const Color(0xFFBFDBFE),
                  width: 1,
                ),
              ),
              child: Icon(Icons.lock_person_outlined, size: 28, color: accentColor),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            'Gender required for $featureTitle',
            textAlign: TextAlign.center,
            style: AppTypography.plusJakarta(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.3,
              color: colors.inkPrimary,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            description,
            textAlign: TextAlign.center,
            style: AppTypography.plusJakarta(
              fontSize: 13.5,
              fontWeight: FontWeight.w400,
              height: 1.45,
              color: colors.inkMuted,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.sm,
              vertical: 10,
            ),
            decoration: BoxDecoration(
              color: colors.surfaceRecessed,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: colors.border),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                Icon(Icons.visibility_outlined, size: 15, color: accentColor),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    'View-only access is enabled for your account',
                    textAlign: TextAlign.center,
                    style: AppTypography.plusJakarta(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: colors.inkPrimary,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (actionLabel != null && onAction != null) ...<Widget>[
            const SizedBox(height: AppSpacing.lg),
            TrashlyButton(
              label: actionLabel!,
              variant: TrashlyButtonVariant.subtle,
              isExpanded: true,
              onPressed: onAction,
            ),
          ],
        ],
      ),
    );
  }
}

/// Compact inline notice replacing interactive composers when the account
/// has no specified gender and is restricted to view-only mode.
class ReadOnlyGenderBanner extends StatelessWidget {
  const ReadOnlyGenderBanner({
    super.key,
    required this.message,
  });

  final String message;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final iconColor =
        isDark ? AppColors.darkPrimaryAccent : AppColors.lightBlueAccent;

    return Container(
      key: const ValueKey<String>('read_only_gender_banner'),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: colors.surfaceRecessed,
        borderRadius: AppRadius.inputAll,
        border: Border.all(color: colors.border, width: 1),
      ),
      child: Row(
        children: <Widget>[
          Icon(Icons.visibility_outlined, size: 17, color: iconColor),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
                color: colors.inkMuted,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
