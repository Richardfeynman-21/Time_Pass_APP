import 'dart:async' show unawaited;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/router/app_routes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/stitch_toast.dart';
import '../../../../core/widgets/trashly_icon_button.dart';
import '../../../../core/widgets/trashly_shell_scaffold.dart';
import '../providers/auth_provider.dart';
import '../widgets/handle_picker_section.dart';
import '../widgets/locked_identity_card.dart';

/// Step 2 of 2 onboarding screen (`/onboarding/identity`) for handle setup.
class IdentitySetupScreen extends ConsumerStatefulWidget {
  const IdentitySetupScreen({super.key});

  @override
  ConsumerState<IdentitySetupScreen> createState() =>
      _IdentitySetupScreenState();
}

class _IdentitySetupScreenState extends ConsumerState<IdentitySetupScreen> {
  late final TextEditingController _handleController;
  late final FocusNode _handleFocusNode;

  @override
  void initState() {
    super.initState();
    _handleController = TextEditingController(
      text: ref.read(authProvider).handle,
    );
    _handleFocusNode = FocusNode();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final state = ref.read(authProvider);
      if (state.quickPickHandles.isEmpty) {
        unawaited(ref.read(authProvider.notifier).loadHandleSuggestions());
      }
    });
  }

  @override
  void dispose() {
    _handleController.dispose();
    _handleFocusNode.dispose();
    super.dispose();
  }

  void _handleBack() {
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      if (router.canPop()) {
        router.pop();
      } else {
        router.go(AppRoutes.signIn);
      }
      return;
    }
    Navigator.maybeOf(context)?.maybePop();
  }

  Future<void> _handleSubmit() async {
    final notifier = ref.read(authProvider.notifier);
    final ok = await notifier.submitIdentity();
    if (!mounted) return;
    if (ok) {
      GoRouter.maybeOf(context)?.go(AppRoutes.feed);
      return;
    }
    final err = ref.read(authProvider).errorMessage;
    if (err != null && err.isNotEmpty) {
      showStitchToast(
        context,
        err,
        icon: Icons.error_outline,
        iconColor: context.trashlyColors.error,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<String>(
      authProvider.select((s) => s.handle),
      (previous, next) {
        if (_handleController.text != next) {
          _handleController.value = TextEditingValue(
            text: next,
            selection: TextSelection.collapsed(offset: next.length),
          );
        }
      },
    );

    final state = ref.watch(authProvider);
    final notifier = ref.read(authProvider.notifier);
    final colors = context.trashlyColors;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final trackBg = isDark ? AppColors.darkBorder : AppColors.lightBorderSubtle;
    final trackFill =
        isDark ? AppColors.darkInkPrimary : AppColors.lightInkPrimary;
    final stepTextColor =
        isDark ? AppColors.darkInkMuted : const Color(0xFF747878);

    final zkCardBg =
        isDark ? AppColors.darkSurfaceControl : AppColors.lightSurfaceContainerLow;
    final zkCardBorder = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final zkIconCircleBg =
        isDark ? AppColors.darkBorder : AppColors.lightSurfaceContainerHigh;
    final zkIconColor =
        isDark ? AppColors.darkPrimaryAccent : colors.inkPrimary;
    final zkDescColor =
        isDark ? AppColors.darkInkSecondary : colors.inkSecondary;

    return Scaffold(
      backgroundColor: colors.canvas,
      resizeToAvoidBottomInset: true,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.screenMargin,
                AppSpacing.xs,
                AppSpacing.screenMargin,
                AppSpacing.sm,
              ),
              child: Row(
                children: <Widget>[
                  TrashlyIconButton(
                    icon: Icons.arrow_back_ios_new,
                    semanticLabel: 'Back',
                    iconSize: 20,
                    backgroundColor: Colors.transparent,
                    borderColor: Colors.transparent,
                    onPressed: _handleBack,
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Container(
                          width: 120,
                          height: 3,
                          decoration: BoxDecoration(
                            color: trackBg,
                            borderRadius: AppRadius.fullAll,
                          ),
                          child: FractionallySizedBox(
                            alignment: Alignment.centerLeft,
                            widthFactor: 1.0,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: trackFill,
                                borderRadius: AppRadius.fullAll,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Step 2 of 2',
                          style: theme.textTheme.labelSmall?.copyWith(
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                            letterSpacing: 0.3,
                            color: stepTextColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  const TrashlyThemeToggleButton(),
                ],
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.xl,
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 480),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        const SizedBox(height: AppSpacing.sm),
                        Text(
                          'Your Campus Identity',
                          style: theme.textTheme.headlineMedium?.copyWith(
                            fontWeight:
                                isDark ? FontWeight.w700 : FontWeight.w600,
                            color: colors.inkPrimary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Verified identity credentials from institutional login.',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: isDark
                                ? AppColors.darkInkSecondary
                                : colors.inkSecondary,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        LockedIdentityCard(profile: state.verifiedProfile),
                        const SizedBox(height: AppSpacing.lg),
                        HandlePickerSection(
                          controller: _handleController,
                          focusNode: _handleFocusNode,
                          currentHandle: state.handle,
                          availability: state.availability,
                          quickPickHandles: state.quickPickHandles,
                          onHandleChanged: notifier.updateHandle,
                          onRegenerate: () => unawaited(
                            notifier.regenerateHandle(),
                          ),
                          onQuickPickSelected: notifier.selectQuickPick,
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        DecoratedBox(
                          decoration: BoxDecoration(
                            color: zkCardBg,
                            borderRadius: AppRadius.inputAll,
                            border: Border.all(color: zkCardBorder, width: 1),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(AppSpacing.lg),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Container(
                                  width: 32,
                                  height: 32,
                                  margin: const EdgeInsets.only(top: 2),
                                  decoration: BoxDecoration(
                                    color: zkIconCircleBg,
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(
                                    Icons.fingerprint,
                                    size: 18,
                                    color: zkIconColor,
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.sm),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: <Widget>[
                                      Text(
                                        'Anonymous Campus Privacy',
                                        style: theme.textTheme.titleSmall
                                            ?.copyWith(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w600,
                                          color: colors.inkPrimary,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        'Your NITW login verifies you belong on campus without ever storing or showing your real name or email.',
                                        style: theme.textTheme.bodySmall
                                            ?.copyWith(
                                          fontSize: 13,
                                          height: 18 / 13,
                                          color: zkDescColor,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.lg),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.xl,
                AppSpacing.sm,
                AppSpacing.xl,
                AppSpacing.lg,
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 480),
                  child: _EnterCampusButton(
                    enabled: state.canEnterCampus,
                    onPressed: () => unawaited(_handleSubmit()),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EnterCampusButton extends StatelessWidget {
  const _EnterCampusButton({
    required this.enabled,
    required this.onPressed,
  });

  final bool enabled;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final bg = enabled
        ? colors.primaryAction
        : colors.primaryAction.withValues(alpha: 0.45);
    final fg = enabled
        ? colors.onPrimaryAction
        : colors.onPrimaryAction.withValues(alpha: 0.45);

    void handleTap() {
      if (!enabled) return;
      unawaited(HapticFeedback.lightImpact());
      onPressed();
    }

    return Semantics(
      button: true,
      enabled: enabled,
      label: 'Enter Campus',
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: AppRadius.fullAll,
          boxShadow: enabled
              ? <BoxShadow>[
                  BoxShadow(
                    color: isDark
                        ? AppColors.darkPrimaryAccent.withValues(alpha: 0.30)
                        : Colors.black.withValues(alpha: 0.14),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ]
              : null,
        ),
        child: Material(
          color: bg,
          shape: const RoundedRectangleBorder(
            borderRadius: AppRadius.fullAll,
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: enabled ? handleTap : null,
            borderRadius: AppRadius.fullAll,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 58),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.lg,
                  vertical: AppSpacing.sm,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    Flexible(
                      child: Text(
                        'Enter Campus',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontSize: 16,
                          fontWeight:
                              isDark ? FontWeight.w700 : FontWeight.w600,
                          color: fg,
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Icon(Icons.arrow_forward, size: 20, color: fg),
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
