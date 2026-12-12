import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/trashly_button.dart';
import '../../domain/models/connect_models.dart';

/// Bounded end-of-deck state shown after all filtered profiles are reviewed.
class ConnectEmptyState extends StatelessWidget {
  const ConnectEmptyState({
    super.key,
    required this.selectedFilter,
    required this.onReviewProfiles,
    required this.onOpenMessages,
  });

  final ConnectAudienceFilter selectedFilter;
  final VoidCallback onReviewProfiles;
  final VoidCallback onOpenMessages;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accentColor =
        isDark ? AppColors.darkPrimaryAccent : AppColors.lightBlueAccent;
    final cardBg = isDark ? AppColors.darkSurface : AppColors.lightSurface;
    final cardBorder = isDark ? AppColors.darkBorder : const Color(0xFFF5F5F4);

    return Container(
      padding: const EdgeInsets.all(AppSpacing.xl),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: cardBorder, width: 1),
        boxShadow: isDark
            ? null
            : const <BoxShadow>[
                BoxShadow(
                  color: Color(0x1418181B),
                  blurRadius: 36,
                  spreadRadius: -4,
                  offset: Offset(0, 12),
                ),
              ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Center(
            child: Container(
              width: 56,
              height: 56,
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
              child: Icon(
                Icons.auto_awesome,
                size: 26,
                color: accentColor,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            "You're all caught up",
            textAlign: TextAlign.center,
            style: AppTypography.plusJakarta(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color:
                  isDark ? AppColors.darkInkPrimary : AppColors.lightConnectInk,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'You reviewed every profile in ${selectedFilter.label}. Revisit the deck or check your active conversations.',
            textAlign: TextAlign.center,
            style: AppTypography.plusJakarta(
              fontSize: 14,
              fontWeight: FontWeight.w400,
              height: 1.45,
              color: isDark
                  ? AppColors.darkInkSecondary
                  : const Color(0xFF78716C),
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          TrashlyButton(
            label: 'Review Profiles',
            isExpanded: true,
            leadingIcon: Icons.refresh,
            onPressed: onReviewProfiles,
          ),
          const SizedBox(height: AppSpacing.sm),
          TrashlyButton(
            label: 'Open Messages',
            variant: TrashlyButtonVariant.subtle,
            isExpanded: true,
            leadingIcon: Icons.chat_bubble_outline,
            onPressed: onOpenMessages,
          ),
        ],
      ),
    );
  }
}
