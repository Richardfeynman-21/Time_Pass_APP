import 'dart:async' show unawaited;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/router/app_routes.dart';
import '../../../../core/session/session_provider.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/coming_soon_view.dart';
import '../../../../core/widgets/trashly_card.dart';
import '../../../../core/widgets/trashly_logo.dart';
import '../../../../core/widgets/trashly_shell_scaffold.dart';
import '../../domain/models/auth_models.dart';
import '../providers/auth_provider.dart';
import '../widgets/auth_dialogs.dart';
import '../widgets/auth_gateway_card.dart';
import '../widgets/auth_mode_switcher.dart';
import '../widgets/google_logo_mark.dart';

/// Role-switched Google Sign-In screen (`/sign-in`) using a docked hero CTA tray.
class SignInScreen extends ConsumerWidget {
  const SignInScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(authProvider);
    final notifier = ref.read(authProvider.notifier);
    final colors = context.trashlyColors;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final isStudent = state.selectedMode == AuthPortalMode.student;
    final isAlumniLoginWishlisted =
        ref.watch(comingSoonWishlistProvider).contains('alumni_login');

    Future<void> handleGoogleSignIn() async {
      final ok = await notifier.authenticateWithGoogleOAuth();
      if (!ok || !context.mounted) return;
      final sessionStatus = ref.read(sessionProvider).status;
      if (sessionStatus == SessionStatus.authenticated) {
        GoRouter.maybeOf(context)?.go(AppRoutes.feed);
      } else {
        GoRouter.maybeOf(context)?.go(AppRoutes.onboardingIdentity);
      }
    }

    final heroHeader = Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screenMargin,
        28,
        AppSpacing.screenMargin,
        AppSpacing.sm,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              const Center(
                child: TrashlyLogoMark(
                  size: 56,
                  showGlow: true,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                'Trashly',
                textAlign: TextAlign.center,
                style: AppTypography.nunitoWordmark(
                  fontSize: 28,
                  color: colors.inkPrimary,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 320),
                  child: Text(
                    'The verified, encrypted network for students & alumni of National Institute of Technology Warangal.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontSize: 13,
                      height: 19 / 13,
                      color: isDark
                          ? AppColors.darkInkSecondary
                          : AppColors.lightInkCaption,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              AuthModeSwitcher(
                selectedMode: state.selectedMode,
                onModeSelected: notifier.selectMode,
              ),
            ],
          ),
        ),
      ),
    );

    final studentGateway = Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screenMargin,
        AppSpacing.xs,
        AppSpacing.screenMargin,
        AppSpacing.sm,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: const AuthGatewayCard(mode: AuthPortalMode.student),
        ),
      ),
    );

    final actionTray = Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screenMargin,
        AppSpacing.xs,
        AppSpacing.screenMargin,
        AppSpacing.lg,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              DecoratedBox(
                decoration: BoxDecoration(
                  color: isDark ? AppColors.darkSurface : AppColors.lightSurface,
                  borderRadius: AppRadius.cardXlAll,
                  border: Border.all(
                    color: isDark
                        ? AppColors.darkBorder
                        : const Color(0xFFE9EAEC),
                    width: 1,
                  ),
                  boxShadow: <BoxShadow>[
                    BoxShadow(
                      color: Colors.black.withValues(alpha: isDark ? 0.80 : 0.06),
                      blurRadius: 30,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    AppSpacing.md,
                    AppSpacing.md,
                    AppSpacing.xs,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      if (state.errorMessage != null) ...<Widget>[
                        TrashlyCard(
                          backgroundColor: colors.accentRedTint,
                          borderColor: colors.accentRedBorder,
                          borderRadius: AppRadius.input,
                          padding: const EdgeInsets.all(AppSpacing.sm),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Icon(
                                Icons.error_outline,
                                size: 18,
                                color: colors.accentRed,
                              ),
                              const SizedBox(width: AppSpacing.sm),
                              Expanded(
                                child: Text(
                                  state.errorMessage!,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: colors.accentRed,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                      ],
                      if (kDemoAuthMode) ...<Widget>[
                        Text(
                          'Demo Mode · Offline preview enabled',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: colors.accentBlue,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                      ],
                      _GoogleSignInPillButton(
                        label: 'Continue with NITW Google',
                        isStudent: true,
                        isLoading: state.isSigningIn,
                        onPressed: handleGoogleSignIn,
                      ),
                      if (state.isSigningIn) ...<Widget>[
                        const SizedBox(height: AppSpacing.xxs),
                        _InlineActionLink(
                          onTap: notifier.cancelGoogleSignIn,
                          child: Text(
                            'Waiting for Google browser login · Cancel',
                            textAlign: TextAlign.center,
                            style: theme.textTheme.bodySmall?.copyWith(
                              fontSize: 12,
                              color: colors.inkMuted,
                              decoration: TextDecoration.underline,
                              decorationColor: colors.inkMuted,
                            ),
                          ),
                        ),
                      ],
                      _InlineActionLink(
                        onTap: () => unawaited(showWebmailHelpSheet(context)),
                        child: Text(
                          'Trouble with student webmail? Contact Admins',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontSize: 12,
                            color: isDark
                                ? AppColors.darkInkMuted
                                : AppColors.lightInkCaption,
                            decoration: TextDecoration.underline,
                            decorationColor: isDark
                                ? AppColors.darkInkMuted
                                : AppColors.lightInkCaption,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              DecoratedBox(
                decoration: BoxDecoration(
                  color: isDark
                      ? AppColors.darkSurface
                      : AppColors.lightSurfaceRecessed,
                  borderRadius: AppRadius.inputAll,
                  border: Border.all(
                    color: isDark
                        ? AppColors.darkBorder
                        : AppColors.lightBorderSubtle,
                    width: 1,
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: 10,
                  ),
                  child: Row(
                    children: <Widget>[
                      Container(
                        width: 24,
                        height: 24,
                        decoration: BoxDecoration(
                          color: isDark
                              ? const Color(0xFF1E1E21)
                              : AppColors.lightSurface,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: isDark
                                ? const Color(0xFF2B2B30)
                                : const Color(0xFFE3E6EB),
                            width: 1,
                          ),
                        ),
                        child: Icon(
                          Icons.shield,
                          size: 14,
                          color: colors.inkPrimary,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              'Cryptographic Identity Shield',
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                height: 1.2,
                                color: colors.inkPrimary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Your real name and roll number are never stored in plain text or visible on campus feeds.',
                              style: theme.textTheme.bodySmall?.copyWith(
                                fontSize: 11,
                                height: 15 / 11,
                                color: isDark
                                    ? AppColors.darkInkSecondary
                                    : const Color(0xFF444747),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.xxs),
              _InlineActionLink(
                onTap: () => unawaited(showHonorCodeDialog(context)),
                child: Text.rich(
                  TextSpan(
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontSize: 11,
                      fontWeight: FontWeight.w400,
                      letterSpacing: 0,
                      height: 15 / 11,
                      color: isDark
                          ? AppColors.darkInkMuted
                          : const Color(0xFF747878),
                    ),
                    children: <InlineSpan>[
                      const TextSpan(
                        text: 'By continuing, you agree to the ',
                      ),
                      TextSpan(
                        text: 'NITW Honor Code',
                        style: TextStyle(
                          color: colors.inkPrimary,
                          decoration: TextDecoration.underline,
                          decorationColor: colors.inkPrimary,
                        ),
                      ),
                      const TextSpan(text: ' & '),
                      TextSpan(
                        text: 'Anti-Doxxing Policy',
                        style: TextStyle(
                          color: colors.inkPrimary,
                          decoration: TextDecoration.underline,
                          decorationColor: colors.inkPrimary,
                        ),
                      ),
                      const TextSpan(text: '.'),
                    ],
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
            ],
          ),
        ),
      ),
    );

    return Scaffold(
      backgroundColor: colors.canvas,
      resizeToAvoidBottomInset: true,
      body: SafeArea(
        child: Stack(
          children: <Widget>[
            LayoutBuilder(
              builder: (context, constraints) {
                if (!isStudent) {
                  final useInnerScroll = constraints.maxHeight >= 760;
                  final alumniComingSoon = Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 680),
                      child: ComingSoonView(
                        key: const ValueKey<String>('alumni_login_coming_soon'),
                        emblemIcon: Icons.school_rounded,
                        title: 'Alumni login is coming soon',
                        description:
                            "We're building verified alumni login for mentorship, job referrals, and alumni-only AMAs.",
                        topLeftChip: const ComingSoonChipSpec(
                          icon: Icons.verified_outlined,
                          label: 'Degree Verify',
                        ),
                        topRightChip: const ComingSoonChipSpec(
                          icon: Icons.handshake_outlined,
                          label: '1:1 Mentorship',
                        ),
                        bottomLeftChip: const ComingSoonChipSpec(
                          icon: Icons.work_outline,
                          label: 'Job Referrals',
                        ),
                        bottomRightChip: const ComingSoonChipSpec(
                          icon: Icons.forum_outlined,
                          label: 'Alumni AMAs',
                        ),
                        isOnWishlist: isAlumniLoginWishlisted,
                        onJoinWishlist: () => ref
                            .read(comingSoonWishlistProvider.notifier)
                            .join('alumni_login'),
                        wishlistToastMessage:
                            "You're on the alumni login wishlist!",
                        scrollable: useInnerScroll,
                        padding: const EdgeInsets.fromLTRB(
                          AppSpacing.screenMargin,
                          AppSpacing.md,
                          AppSpacing.screenMargin,
                          AppSpacing.lg,
                        ),
                        onOpenSuggestion: () => unawaited(
                          showComingSoonSuggestionSheet(
                            context: context,
                            topicHint:
                                'e.g., Degree Verification, Mentorship, AMAs',
                            domainLabel:
                                'Graduation Batch / Field (optional)',
                            domainHint:
                                "e.g., Class of '22, Software, Core, Grad School",
                            questionHint:
                                'e.g., LinkedIn verification, alumni directory, 1:1 coffee chats...',
                          ),
                        ),
                      ),
                    ),
                  );

                  if (!useInnerScroll) {
                    return SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          heroHeader,
                          alumniComingSoon,
                        ],
                      ),
                    );
                  }

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      heroHeader,
                      Expanded(child: alumniComingSoon),
                    ],
                  );
                }

                if (constraints.maxHeight < 680) {
                  return SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        heroHeader,
                        studentGateway,
                        actionTray,
                      ],
                    ),
                  );
                }

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Expanded(
                      child: SingleChildScrollView(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            heroHeader,
                            studentGateway,
                          ],
                        ),
                      ),
                    ),
                    actionTray,
                  ],
                );
              },
            ),
            const Positioned(
              top: 4,
              right: AppSpacing.md,
              child: TrashlyThemeToggleButton(),
            ),
          ],
        ),
      ),
    );
  }
}

class _GoogleSignInPillButton extends StatelessWidget {
  const _GoogleSignInPillButton({
    required this.label,
    required this.isStudent,
    required this.isLoading,
    required this.onPressed,
  });

  final String label;
  final bool isStudent;
  final bool isLoading;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final Color bgColor;
    final Color? borderColor;
    final List<BoxShadow> shadows;
    final bool useWhiteBadgeForGoogleLogo;

    if (!isDark) {
      bgColor = AppColors.lightInkPrimary;
      borderColor = null;
      shadows = <BoxShadow>[
        BoxShadow(
          color: AppColors.lightInkPrimary.withValues(alpha: 0.14),
          blurRadius: 16,
          offset: const Offset(0, 4),
        ),
      ];
      useWhiteBadgeForGoogleLogo = false;
    } else if (isStudent) {
      bgColor = AppColors.darkPrimaryAccent;
      borderColor = null;
      shadows = <BoxShadow>[
        BoxShadow(
          color: AppColors.darkPrimaryAccent.withValues(alpha: 0.35),
          blurRadius: 20,
          offset: const Offset(0, 4),
        ),
      ];
      useWhiteBadgeForGoogleLogo = true;
    } else {
      bgColor = AppColors.darkSurfaceControl;
      borderColor = const Color(0xFF2B2B30);
      shadows = <BoxShadow>[
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.50),
          blurRadius: 16,
          offset: const Offset(0, 4),
        ),
      ];
      useWhiteBadgeForGoogleLogo = false;
    }

    void handleTap() {
      if (isLoading) return;
      unawaited(HapticFeedback.lightImpact());
      onPressed();
    }

    return Semantics(
      button: true,
      enabled: !isLoading,
      label: label,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: AppRadius.fullAll,
          boxShadow: shadows,
        ),
        child: Material(
          color: bgColor,
          shape: RoundedRectangleBorder(
            borderRadius: AppRadius.fullAll,
            side: borderColor != null
                ? BorderSide(color: borderColor, width: 1)
                : BorderSide.none,
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: isLoading ? null : handleTap,
            borderRadius: AppRadius.fullAll,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 54),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.lg,
                  vertical: AppSpacing.sm,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    if (isLoading)
                      const RepaintBoundary(
                        child: SizedBox.square(
                          dimension: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.2,
                            color: Colors.white,
                          ),
                        ),
                      )
                    else if (useWhiteBadgeForGoogleLogo)
                      Container(
                        width: 26,
                        height: 26,
                        decoration: const BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                        ),
                        alignment: Alignment.center,
                        child: const GoogleLogoMark(size: 16),
                      )
                    else
                      const GoogleLogoMark(size: 20),
                    const SizedBox(width: AppSpacing.sm),
                    Flexible(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontSize: 15,
                          fontWeight:
                              isDark ? FontWeight.w700 : FontWeight.w600,
                          letterSpacing: -0.15,
                          color: Colors.white,
                        ),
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

class _InlineActionLink extends StatelessWidget {
  const _InlineActionLink({
    required this.onTap,
    required this.child,
  });

  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      borderRadius: AppRadius.mdAll,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadius.mdAll,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minWidth: AppSpacing.minTouchTarget,
            minHeight: AppSpacing.minTouchTarget,
          ),
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.xs,
                vertical: AppSpacing.xs,
              ),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}
