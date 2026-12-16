import 'dart:async' show unawaited;

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/router/app_routes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/trashly_button.dart';
import '../../../profile/presentation/screens/change_deck_screen.dart';

/// Strict deck-creation gate shown on Connect, Requests, and Messages until the
/// user creates their Match Deck (`hasConfiguredDeck == true`).
class ConnectDeckGateView extends StatelessWidget {
  const ConnectDeckGateView({
    super.key,
    required this.featureTitle,
    required this.description,
    this.icon = Icons.style_outlined,
  });

  final String featureTitle;
  final String description;
  final IconData icon;

  void _openCreateDeck(BuildContext context) {
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      unawaited(router.push(AppRoutes.profileChangeDeck));
      return;
    }
    unawaited(
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => const ChangeDeckScreen(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accentColor =
        isDark ? AppColors.darkPrimaryAccent : AppColors.lightBlueAccent;
    final cardBg = isDark ? AppColors.darkSurface : AppColors.lightSurface;
    final cardBorder = isDark ? AppColors.darkBorder : const Color(0xFFF5F5F4);
    final inkPrimary =
        isDark ? AppColors.darkInkPrimary : AppColors.lightConnectInk;
    final inkMuted =
        isDark ? AppColors.darkInkSecondary : const Color(0xFF78716C);

    return Container(
      key: const ValueKey<String>('connect_deck_gate_view'),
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
              child: Icon(icon, size: 28, color: accentColor),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            'Create your Match Deck first',
            textAlign: TextAlign.center,
            style: AppTypography.plusJakarta(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.4,
              color: inkPrimary,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            description,
            textAlign: TextAlign.center,
            style: AppTypography.plusJakarta(
              fontSize: 14,
              fontWeight: FontWeight.w400,
              height: 1.45,
              color: inkMuted,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.sm,
              vertical: 10,
            ),
            decoration: BoxDecoration(
              color: isDark
                  ? AppColors.darkSurfaceRecessed
                  : const Color(0xFFF5F5F4),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: isDark ? AppColors.darkBorder : const Color(0xFFE7E5E4),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                Icon(Icons.lock_outline, size: 15, color: accentColor),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    '$featureTitle unlocks once your deck is created',
                    textAlign: TextAlign.center,
                    style: AppTypography.plusJakarta(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: inkPrimary,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          TrashlyButton(
            key: const ValueKey<String>('create_deck_gate_cta'),
            label: 'Create My Deck',
            leadingIcon: Icons.add_circle_outline,
            isExpanded: true,
            onPressed: () => _openCreateDeck(context),
          ),
        ],
      ),
    );
  }
}
