import 'dart:async' show unawaited;
import 'dart:io' show Platform;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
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
import '../../../../core/widgets/trashly_pulse_dot.dart';
import '../../../../core/widgets/trashly_shell_scaffold.dart';
import '../../domain/models/auth_models.dart';
import '../providers/auth_provider.dart';
import '../widgets/auth_dialogs.dart';
import '../widgets/auth_mode_switcher.dart';
import '../widgets/google_logo_mark.dart';
import '../widgets/liquid_glass_login_hero.dart';

bool get _isFlutterTest =>
    !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');

/// Liquid-glass Login screen matching both the Light Mode (`#F5F6FA`) and
/// Dark Mode (`#07080D`) HTML specifications while preserving OAuth, Alumni
/// Coming Soon, Theme toggle, and NITW help/policy dialogs.
class SignInScreen extends ConsumerWidget {
  const SignInScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(authProvider);
    final notifier = ref.read(authProvider.notifier);
    final colors = context.trashlyColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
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

    final canvasColor =
        isDark ? const Color(0xFF07080D) : const Color(0xFFF5F6FA);

    return Scaffold(
      backgroundColor: canvasColor,
      body: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          _AmbientBackdropGlows(isDark: isDark),
          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final isCompactHeight = constraints.maxHeight < 660;
                final verticalPad = isCompactHeight ? 6.0 : 30.0;
                return SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(
                    24,
                    isCompactHeight ? 2 : 10,
                    24,
                    isCompactHeight ? 4 : 20,
                  ),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: 390,
                        minHeight: constraints.maxHeight > verticalPad
                            ? constraints.maxHeight - verticalPad
                            : 0,
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: <Widget>[
                          // TOP BAR: Live Campus Pulse Chip + Theme Toggle
                          SizedBox(
                            height: AppSpacing.minTouchTarget,
                            width: double.infinity,
                            child: Row(
                              children: <Widget>[
                                const SizedBox(
                                  width: AppSpacing.minTouchTarget,
                                ),
                                Expanded(
                                  child: Center(
                                    child: _LivePulseChip(isDark: isDark),
                                  ),
                                ),
                                const TrashlyThemeToggleButton(),
                              ],
                            ),
                          ),

                          if (isStudent) ...<Widget>[
                            SizedBox(height: isCompactHeight ? 2 : 8),
                            LiquidGlassLoginHero(compact: isCompactHeight),
                            SizedBox(height: isCompactHeight ? 2 : 10),
                            _BrandTitleBlock(
                              isDark: isDark,
                              compact: isCompactHeight,
                            ),
                            SizedBox(height: isCompactHeight ? 4 : 18),
                            AuthModeSwitcher(
                              selectedMode: state.selectedMode,
                              onModeSelected: notifier.selectMode,
                              compact: isCompactHeight,
                            ),
                            SizedBox(height: isCompactHeight ? 4 : 16),
                            _TrustPillRow(
                              isDark: isDark,
                              compact: isCompactHeight,
                            ),
                            SizedBox(height: isCompactHeight ? 4 : 18),
                            if (kDemoAuthMode) ...<Widget>[
                              _DemoModeBanner(isDark: isDark),
                              SizedBox(height: isCompactHeight ? 4 : 10),
                            ],
                            if (state.errorMessage != null) ...<Widget>[
                              _SignInErrorBanner(
                                message: state.errorMessage!,
                                isDark: isDark,
                              ),
                              SizedBox(height: isCompactHeight ? 6 : 12),
                            ],
                            _LiquidGoogleCtaButton(
                              isDark: isDark,
                              isLoading: state.isSigningIn,
                              compact: isCompactHeight,
                              onPressed: state.isSigningIn
                                  ? null
                                  : handleGoogleSignIn,
                            ),
                            if (state.isSigningIn) ...<Widget>[
                              const SizedBox(height: 6),
                              _InlineActionLink(
                                label: 'Cancel sign-in',
                                color: colors.accentRed,
                                onTap: notifier.cancelGoogleSignIn,
                              ),
                            ],
                            SizedBox(height: isCompactHeight ? 6 : 10),
                            _DomainHintRow(isDark: isDark),
                            _InlineActionLink(
                              label: 'Trouble signing in? Contact admins',
                              color: isDark
                                  ? const Color(0xFF939BAE)
                                  : const Color(0xFF4B5366),
                              underlined: true,
                              onTap: () => showWebmailHelpSheet(context),
                            ),
                          ] else ...<Widget>[
                            const SizedBox(height: 12),
                            _BrandTitleBlock(isDark: isDark),
                            const SizedBox(height: 18),
                            AuthModeSwitcher(
                              selectedMode: state.selectedMode,
                              onModeSelected: notifier.selectMode,
                              compact: isCompactHeight,
                            ),
                            const SizedBox(height: 18),
                            DecoratedBox(
                              decoration: BoxDecoration(
                                color: isDark
                                    ? Colors.white.withValues(alpha: 0.04)
                                    : Colors.white.withValues(alpha: 0.78),
                                borderRadius: AppRadius.cardLargeAll,
                                border: Border.all(
                                  color: isDark
                                      ? Colors.white.withValues(alpha: 0.12)
                                      : Colors.white.withValues(alpha: 0.92),
                                ),
                                boxShadow: <BoxShadow>[
                                  BoxShadow(
                                    color: isDark
                                        ? Colors.black.withValues(alpha: 0.40)
                                        : const Color(0xFF0F172A)
                                            .withValues(alpha: 0.06),
                                    blurRadius: 24,
                                    offset: const Offset(0, 10),
                                  ),
                                ],
                              ),
                              child: ComingSoonView(
                                emblemIcon: Icons.workspace_premium_outlined,
                                title: 'Alumni login is coming soon',
                                description:
                                    'Verify your NIT Warangal degree and unlock anonymous alumni AMAs, mentorship threads, and career advice without exposing your batch.',
                                topLeftChip: const ComingSoonChipSpec(
                                  icon: Icons.verified_user_outlined,
                                  label: 'Degree Verify',
                                ),
                                topRightChip: const ComingSoonChipSpec(
                                  icon: Icons.groups_outlined,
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
                                wishlistToastMessage:
                                    "You're on the alumni login wishlist!",
                                onJoinWishlist: () => ref
                                    .read(comingSoonWishlistProvider.notifier)
                                    .join('alumni_login'),
                                onOpenSuggestion: () =>
                                    showComingSoonSuggestionSheet(
                                  context: context,
                                  title: "Suggest what you'd like to see",
                                  topicLabel: 'Alumni feature / topic',
                                  topicHint:
                                      'e.g., Degree verification, Referrals, Alumni AMAs',
                                  domainLabel: 'Department or batch (optional)',
                                  domainHint: 'e.g., CSE 2021, ECE 2019',
                                  questionLabel: 'Your suggestion',
                                  questionHint:
                                      'Share what would make NITW Alumni login worth joining...',
                                ),
                                scrollable: false,
                                padding: const EdgeInsets.fromLTRB(
                                  AppSpacing.md,
                                  AppSpacing.lg,
                                  AppSpacing.md,
                                  AppSpacing.lg,
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),
                          ],

                          // FOOTER
                          _FooterSection(
                            isDark: isDark,
                            compact: isCompactHeight,
                            onOpenPolicy: () => showHonorCodeDialog(context),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _AmbientBackdropGlows extends StatelessWidget {
  const _AmbientBackdropGlows({required this.isDark});

  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          Positioned(
            top: -110,
            left: 0,
            right: 0,
            child: Center(
              child: Container(
                width: 380,
                height: 380,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: <Color>[
                      const Color(0xFFE5232F).withValues(
                        alpha: isDark ? 0.25 : 0.13,
                      ),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            top: 160,
            right: -110,
            child: Container(
              width: 280,
              height: 280,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: <Color>[
                    (isDark ? const Color(0xFF242C6E) : const Color(0xFF4F5FD9))
                        .withValues(alpha: isDark ? 0.35 : 0.12),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            bottom: 70,
            left: -110,
            child: Container(
              width: 260,
              height: 260,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: <Color>[
                    const Color(0xFFE5232F).withValues(
                      alpha: isDark ? 0.14 : 0.08,
                    ),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
          if (isDark)
            Positioned(
              bottom: -70,
              left: 0,
              right: 0,
              child: Center(
                child: Container(
                  width: 340,
                  height: 220,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: <Color>[
                        const Color(0xFF1B2252).withValues(alpha: 0.30),
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _LivePulseChip extends StatelessWidget {
  const _LivePulseChip({required this.isDark});

  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: AppRadius.fullAll,
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          decoration: BoxDecoration(
            borderRadius: AppRadius.fullAll,
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: isDark
                  ? <Color>[
                      Colors.white.withValues(alpha: 0.09),
                      Colors.white.withValues(alpha: 0.035),
                    ]
                  : <Color>[
                      Colors.white.withValues(alpha: 0.82),
                      Colors.white.withValues(alpha: 0.58),
                    ],
            ),
            border: Border.all(
              color: isDark
                  ? Colors.white.withValues(alpha: 0.14)
                  : Colors.white.withValues(alpha: 0.92),
            ),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: isDark
                    ? Colors.black.withValues(alpha: 0.45)
                    : const Color(0xFF0F172A).withValues(alpha: 0.06),
                blurRadius: isDark ? 24 : 18,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const TrashlyPulseDot(
                color: Color(0xFFE5232F),
                size: 8,
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  '312 posts tonight',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    letterSpacing: -0.01 * 12,
                    fontFeatures: const <FontFeature>[
                      FontFeature.tabularFigures(),
                    ],
                    color: isDark
                        ? const Color(0xFFF5F7FA)
                        : const Color(0xFF141824),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BrandTitleBlock extends StatelessWidget {
  const _BrandTitleBlock({
    required this.isDark,
    this.compact = false,
  });

  final bool isDark;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final titleSize = compact ? 26.0 : 38.0;
    final wordmarkBase = AppTypography.nunitoWordmark(
      fontSize: titleSize,
      color: isDark ? Colors.white : const Color(0xFF0B0D14),
    ).copyWith(
      fontWeight: FontWeight.w900,
      letterSpacing: -0.03 * titleSize,
      height: 1.05,
      shadows: isDark
          ? <Shadow>[
              Shadow(
                color: const Color(0xFFE5232F).withValues(alpha: 0.28),
                blurRadius: 24,
                offset: const Offset(0, 4),
              ),
            ]
          : null,
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Semantics(
          header: true,
          label: 'Trashly',
          child: Text.rich(
            TextSpan(
              children: <InlineSpan>[
                TextSpan(text: 'Trash', style: wordmarkBase),
                TextSpan(
                  text: 'ly',
                  style: wordmarkBase.copyWith(
                    color: isDark
                        ? const Color(0xFFFF4D58)
                        : const Color(0xFFE5232F),
                  ),
                ),
              ],
            ),
            textAlign: TextAlign.center,
          ),
        ),
        SizedBox(height: compact ? 2 : 6),
        Text(
          'Spill it. Stay anonymous.',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: compact ? 12.0 : 16,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.015 * (compact ? 12.0 : 16),
            color: isDark ? const Color(0xFFF5F7FA) : const Color(0xFF111522),
          ),
        ),
        SizedBox(height: compact ? 1 : 4),
        Text(
          'The verified network for NIT Warangal.',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: compact ? 11.0 : 13,
            fontWeight: FontWeight.w400,
            color: isDark ? const Color(0xFFA3AABB) : const Color(0xFF4B5366),
          ),
        ),
      ],
    );
  }
}

class _TrustPillRow extends StatelessWidget {
  const _TrustPillRow({
    required this.isDark,
    this.compact = false,
  });

  final bool isDark;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: compact ? 4 : 6,
      runSpacing: compact ? 4 : 6,
      children: <Widget>[
        _TrustPill(
          icon: Icons.shield_outlined,
          label: 'Zero-knowledge',
          isDark: isDark,
          compact: compact,
        ),
        _TrustPill(
          icon: Icons.verified_outlined,
          label: 'Campus-only',
          isDark: isDark,
          compact: compact,
        ),
        _TrustPill(
          icon: Icons.visibility_off_outlined,
          label: 'No audit trail',
          isDark: isDark,
          compact: compact,
        ),
      ],
    );
  }
}

class _TrustPill extends StatelessWidget {
  const _TrustPill({
    required this.icon,
    required this.label,
    required this.isDark,
    this.compact = false,
  });

  final IconData icon;
  final String label;
  final bool isDark;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: AppRadius.fullAll,
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: Container(
          padding: EdgeInsets.symmetric(
            horizontal: compact ? 8 : 10,
            vertical: compact ? 2 : 6,
          ),
          decoration: BoxDecoration(
            borderRadius: AppRadius.fullAll,
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: isDark
                  ? <Color>[
                      Colors.white.withValues(alpha: 0.09),
                      Colors.white.withValues(alpha: 0.035),
                    ]
                  : <Color>[
                      Colors.white.withValues(alpha: 0.82),
                      Colors.white.withValues(alpha: 0.58),
                    ],
            ),
            border: Border.all(
              color: isDark
                  ? Colors.white.withValues(alpha: 0.14)
                  : Colors.white.withValues(alpha: 0.92),
            ),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: isDark
                    ? Colors.black.withValues(alpha: 0.35)
                    : const Color(0xFF0F172A).withValues(alpha: 0.05),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(
                icon,
                size: 13,
                color: isDark
                    ? const Color(0xFFFF5A65)
                    : const Color(0xFFE5232F),
              ),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: compact ? 10 : 11,
                    fontWeight: FontWeight.w500,
                    color: isDark
                        ? const Color(0xFFDCE2EE)
                        : const Color(0xFF1F2533),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DemoModeBanner extends StatelessWidget {
  const _DemoModeBanner({required this.isDark});

  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: isDark
            ? colors.accentBlueTint.withValues(alpha: 0.85)
            : colors.accentBlueTint,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colors.accentBlue.withValues(alpha: 0.32)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(
            Icons.bolt_rounded,
            size: 16,
            color: colors.accentBlue,
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              'Demo Mode · Offline preview enabled',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: colors.accentBlue,
                    fontWeight: FontWeight.w600,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SignInErrorBanner extends StatelessWidget {
  const _SignInErrorBanner({
    required this.message,
    required this.isDark,
  });

  final String message;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    return Semantics(
      liveRegion: true,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isDark
              ? const Color(0xFF2A0C0C).withValues(alpha: 0.9)
              : colors.accentRedTint,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: colors.error.withValues(alpha: 0.38)),
        ),
        child: Row(
          children: <Widget>[
            Icon(
              Icons.error_outline,
              size: 18,
              color: colors.error,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                message,
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: colors.error,
                    ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LiquidGoogleCtaButton extends StatefulWidget {
  const _LiquidGoogleCtaButton({
    required this.isDark,
    required this.isLoading,
    required this.onPressed,
    this.compact = false,
  });

  final bool isDark;
  final bool isLoading;
  final VoidCallback? onPressed;
  final bool compact;

  @override
  State<_LiquidGoogleCtaButton> createState() => _LiquidGoogleCtaButtonState();
}

class _LiquidGoogleCtaButtonState extends State<_LiquidGoogleCtaButton>
    with SingleTickerProviderStateMixin {
  AnimationController? _sheenController;
  bool _isPressed = false;

  @override
  void initState() {
    super.initState();
    if (!_isFlutterTest) {
      _sheenController = AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 4600),
      );
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final controller = _sheenController;
    if (controller == null) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      controller.stop();
    } else if (!controller.isAnimating) {
      unawaited(controller.repeat());
    }
  }

  @override
  void dispose() {
    _sheenController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null && !widget.isLoading;
    final disableAnimations =
        _sheenController == null || MediaQuery.disableAnimationsOf(context);
    final bgColor = widget.isDark
        ? Colors.white.withValues(alpha: 0.94)
        : const Color(0xFF0B0D14);
    final fgColor = widget.isDark ? const Color(0xFF07080D) : Colors.white;
    final borderColor =
        widget.isDark ? Colors.white : const Color(0xFF232838);

    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.isLoading
          ? 'Connecting to Google...'
          : 'Continue with NITW Google',
      child: AnimatedScale(
        scale: _isPressed ? 0.985 : 1.0,
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOut,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: AppRadius.fullAll,
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: widget.isDark
                    ? Colors.black.withValues(alpha: 0.55)
                    : const Color(0xFF0B0D14).withValues(alpha: 0.22),
                blurRadius: widget.isDark ? 34 : 30,
                offset: const Offset(0, 14),
              ),
              if (widget.isDark)
                BoxShadow(
                  color: const Color(0xFFE5232F).withValues(alpha: 0.22),
                  blurRadius: 28,
                ),
            ],
          ),
          child: ClipRRect(
            borderRadius: AppRadius.fullAll,
            child: Material(
              color: bgColor,
              shape: RoundedRectangleBorder(
                borderRadius: AppRadius.fullAll,
                side: BorderSide(color: borderColor),
              ),
              child: InkWell(
                onTap: enabled
                    ? () {
                        unawaited(HapticFeedback.lightImpact());
                        widget.onPressed?.call();
                      }
                    : null,
                onHighlightChanged: (pressed) {
                  if (_isPressed != pressed) {
                    setState(() => _isPressed = pressed);
                  }
                },
                borderRadius: AppRadius.fullAll,
                child: SizedBox(
                  width: double.infinity,
                  height: widget.compact ? 48 : 56,
                  child: Stack(
                    alignment: Alignment.center,
                    children: <Widget>[
                      if (!disableAnimations && !widget.isLoading)
                        Positioned.fill(
                          child: IgnorePointer(
                            child: AnimatedBuilder(
                              animation: _sheenController!,
                              builder: (context, _) {
                                final t = _sheenController!.value;
                                // Sweep across in the first 45% of the cycle.
                                final progress =
                                    (t / 0.45).clamp(0.0, 1.0);
                                final x = -1.4 + progress * 3.8;
                                return FractionallySizedBox(
                                  widthFactor: 0.45,
                                  child: Transform(
                                    alignment: Alignment.center,
                                    transform: Matrix4.translationValues(
                                      x * 140,
                                      0,
                                      0,
                                    )..multiply(Matrix4.skewX(-0.38)),
                                    child: Container(
                                      decoration: BoxDecoration(
                                        gradient: LinearGradient(
                                          colors: <Color>[
                                            Colors.transparent,
                                            Colors.white.withValues(
                                              alpha:
                                                  widget.isDark ? 0.55 : 0.22,
                                            ),
                                            Colors.transparent,
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                        ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: widget.isLoading
                            ? Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                mainAxisSize: MainAxisSize.min,
                                children: <Widget>[
                                  SizedBox.square(
                                    dimension: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.2,
                                      valueColor: AlwaysStoppedAnimation<Color>(
                                        fgColor,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Flexible(
                                    child: Text(
                                      'Connecting to Google...',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w600,
                                        letterSpacing: -0.01 * 15,
                                        color: fgColor,
                                      ),
                                    ),
                                  ),
                                ],
                              )
                            : Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                mainAxisSize: MainAxisSize.min,
                                children: <Widget>[
                                  const GoogleLogoMark(size: 20),
                                  const SizedBox(width: 12),
                                  Flexible(
                                    child: Text(
                                      'Continue with NITW Google',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w600,
                                        letterSpacing: -0.01 * 15,
                                        color: fgColor,
                                      ),
                                    ),
                                  ),
                                ],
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
    );
  }
}

class _DomainHintRow extends StatelessWidget {
  const _DomainHintRow({required this.isDark});

  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final hintColor =
        isDark ? const Color(0xFFA3AABB) : const Color(0xFF4B5366);
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Icon(Icons.lock_outline, size: 14, color: hintColor),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            '@student.nitw.ac.in accounts only',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w400,
              color: hintColor,
            ),
          ),
        ),
      ],
    );
  }
}

class _FooterSection extends StatelessWidget {
  const _FooterSection({
    required this.isDark,
    required this.onOpenPolicy,
    this.compact = false,
  });

  final bool isDark;
  final VoidCallback onOpenPolicy;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final noteColor =
        isDark ? const Color(0xFF8E96A8) : const Color(0xFF555E70);
    final linkColor =
        isDark ? const Color(0xFFC2C8D6) : const Color(0xFF1F2533);

    return Padding(
      padding: EdgeInsets.only(top: compact ? 0 : 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            'Your real name and roll number are never stored or shown.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: compact ? 10 : 11,
              height: compact ? 1.25 : 1.45,
              color: noteColor,
            ),
          ),
          Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              _InlineActionLink(
                label: 'Terms',
                color: linkColor,
                fontSize: 11,
                underlined: true,
                onTap: onOpenPolicy,
              ),
              Text(
                '·',
                style: TextStyle(
                  fontSize: 12,
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.30)
                      : const Color(0xFF0B0D14).withValues(alpha: 0.25),
                ),
              ),
              _InlineActionLink(
                label: 'Privacy',
                color: linkColor,
                fontSize: 11,
                underlined: true,
                onTap: onOpenPolicy,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _InlineActionLink extends StatelessWidget {
  const _InlineActionLink({
    required this.label,
    required this.color,
    required this.onTap,
    this.fontSize = 12,
    this.underlined = false,
  });

  final String label;
  final Color color;
  final VoidCallback onTap;
  final double fontSize;
  final bool underlined;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {
            unawaited(HapticFeedback.selectionClick());
            onTap();
          },
          borderRadius: BorderRadius.circular(10),
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minWidth: AppSpacing.minTouchTarget,
              minHeight: AppSpacing.minTouchTarget,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              child: Center(
                widthFactor: 1.0,
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: fontSize,
                    fontWeight: FontWeight.w500,
                    color: color,
                    decoration:
                        underlined ? TextDecoration.underline : null,
                    decorationColor: color.withValues(alpha: 0.35),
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
