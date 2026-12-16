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

/// About Me screen (`/profile/about`) allowing users to select their interests.
class AboutMeScreen extends ConsumerStatefulWidget {
  const AboutMeScreen({super.key});

  @override
  ConsumerState<AboutMeScreen> createState() => _AboutMeScreenState();
}

class _AboutMeScreenState extends ConsumerState<AboutMeScreen> {
  late List<String> _interests;
  late final TextEditingController _customInterestController;
  bool _hasLocalEdits = false;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    final state = ref.read(profileProvider);
    _interests = List<String>.from(state.interests);
    _customInterestController = TextEditingController();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(ref.read(deckPresetsProvider.notifier).loadPresets());
    });
  }

  @override
  void dispose() {
    _customInterestController.dispose();
    super.dispose();
  }

  void _toggleInterest(String interest) {
    setState(() {
      _hasLocalEdits = true;
      if (_interests.contains(interest)) {
        if (_interests.length > 1) {
          _interests.remove(interest);
        } else {
          showStitchToast(context, 'Keep at least 1 interest');
        }
      } else if (_interests.length < 6) {
        _interests.add(interest);
      } else {
        showStitchToast(context, 'You can pick up to 6 interests');
      }
    });
  }

  void _addCustomInterest() {
    final raw = _customInterestController.text.trim();
    if (raw.isEmpty) return;
    if (_interests.any((c) => c.toLowerCase() == raw.toLowerCase())) {
      _customInterestController.clear();
      return;
    }
    if (_interests.length >= 6) {
      showStitchToast(context, 'You can pick up to 6 interests');
      return;
    }
    setState(() {
      _hasLocalEdits = true;
      _interests.add(raw);
      _customInterestController.clear();
    });
  }

  Future<void> _saveAboutMe() async {
    if (_isSaving) return;
    setState(() => _isSaving = true);
    try {
      final error = await ref.read(profileProvider.notifier).updateAboutMe(
            interests: List<String>.from(_interests),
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
      showStitchToast(context, 'About me saved', icon: Icons.check_circle);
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
          _interests = List<String>.from(next.interests);
        });
      }
    });

    final colors = context.trashlyColors;
    final textTheme = Theme.of(context).textTheme;
    final presetsBundle = ref.watch(deckPresetsProvider);
    final interestPool = <String>[
      ...presetsBundle.interestPool,
      for (final item in _interests)
        if (!presetsBundle.interestPool.contains(item)) item,
    ];

    return Scaffold(
      resizeToAvoidBottomInset: true,
      backgroundColor: colors.canvas,
      body: Column(
        children: <Widget>[
          const ProfileHeader(
            title: 'About Me',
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
                              Row(
                                children: <Widget>[
                                  Expanded(
                                    child: Text(
                                      'Interests',
                                      style: textTheme.titleMedium?.copyWith(
                                        color: colors.inkPrimary,
                                      ),
                                    ),
                                  ),
                                  Text(
                                    'Pick up to 6',
                                    style: textTheme.labelSmall?.copyWith(
                                      color: colors.inkMuted,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: AppSpacing.md),
                              if (interestPool.isNotEmpty)
                                Wrap(
                                  spacing: AppSpacing.xs,
                                  runSpacing: 0,
                                  children: interestPool
                                      .map(
                                        (interest) => ProfileSelectableChip(
                                          label: interest,
                                          isSelected:
                                              _interests.contains(interest),
                                          onTap: () => _toggleInterest(interest),
                                        ),
                                      )
                                      .toList(growable: false),
                                ),
                              const SizedBox(height: AppSpacing.xs),
                              Row(
                                children: <Widget>[
                                  Expanded(
                                    child: TextField(
                                      controller: _customInterestController,
                                      maxLength: 24,
                                      textInputAction: TextInputAction.done,
                                      onSubmitted: (_) => _addCustomInterest(),
                                      style: textTheme.bodySmall?.copyWith(
                                        color: colors.inkPrimary,
                                      ),
                                      decoration: InputDecoration(
                                        hintText: 'Add a custom interest...',
                                        isDense: true,
                                        filled: true,
                                        fillColor:
                                            ProfileStyleTokens.subtleSurface(
                                          context,
                                        ),
                                        counterText: '',
                                        contentPadding:
                                            const EdgeInsets.symmetric(
                                          horizontal: AppSpacing.md,
                                          vertical: AppSpacing.sm,
                                        ),
                                        enabledBorder: OutlineInputBorder(
                                          borderRadius: AppRadius.mdAll,
                                          borderSide: BorderSide(
                                            color: colors.border,
                                            width: 1,
                                          ),
                                        ),
                                        focusedBorder: OutlineInputBorder(
                                          borderRadius: AppRadius.mdAll,
                                          borderSide: BorderSide(
                                            color: ProfileStyleTokens.accentSolid(
                                              context,
                                            ),
                                            width: 1.5,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: AppSpacing.xs),
                                  TextButton(
                                    onPressed: _addCustomInterest,
                                    child: const Text('Add'),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        ProfileCtaButton(
                          label: _isSaving ? 'Saving...' : 'Save about me',
                          onPressed:
                              _isSaving ? null : () => unawaited(_saveAboutMe()),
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
