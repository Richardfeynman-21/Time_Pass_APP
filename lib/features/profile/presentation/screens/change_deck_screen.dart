import 'dart:async' show unawaited;
import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/router/app_routes.dart';
import '../../../../core/session/session_provider.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/gender_required_notice.dart';
import '../../../../core/widgets/stitch_toast.dart';
import '../../domain/models/profile_models.dart';
import '../providers/profile_provider.dart';
import '../widgets/profile_header.dart';
import '../widgets/profile_shared_widgets.dart';

const String _kCustomPromptOption = '__custom_prompt__';
const int _kMaxAnswerChars = 110;

/// Change / Edit Deck screen (`/profile/change-deck`) styled with Stitch
/// Liquid Glass Light & Dark surfaces while preserving the shared header.
class ChangeDeckScreen extends ConsumerStatefulWidget {
  const ChangeDeckScreen({super.key});

  @override
  ConsumerState<ChangeDeckScreen> createState() => _ChangeDeckScreenState();
}

class _ChangeDeckScreenState extends ConsumerState<ChangeDeckScreen> {
  int _activeSlot = 0;
  late String _selectedDeckId;
  late String _promptLabel;
  late String _secondPromptLabel;
  late final TextEditingController _answerController;
  late final TextEditingController _customPromptController;
  late final TextEditingController _secondAnswerController;
  late final TextEditingController _secondCustomPromptController;
  late final TextEditingController _customVibeController;
  final FocusNode _answerFocusNode = FocusNode();
  late List<String> _selectedChips;
  late bool _showInConnect;
  bool _useCustomPrompt = false;
  bool _useSecondCustomPrompt = false;
  bool _hasLocalEdits = false;
  bool _isSaving = false;
  bool _answerFocused = false;

  @override
  void initState() {
    super.initState();
    final state = ref.read(profileProvider);
    _selectedDeckId = state.activeDeckId;
    _promptLabel = state.leadPromptLabel;
    _secondPromptLabel = state.secondPromptLabel;
    _answerController = TextEditingController(text: state.leadPromptAnswer);
    _customPromptController =
        TextEditingController(text: state.leadPromptLabel);
    _secondAnswerController =
        TextEditingController(text: state.secondPromptAnswer);
    _secondCustomPromptController =
        TextEditingController(text: state.secondPromptLabel);
    _customVibeController = TextEditingController();
    _selectedChips = List<String>.from(state.vibeChips);
    _showInConnect = state.isDeckLive;
    _answerFocusNode.addListener(_onAnswerFocusChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(ref.read(deckPresetsProvider.notifier).loadPresets());
    });
  }

  void _onAnswerFocusChanged() {
    if (mounted && _answerFocused != _answerFocusNode.hasFocus) {
      setState(() => _answerFocused = _answerFocusNode.hasFocus);
    }
  }

  @override
  void dispose() {
    _answerFocusNode
      ..removeListener(_onAnswerFocusChanged)
      ..dispose();
    _answerController.dispose();
    _customPromptController.dispose();
    _secondAnswerController.dispose();
    _secondCustomPromptController.dispose();
    _customVibeController.dispose();
    super.dispose();
  }

  void _syncFromProfile(UserProfileState next) {
    setState(() {
      _selectedDeckId = next.activeDeckId;
      _promptLabel = next.leadPromptLabel;
      _secondPromptLabel = next.secondPromptLabel;
      _answerController.text = next.leadPromptAnswer;
      _customPromptController.text = next.leadPromptLabel;
      _secondAnswerController.text = next.secondPromptAnswer;
      _secondCustomPromptController.text = next.secondPromptLabel;
      _selectedChips = List<String>.from(next.vibeChips);
      _showInConnect = next.isDeckLive;
    });
  }

  void _switchSlot(int slot, {bool focusAnswer = false}) {
    unawaited(HapticFeedback.selectionClick());
    setState(() => _activeSlot = slot);
    if (focusAnswer) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _answerFocusNode.requestFocus();
        }
      });
    }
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

  Future<void> _saveAndApply(
    String effectivePrompt,
    String effectiveSecondPrompt,
  ) async {
    if (_isSaving) return;
    final wasConfigured = ref.read(profileProvider).hasConfiguredDeck;
    setState(() => _isSaving = true);
    final notifier = ref.read(profileProvider.notifier);
    final answer = _answerController.text.trim();
    final secondAnswer = _secondAnswerController.text.trim();
    final deckId = _selectedDeckId.trim().isEmpty ? 'custom' : _selectedDeckId;
    final error = await notifier.saveDeckCustomization(
      activeDeckId: deckId,
      promptLabel: effectivePrompt,
      promptAnswer: answer,
      secondPromptLabel: effectiveSecondPrompt,
      secondPromptAnswer: secondAnswer,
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
    if (!wasConfigured && Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<UserProfileState>(profileProvider, (previous, next) {
      if (!_hasLocalEdits && previous != next) {
        _syncFromProfile(next);
      }
    });

    final profile = ref.watch(profileProvider);
    final isGenderMissing = ref.watch(
      sessionProvider.select((s) => s.isGenderMissing),
    );
    if (isGenderMissing) {
      final isDark = Theme.of(context).brightness == Brightness.dark;
      final canvasBg =
          isDark ? const Color(0xFF07080D) : const Color(0xFFF4F5F9);
      return Scaffold(
        resizeToAvoidBottomInset: true,
        backgroundColor: canvasBg,
        body: Column(
          children: <Widget>[
            const ProfileHeader(
              title: 'Match Deck',
              backLabel: 'Profile',
              fallbackRoute: AppRoutes.profile,
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 448),
                    child: GenderRequiredGateView(
                      featureTitle: 'Match Deck',
                      actionLabel: 'Back to Profile',
                      onAction: () => Navigator.of(context).maybePop(),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }
    final presetsBundle = ref.watch(deckPresetsProvider);
    final serverPromptOptions = presetsBundle.promptOptions;
    final firstDropdownOptions = <String>[
      ...serverPromptOptions,
      if (_promptLabel.trim().isNotEmpty &&
          !serverPromptOptions.contains(_promptLabel))
        _promptLabel,
      _kCustomPromptOption,
    ];
    final secondDropdownOptions = <String>[
      ...serverPromptOptions,
      if (_secondPromptLabel.trim().isNotEmpty &&
          !serverPromptOptions.contains(_secondPromptLabel))
        _secondPromptLabel,
      _kCustomPromptOption,
    ];

    final String? firstSelectedDropdownValue = _useCustomPrompt
        ? _kCustomPromptOption
        : (_promptLabel.trim().isNotEmpty &&
                firstDropdownOptions.contains(_promptLabel)
            ? _promptLabel
            : null);
    final String? secondSelectedDropdownValue = _useSecondCustomPrompt
        ? _kCustomPromptOption
        : (_secondPromptLabel.trim().isNotEmpty &&
                secondDropdownOptions.contains(_secondPromptLabel)
            ? _secondPromptLabel
            : null);

    final effectivePromptLabel = _useCustomPrompt
        ? _customPromptController.text.trim()
        : (firstSelectedDropdownValue ?? '');
    final effectiveSecondPromptLabel = _useSecondCustomPrompt
        ? _secondCustomPromptController.text.trim()
        : (secondSelectedDropdownValue ?? '');

    final isFirstSlot = _activeSlot == 0;
    final activeDropdownOptions =
        isFirstSlot ? firstDropdownOptions : secondDropdownOptions;
    final activeDropdownValue =
        isFirstSlot ? firstSelectedDropdownValue : secondSelectedDropdownValue;
    final showActiveCustomPrompt =
        isFirstSlot ? _useCustomPrompt : _useSecondCustomPrompt;
    final activeCustomPromptController =
        isFirstSlot ? _customPromptController : _secondCustomPromptController;
    final activeAnswerController =
        isFirstSlot ? _answerController : _secondAnswerController;

    final vibePool = <String>[
      ...presetsBundle.vibePool,
      for (final chip in _selectedChips)
        if (!presetsBundle.vibePool.contains(chip)) chip,
    ];

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textTheme = Theme.of(context).textTheme;
    final canvasBg = isDark ? const Color(0xFF07080D) : const Color(0xFFF4F5F9);
    final inkPrimary =
        isDark ? const Color(0xFFF5F7FA) : const Color(0xFF0E1117);
    final inkSecondary =
        isDark ? const Color(0xFFB8C0D2) : const Color(0xFF4A5366);
    final inkMuted =
        isDark ? const Color(0xFF8C96AA) : const Color(0xFF5B6478);
    final crimsonAccent =
        isDark ? const Color(0xFFFF6B74) : const Color(0xFFC81E29);
    final amberAccent =
        isDark ? const Color(0xFFFBBF24) : const Color(0xFFB45309);
    const crimsonSolid = Color(0xFFE5232F);
    const amberSolid = Color(0xFFF59E0B);

    final liveAnswer = _answerController.text.trim().isEmpty
        ? 'Write your prompt answer...'
        : _answerController.text.trim();
    final liveSecondAnswer = _secondAnswerController.text.trim().isEmpty
        ? 'Write your second answer...'
        : _secondAnswerController.text.trim();
    final displayHandle = profile.formattedHandle.isEmpty
        ? '@anonymous'
        : profile.formattedHandle;
    final identitySubtitle = profile.gender.trim().isEmpty
        ? 'Real name hidden'
        : '${profile.gender.trim()} · Real name hidden';
    final badgeLabel = profile.hasConfiguredDeck ||
            _hasLocalEdits ||
            _selectedDeckId.isNotEmpty
        ? 'Custom Deck'
        : 'Draft';
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final answerRemaining =
        math.max(0, _kMaxAnswerChars - activeAnswerController.text.length);
    final answerProgress =
        (activeAnswerController.text.length / _kMaxAnswerChars).clamp(0.0, 1.0);

    return Scaffold(
      resizeToAvoidBottomInset: true,
      backgroundColor: canvasBg,
      body: Column(
        children: <Widget>[
          ProfileHeader(
            title: profile.hasConfiguredDeck ? 'Edit My Deck' : 'Create My Deck',
            backLabel: 'Profile',
            fallbackRoute: AppRoutes.profile,
          ),
          Expanded(
            child: Stack(
              children: <Widget>[
                Positioned.fill(
                  child: _AmbientDeckOrbs(isDark: isDark),
                ),
                Column(
                  children: <Widget>[
                    Expanded(
                      child: SingleChildScrollView(
                        keyboardDismissBehavior:
                            ScrollViewKeyboardDismissBehavior.onDrag,
                        padding: const EdgeInsets.fromLTRB(
                          AppSpacing.md,
                          AppSpacing.sm,
                          AppSpacing.md,
                          AppSpacing.lg,
                        ),
                        child: Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 448),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: <Widget>[
                                // Live Preview Pill + Match Deck visibility badge
                                Wrap(
                                  alignment: WrapAlignment.spaceBetween,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  spacing: AppSpacing.xs,
                                  runSpacing: AppSpacing.xs,
                                  children: <Widget>[
                                    _LiquidGlassStatusPill(
                                      isDark: isDark,
                                      dotColor: crimsonSolid,
                                      label: 'Live preview',
                                    ),
                                    _LiquidGlassStatusPill(
                                      isDark: isDark,
                                      icon: _showInConnect
                                          ? Icons.visibility
                                          : Icons.visibility_off,
                                      iconColor: _showInConnect
                                          ? crimsonAccent
                                          : inkMuted,
                                      label: _showInConnect
                                          ? 'Shown in Match Deck'
                                          : 'Hidden from Match Deck',
                                      labelColor: _showInConnect
                                          ? crimsonAccent
                                          : inkSecondary,
                                    ),
                                  ],
                                ),
                                const SizedBox(height: AppSpacing.sm),

                                // HERO: Floating 3D Liquid Glass Live Match Card
                                _HeroDeckPreviewCard(
                                  isDark: isDark,
                                  reduceMotion: reduceMotion,
                                  isFocused: _answerFocused,
                                  activeSlot: _activeSlot,
                                  isVisible: _showInConnect,
                                  emoji: profile.avatarEmoji,
                                  presetIcon: _presetIcon(_selectedDeckId),
                                  handle: displayHandle,
                                  identitySubtitle: identitySubtitle,
                                  badgeLabel: badgeLabel,
                                  promptLabel: effectivePromptLabel.isEmpty
                                      ? 'CHOOSE A LEAD PROMPT'
                                      : effectivePromptLabel.toUpperCase(),
                                  hasPromptLabel:
                                      effectivePromptLabel.isNotEmpty,
                                  answer: liveAnswer,
                                  secondPromptLabel:
                                      effectiveSecondPromptLabel.isEmpty
                                          ? 'SECOND QUESTION'
                                          : effectiveSecondPromptLabel
                                              .toUpperCase(),
                                  hasSecondPromptLabel:
                                      effectiveSecondPromptLabel.isNotEmpty,
                                  secondAnswer: liveSecondAnswer,
                                  hasSecondAnswer: _secondAnswerController.text
                                      .trim()
                                      .isNotEmpty,
                                  chips: _selectedChips,
                                  onTapFirstPrompt: () =>
                                      _switchSlot(0, focusAnswer: true),
                                  onTapSecondPrompt: () =>
                                      _switchSlot(1, focusAnswer: true),
                                ),
                                const SizedBox(height: AppSpacing.lg),

                                // Card Questions Switcher + Prompt Selector
                                _SectionHeaderRow(
                                  title: 'Card questions',
                                  subtitle: 'Instant sync',
                                  titleColor: inkSecondary,
                                  subtitleColor: inkMuted,
                                ),
                                const SizedBox(height: AppSpacing.xs),
                                _QuestionSlotSwitcher(
                                  activeSlot: _activeSlot,
                                  isDark: isDark,
                                  onSelectSlot: _switchSlot,
                                ),
                                const SizedBox(height: AppSpacing.xs),
                                _LiquidGlassBox(
                                  isDark: isDark,
                                  borderRadius: 22,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: AppSpacing.md,
                                    vertical: AppSpacing.xxs,
                                  ),
                                  child: DropdownButtonFormField<String>(
                                    key: ValueKey<int>(_activeSlot),
                                    initialValue: activeDropdownValue,
                                    hint: Text(
                                      isFirstSlot
                                          ? 'Select a lead prompt'
                                          : 'Select second prompt',
                                      style: textTheme.bodySmall?.copyWith(
                                        color: inkMuted,
                                      ),
                                    ),
                                    isExpanded: true,
                                    dropdownColor: isDark
                                        ? const Color(0xFF141724)
                                        : Colors.white,
                                    style: textTheme.bodySmall?.copyWith(
                                      color: inkPrimary,
                                      fontWeight: FontWeight.w600,
                                    ),
                                    decoration: const InputDecoration(
                                      border: InputBorder.none,
                                      enabledBorder: InputBorder.none,
                                      focusedBorder: InputBorder.none,
                                      filled: false,
                                      contentPadding: EdgeInsets.symmetric(
                                        vertical: 10,
                                      ),
                                    ),
                                    items: activeDropdownOptions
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
                                        if (isFirstSlot) {
                                          if (val == _kCustomPromptOption) {
                                            _useCustomPrompt = true;
                                          } else {
                                            _useCustomPrompt = false;
                                            _promptLabel = val;
                                            _customPromptController.text = val;
                                          }
                                        } else {
                                          if (val == _kCustomPromptOption) {
                                            _useSecondCustomPrompt = true;
                                          } else {
                                            _useSecondCustomPrompt = false;
                                            _secondPromptLabel = val;
                                            _secondCustomPromptController.text =
                                                val;
                                          }
                                        }
                                      });
                                    },
                                  ),
                                ),
                                if (showActiveCustomPrompt) ...<Widget>[
                                  const SizedBox(height: AppSpacing.xs),
                                  _LiquidGlassBox(
                                    isDark: isDark,
                                    borderRadius: 22,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: AppSpacing.md,
                                      vertical: 6,
                                    ),
                                    child: Row(
                                      children: <Widget>[
                                        Icon(
                                          Icons.edit_note,
                                          size: 20,
                                          color: isFirstSlot
                                              ? crimsonAccent
                                              : amberAccent,
                                        ),
                                        const SizedBox(width: AppSpacing.xs),
                                        Expanded(
                                          child: TextField(
                                            controller:
                                                activeCustomPromptController,
                                            maxLength: 64,
                                            onChanged: (_) => setState(() {
                                              _hasLocalEdits = true;
                                            }),
                                            style:
                                                textTheme.bodySmall?.copyWith(
                                              color: inkPrimary,
                                              fontWeight: FontWeight.w600,
                                            ),
                                            decoration: InputDecoration(
                                              hintText: isFirstSlot
                                                  ? 'e.g., My ideal midnight snack is...'
                                                  : 'e.g., Favorite campus hangout...',
                                              hintStyle:
                                                  textTheme.bodySmall?.copyWith(
                                                color: inkMuted,
                                              ),
                                              border: InputBorder.none,
                                              enabledBorder: InputBorder.none,
                                              focusedBorder: InputBorder.none,
                                              filled: false,
                                              counterText: '',
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                                const SizedBox(height: AppSpacing.md),

                                // Your Answer + Animated Character Ring
                                _SectionHeaderRow(
                                  title: 'Your answer',
                                  subtitle: isFirstSlot
                                      ? 'First question'
                                      : 'Second question',
                                  titleColor: inkSecondary,
                                  subtitleColor: isFirstSlot
                                      ? crimsonAccent
                                      : amberAccent,
                                ),
                                const SizedBox(height: AppSpacing.xs),
                                _LiquidGlassBox(
                                  isDark: isDark,
                                  borderRadius: 22,
                                  padding: const EdgeInsets.fromLTRB(
                                    AppSpacing.md,
                                    AppSpacing.xs,
                                    AppSpacing.sm,
                                    AppSpacing.xs,
                                  ),
                                  child: Row(
                                    children: <Widget>[
                                      Expanded(
                                        child: TextField(
                                          controller: activeAnswerController,
                                          focusNode: _answerFocusNode,
                                          maxLines: 2,
                                          minLines: 1,
                                          maxLength: _kMaxAnswerChars,
                                          onChanged: (_) => setState(() {
                                            _hasLocalEdits = true;
                                          }),
                                          style:
                                              textTheme.bodyMedium?.copyWith(
                                            color: inkPrimary,
                                            fontWeight: FontWeight.w500,
                                          ),
                                          decoration: InputDecoration(
                                            hintText: isFirstSlot
                                                ? 'Share something fun about yourself...'
                                                : 'Write your answer for question 2...',
                                            hintStyle:
                                                textTheme.bodySmall?.copyWith(
                                              color: inkMuted,
                                            ),
                                            border: InputBorder.none,
                                            enabledBorder: InputBorder.none,
                                            focusedBorder: InputBorder.none,
                                            filled: false,
                                            counterText: '',
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: AppSpacing.xs),
                                      _CharProgressRing(
                                        progress: answerProgress,
                                        remaining: answerRemaining,
                                        accentColor: isFirstSlot
                                            ? crimsonSolid
                                            : amberSolid,
                                        isDark: isDark,
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: AppSpacing.md),

                                // 4. Vibes & Interests (Custom + Quick Picks)
                                _SectionHeaderRow(
                                  title: 'Vibes & interests',
                                  subtitle:
                                      '${_selectedChips.length} / 4 selected',
                                  titleColor: inkSecondary,
                                  subtitleColor: inkMuted,
                                ),
                                const SizedBox(height: AppSpacing.xs),
                                _LiquidGlassBox(
                                  isDark: isDark,
                                  borderRadius: 22,
                                  padding: const EdgeInsets.fromLTRB(
                                    AppSpacing.md,
                                    6,
                                    AppSpacing.xs,
                                    6,
                                  ),
                                  child: Row(
                                    children: <Widget>[
                                      Icon(
                                        Icons.add_reaction_outlined,
                                        size: 19,
                                        color: crimsonAccent,
                                      ),
                                      const SizedBox(width: AppSpacing.xs),
                                      Expanded(
                                        child: TextField(
                                          controller: _customVibeController,
                                          maxLength: 24,
                                          textInputAction: TextInputAction.done,
                                          onSubmitted: (_) => _addCustomVibe(),
                                          style: textTheme.bodySmall?.copyWith(
                                            color: inkPrimary,
                                            fontWeight: FontWeight.w500,
                                          ),
                                          decoration: InputDecoration(
                                            hintText:
                                                'Add a custom vibe chip...',
                                            hintStyle:
                                                textTheme.bodySmall?.copyWith(
                                              color: inkMuted,
                                            ),
                                            isDense: true,
                                            border: InputBorder.none,
                                            enabledBorder: InputBorder.none,
                                            focusedBorder: InputBorder.none,
                                            filled: false,
                                            counterText: '',
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: AppSpacing.xs),
                                      _LiquidGradientButton(
                                        label: 'Add',
                                        compact: true,
                                        isDark: isDark,
                                        onPressed: _addCustomVibe,
                                      ),
                                    ],
                                  ),
                                ),
                                if (vibePool.isNotEmpty) ...<Widget>[
                                  const SizedBox(height: AppSpacing.xs),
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
                                ],
                                const SizedBox(height: AppSpacing.md),

                                // 5. Show Deck Toggle Row
                                _LiquidGlassBox(
                                  isDark: isDark,
                                  borderRadius: 22,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: AppSpacing.md,
                                    vertical: 10,
                                  ),
                                  child: Row(
                                    children: <Widget>[
                                      Icon(
                                        Icons.visibility_outlined,
                                        size: 20,
                                        color: crimsonAccent,
                                      ),
                                      const SizedBox(width: AppSpacing.sm),
                                      Expanded(
                                        child: GestureDetector(
                                          behavior: HitTestBehavior.opaque,
                                          onTap: () => setState(() {
                                            _hasLocalEdits = true;
                                            _showInConnect = !_showInConnect;
                                          }),
                                          child: Text(
                                            'Show deck in Campus Connect',
                                            style:
                                                textTheme.bodyMedium?.copyWith(
                                              color: inkPrimary,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                      ),
                                      Switch.adaptive(
                                        value: _showInConnect,
                                        activeThumbColor: Colors.white,
                                        activeTrackColor: crimsonSolid,
                                        inactiveThumbColor: Colors.white,
                                        inactiveTrackColor: isDark
                                            ? Colors.white.withValues(
                                                alpha: 0.20,
                                              )
                                            : Colors.black.withValues(
                                                alpha: 0.18,
                                              ),
                                        onChanged: (val) => setState(() {
                                          _hasLocalEdits = true;
                                          _showInConnect = val;
                                        }),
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

                    // Sticky Primary CTA Bar
                    Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.bottomCenter,
                          end: Alignment.topCenter,
                          colors: <Color>[
                            canvasBg,
                            canvasBg.withValues(alpha: 0.88),
                            canvasBg.withValues(alpha: 0.0),
                          ],
                        ),
                      ),
                      child: SafeArea(
                        top: false,
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(
                            AppSpacing.md,
                            AppSpacing.sm,
                            AppSpacing.md,
                            AppSpacing.md,
                          ),
                          child: Center(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 448),
                              child: _LiquidGradientButton(
                                label: _isSaving
                                    ? 'Saving...'
                                    : 'Save & Apply Deck',
                                icon: _isSaving
                                    ? null
                                    : Icons.check_circle_outline,
                                isDark: isDark,
                                onPressed: _isSaving
                                    ? null
                                    : () => unawaited(
                                          _saveAndApply(
                                            effectivePromptLabel,
                                            effectiveSecondPromptLabel,
                                          ),
                                        ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AmbientDeckOrbs extends StatelessWidget {
  const _AmbientDeckOrbs({required this.isDark});

  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          Positioned(
            top: -80,
            left: 0,
            right: 0,
            child: Center(
              child: Container(
                width: 340,
                height: 340,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: <Color>[
                      const Color(0xFFE5232F)
                          .withValues(alpha: isDark ? 0.22 : 0.12),
                      const Color(0xFFE5232F).withValues(alpha: 0.0),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            top: 220,
            right: -90,
            child: Container(
              width: 260,
              height: 260,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: <Color>[
                    const Color(0xFF4F5FD9)
                        .withValues(alpha: isDark ? 0.24 : 0.10),
                    const Color(0xFF4F5FD9).withValues(alpha: 0.0),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            bottom: 80,
            left: -90,
            child: Container(
              width: 240,
              height: 240,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: <Color>[
                    const Color(0xFFF59E0B)
                        .withValues(alpha: isDark ? 0.14 : 0.10),
                    const Color(0xFFF59E0B).withValues(alpha: 0.0),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HeroDeckPreviewCard extends StatelessWidget {
  const _HeroDeckPreviewCard({
    required this.isDark,
    required this.reduceMotion,
    required this.isFocused,
    required this.activeSlot,
    required this.isVisible,
    required this.emoji,
    required this.presetIcon,
    required this.handle,
    required this.identitySubtitle,
    required this.badgeLabel,
    required this.promptLabel,
    required this.hasPromptLabel,
    required this.answer,
    required this.secondPromptLabel,
    required this.hasSecondPromptLabel,
    required this.secondAnswer,
    required this.hasSecondAnswer,
    required this.chips,
    required this.onTapFirstPrompt,
    required this.onTapSecondPrompt,
  });

  final bool isDark;
  final bool reduceMotion;
  final bool isFocused;
  final int activeSlot;
  final bool isVisible;
  final String emoji;
  final IconData presetIcon;
  final String handle;
  final String identitySubtitle;
  final String badgeLabel;
  final String promptLabel;
  final bool hasPromptLabel;
  final String answer;
  final String secondPromptLabel;
  final bool hasSecondPromptLabel;
  final String secondAnswer;
  final bool hasSecondAnswer;
  final List<String> chips;
  final VoidCallback onTapFirstPrompt;
  final VoidCallback onTapSecondPrompt;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final inkPrimary =
        isDark ? const Color(0xFFF5F7FA) : const Color(0xFF0E1117);
    final inkMuted =
        isDark ? const Color(0xFF9CA6BA) : const Color(0xFF5B6478);
    final crimsonAccent =
        isDark ? const Color(0xFFFF6B74) : const Color(0xFFC81E29);
    final amberAccent =
        isDark ? const Color(0xFFFBBF24) : const Color(0xFFB45309);
    final activeAccentColor = activeSlot == 1
        ? const Color(0xFFF59E0B)
        : const Color(0xFFE5232F);

    final tiltMatrix = Matrix4.identity()
      ..setEntry(3, 2, 0.001)
      ..rotateX(reduceMotion || isFocused ? 0.0 : 0.038)
      ..rotateY(reduceMotion || isFocused ? 0.0 : -0.022);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        AnimatedContainer(
          duration:
              reduceMotion ? Duration.zero : const Duration(milliseconds: 280),
          curve: Curves.easeOutCubic,
          transform: tiltMatrix,
          transformAlignment: Alignment.center,
          child: AnimatedOpacity(
            duration: reduceMotion
                ? Duration.zero
                : const Duration(milliseconds: 200),
            opacity: isVisible ? 1.0 : 0.52,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(30),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: isDark
                          ? <Color>[
                              Colors.white.withValues(alpha: 0.11),
                              Colors.white.withValues(alpha: 0.035),
                              const Color(0xFFE5232F).withValues(alpha: 0.06),
                            ]
                          : <Color>[
                              Colors.white.withValues(alpha: 0.94),
                              Colors.white.withValues(alpha: 0.80),
                            ],
                    ),
                    borderRadius: BorderRadius.circular(30),
                    border: Border.all(
                      color: isDark
                          ? activeAccentColor.withValues(alpha: 0.42)
                          : activeAccentColor.withValues(alpha: 0.30),
                      width: 1,
                    ),
                    boxShadow: isDark
                        ? null
                        : <BoxShadow>[
                            BoxShadow(
                              color: activeAccentColor.withValues(alpha: 0.13),
                              blurRadius: 32,
                              offset: const Offset(0, 14),
                            ),
                          ],
                  ),
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      // Identity Row + Preset Badge
                      LayoutBuilder(
                        builder: (context, constraints) {
                          final maxBadgeWidth =
                              math.max(0.0, (constraints.maxWidth - 72) * 0.45);
                          return Row(
                            children: <Widget>[
                              SizedBox(
                                width: 46,
                                height: 46,
                                child: Stack(
                                  children: <Widget>[
                                    Container(
                                      width: 44,
                                      height: 44,
                                      decoration: BoxDecoration(
                                        color: isDark
                                            ? Colors.white
                                                .withValues(alpha: 0.10)
                                            : const Color(0xFFFEE2E2),
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: isDark
                                              ? Colors.white
                                                  .withValues(alpha: 0.24)
                                              : Colors.black
                                                  .withValues(alpha: 0.10),
                                          width: 1,
                                        ),
                                      ),
                                      alignment: Alignment.center,
                                      child: emoji.trim().isNotEmpty
                                          ? Text(
                                              emoji,
                                              style:
                                                  const TextStyle(fontSize: 20),
                                            )
                                          : Icon(
                                              presetIcon,
                                              size: 20,
                                              color: crimsonAccent,
                                            ),
                                    ),
                                    Positioned(
                                      right: 0,
                                      bottom: 0,
                                      child: Container(
                                        width: 12,
                                        height: 12,
                                        decoration: BoxDecoration(
                                          color: const Color(0xFF22C55E),
                                          shape: BoxShape.circle,
                                          border: Border.all(
                                            color: isDark
                                                ? const Color(0xFF12141E)
                                                : Colors.white,
                                            width: 2,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: AppSpacing.sm),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Text(
                                      handle,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: textTheme.titleSmall?.copyWith(
                                        color: inkPrimary,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Row(
                                      children: <Widget>[
                                        Icon(
                                          Icons.verified_user,
                                          size: 13,
                                          color: crimsonAccent,
                                        ),
                                        const SizedBox(width: 4),
                                        Flexible(
                                          child: Text(
                                            identitySubtitle,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style:
                                                textTheme.labelSmall?.copyWith(
                                              color: inkMuted,
                                              fontWeight: FontWeight.w500,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: AppSpacing.xs),
                              ConstrainedBox(
                                constraints:
                                    BoxConstraints(maxWidth: maxBadgeWidth),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: AppSpacing.xs,
                                    vertical: AppSpacing.xxs,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isDark
                                        ? Colors.white.withValues(alpha: 0.08)
                                        : Colors.black.withValues(alpha: 0.05),
                                    borderRadius: AppRadius.fullAll,
                                    border: Border.all(
                                      color: isDark
                                          ? Colors.white.withValues(alpha: 0.16)
                                          : Colors.black
                                              .withValues(alpha: 0.08),
                                      width: 1,
                                    ),
                                  ),
                                  child: Text(
                                    badgeLabel,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    textAlign: TextAlign.center,
                                    style: textTheme.labelSmall?.copyWith(
                                      color: inkPrimary,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      _HairlineGradientDivider(isDark: isDark),
                      const SizedBox(height: AppSpacing.sm),

                      // Prompt Block 1
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: onTapFirstPrompt,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Row(
                              children: <Widget>[
                                Icon(
                                  presetIcon,
                                  size: 14,
                                  color: hasPromptLabel
                                      ? crimsonAccent
                                      : inkMuted,
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    promptLabel,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: textTheme.labelSmall?.copyWith(
                                      color: hasPromptLabel
                                          ? crimsonAccent
                                          : inkMuted,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 0.9,
                                      fontSize: 11,
                                    ),
                                  ),
                                ),
                                Text(
                                  'Tap to edit',
                                  style: textTheme.labelSmall?.copyWith(
                                    color: inkMuted,
                                    fontSize: 11,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              answer,
                              style: AppTypography.playfairQuote(
                                fontSize: 21,
                                color: inkPrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      _HairlineGradientDivider(isDark: isDark),
                      const SizedBox(height: AppSpacing.sm),

                      // Prompt Block 2
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: onTapSecondPrompt,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Row(
                              children: <Widget>[
                                Icon(
                                  Icons.location_on_outlined,
                                  size: 14,
                                  color: hasSecondPromptLabel
                                      ? amberAccent
                                      : inkMuted,
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    secondPromptLabel,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: textTheme.labelSmall?.copyWith(
                                      color: hasSecondPromptLabel
                                          ? amberAccent
                                          : inkMuted,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 0.9,
                                      fontSize: 11,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              secondAnswer,
                              style: AppTypography.playfairQuote(
                                fontSize: 21,
                                color: hasSecondAnswer ? inkPrimary : inkMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      _HairlineGradientDivider(isDark: isDark),
                      const SizedBox(height: AppSpacing.sm),

                      // Vibe Chips inside Hero Card
                      Text(
                        'VIBE & INTERESTS',
                        style: textTheme.labelSmall?.copyWith(
                          color: inkMuted,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.0,
                        ),
                      ),
                      const SizedBox(height: 6),
                      if (chips.isEmpty)
                        Text(
                          'Pick 1 to 4 vibes below',
                          style: textTheme.labelSmall?.copyWith(
                            color: inkMuted,
                            fontStyle: FontStyle.italic,
                          ),
                        )
                      else
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: chips
                              .map(
                                (chip) => Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isDark
                                        ? Colors.white.withValues(alpha: 0.08)
                                        : Colors.black.withValues(alpha: 0.04),
                                    borderRadius: AppRadius.fullAll,
                                    border: Border.all(
                                      color: isDark
                                          ? Colors.white.withValues(alpha: 0.14)
                                          : Colors.black
                                              .withValues(alpha: 0.08),
                                      width: 1,
                                    ),
                                  ),
                                  child: Text(
                                    chip,
                                    style: textTheme.labelSmall?.copyWith(
                                      color: inkPrimary,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ),
                              )
                              .toList(growable: false),
                        ),
                      const SizedBox(height: AppSpacing.sm),
                      Divider(
                        height: 1,
                        thickness: 1,
                        color: isDark
                            ? Colors.white.withValues(alpha: 0.08)
                            : Colors.black.withValues(alpha: 0.07),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Row(
                        children: <Widget>[
                          Icon(
                            Icons.shield_outlined,
                            size: 14,
                            color: crimsonAccent,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              'Real identity encrypted until mutual reveal',
                              style: textTheme.labelSmall?.copyWith(
                                color: inkMuted,
                                fontSize: 11,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        // Soft Reflection Glow below card
        Container(
          margin: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          height: 14,
          decoration: BoxDecoration(
            borderRadius: AppRadius.fullAll,
            gradient: RadialGradient(
              radius: 2.4,
              colors: <Color>[
                const Color(0xFFE5232F).withValues(alpha: isDark ? 0.24 : 0.14),
                const Color(0xFFE5232F).withValues(alpha: 0.0),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _QuestionSlotSwitcher extends StatelessWidget {
  const _QuestionSlotSwitcher({
    required this.activeSlot,
    required this.isDark,
    required this.onSelectSlot,
  });

  final int activeSlot;
  final bool isDark;
  final ValueChanged<int> onSelectSlot;

  @override
  Widget build(BuildContext context) {
    return _LiquidGlassBox(
      isDark: isDark,
      borderRadius: 999,
      padding: const EdgeInsets.all(4),
      child: Row(
        children: <Widget>[
          Expanded(
            child: _SlotPillTab(
              label: 'First question',
              isSelected: activeSlot == 0,
              isDark: isDark,
              onTap: () => onSelectSlot(0),
            ),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: _SlotPillTab(
              label: 'Second question',
              isSelected: activeSlot == 1,
              isDark: isDark,
              onTap: () => onSelectSlot(1),
            ),
          ),
        ],
      ),
    );
  }
}

class _SlotPillTab extends StatelessWidget {
  const _SlotPillTab({
    required this.label,
    required this.isSelected,
    required this.isDark,
    required this.onTap,
  });

  final String label;
  final bool isSelected;
  final bool isDark;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textColor = isSelected
        ? Colors.white
        : (isDark ? const Color(0xFFDCE2EE) : const Color(0xFF2A3140));
    return Semantics(
      button: true,
      selected: isSelected,
      label: label,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: AppRadius.fullAll,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: AppSpacing.minTouchTarget),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOutCubic,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                gradient: isSelected
                    ? const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: <Color>[Color(0xFFD91E2A), Color(0xFFB91C1C)],
                      )
                    : null,
                borderRadius: AppRadius.fullAll,
                border: isSelected
                    ? Border.all(
                        color: Colors.white.withValues(alpha: 0.32),
                        width: 1,
                      )
                    : null,
              ),
              alignment: Alignment.center,
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: textColor,
                      fontWeight:
                          isSelected ? FontWeight.w700 : FontWeight.w500,
                    ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _HairlineGradientDivider extends StatelessWidget {
  const _HairlineGradientDivider({required this.isDark});

  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final midColor = isDark
        ? Colors.white.withValues(alpha: 0.14)
        : Colors.black.withValues(alpha: 0.08);
    return Container(
      height: 1,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: <Color>[
            midColor.withValues(alpha: 0.0),
            midColor,
            midColor.withValues(alpha: 0.0),
          ],
        ),
      ),
    );
  }
}

class _LiquidGlassStatusPill extends StatelessWidget {
  const _LiquidGlassStatusPill({
    required this.isDark,
    required this.label,
    this.dotColor,
    this.icon,
    this.iconColor,
    this.labelColor,
  });

  final bool isDark;
  final String label;
  final Color? dotColor;
  final IconData? icon;
  final Color? iconColor;
  final Color? labelColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: isDark
            ? Colors.white.withValues(alpha: 0.06)
            : Colors.white.withValues(alpha: 0.78),
        borderRadius: AppRadius.fullAll,
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.12)
              : const Color(0x140F172A),
          width: 1,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (dotColor != null) ...<Widget>[
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                color: dotColor,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 6),
          ],
          if (icon != null) ...<Widget>[
            Icon(icon, size: 13, color: iconColor),
            const SizedBox(width: 5),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: labelColor ??
                        (isDark
                            ? const Color(0xFFDCE2EE)
                            : const Color(0xFF3D4556)),
                    fontWeight: FontWeight.w600,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionHeaderRow extends StatelessWidget {
  const _SectionHeaderRow({
    required this.title,
    required this.subtitle,
    required this.titleColor,
    required this.subtitleColor,
  });

  final String title;
  final String subtitle;
  final Color titleColor;
  final Color subtitleColor;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              title.toUpperCase(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: textTheme.labelSmall?.copyWith(
                color: titleColor,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.9,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          Flexible(
            child: Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: textTheme.labelSmall?.copyWith(
                color: subtitleColor,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LiquidGlassBox extends StatelessWidget {
  const _LiquidGlassBox({
    required this.isDark,
    required this.child,
    this.padding = EdgeInsets.zero,
    this.borderRadius = 20,
  });

  final bool isDark;
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: isDark
              ? <Color>[
                  Colors.white.withValues(alpha: 0.085),
                  Colors.white.withValues(alpha: 0.032),
                ]
              : <Color>[
                  Colors.white.withValues(alpha: 0.86),
                  Colors.white.withValues(alpha: 0.66),
                ],
        ),
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.14)
              : const Color(0x140F172A),
          width: 1,
        ),
        boxShadow: isDark
            ? null
            : const <BoxShadow>[
                BoxShadow(
                  color: Color(0x0D0F172A),
                  blurRadius: 20,
                  offset: Offset(0, 6),
                ),
              ],
      ),
      padding: padding,
      child: child,
    );
  }
}

class _CharProgressRing extends StatelessWidget {
  const _CharProgressRing({
    required this.progress,
    required this.remaining,
    required this.accentColor,
    required this.isDark,
  });

  final double progress;
  final int remaining;
  final Color accentColor;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 32,
      height: 32,
      child: Stack(
        alignment: Alignment.center,
        children: <Widget>[
          CustomPaint(
            size: const Size.square(32),
            painter: _RingPainter(
              progress: progress,
              trackColor: isDark
                  ? Colors.white.withValues(alpha: 0.12)
                  : Colors.black.withValues(alpha: 0.10),
              fillColor: accentColor,
            ),
          ),
          Text(
            '$remaining',
            style: AppTypography.tabular(
              const TextStyle(fontSize: 9.5, fontWeight: FontWeight.w700),
            ).copyWith(
              color: isDark ? const Color(0xFFDCE2EE) : const Color(0xFF3D4556),
            ),
          ),
        ],
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  const _RingPainter({
    required this.progress,
    required this.trackColor,
    required this.fillColor,
  });

  final double progress;
  final Color trackColor;
  final Color fillColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width - 4) / 2;
    final trackPaint = Paint()
      ..color = trackColor
      ..strokeWidth = 2.5
      ..style = PaintingStyle.stroke;
    final fillPaint = Paint()
      ..color = fillColor
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    canvas.drawCircle(center, radius, trackPaint);
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      2 * math.pi * progress,
      false,
      fillPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _RingPainter oldDelegate) {
    return progress != oldDelegate.progress ||
        trackColor != oldDelegate.trackColor ||
        fillColor != oldDelegate.fillColor;
  }
}

class _LiquidGradientButton extends StatelessWidget {
  const _LiquidGradientButton({
    required this.label,
    required this.isDark,
    required this.onPressed,
    this.icon,
    this.compact = false,
  });

  final String label;
  final bool isDark;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onPressed,
          borderRadius: AppRadius.fullAll,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minWidth: AppSpacing.minTouchTarget,
              minHeight: compact ? 36 : AppSpacing.minTouchTarget,
            ),
            child: Container(
              height: compact ? 36 : 50,
              padding: EdgeInsets.symmetric(
                horizontal: compact ? AppSpacing.md : AppSpacing.lg,
              ),
              decoration: BoxDecoration(
                gradient: enabled
                    ? const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: <Color>[
                          Color(0xFFD91E2A),
                          Color(0xFFB91C1C),
                        ],
                      )
                    : null,
                color: enabled
                    ? null
                    : (isDark
                        ? Colors.white.withValues(alpha: 0.10)
                        : Colors.black.withValues(alpha: 0.08)),
                borderRadius: AppRadius.fullAll,
                border: Border.all(
                  color: Colors.white.withValues(alpha: isDark ? 0.28 : 0.36),
                  width: 1,
                ),
                boxShadow: isDark || !enabled
                    ? null
                    : <BoxShadow>[
                        BoxShadow(
                          color:
                              const Color(0xFFE5232F).withValues(alpha: 0.30),
                          blurRadius: 20,
                          offset: const Offset(0, 8),
                        ),
                      ],
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: compact ? MainAxisSize.min : MainAxisSize.max,
                children: <Widget>[
                  if (icon != null) ...<Widget>[
                    Icon(icon, size: 19, color: Colors.white),
                    const SizedBox(width: 8),
                  ],
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                            color: enabled
                                ? Colors.white
                                : (isDark
                                    ? const Color(0xFF8C96AA)
                                    : const Color(0xFF6B7280)),
                            fontWeight: FontWeight.w700,
                            fontSize: compact ? 12.5 : 15,
                          ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
