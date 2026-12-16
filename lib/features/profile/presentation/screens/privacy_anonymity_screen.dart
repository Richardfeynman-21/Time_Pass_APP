import 'dart:async' show unawaited;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/router/app_routes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/stitch_toast.dart';
import '../../domain/models/profile_models.dart';
import '../providers/profile_provider.dart';
import '../widgets/profile_header.dart';
import '../widgets/profile_shared_widgets.dart';

/// Privacy & Anonymity screen (`/profile/privacy`) matching Stitch designs.
class PrivacyAnonymityScreen extends ConsumerStatefulWidget {
  const PrivacyAnonymityScreen({super.key});

  @override
  ConsumerState<PrivacyAnonymityScreen> createState() =>
      _PrivacyAnonymityScreenState();
}

class _PrivacyAnonymityScreenState
    extends ConsumerState<PrivacyAnonymityScreen> {
  late ProfileVisibilityMode _visibilityMode;
  late bool _mutualRevealEnabled;
  late bool _hideBranchAndYear;
  late bool _anonymousConfessionMode;
  bool _hasLocalEdits = false;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    final state = ref.read(profileProvider);
    _visibilityMode = state.visibilityMode;
    _mutualRevealEnabled = state.mutualRevealEnabled;
    _hideBranchAndYear = state.hideBranchAndYear;
    _anonymousConfessionMode = state.anonymousConfessionMode;
  }

  Future<void> _savePrivacy() async {
    if (_isSaving) return;
    setState(() => _isSaving = true);
    try {
      final error = await ref.read(profileProvider.notifier).updatePrivacy(
            visibilityMode: _visibilityMode,
            mutualRevealEnabled: _mutualRevealEnabled,
            hideBranchAndYear: _hideBranchAndYear,
            anonymousConfessionMode: _anonymousConfessionMode,
          );
      if (!mounted) return;
      if (error != null) {
        showStitchToast(
          context,
          error,
          icon: Icons.error_outline,
          iconColor: context.trashlyColors.error,
        );
        return;
      }
      _hasLocalEdits = false;
      showStitchToast(context, 'Privacy saved', icon: Icons.check_circle);
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<UserProfileState>(profileProvider, (previous, next) {
      if (!_hasLocalEdits && previous != next) {
        setState(() {
          _visibilityMode = next.visibilityMode;
          _mutualRevealEnabled = next.mutualRevealEnabled;
          _hideBranchAndYear = next.hideBranchAndYear;
          _anonymousConfessionMode = next.anonymousConfessionMode;
        });
      }
    });

    final colors = context.trashlyColors;

    return Scaffold(
      resizeToAvoidBottomInset: true,
      backgroundColor: colors.canvas,
      body: Column(
        children: <Widget>[
          const ProfileHeader(
            title: 'Privacy',
            backLabel: 'Profile',
            fallbackRoute: AppRoutes.profile,
          ),
          Expanded(
            child: SingleChildScrollView(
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
                        const ProfileSectionLabel(label: 'Profile Visibility'),
                        const SizedBox(height: AppSpacing.xs),
                        Container(
                          decoration: BoxDecoration(
                            color: colors.cardSurface,
                            borderRadius: AppRadius.cardXlAll,
                            border: Border.all(color: colors.border, width: 1),
                          ),
                          padding: const EdgeInsets.all(AppSpacing.md),
                          child: Column(
                            children: <Widget>[
                              for (var i = 0;
                                  i < ProfileVisibilityMode.values.length;
                                  i++) ...<Widget>[
                                ProfileRadioOptionTile(
                                  title: ProfileVisibilityMode.values[i].title,
                                  subtitle:
                                      ProfileVisibilityMode.values[i].subtitle,
                                  isSelected: _visibilityMode ==
                                      ProfileVisibilityMode.values[i],
                                  onTap: () => setState(() {
                                    _hasLocalEdits = true;
                                    _visibilityMode =
                                        ProfileVisibilityMode.values[i];
                                  }),
                                ),
                                if (i < ProfileVisibilityMode.values.length - 1)
                                  const SizedBox(height: AppSpacing.xs),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        const ProfileSectionLabel(label: 'Anonymity Controls'),
                        const SizedBox(height: AppSpacing.xs),
                        Container(
                          decoration: BoxDecoration(
                            color: colors.cardSurface,
                            borderRadius: AppRadius.cardXlAll,
                            border: Border.all(color: colors.border, width: 1),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: Column(
                            children: <Widget>[
                              ProfileSwitchRow(
                                title: 'Mutual reveal for chats',
                                subtitle:
                                    'Real identity stays encrypted until both agree',
                                value: _mutualRevealEnabled,
                                onChanged: (val) => setState(() {
                                  _hasLocalEdits = true;
                                  _mutualRevealEnabled = val;
                                }),
                              ),
                              Divider(
                                height: 1,
                                thickness: 1,
                                color: colors.divider,
                              ),
                              ProfileSwitchRow(
                                title: 'Hide branch & year',
                                subtitle:
                                    'Conceal academic details on Match Deck cards',
                                value: _hideBranchAndYear,
                                onChanged: (val) => setState(() {
                                  _hasLocalEdits = true;
                                  _hideBranchAndYear = val;
                                }),
                              ),
                              Divider(
                                height: 1,
                                thickness: 1,
                                color: colors.divider,
                              ),
                              ProfileSwitchRow(
                                title: 'Anonymous confession mode',
                                subtitle:
                                    'Mask your handle on Guess Who confessions',
                                value: _anonymousConfessionMode,
                                onChanged: (val) => setState(() {
                                  _hasLocalEdits = true;
                                  _anonymousConfessionMode = val;
                                }),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        ProfileCtaButton(
                          label: _isSaving ? 'Saving...' : 'Save privacy settings',
                          onPressed:
                              _isSaving ? null : () => unawaited(_savePrivacy()),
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
