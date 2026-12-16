import 'dart:async' show unawaited;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/router/app_routes.dart';
import '../../../../core/session/session_provider.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/stitch_toast.dart';
import '../../../auth/domain/models/auth_models.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../domain/models/profile_models.dart';
import '../providers/profile_provider.dart';
import '../widgets/profile_header.dart';
import '../widgets/profile_shared_widgets.dart';

/// Account screen (`/profile/account`) showing verified campus identity and handle settings.
class AccountSecurityScreen extends ConsumerStatefulWidget {
  const AccountSecurityScreen({super.key});

  @override
  ConsumerState<AccountSecurityScreen> createState() =>
      _AccountSecurityScreenState();
}

class _AccountSecurityScreenState extends ConsumerState<AccountSecurityScreen> {
  late final TextEditingController _handleController;
  bool _hasEditedHandle = false;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _handleController = TextEditingController(
      text: ref.read(profileProvider).formattedHandle,
    );
  }

  @override
  void dispose() {
    _handleController.dispose();
    super.dispose();
  }

  Future<void> _saveChanges() async {
    if (_isSaving) return;
    setState(() => _isSaving = true);
    try {
      final handleInput = _handleController.text.trim();
      final notifier = ref.read(profileProvider.notifier);
      if (handleInput.isNotEmpty &&
          handleInput.replaceFirst(RegExp(r'^@+'), '') !=
              ref.read(profileProvider).handle) {
        final handleErr = await notifier.updateHandle(handleInput);
        if (!mounted) return;
        if (handleErr != null) {
          showStitchToast(
            context,
            handleErr,
            icon: Icons.error_outline,
            iconColor: context.trashlyColors.error,
          );
          return;
        }
        _handleController.text = ref.read(profileProvider).formattedHandle;
      }

      FocusScope.of(context).unfocus();
      showStitchToast(context, 'Account saved', icon: Icons.check_circle);
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<UserProfileState>(profileProvider, (previous, next) {
      if (!_hasEditedHandle && previous?.handle != next.handle) {
        _handleController.text = next.formattedHandle;
      }
    });

    final profile = ref.watch(profileProvider);
    final session = ref.watch(sessionProvider);
    final isAlumni = session.verifiedProfile?.mode == AuthPortalMode.alumni;
    final colors = context.trashlyColors;
    final textTheme = Theme.of(context).textTheme;
    final subtle = ProfileStyleTokens.subtleSurface(context);
    final accent = ProfileStyleTokens.accentSolid(context);
    final accentFg = ProfileStyleTokens.accentText(context);
    final accentSoft = ProfileStyleTokens.accentSoftFill(context);

    InputDecoration fieldDecoration({
      String? hintText,
      Color? fillColor,
      Widget? suffixIcon,
    }) {
      return InputDecoration(
        hintText: hintText,
        filled: true,
        fillColor: fillColor ?? subtle,
        suffixIcon: suffixIcon,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: AppRadius.mdAll,
          borderSide: BorderSide(color: colors.border, width: 1),
        ),
        disabledBorder: OutlineInputBorder(
          borderRadius: AppRadius.mdAll,
          borderSide: BorderSide(color: colors.border, width: 1),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: AppRadius.mdAll,
          borderSide: BorderSide(color: accent, width: 1.5),
        ),
      );
    }

    return Scaffold(
      resizeToAvoidBottomInset: true,
      backgroundColor: colors.canvas,
      body: Column(
        children: <Widget>[
          const ProfileHeader(
            title: 'Account',
            backLabel: 'Profile',
            fallbackRoute: AppRoutes.profile,
          ),
          Expanded(
            child: SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.md,
                AppSpacing.md,
                AppSpacing.xl,
              ),
              child: SafeArea(
                top: false,
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 448),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        // Verified Campus Status Card
                        Container(
                          decoration: BoxDecoration(
                            color: colors.cardSurface,
                            borderRadius: AppRadius.cardXlAll,
                            border: Border.all(color: colors.border, width: 1),
                          ),
                          padding: const EdgeInsets.all(AppSpacing.md),
                          child: Row(
                            children: <Widget>[
                              Container(
                                width: 44,
                                height: 44,
                                decoration: BoxDecoration(
                                  color: accentSoft,
                                  borderRadius: AppRadius.inputAll,
                                ),
                                alignment: Alignment.center,
                                child: Icon(
                                  Icons.verified_user,
                                  size: 22,
                                  color: accentFg,
                                ),
                              ),
                              const SizedBox(width: AppSpacing.md),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Text(
                                      isAlumni
                                          ? 'NIT Warangal Alumni'
                                          : 'NIT Warangal Student',
                                      style: textTheme.bodyMedium?.copyWith(
                                        color: colors.inkPrimary,
                                        fontWeight: FontWeight.w600,
                                        fontSize: 14,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      'Campus ID verified · Real name hidden',
                                      style: textTheme.labelMedium?.copyWith(
                                        color: colors.inkMuted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        // Anonymous Handle & Locked Campus Email
                        Container(
                          decoration: BoxDecoration(
                            color: colors.cardSurface,
                            borderRadius: AppRadius.cardXlAll,
                            border: Border.all(color: colors.border, width: 1),
                          ),
                          padding: const EdgeInsets.all(AppSpacing.md),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: <Widget>[
                              Text(
                                'Anonymous handle',
                                style: textTheme.labelMedium?.copyWith(
                                  color: colors.inkMuted,
                                ),
                              ),
                              const SizedBox(height: AppSpacing.xs),
                              TextField(
                                controller: _handleController,
                                maxLength: AuthNotifier.maxHandleLength,
                                onChanged: (_) => _hasEditedHandle = true,
                                inputFormatters: <TextInputFormatter>[
                                  FilteringTextInputFormatter.allow(
                                    RegExp(r'[@a-zA-Z0-9_]'),
                                  ),
                                ],
                                textInputAction: TextInputAction.done,
                                onSubmitted: (_) => unawaited(_saveChanges()),
                                style: textTheme.bodySmall?.copyWith(
                                  color: colors.inkPrimary,
                                ),
                                decoration: fieldDecoration().copyWith(
                                  counterText: '',
                                ),
                              ),
                              const SizedBox(height: AppSpacing.xxs),
                              Text(
                                'You can change your handle anytime. Your real name is never shown.',
                                style: textTheme.labelSmall?.copyWith(
                                  color: colors.inkMuted,
                                  fontWeight: FontWeight.w400,
                                ),
                              ),
                              const SizedBox(height: AppSpacing.md),
                              Divider(
                                height: 1,
                                thickness: 1,
                                color: colors.divider,
                              ),
                              const SizedBox(height: AppSpacing.md),
                              Row(
                                children: <Widget>[
                                  Expanded(
                                    child: Text(
                                      'Campus email (locked)',
                                      style: textTheme.labelMedium?.copyWith(
                                        color: colors.inkMuted,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: AppSpacing.xs),
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: <Widget>[
                                      Icon(
                                        Icons.lock_outline,
                                        size: 13,
                                        color: colors.inkMuted,
                                      ),
                                      const SizedBox(width: AppSpacing.xxs),
                                      Text(
                                        'Cannot be changed',
                                        style: textTheme.labelSmall?.copyWith(
                                          color: colors.inkMuted,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                              const SizedBox(height: AppSpacing.xs),
                              TextFormField(
                                key: ValueKey<String>(
                                  'locked_email_${profile.lockedEmail}',
                                ),
                                initialValue: profile.lockedEmail,
                                enabled: false,
                                readOnly: true,
                                style: textTheme.bodySmall?.copyWith(
                                  color: colors.inkMuted,
                                ),
                                decoration: fieldDecoration(
                                  fillColor: subtle.withValues(alpha: 0.6),
                                  suffixIcon: Icon(
                                    Icons.lock_outline,
                                    size: 16,
                                    color: colors.inkMuted,
                                  ),
                                ),
                              ),
                              const SizedBox(height: AppSpacing.xxs),
                              Text(
                                'Bound to your verified NITW student account for campus safety.',
                                style: textTheme.labelSmall?.copyWith(
                                  color: colors.inkMuted,
                                  fontWeight: FontWeight.w400,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        ProfileCtaButton(
                          label: _isSaving ? 'Saving...' : 'Save changes',
                          onPressed:
                              _isSaving ? null : () => unawaited(_saveChanges()),
                        ),
                      ],
                    ),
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
