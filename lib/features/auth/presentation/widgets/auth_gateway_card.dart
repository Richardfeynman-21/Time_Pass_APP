import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../domain/models/auth_models.dart';

/// Stitch gateway details card adapting to Student Access or Alumni Portal mode.
class AuthGatewayCard extends StatelessWidget {
  const AuthGatewayCard({
    super.key,
    required this.mode,
  });

  final AuthPortalMode mode;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final isStudent = mode == AuthPortalMode.student;

    final cardBg = isDark ? AppColors.darkSurface : AppColors.lightSurface;
    final cardBorder = isDark ? AppColors.darkBorder : const Color(0xFFE9EAEC);
    final dividerColor =
        isDark ? AppColors.darkBorder : const Color(0xFFF0F2F5);

    final headerCircleBg = isStudent
        ? (isDark ? AppColors.darkRedTint : AppColors.lightEmeraldSoft)
        : (isDark ? const Color(0xFF1E1E21) : const Color(0xFFEEF4FE));
    final headerCircleBorder = isStudent
        ? null
        : (isDark ? const Border.fromBorderSide(BorderSide(color: Color(0xFF2B2B30))) : null);
    final headerIcon = isStudent ? Icons.verified_user : Icons.school;
    final headerIconColor = isStudent
        ? (isDark ? AppColors.darkRedText : AppColors.lightGreen)
        : (isDark ? AppColors.darkInkPrimary : const Color(0xFF0050D7));

    final bannerBg =
        isDark ? AppColors.darkSurfaceControl : AppColors.lightSurfaceAlt;
    final bannerBorder =
        isDark ? AppColors.darkDivider : const Color(0xFFE9ECEF);
    final bannerIconBoxBg =
        isDark ? const Color(0xFF1E1E21) : AppColors.lightSurface;
    final bannerIconBoxBorder =
        isDark ? const Color(0xFF2B2B30) : const Color(0xFFECEFF2);
    final bannerIconColor = isStudent
        ? (isDark ? AppColors.darkInkSecondary : AppColors.lightInkCaption)
        : (isDark ? AppColors.darkInkPrimary : const Color(0xFF0050D7));
    final bannerTextColor =
        isDark ? AppColors.darkInkSecondary : const Color(0xFF444747);

    return DecoratedBox(
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: AppRadius.cardXlAll,
        border: Border.all(color: cardBorder, width: 1),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.80 : 0.04),
            blurRadius: isDark ? 32 : 28,
            offset: Offset(0, isDark ? 8 : 6),
          ),
        ],
      ),
      child: AnimatedSize(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOutCubic,
        alignment: Alignment.topCenter,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 180),
            child: Column(
              key: ValueKey<AuthPortalMode>(mode),
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
            Row(
              children: <Widget>[
                Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    color: headerCircleBg,
                    shape: BoxShape.circle,
                    border: headerCircleBorder,
                  ),
                  child: Icon(
                    headerIcon,
                    size: 15,
                    color: headerIconColor,
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Text(
                    isStudent
                        ? 'UG & PG STUDENT GATEWAY'
                        : 'NITW ALUMNI & MENTORS',
                    style: theme.textTheme.labelMedium?.copyWith(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.6,
                      color: colors.inkPrimary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Divider(height: 1, thickness: 1, color: dividerColor),
            const SizedBox(height: 14),
            if (isStudent) ...<Widget>[
              _GatewayFeatureEnclosure(
                icon: Icons.lock,
                iconBg:
                    isDark ? AppColors.darkRedTint : AppColors.lightEmeraldSoft,
                iconBorder:
                    isDark ? const Color(0xFF3E1414) : const Color(0xFFD1F7DB),
                iconColor:
                    isDark ? AppColors.darkRedText : AppColors.lightGreen,
                title: '100% Zero-Knowledge Student Encryption',
                description:
                    'Campus confession feed, Guess Who dating, and Midnight Purge with zero plain-text audit trails.',
              ),
              const SizedBox(height: 10),
              _GatewayFeatureEnclosure(
                icon: Icons.local_fire_department,
                iconBg:
                    isDark ? const Color(0xFF1E1E21) : const Color(0xFFF4F6F8),
                iconBorder:
                    isDark ? const Color(0xFF2B2B30) : const Color(0xFFECEFF2),
                iconColor: colors.inkPrimary,
                title: 'Hostel & Branch Feed Channels',
                description:
                    'Exclusive unmasked updates, exam archives, fest banter, and anonymous voting polls.',
              ),
            ] else ...<Widget>[
              _GatewayFeatureEnclosure(
                icon: Icons.hub,
                iconBg:
                    isDark ? const Color(0xFF1E1E21) : const Color(0xFFF4F6F8),
                iconBorder:
                    isDark ? const Color(0xFF2B2B30) : const Color(0xFFECEFF2),
                iconColor: colors.inkPrimary,
                title: 'Restricted Alumni Portal & 1-on-1 AMAs',
                description:
                    'Host career sessions, post official job referrals, and conduct junior resume teardowns.',
              ),
              const SizedBox(height: 10),
              _GatewayFeatureEnclosure(
                icon: Icons.domain_disabled,
                iconBg:
                    isDark ? AppColors.darkRedTint : const Color(0xFFFFF4F2),
                iconBorder:
                    isDark ? const Color(0xFF3E1414) : const Color(0xFFFFE3DF),
                iconColor:
                    isDark ? AppColors.darkRedText : AppColors.lightError,
                title: 'Strict Privacy Partitioning',
                description:
                    'Student gossip, purge rooms & anonymous dating feeds are strictly partitioned off for alumni accounts.',
              ),
            ],
            const SizedBox(height: 14),
            DecoratedBox(
              decoration: BoxDecoration(
                color: bannerBg,
                borderRadius: AppRadius.inputAll,
                border: Border.all(color: bannerBorder, width: 1),
              ),
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.sm),
                child: Row(
                  children: <Widget>[
                    Container(
                      width: 24,
                      height: 24,
                      decoration: BoxDecoration(
                        color: bannerIconBoxBg,
                        borderRadius: AppRadius.smAll,
                        border:
                            Border.all(color: bannerIconBoxBorder, width: 1),
                      ),
                      child: Icon(
                        isStudent ? Icons.mark_email_read : Icons.badge,
                        size: 15,
                        color: bannerIconColor,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text.rich(
                        TextSpan(
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontSize: 11.5,
                            height: 16 / 11.5,
                            color: bannerTextColor,
                          ),
                          children: isStudent
                              ? <InlineSpan>[
                                  const TextSpan(
                                    text: 'Restricted access: Requires active ',
                                  ),
                                  TextSpan(
                                    text: '@student.nitw.ac.in',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w600,
                                      color: colors.inkPrimary,
                                    ),
                                  ),
                                  const TextSpan(
                                    text: ' Google Workspace login.',
                                  ),
                                ]
                              : <InlineSpan>[
                                  const TextSpan(text: 'Sign in with any '),
                                  TextSpan(
                                    text: 'personal Gmail',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w600,
                                      color: colors.inkPrimary,
                                    ),
                                  ),
                                  const TextSpan(
                                    text:
                                        ' account · Institute degree verification follows.',
                                  ),
                                ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
            ),
          ),
        ),
      ),
    );
  }
}

class _GatewayFeatureEnclosure extends StatelessWidget {
  const _GatewayFeatureEnclosure({
    required this.icon,
    required this.iconBg,
    required this.iconBorder,
    required this.iconColor,
    required this.title,
    required this.description,
  });

  final IconData icon;
  final Color iconBg;
  final Color iconBorder;
  final Color iconColor;
  final String title;
  final String description;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final enclosureBg =
        isDark ? AppColors.darkSurfaceControl : AppColors.lightCanvas;
    final enclosureBorder =
        isDark ? AppColors.darkDivider : const Color(0xFFECEFF2);
    final descColor =
        isDark ? AppColors.darkInkSecondary : AppColors.lightInkCaption;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: enclosureBg,
        borderRadius: AppRadius.inputAll,
        border: Border.all(color: enclosureBorder, width: 1),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.sm),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Container(
              width: 28,
              height: 28,
              margin: const EdgeInsets.only(top: 2),
              decoration: BoxDecoration(
                color: iconBg,
                borderRadius: AppRadius.mdAll,
                border: Border.all(color: iconBorder, width: 1),
              ),
              child: Icon(icon, size: 14, color: iconColor),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    title,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      height: 1.25,
                      color: colors.inkPrimary,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xxs),
                  Text(
                    description,
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontSize: 11.5,
                      height: 16 / 11.5,
                      color: descColor,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
