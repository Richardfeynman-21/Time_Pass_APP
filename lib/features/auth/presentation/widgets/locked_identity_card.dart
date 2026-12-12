import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../domain/models/auth_models.dart';

/// Displays locked institutional credentials verified via Google OAuth.
class LockedIdentityCard extends StatelessWidget {
  const LockedIdentityCard({
    super.key,
    required this.profile,
  });

  final VerifiedCampusProfile? profile;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final cardBg = isDark ? AppColors.darkSurface : AppColors.lightSurface;
    final cardBorder = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final headerLabelColor =
        isDark ? AppColors.darkInkMuted : colors.inkMuted;
    final domainColor =
        isDark ? AppColors.darkInkSecondary : const Color(0xFF747878);
    final badgeBg =
        isDark ? AppColors.darkRedTint : AppColors.lightGreenTint;
    final badgeBorder =
        isDark ? AppColors.darkRedTintBorder : null;
    final badgeFg =
        isDark ? AppColors.darkRedText : AppColors.lightGreen;
    final dividerColor =
        isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final footerColor =
        isDark ? AppColors.darkInkMuted : colors.inkMuted;
    final resolvedProfile = profile ??
        const VerifiedCampusProfile(
          genderLabel: 'Not verified yet',
          domainLabel: '@student.nitw.ac.in',
          cohortBadge: 'Permanently locked',
          mode: AuthPortalMode.student,
        );

    return DecoratedBox(
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: AppRadius.cardLargeAll,
        border: Border.all(color: cardBorder, width: 1),
        boxShadow: isDark
            ? null
            : <BoxShadow>[
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.03),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    'VERIFIED FROM GOOGLE OAUTH',
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.6,
                      color: headerLabelColor,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                Icon(
                  Icons.verified,
                  size: 16,
                  color: headerLabelColor,
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            LayoutBuilder(
              builder: (context, constraints) {
                final scaledFont = MediaQuery.textScalerOf(context).scale(14.0);
                final stackVertically =
                    constraints.maxWidth < 260 || scaledFont > 17.5;

                final details = Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      resolvedProfile.genderLabel,
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontSize: 20,
                        fontWeight: FontWeight.w600,
                        color: colors.inkPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      resolvedProfile.domainLabel,
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: domainColor,
                      ),
                    ),
                  ],
                );

                final lockBadge = DecoratedBox(
                  decoration: BoxDecoration(
                    color: badgeBg,
                    borderRadius: AppRadius.fullAll,
                    border: badgeBorder != null
                        ? Border.all(color: badgeBorder, width: 1)
                        : null,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 4,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Icon(Icons.lock, size: 13, color: badgeFg),
                        const SizedBox(width: 6),
                        Text(
                          resolvedProfile.cohortBadge,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelSmall?.copyWith(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.2,
                            color: badgeFg,
                          ),
                        ),
                      ],
                    ),
                  ),
                );

                if (stackVertically) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      details,
                      const SizedBox(height: AppSpacing.xs),
                      lockBadge,
                    ],
                  );
                }

                return Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: <Widget>[
                    Expanded(child: details),
                    const SizedBox(width: AppSpacing.xs),
                    Flexible(flex: 0, child: lockBadge),
                  ],
                );
              },
            ),
            const SizedBox(height: AppSpacing.md),
            Divider(height: 1, thickness: 1, color: dividerColor),
            const SizedBox(height: 14),
            if (resolvedProfile.email != null) ...<Widget>[
              _OAuthDebugRow(
                label: 'Google Email',
                value: resolvedProfile.email!,
              ),
              const SizedBox(height: AppSpacing.xxs),
              _OAuthDebugRow(
                label: 'NITW Check',
                value: resolvedProfile.isNitwStudent
                    ? 'Verified (@student.nitw.ac.in)'
                    : 'Non-NITW / Alumni account',
              ),
              if (resolvedProfile.genderDiagnostic != null) ...<Widget>[
                const SizedBox(height: AppSpacing.xxs),
                _OAuthDebugRow(
                  label: 'Gender API',
                  value: resolvedProfile.genderDiagnostic!,
                ),
              ],
              if (resolvedProfile.grantedScopes.isNotEmpty) ...<Widget>[
                const SizedBox(height: AppSpacing.xxs),
                _OAuthDebugRow(
                  label: 'Scopes',
                  value: resolvedProfile.grantedScopes
                      .map((s) => s.split('/').last)
                      .join(', '),
                ),
              ],
              const SizedBox(height: AppSpacing.sm),
              Divider(height: 1, thickness: 1, color: dividerColor),
              const SizedBox(height: AppSpacing.sm),
            ],
            Text(
              'Cannot be edited later. Your real name & student email stay permanently encrypted and hidden from campus peers.',
              style: theme.textTheme.bodySmall?.copyWith(
                fontSize: 13,
                height: 19 / 13,
                color: footerColor,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OAuthDebugRow extends StatelessWidget {
  const _OAuthDebugRow({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final theme = Theme.of(context);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        SizedBox(
          width: 96,
          child: Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              color: colors.inkMuted,
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.xs),
        Expanded(
          child: Text(
            value,
            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.inkSecondary,
            ),
          ),
        ),
      ],
    );
  }
}
