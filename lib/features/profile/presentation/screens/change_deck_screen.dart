import 'dart:async' show unawaited;
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/router/app_routes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/stitch_toast.dart';
import '../../../../core/widgets/trashly_button.dart';
import '../../domain/models/profile_models.dart';
import '../providers/profile_provider.dart';
import '../widgets/profile_header.dart';
import '../widgets/profile_shared_widgets.dart';

const String _kCustomPromptOption = '__custom_prompt__';

/// Change / Edit Deck screen (`/profile/change-deck`) matching Stitch designs.
class ChangeDeckScreen extends ConsumerStatefulWidget {
  const ChangeDeckScreen({super.key});

  @override
  ConsumerState<ChangeDeckScreen> createState() => _ChangeDeckScreenState();
}

class _ChangeDeckScreenState extends ConsumerState<ChangeDeckScreen> {
  late String _selectedDeckId;
  late String _promptLabel;
  late final TextEditingController _answerController;
  late final TextEditingController _customPromptController;
  late final TextEditingController _customVibeController;
  late List<String> _selectedChips;
  late bool _showInConnect;
  bool _useCustomPrompt = false;
  bool _hasLocalEdits = false;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    final state = ref.read(profileProvider);
    _selectedDeckId = state.activeDeckId;
    _promptLabel = state.leadPromptLabel;
    _answerController = TextEditingController(text: state.leadPromptAnswer);
    _customPromptController = TextEditingController(text: state.leadPromptLabel);
    _customVibeController = TextEditingController();
    _selectedChips = List<String>.from(state.vibeChips);
    _showInConnect = state.isDeckLive;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(ref.read(deckPresetsProvider.notifier).loadPresets());
    });
  }

  @override
  void dispose() {
    _answerController.dispose();
    _customPromptController.dispose();
    _customVibeController.dispose();
    super.dispose();
  }

  void _syncFromProfile(UserProfileState next) {
    setState(() {
      _selectedDeckId = next.activeDeckId;
      _promptLabel = next.leadPromptLabel;
      _answerController.text = next.leadPromptAnswer;
      _customPromptController.text = next.leadPromptLabel;
      _selectedChips = List<String>.from(next.vibeChips);
      _showInConnect = next.isDeckLive;
    });
  }

  IconData _presetIcon(String id) {
    return switch (id) {
      'coffee-cinema' => Icons.local_cafe,
      'midnight-coders' => Icons.nights_stay_outlined,
      'indie-acoustic' || 'finals-indie' => Icons.headphones,
      'trail-runners' => Icons.directions_bike_outlined,
      'campus-foodie' => Icons.ramen_dining,
      _ => Icons.style,
    };
  }

  void _selectPreset(MatchDeckPreset preset) {
    unawaited(HapticFeedback.selectionClick());
    setState(() {
      _hasLocalEdits = true;
      _useCustomPrompt = false;
      _selectedDeckId = preset.id;
      _promptLabel = preset.promptLabel;
      _customPromptController.text = preset.promptLabel;
      _answerController.text = preset.promptAnswer;
      _selectedChips = List<String>.from(preset.chips);
    });
  }

  void _toggleChip(String chip) {
    setState(() {
      _hasLocalEdits = true;
      if (_selectedChips.contains(chip)) {
        if (_selectedChips.length > 1) {
          _selectedChips.remove(chip);
        } else {
          showStitchToast(context, 'Keep at least 1 vibe chip');
        }
      } else if (_selectedChips.length < 4) {
        _selectedChips.add(chip);
      } else {
        showStitchToast(context, 'You can pick up to 4 vibe chips');
      }
    });
  }

  void _addCustomVibe() {
    final raw = _customVibeController.text.trim();
    if (raw.isEmpty) return;
    if (_selectedChips.any((c) => c.toLowerCase() == raw.toLowerCase())) {
      _customVibeController.clear();
      return;
    }
    if (_selectedChips.length >= 4) {
      showStitchToast(context, 'You can pick up to 4 vibe chips');
      return;
    }
    unawaited(HapticFeedback.selectionClick());
    setState(() {
      _hasLocalEdits = true;
      _selectedChips.add(raw);
      _customVibeController.clear();
    });
  }

  Future<void> _saveAndApply(String effectivePrompt) async {
    if (_isSaving) return;
    setState(() => _isSaving = true);
    final notifier = ref.read(profileProvider.notifier);
    final answer = _answerController.text.trim();
    final deckId = _selectedDeckId.trim().isEmpty ? 'custom' : _selectedDeckId;
    final error = await notifier.saveDeckCustomization(
      activeDeckId: deckId,
      promptLabel: effectivePrompt,
      promptAnswer: answer,
      chips: List<String>.from(_selectedChips),
      showInConnect: _showInConnect,
    );
    if (!mounted) return;
    setState(() => _isSaving = false);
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
    showStitchToast(context, 'Deck updated', icon: Icons.check_circle);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<UserProfileState>(profileProvider, (previous, next) {
      if (!_hasLocalEdits && previous != next) {
        _syncFromProfile(next);
      }
    });

    final profile = ref.watch(profileProvider);
    final presetsBundle = ref.watch(deckPresetsProvider);
    final presets = presetsBundle.presets;
    final serverPromptOptions = presetsBundle.promptOptions;
    final dropdownOptions = <String>[
      ...serverPromptOptions,
      if (_promptLabel.trim().isNotEmpty &&
          !serverPromptOptions.contains(_promptLabel))
        _promptLabel,
      _kCustomPromptOption,
    ];
    final showCustomPromptField = _useCustomPrompt;
    final String? selectedDropdownValue = showCustomPromptField
        ? _kCustomPromptOption
        : (_promptLabel.trim().isNotEmpty &&
                dropdownOptions.contains(_promptLabel)
            ? _promptLabel
            : null);
    final effectivePromptLabel = showCustomPromptField
        ? _customPromptController.text.trim()
        : (selectedDropdownValue ?? '');

    final vibePool = <String>[
      ...presetsBundle.vibePool,
      for (final chip in _selectedChips)
        if (!presetsBundle.vibePool.contains(chip)) chip,
    ];
    final colors = context.trashlyColors;
    final textTheme = Theme.of(context).textTheme;
    final subtle = ProfileStyleTokens.subtleSurface(context);
    final accent = ProfileStyleTokens.accentSolid(context);
    final accentFg = ProfileStyleTokens.accentText(context);
    final accentSoft = ProfileStyleTokens.accentSoftFill(context);

    final activePreset = _selectedDeckId.isEmpty
        ? const MatchDeckPreset.empty()
        : presets.firstWhere(
            (d) => d.id == _selectedDeckId,
            orElse: () => const MatchDeckPreset.empty(),
          );
    final liveAnswer = _answerController.text.trim().isEmpty
        ? 'Write your prompt answer...'
        : _answerController.text.trim();
    final displayHandle = profile.formattedHandle.isEmpty
        ? '@anonymous'
        : profile.formattedHandle;
    final identitySubtitle = profile.gender.trim().isEmpty
        ? 'Real name hidden'
        : '${profile.gender.trim()} · Real name hidden';

    return Scaffold(
      resizeToAvoidBottomInset: true,
      backgroundColor: colors.canvas,
      body: Column(
        children: <Widget>[
          ProfileHeader(
            title: profile.hasConfiguredDeck ? 'Edit My Deck' : 'Create My Deck',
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
                AppSpacing.xxl,
              ),
              child: SafeArea(
                top: false,
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 448),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        // LIVE PREVIEW
                        Row(
                          children: <Widget>[
                            const Expanded(
                              child: ProfileSectionLabel(label: 'Live Preview'),
                            ),
                            const SizedBox(width: AppSpacing.xs),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.xs,
                                vertical: AppSpacing.xxs,
                              ),
                              decoration: BoxDecoration(
                                color: accentSoft,
                                borderRadius: AppRadius.fullAll,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: <Widget>[
                                  Icon(
                                    _showInConnect
                                        ? Icons.visibility
                                        : Icons.visibility_off,
                                    size: 13,
                                    color: accentFg,
                                  ),
                                  const SizedBox(width: AppSpacing.xxs),
                                  Text(
                                    _showInConnect
                                        ? 'Shown in Match Deck'
                                        : 'Hidden from Match Deck',
                                    style: textTheme.labelSmall?.copyWith(
                                      color: accentFg,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Stack(
                          clipBehavior: Clip.none,
                          children: <Widget>[
                            Positioned(
                              left: 16,
                              right: 16,
                              bottom: 0,
                              child: Transform.rotate(
                                angle: 1.5 * math.pi / 180,
                                child: Container(
                                  height: 56,
                                  decoration: BoxDecoration(
                                    color: subtle,
                                    borderRadius: AppRadius.cardXlAll,
                                    border: Border.all(
                                      color: colors.border,
                                      width: 1,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: Container(
                                decoration: BoxDecoration(
                                  color: colors.cardSurface,
                                  borderRadius: AppRadius.cardXlAll,
                                  border: Border.all(
                                    color: colors.border,
                                    width: 1,
                                  ),
                                ),
                                padding: const EdgeInsets.all(AppSpacing.md),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: <Widget>[
                                    Row(
                                      children: <Widget>[
                                        Container(
                                          width: 44,
                                          height: 44,
                                          decoration: BoxDecoration(
                                            color: subtle,
                                            borderRadius: AppRadius.inputAll,
                                            border: Border.all(
                                              color: colors.border,
                                              width: 1,
                                            ),
                                          ),
                                          alignment: Alignment.center,
                                          child: Icon(
                                            _presetIcon(activePreset.id),
                                            size: 22,
                                            color: accentFg,
                                          ),
                                        ),
                                        const SizedBox(width: AppSpacing.sm),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: <Widget>[
                                              Text(
                                                displayHandle,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: textTheme.titleMedium
                                                    ?.copyWith(
                                                  color: colors.inkPrimary,
                                                ),
                                              ),
                                              Text(
                                                identitySubtitle,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: textTheme.labelSmall
                                                    ?.copyWith(
                                                  color: colors.inkMuted,
                                                  fontWeight: FontWeight.w500,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(width: AppSpacing.xs),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: AppSpacing.xs,
                                            vertical: AppSpacing.xxs,
                                          ),
                                          decoration: BoxDecoration(
                                            color: subtle,
                                            borderRadius: AppRadius.fullAll,
                                            border: Border.all(
                                              color: colors.border,
                                              width: 1,
                                            ),
                                          ),
                                          child: Text(
                                            activePreset.badgeLabel.isNotEmpty
                                                ? activePreset.badgeLabel
                                                : (profile.hasConfiguredDeck ||
                                                        _hasLocalEdits ||
                                                        _selectedDeckId
                                                            .isNotEmpty
                                                    ? 'Custom Deck'
                                                    : 'Draft'),
                                            style:
                                                textTheme.labelSmall?.copyWith(
                                              color: colors.inkPrimary,
                                              fontWeight: FontWeight.w500,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: AppSpacing.sm),
                                    Divider(
                                      height: 1,
                                      thickness: 1,
                                      color: colors.divider,
                                    ),
                                    const SizedBox(height: AppSpacing.md),
                                    Container(
                                      decoration: BoxDecoration(
                                        color: subtle,
                                        borderRadius: AppRadius.inputAll,
                                        border: Border.all(
                                          color: colors.border,
                                          width: 1,
                                        ),
                                      ),
                                      padding:
                                          const EdgeInsets.all(AppSpacing.md),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: <Widget>[
                                          Text(
                                            (effectivePromptLabel.isEmpty
                                                    ? 'CHOOSE A LEAD PROMPT'
                                                    : effectivePromptLabel)
                                                .toUpperCase(),
                                            style: textTheme.labelSmall
                                                ?.copyWith(
                                              color: effectivePromptLabel.isEmpty
                                                  ? colors.inkMuted
                                                  : accentFg,
                                              fontWeight: FontWeight.w600,
                                              letterSpacing: 0.6,
                                            ),
                                          ),
                                          const SizedBox(height: AppSpacing.xs),
                                          Text(
                                            liveAnswer,
                                            style:
                                                textTheme.bodyMedium?.copyWith(
                                              color: colors.inkPrimary,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(height: AppSpacing.md),
                                    Wrap(
                                      spacing: AppSpacing.xs,
                                      runSpacing: AppSpacing.xs,
                                      children: _selectedChips
                                          .map(
                                            (chip) => Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: AppSpacing.xs,
                                                vertical: AppSpacing.xxs,
                                              ),
                                              decoration: BoxDecoration(
                                                color: subtle,
                                                borderRadius: AppRadius.fullAll,
                                                border: Border.all(
                                                  color: colors.border,
                                                  width: 1,
                                                ),
                                              ),
                                              child: Text(
                                                chip,
                                                style: textTheme.labelSmall
                                                    ?.copyWith(
                                                  color: colors.inkPrimary,
                                                  fontWeight: FontWeight.w500,
                                                ),
                                              ),
                                            ),
                                          )
                                          .toList(growable: false),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.xl),
                        // Pick a deck preset
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.xxs,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                'Pick a deck preset',
                                style: textTheme.titleMedium?.copyWith(
                                  color: colors.inkPrimary,
                                ),
                              ),
                              const SizedBox(height: AppSpacing.xxs),
                              Text(
                                'Choose a curated vibe or customize your own prompts below.',
                                style: textTheme.bodySmall?.copyWith(
                                  color: colors.inkMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        if (presetsBundle.isLoading && presets.isEmpty)
                          const Padding(
                            padding: EdgeInsets.symmetric(
                              vertical: AppSpacing.md,
                            ),
                            child: Center(
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                          )
                        else if (presetsBundle.errorMessage != null &&
                            presets.isEmpty)
                          Container(
                            decoration: BoxDecoration(
                              color: colors.cardSurface,
                              borderRadius: AppRadius.inputAll,
                              border: Border.all(color: colors.border, width: 1),
                            ),
                            padding: const EdgeInsets.all(AppSpacing.md),
                            child: Row(
                              children: <Widget>[
                                Expanded(
                                  child: Text(
                                    'Could not load presets. You can still customize your own deck below.',
                                    style: textTheme.bodySmall?.copyWith(
                                      color: colors.inkMuted,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.sm),
                                TrashlyButton(
                                  label: 'Retry',
                                  variant: TrashlyButtonVariant.subtle,
                                  size: TrashlyButtonSize.compact,
                                  onPressed: () => unawaited(
                                    ref
                                        .read(deckPresetsProvider.notifier)
                                        .loadPresets(force: true),
                                  ),
                                ),
                              ],
                            ),
                          )
                        else
                          for (final preset in presets) ...<Widget>[
                            _DeckPresetCard(
                              preset: preset,
                              icon: _presetIcon(preset.id),
                              isSelected: preset.id == _selectedDeckId,
                              onTap: () => _selectPreset(preset),
                            ),
                            const SizedBox(height: AppSpacing.xs),
                          ],
                        const SizedBox(height: AppSpacing.md),
                        // Customize prompt & vibes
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
                                      'Customize prompt & vibes',
                                      style: textTheme.titleMedium?.copyWith(
                                        color: colors.inkPrimary,
                                      ),
                                    ),
                                  ),
                                  Text(
                                    'Updates live',
                                    style: textTheme.labelSmall?.copyWith(
                                      color: colors.inkMuted,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: AppSpacing.md),
                              Text(
                                'Lead prompt',
                                style: textTheme.labelMedium?.copyWith(
                                  color: colors.inkMuted,
                                ),
                              ),
                              const SizedBox(height: AppSpacing.xs),
                              DropdownButtonFormField<String>(
                                key: ValueKey<String>(
                                  'prompt_${selectedDropdownValue ?? 'none'}_${dropdownOptions.length}',
                                ),
                                initialValue: selectedDropdownValue,
                                hint: Text(
                                  'Select a lead prompt',
                                  style: textTheme.bodySmall?.copyWith(
                                    color: colors.inkMuted,
                                  ),
                                ),
                                isExpanded: true,
                                dropdownColor: colors.cardSurface,
                                style: textTheme.bodySmall?.copyWith(
                                  color: colors.inkPrimary,
                                ),
                                decoration: InputDecoration(
                                  filled: true,
                                  fillColor: subtle,
                                  contentPadding: const EdgeInsets.symmetric(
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
                                      color: accent,
                                      width: 1.5,
                                    ),
                                  ),
                                ),
                                items: dropdownOptions
                                    .map(
                                      (opt) => DropdownMenuItem<String>(
                                        value: opt,
                                        child: Text(
                                          opt == _kCustomPromptOption
                                              ? 'Write custom prompt...'
                                              : opt,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    )
                                    .toList(growable: false),
                                onChanged: (val) {
                                  if (val == null) return;
                                  setState(() {
                                    _hasLocalEdits = true;
                                    if (val == _kCustomPromptOption) {
                                      _useCustomPrompt = true;
                                    } else {
                                      _useCustomPrompt = false;
                                      _promptLabel = val;
                                      _customPromptController.text = val;
                                    }
                                  });
                                },
                              ),
                              if (showCustomPromptField) ...<Widget>[
                                const SizedBox(height: AppSpacing.sm),
                                TextField(
                                  controller: _customPromptController,
                                  maxLength: 64,
                                  onChanged: (_) => setState(() {
                                    _hasLocalEdits = true;
                                  }),
                                  style: textTheme.bodySmall?.copyWith(
                                    color: colors.inkPrimary,
                                  ),
                                  decoration: InputDecoration(
                                    hintText: 'e.g., My ideal midnight snack is...',
                                    filled: true,
                                    fillColor: subtle,
                                    counterText: '',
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
                                        color: accent,
                                        width: 1.5,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                              const SizedBox(height: AppSpacing.md),
                              Text(
                                'Your answer',
                                style: textTheme.labelMedium?.copyWith(
                                  color: colors.inkMuted,
                                ),
                              ),
                              const SizedBox(height: AppSpacing.xs),
                              TextField(
                                controller: _answerController,
                                maxLines: 2,
                                maxLength: 110,
                                onChanged: (_) => setState(() {
                                  _hasLocalEdits = true;
                                }),
                                style: textTheme.bodySmall?.copyWith(
                                  color: colors.inkPrimary,
                                ),
                                decoration: InputDecoration(
                                  hintText: 'Share something fun about yourself...',
                                  filled: true,
                                  fillColor: subtle,
                                  counterText: '',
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
                                      color: accent,
                                      width: 1.5,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: AppSpacing.md),
                              Text(
                                'Vibe chips (pick 1 to 4)',
                                style: textTheme.labelMedium?.copyWith(
                                  color: colors.inkMuted,
                                ),
                              ),
                              const SizedBox(height: AppSpacing.xs),
                              if (vibePool.isNotEmpty)
                                Wrap(
                                  spacing: AppSpacing.xs,
                                  runSpacing: 0,
                                  children: vibePool
                                      .map(
                                        (chip) => ProfileSelectableChip(
                                          label: chip,
                                          isSelected:
                                              _selectedChips.contains(chip),
                                          onTap: () => _toggleChip(chip),
                                        ),
                                      )
                                      .toList(growable: false),
                                ),
                              const SizedBox(height: AppSpacing.xs),
                              Row(
                                children: <Widget>[
                                  Expanded(
                                    child: TextField(
                                      controller: _customVibeController,
                                      maxLength: 24,
                                      textInputAction: TextInputAction.done,
                                      onSubmitted: (_) => _addCustomVibe(),
                                      style: textTheme.bodySmall?.copyWith(
                                        color: colors.inkPrimary,
                                      ),
                                      decoration: InputDecoration(
                                        hintText: 'Add a custom vibe chip...',
                                        isDense: true,
                                        filled: true,
                                        fillColor: subtle,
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
                                            color: accent,
                                            width: 1.5,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: AppSpacing.xs),
                                  TrashlyButton(
                                    label: 'Add',
                                    variant: TrashlyButtonVariant.subtle,
                                    size: TrashlyButtonSize.compact,
                                    onPressed: _addCustomVibe,
                                  ),
                                ],
                              ),
                              const SizedBox(height: AppSpacing.sm),
                              Divider(
                                height: 1,
                                thickness: 1,
                                color: colors.divider,
                              ),
                              ProfileSwitchRow(
                                title: 'Show deck in Campus Connect',
                                value: _showInConnect,
                                padding: const EdgeInsets.only(
                                  top: AppSpacing.xs,
                                ),
                                onChanged: (val) => setState(() {
                                  _hasLocalEdits = true;
                                  _showInConnect = val;
                                }),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        ProfileCtaButton(
                          label: _isSaving ? 'Saving...' : 'Save & Apply Deck',
                          icon: _isSaving ? null : Icons.check,
                          onPressed: _isSaving
                              ? null
                              : () => unawaited(
                                    _saveAndApply(effectivePromptLabel),
                                  ),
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

class _DeckPresetCard extends StatelessWidget {
  const _DeckPresetCard({
    required this.preset,
    required this.icon,
    required this.isSelected,
    required this.onTap,
  });

  final MatchDeckPreset preset;
  final IconData icon;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final textTheme = Theme.of(context).textTheme;
    final accent = ProfileStyleTokens.accentSolid(context);
    final accentFg = ProfileStyleTokens.accentText(context);
    final subtle = ProfileStyleTokens.subtleSurface(context);

    return Semantics(
      button: true,
      selected: isSelected,
      label: preset.title,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
        decoration: BoxDecoration(
          color: colors.cardSurface,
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
            constraints: const BoxConstraints(minHeight: 68),
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Row(
                children: <Widget>[
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: subtle,
                      borderRadius: AppRadius.mdAll,
                    ),
                    alignment: Alignment.center,
                    child: Icon(icon, size: 22, color: colors.inkPrimary),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Text(
                          preset.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.bodyMedium?.copyWith(
                            color: colors.inkPrimary,
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          preset.promptAnswer,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.labelMedium?.copyWith(
                            color: colors.inkMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  AnimatedScale(
                    scale: isSelected ? 1.0 : 0.7,
                    duration: const Duration(milliseconds: 180),
                    curve: Curves.easeOutBack,
                    child: AnimatedOpacity(
                      opacity: isSelected ? 1.0 : 0.0,
                      duration: const Duration(milliseconds: 160),
                      child: Icon(
                        Icons.check_circle,
                        size: 22,
                        color: accentFg,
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
