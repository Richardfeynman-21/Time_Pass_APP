import 'dart:async' show unawaited;

import 'package:flutter/services.dart';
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

const List<String> _kGenderOptions = <String>[
  'Male',
  'Female',
  'Non-binary',
];

/// About Me screen (`/profile/about`) matching Stitch designs.
class AboutMeScreen extends ConsumerStatefulWidget {
  const AboutMeScreen({super.key});

  @override
  ConsumerState<AboutMeScreen> createState() => _AboutMeScreenState();
}

class _AboutMeScreenState extends ConsumerState<AboutMeScreen> {
  late String _gender;
  late List<String> _interests;
  late RelationshipPreference _relationshipPreference;
  late final TextEditingController _customInterestController;
  bool _hasLocalEdits = false;

  @override
  void initState() {
    super.initState();
    final state = ref.read(profileProvider);
    _gender = state.gender;
    _interests = List<String>.from(state.interests);
    _relationshipPreference = state.relationshipPreference;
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
    final error = await ref.read(profileProvider.notifier).updateAboutMe(
          gender: _gender,
          interests: List<String>.from(_interests),
          relationshipPreference: _relationshipPreference,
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
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<UserProfileState>(profileProvider, (previous, next) {
      if (!_hasLocalEdits && previous != next) {
        setState(() {
          _gender = next.gender;
          _interests = List<String>.from(next.interests);
          _relationshipPreference = next.relationshipPreference;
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
                        const ProfileSectionLabel(label: 'Gender'),
                        const SizedBox(height: AppSpacing.xs),
                        Row(
                          children: <Widget>[
                            for (var i = 0;
                                i < _kGenderOptions.length;
                                i++) ...<Widget>[
                              Expanded(
                                child: _GenderSelectorButton(
                                  label: _kGenderOptions[i],
                                  isSelected: _gender == _kGenderOptions[i],
                                  onTap: () {
                                    unawaited(HapticFeedback.selectionClick());
                                    setState(() {
                                      _hasLocalEdits = true;
                                      _gender = _kGenderOptions[i];
                                    });
                                  },
                                ),
                              ),
                              if (i < _kGenderOptions.length - 1)
                                const SizedBox(width: AppSpacing.xs),
                            ],
                          ],
                        ),
                        const SizedBox(height: AppSpacing.lg),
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
                        const ProfileSectionLabel(
                          label: 'Relationship Preferences',
                        ),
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
                                  i < RelationshipPreference.values.length;
                                  i++) ...<Widget>[
                                ProfileRadioOptionTile(
                                  title: RelationshipPreference.values[i].label,
                                  isSelected: _relationshipPreference ==
                                      RelationshipPreference.values[i],
                                  onTap: () => setState(() {
                                    _hasLocalEdits = true;
                                    _relationshipPreference =
                                        RelationshipPreference.values[i];
                                  }),
                                ),
                                if (i <
                                    RelationshipPreference.values.length - 1)
                                  const SizedBox(height: AppSpacing.xs),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        ProfileCtaButton(
                          label: 'Save about me',
                          onPressed: () => unawaited(_saveAboutMe()),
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

class _GenderSelectorButton extends StatelessWidget {
  const _GenderSelectorButton({
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final textTheme = Theme.of(context).textTheme;
    final accent = ProfileStyleTokens.accentSolid(context);
    final bg = isSelected
        ? ProfileStyleTokens.accentSoftFill(context)
        : colors.cardSurface;
    final fg = isSelected
        ? ProfileStyleTokens.accentText(context)
        : colors.inkPrimary;

    return Semantics(
      button: true,
      selected: isSelected,
      label: label,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOutCubic,
        decoration: BoxDecoration(
          color: bg,
          borderRadius: AppRadius.inputAll,
          border: Border.all(
            color: isSelected ? accent : colors.border,
            width: isSelected ? 2 : 1,
          ),
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: AppRadius.inputAll,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            borderRadius: AppRadius.inputAll,
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: AppSpacing.minTouchTarget,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.xs,
                  vertical: AppSpacing.sm,
                ),
                child: Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      label,
                      maxLines: 1,
                      style: textTheme.bodyMedium?.copyWith(
                        color: fg,
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                      ),
                    ),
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
