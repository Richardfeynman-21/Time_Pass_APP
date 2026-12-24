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
import '../../../../core/widgets/gender_required_notice.dart';
import '../../../../core/widgets/stitch_toast.dart';
import '../../../../core/widgets/trashly_button.dart';
import '../../../../core/widgets/trashly_icon_button.dart';
import '../../domain/services/confession_quota_tracker.dart';
import '../../domain/validators/confession_validator.dart';
import '../providers/confession_provider.dart';
import '../widgets/confession_glass_style.dart';

/// Post Confession composer screen matching the Liquid Glass Dark & Light
/// templates with title presets (`Guess Who` / `NGL` + custom title),
/// Playfair Display confession editor, optional custom clues, and sticky CTA.
class NewConfessionScreen extends ConsumerStatefulWidget {
  const NewConfessionScreen({super.key});

  @override
  ConsumerState<NewConfessionScreen> createState() =>
      _NewConfessionScreenState();
}

class _NewConfessionScreenState extends ConsumerState<NewConfessionScreen> {
  static const int _maxTitleLength = 48;
  static const int _maxBodyLength = 280;
  static const int _maxClueCount = 5;
  static const int _maxClueLength = 48;

  static const List<({String label, IconData icon})> _titlePresets =
      <({String label, IconData icon})>[
    (label: 'Guess Who', icon: Icons.theater_comedy),
    (label: 'NGL', icon: Icons.bolt),
  ];

  late final TextEditingController _customTitleController;
  late final TextEditingController _bodyController;
  final List<TextEditingController> _clueControllers =
      <TextEditingController>[];
  final List<String?> _clueRowErrors = <String?>[];

  String? _selectedPresetTitle = 'Guess Who';
  bool _postWithoutClues = true;
  bool _isPublishing = false;
  String? _titleError;
  String? _bodyError;

  @override
  void initState() {
    super.initState();
    _customTitleController = TextEditingController();
    _bodyController = TextEditingController();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(ref.read(confessionQuotaProvider.notifier).refresh());
    });
  }

  @override
  void dispose() {
    _customTitleController.dispose();
    _bodyController.dispose();
    for (final controller in _clueControllers) {
      controller.dispose();
    }
    super.dispose();
  }

  void _handleClose() {
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      if (router.canPop()) {
        router.pop();
      } else {
        router.go(AppRoutes.confessions);
      }
      return;
    }
    Navigator.maybeOf(context)?.maybePop();
  }

  void _selectPresetTitle(String title) {
    unawaited(HapticFeedback.selectionClick());
    setState(() {
      _selectedPresetTitle = title;
      _customTitleController.clear();
      _titleError = null;
    });
  }

  void _togglePostWithoutClues(bool value) {
    setState(() {
      _postWithoutClues = value;
      if (value) {
        for (var i = 0; i < _clueRowErrors.length; i++) {
          _clueRowErrors[i] = null;
        }
      }
    });
  }

  void _addClueRow() {
    if (_clueControllers.length >= _maxClueCount) return;
    setState(() {
      _clueControllers.add(TextEditingController());
      _clueRowErrors.add(null);
    });
  }

  void _removeClueRow(int index) {
    if (index < 0 || index >= _clueControllers.length) return;
    setState(() {
      _clueControllers[index].dispose();
      _clueControllers.removeAt(index);
      _clueRowErrors.removeAt(index);
    });
  }

  String get _effectiveTitle {
    final custom = _customTitleController.text.trim();
    if (custom.isNotEmpty) return custom;
    return _selectedPresetTitle ?? 'Guess Who';
  }

  Future<void> _handlePublish() async {
    if (_isPublishing) return;
    final rawCustomTitle = _customTitleController.text.trim();
    String? titleError;
    if (rawCustomTitle.isNotEmpty) {
      titleError = ConfessionValidator.validateClue(rawCustomTitle);
    }

    final rawBody = _bodyController.text;
    final trimmedBody = rawBody.trim();
    final bodyError = trimmedBody.isEmpty
        ? 'Please write your confession before publishing.'
        : ConfessionValidator.validateBody(rawBody);

    var hasRowError = false;
    final nextRowErrors = List<String?>.filled(_clueControllers.length, null);
    final collectedClues = <String>[];

    if (!_postWithoutClues) {
      for (var i = 0; i < _clueControllers.length; i++) {
        final clue = _clueControllers[i].text.trim();
        if (clue.isEmpty) {
          nextRowErrors[i] = 'Enter a clue or remove empty row.';
          hasRowError = true;
        } else {
          final privacyError = ConfessionValidator.validateClue(clue);
          if (privacyError != null) {
            nextRowErrors[i] = privacyError;
            hasRowError = true;
          } else {
            collectedClues.add(clue);
          }
        }
      }
    }

    if (titleError != null || bodyError != null || hasRowError) {
      setState(() {
        _titleError = titleError;
        _bodyError = bodyError;
        for (var i = 0; i < nextRowErrors.length; i++) {
          _clueRowErrors[i] = nextRowErrors[i];
        }
      });
      return;
    }

    setState(() => _isPublishing = true);
    final publishError =
        await ref.read(confessionsProvider.notifier).publishConfession(
              confessionTitle: _effectiveTitle,
              body: rawBody,
              customClues: _postWithoutClues ? null : collectedClues,
              postWithoutClues: _postWithoutClues,
            );
    if (!mounted) return;

    if (publishError != null) {
      setState(() {
        _isPublishing = false;
        _bodyError = publishError;
      });
      return;
    }

    setState(() => _isPublishing = false);
    showStitchToast(
      context,
      'Confession published anonymously!',
      icon: Icons.check_circle,
    );
    _handleClose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final textTheme = Theme.of(context).textTheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final canvasColor = ConfessionGlassStyle.canvasColor(isDark);
    final inkPrimary = ConfessionGlassStyle.inkPrimary(isDark);
    final inkMuted = ConfessionGlassStyle.inkMuted(isDark);

    final session = ref.watch(sessionProvider);
    final quota = ref.watch(confessionQuotaProvider);
    final isLimitReached = quota.isLimitReached;
    final isGenderMissing = session.isGenderMissing;
    final initials = session.avatarInitials;
    final handle = session.formattedHandle.isNotEmpty
        ? session.formattedHandle
        : '@anonymous';
    final genderBadge = session.user.gender.trim().isNotEmpty
        ? session.user.gender.trim()
        : 'Anonymous';

    if (isGenderMissing) {
      return Scaffold(
        resizeToAvoidBottomInset: true,
        backgroundColor: canvasColor,
        body: SafeArea(
          child: Column(
            children: <Widget>[
              Align(
                alignment: Alignment.centerLeft,
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.xs),
                  child: TrashlyIconButton(
                    icon: Icons.close,
                    semanticLabel: 'Close',
                    onPressed: _handleClose,
                  ),
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 448),
                      child: GenderRequiredGateView(
                        featureTitle: 'Posting Confessions',
                        actionLabel: 'Back to Confessions',
                        onAction: _handleClose,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return Scaffold(
      resizeToAvoidBottomInset: true,
      backgroundColor: canvasColor,
      body: Stack(
        children: <Widget>[
          const Positioned.fill(child: ConfessionsAmbientBackdrop()),
          Column(
            children: <Widget>[
              _PostConfessionGlassHeader(
                initials: initials,
                onClose: _handleClose,
              ),
              Expanded(
                child: SafeArea(
                  top: false,
                  bottom: false,
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final horizontalPadding = constraints.maxWidth >= 720
                          ? (constraints.maxWidth - 680) / 2
                          : AppSpacing.md;

                      return SingleChildScrollView(
                        padding: EdgeInsets.fromLTRB(
                          horizontalPadding,
                          AppSpacing.sm,
                          horizontalPadding,
                          AppSpacing.lg,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            _DailyQuotaBanner(quota: quota, isDark: isDark),
                            const SizedBox(height: AppSpacing.sm),
                            // 1. CONFESSION TITLE CARD
                            DecoratedBox(
                              decoration: ConfessionGlassStyle.cardDecoration(
                                isDark: isDark,
                                radius: 28,
                              ),
                              child: Padding(
                                padding: const EdgeInsets.all(20),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Wrap(
                                      spacing: AppSpacing.xs,
                                      runSpacing: 2,
                                      alignment: WrapAlignment.spaceBetween,
                                      crossAxisAlignment:
                                          WrapCrossAlignment.center,
                                      children: <Widget>[
                                        Text(
                                          'Confession title',
                                          style: TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w700,
                                            color: inkPrimary,
                                          ),
                                        ),
                                        Text(
                                          'Pick a type or write your own',
                                          style: TextStyle(
                                            fontSize: 11,
                                            color: inkMuted,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 12),
                                    Wrap(
                                      spacing: AppSpacing.xs,
                                      runSpacing: AppSpacing.xs,
                                      children: <Widget>[
                                        for (final preset in _titlePresets)
                                          _TitlePresetChip(
                                            label: preset.label,
                                            icon: preset.icon,
                                            isSelected: _selectedPresetTitle ==
                                                preset.label,
                                            onTap: () =>
                                                _selectPresetTitle(preset.label),
                                          ),
                                      ],
                                    ),
                                    const SizedBox(height: 12),
                                    TextField(
                                      key: const ValueKey<String>(
                                        'new_confession_title_field',
                                      ),
                                      controller: _customTitleController,
                                      maxLength: _maxTitleLength,
                                      buildCounter: (
                                        _, {
                                        required currentLength,
                                        required isFocused,
                                        required maxLength,
                                      }) =>
                                          null,
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w500,
                                        color: inkPrimary,
                                      ),
                                      onChanged: (value) {
                                        setState(() {
                                          if (_titleError != null) {
                                            _titleError = null;
                                          }
                                          if (value.trim().isNotEmpty) {
                                            _selectedPresetTitle = null;
                                          } else {
                                            _selectedPresetTitle ??=
                                                'Guess Who';
                                          }
                                        });
                                      },
                                      decoration: InputDecoration(
                                        filled: true,
                                        fillColor: isDark
                                            ? Colors.white
                                                .withValues(alpha: 0.05)
                                            : Colors.white,
                                        hintText:
                                            'Or type a custom title (e.g. Library crush, Midnight chai)...',
                                        hintStyle: TextStyle(
                                          fontSize: 12.5,
                                          color: isDark
                                              ? const Color(0xFF7E879B)
                                              : const Color(0xFF64748B),
                                        ),
                                        contentPadding:
                                            const EdgeInsets.symmetric(
                                          horizontal: 14,
                                          vertical: 12,
                                        ),
                                        enabledBorder: OutlineInputBorder(
                                          borderRadius:
                                              BorderRadius.circular(12),
                                          borderSide: BorderSide(
                                            color: _titleError != null
                                                ? colors.error
                                                : (isDark
                                                    ? Colors.white
                                                        .withValues(alpha: 0.14)
                                                    : const Color(0xFF0B0D14)
                                                        .withValues(
                                                            alpha: 0.10)),
                                            width: 1,
                                          ),
                                        ),
                                        focusedBorder: OutlineInputBorder(
                                          borderRadius:
                                              BorderRadius.circular(12),
                                          borderSide: BorderSide(
                                            color: _titleError != null
                                                ? colors.error
                                                : const Color(0xFFE5232F),
                                            width: 1.4,
                                          ),
                                        ),
                                      ),
                                    ),
                                    if (_titleError != null) ...<Widget>[
                                      const SizedBox(height: 6),
                                      Text(
                                        _titleError!,
                                        style: textTheme.labelSmall?.copyWith(
                                          color: colors.error,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 16),

                            // 2. CONFESSION COMPOSER CARD
                            DecoratedBox(
                              decoration: ConfessionGlassStyle.cardDecoration(
                                isDark: isDark,
                                radius: 28,
                              ),
                              child: Padding(
                                padding: const EdgeInsets.all(20),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: <Widget>[
                                    Row(
                                      children: <Widget>[
                                        ConfessionAvatarCircle(
                                          itemKey: 'compose:$handle',
                                          handle: handle,
                                          initials: initials,
                                          size: 36,
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: <Widget>[
                                              Text(
                                                handle,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  fontSize: 13.5,
                                                  fontWeight: FontWeight.w700,
                                                  color: inkPrimary,
                                                ),
                                              ),
                                              Text(
                                                'Posted anonymously',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  color: inkMuted,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(width: AppSpacing.xs),
                                        DecoratedBox(
                                          decoration: BoxDecoration(
                                            color: isDark
                                                ? Colors.white
                                                    .withValues(alpha: 0.08)
                                                : const Color(0xFF0B0D14)
                                                    .withValues(alpha: 0.06),
                                            borderRadius: AppRadius.fullAll,
                                            border: Border.all(
                                              color: isDark
                                                  ? Colors.white
                                                      .withValues(alpha: 0.14)
                                                  : Colors.transparent,
                                              width: 1,
                                            ),
                                          ),
                                          child: Padding(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 10,
                                              vertical: 4,
                                            ),
                                            child: Text(
                                              genderBadge,
                                              style: TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w600,
                                                color: isDark
                                                    ? const Color(0xFFD5DCEB)
                                                    : const Color(0xFF334155),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 14),
                                    TextField(
                                      key: const ValueKey<String>(
                                        'new_confession_body_field',
                                      ),
                                      controller: _bodyController,
                                      maxLength: _maxBodyLength,
                                      minLines: 4,
                                      maxLines: 6,
                                      buildCounter: (
                                        _, {
                                        required currentLength,
                                        required isFocused,
                                        required maxLength,
                                      }) =>
                                          null,
                                      style: AppTypography.playfairQuote(
                                        fontSize: 18,
                                        color: inkPrimary,
                                      ).copyWith(height: 1.42),
                                      onChanged: (_) {
                                        setState(() {
                                          if (_bodyError != null) {
                                            _bodyError = null;
                                          }
                                        });
                                      },
                                      decoration: InputDecoration(
                                        filled: true,
                                        fillColor: _bodyError != null
                                            ? colors.accentRedTint
                                                .withValues(alpha: 0.35)
                                            : (isDark
                                                ? Colors.white
                                                    .withValues(alpha: 0.04)
                                                : const Color(0xFF0B0D14)
                                                    .withValues(alpha: 0.03)),
                                        hintText: 'Write your confession...',
                                        hintStyle: AppTypography.playfairQuote(
                                          fontSize: 17,
                                          color: isDark
                                              ? const Color(0xFF7E879B)
                                              : const Color(0xFF64748B),
                                        ),
                                        contentPadding:
                                            const EdgeInsets.all(14),
                                        enabledBorder: OutlineInputBorder(
                                          borderRadius:
                                              BorderRadius.circular(16),
                                          borderSide: BorderSide(
                                            color: _bodyError != null
                                                ? colors.error
                                                : (isDark
                                                    ? Colors.white
                                                        .withValues(alpha: 0.10)
                                                    : const Color(0xFF0B0D14)
                                                        .withValues(
                                                            alpha: 0.09)),
                                            width: _bodyError != null ? 1.5 : 1,
                                          ),
                                        ),
                                        focusedBorder: OutlineInputBorder(
                                          borderRadius:
                                              BorderRadius.circular(16),
                                          borderSide: BorderSide(
                                            color: _bodyError != null
                                                ? colors.error
                                                : const Color(0xFFE5232F),
                                            width: 1.5,
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 10),
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: <Widget>[
                                        Expanded(
                                          child: Text(
                                            'Tap to edit your confession',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 11.5,
                                              color: inkMuted,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: AppSpacing.xs),
                                        Text(
                                          '${_bodyController.text.length} / $_maxBodyLength',
                                          style: AppTypography.tabular(
                                            TextStyle(
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w600,
                                              color: _bodyError != null
                                                  ? colors.error
                                                  : (isDark
                                                      ? const Color(0xFFDCE2EE)
                                                      : const Color(
                                                          0xFF1E293B)),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    AnimatedSize(
                                      duration:
                                          const Duration(milliseconds: 180),
                                      curve: Curves.easeOutCubic,
                                      alignment: Alignment.topCenter,
                                      child: _bodyError != null
                                          ? Padding(
                                              padding: const EdgeInsets.only(
                                                top: AppSpacing.xs,
                                              ),
                                              child: DecoratedBox(
                                                decoration: BoxDecoration(
                                                  color: colors.accentRedTint,
                                                  borderRadius: AppRadius.mdAll,
                                                  border: Border.all(
                                                    color: colors.error
                                                        .withValues(alpha: 0.3),
                                                    width: 1,
                                                  ),
                                                ),
                                                child: Padding(
                                                  padding: const EdgeInsets
                                                      .symmetric(
                                                    horizontal: AppSpacing.sm,
                                                    vertical: AppSpacing.xs,
                                                  ),
                                                  child: Row(
                                                    children: <Widget>[
                                                      Icon(
                                                        Icons.error,
                                                        size: 16,
                                                        color: colors.error,
                                                      ),
                                                      const SizedBox(
                                                        width: AppSpacing.xs,
                                                      ),
                                                      Expanded(
                                                        child: Text(
                                                          _bodyError!,
                                                          style: textTheme
                                                              .labelSmall
                                                              ?.copyWith(
                                                            color: colors.error,
                                                            fontWeight:
                                                                FontWeight.w500,
                                                          ),
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              ),
                                            )
                                          : const SizedBox.shrink(),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 16),

                            // 3. CLUES CARD
                            AnimatedOpacity(
                              duration: const Duration(milliseconds: 200),
                              opacity: _postWithoutClues ? 0.45 : 1.0,
                              child: IgnorePointer(
                                ignoring: _postWithoutClues,
                                child: DecoratedBox(
                                  decoration:
                                      ConfessionGlassStyle.cardDecoration(
                                    isDark: isDark,
                                    radius: 28,
                                  ),
                                  child: Padding(
                                    padding: const EdgeInsets.all(20),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: <Widget>[
                                        Wrap(
                                          spacing: AppSpacing.sm,
                                          runSpacing: AppSpacing.xs,
                                          alignment: WrapAlignment.spaceBetween,
                                          crossAxisAlignment:
                                              WrapCrossAlignment.center,
                                          children: <Widget>[
                                            Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: <Widget>[
                                                Text(
                                                  'Clues',
                                                  style: TextStyle(
                                                    fontSize: 13,
                                                    fontWeight: FontWeight.w700,
                                                    color: inkPrimary,
                                                  ),
                                                ),
                                                const SizedBox(width: 8),
                                                DecoratedBox(
                                                  decoration: BoxDecoration(
                                                    color: isDark
                                                        ? Colors.white
                                                            .withValues(
                                                            alpha: 0.08,
                                                          )
                                                        : const Color(
                                                                0xFF0B0D14)
                                                            .withValues(
                                                            alpha: 0.06,
                                                          ),
                                                    borderRadius:
                                                        AppRadius.fullAll,
                                                  ),
                                                  child: Padding(
                                                    padding: const EdgeInsets
                                                        .symmetric(
                                                      horizontal: 8,
                                                      vertical: 2,
                                                    ),
                                                    child: Text(
                                                      'Optional',
                                                      style: TextStyle(
                                                        fontSize: 10.5,
                                                        fontWeight:
                                                            FontWeight.w600,
                                                        color: inkMuted,
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                            if (_clueControllers.length <
                                                _maxClueCount)
                                              TrashlyButton(
                                                label: 'Add a clue',
                                                leadingIcon: Icons.add,
                                                variant:
                                                    TrashlyButtonVariant.subtle,
                                                size: TrashlyButtonSize.compact,
                                                backgroundColor:
                                                    ConfessionGlassStyle
                                                        .subtlePillBg(isDark),
                                                foregroundColor: inkPrimary,
                                                borderColor:
                                                    ConfessionGlassStyle
                                                        .subtlePillBorder(
                                                  isDark,
                                                ),
                                                onPressed: _addClueRow,
                                              ),
                                          ],
                                        ),
                                        AnimatedSize(
                                          duration:
                                              const Duration(milliseconds: 200),
                                          curve: Curves.easeOutCubic,
                                          alignment: Alignment.topCenter,
                                          child: (!_postWithoutClues &&
                                                  _clueControllers.isNotEmpty)
                                              ? Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment
                                                          .stretch,
                                                  children: <Widget>[
                                                    const SizedBox(height: 12),
                                                    for (var i = 0;
                                                        i <
                                                            _clueControllers
                                                                .length;
                                                        i++) ...<Widget>[
                                                      _ClueInputRow(
                                                        controller:
                                                            _clueControllers[i],
                                                        index: i,
                                                        maxLength:
                                                            _maxClueLength,
                                                        errorText:
                                                            _clueRowErrors[i],
                                                        onChanged: () {
                                                          setState(() {
                                                            if (_clueRowErrors[
                                                                    i] !=
                                                                null) {
                                                              _clueRowErrors[
                                                                  i] = null;
                                                            }
                                                          });
                                                        },
                                                        onRemove: () =>
                                                            _removeClueRow(i),
                                                      ),
                                                      if (i <
                                                          _clueControllers
                                                                  .length -
                                                              1)
                                                        const SizedBox(
                                                          height: 8,
                                                        ),
                                                    ],
                                                  ],
                                                )
                                              : const SizedBox.shrink(),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 16),

                            // 4. POST WITHOUT CLUES TOGGLE CARD
                            DecoratedBox(
                              decoration: ConfessionGlassStyle.cardDecoration(
                                isDark: isDark,
                                radius: 24,
                              ),
                              child: Padding(
                                padding: const EdgeInsets.all(16),
                                child: Row(
                                  children: <Widget>[
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: <Widget>[
                                          Text(
                                            'Post without clues',
                                            style: TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w700,
                                              color: inkPrimary,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            _postWithoutClues
                                                ? 'Confession will post with no clue chips'
                                                : 'Clues will appear on your confession',
                                            style: TextStyle(
                                              fontSize: 11.5,
                                              color: inkMuted,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Semantics(
                                      label: 'Post without clues',
                                      toggled: _postWithoutClues,
                                      child: Switch.adaptive(
                                        value: _postWithoutClues,
                                        onChanged: (val) {
                                          unawaited(
                                            HapticFeedback.selectionClick(),
                                          );
                                          _togglePostWithoutClues(val);
                                        },
                                        activeTrackColor:
                                            const Color(0xFFE5232F),
                                        activeThumbColor: Colors.white,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ),

              // 5. STICKY BOTTOM ACTION FOOTER
              Container(
                padding: EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  12,
                  AppSpacing.md,
                  14 + bottomInset,
                ),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.bottomCenter,
                    end: Alignment.topCenter,
                    stops: const <double>[0.0, 0.72, 1.0],
                    colors: <Color>[
                      canvasColor,
                      canvasColor.withValues(alpha: 0.90),
                      canvasColor.withValues(alpha: 0.0),
                    ],
                  ),
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 680),
                    child: TrashlyButton(
                      label: isLimitReached
                          ? 'Limit reached (${quota.usedCount}/${quota.maxPerWindow})'
                          : 'Post confession',
                      isExpanded: true,
                      isLoading: _isPublishing,
                      gradient: isLimitReached
                          ? null
                          : ConfessionGlassStyle.activeCrimsonGradient(),
                      foregroundColor: Colors.white,
                      borderColor: isLimitReached
                          ? null
                          : ConfessionGlassStyle.activePillBorder(isDark),
                      trailingIcon:
                          isLimitReached ? Icons.schedule : Icons.arrow_forward,
                      onPressed: _isPublishing || isLimitReached
                          ? null
                          : () => unawaited(_handlePublish()),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DailyQuotaBanner extends StatelessWidget {
  const _DailyQuotaBanner({
    required this.quota,
    required this.isDark,
  });

  final ConfessionQuotaStatus quota;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final isLimitReached = quota.isLimitReached;
    final accent = isLimitReached
        ? const Color(0xFFE5232F)
        : (isDark ? const Color(0xFF5EEAD4) : const Color(0xFF0F766E));
    final message = isLimitReached
        ? 'Daily limit reached (${quota.usedCount}/${quota.maxPerWindow}). '
            'Next confession unlocks in ${quota.formattedTimeUntilNextSlot}.'
        : '${quota.remainingCount} of ${quota.maxPerWindow} confessions left '
            'in your 24h window.';

    return Container(
      key: const ValueKey<String>('confession_quota_banner'),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: isDark ? 0.14 : 0.09),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: accent.withValues(alpha: isDark ? 0.34 : 0.24),
        ),
      ),
      child: Row(
        children: <Widget>[
          Icon(
            isLimitReached ? Icons.schedule_rounded : Icons.verified_outlined,
            size: 16,
            color: accent,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: isLimitReached
                    ? accent
                    : ConfessionGlassStyle.inkPrimary(isDark),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PostConfessionGlassHeader extends StatelessWidget {
  const _PostConfessionGlassHeader({
    required this.initials,
    required this.onClose,
  });

  final String initials;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final inkPrimary = ConfessionGlassStyle.inkPrimary(isDark);

    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.xs,
          AppSpacing.md,
          AppSpacing.xs,
        ),
        child: DecoratedBox(
          decoration: ConfessionGlassStyle.cardDecoration(
            isDark: isDark,
            radius: 999,
          ),
          child: SizedBox(
            height: 52,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Row(
                children: <Widget>[
                  TrashlyIconButton(
                    icon: Icons.close,
                    semanticLabel: 'Close',
                    iconSize: 18,
                    visualSize: 36,
                    backgroundColor: isDark
                        ? Colors.white.withValues(alpha: 0.08)
                        : const Color(0xFF0B0D14).withValues(alpha: 0.06),
                    borderColor: isDark
                        ? Colors.white.withValues(alpha: 0.12)
                        : Colors.transparent,
                    iconColor: isDark
                        ? const Color(0xFFDCE2EE)
                        : const Color(0xFF334155),
                    onPressed: onClose,
                  ),
                  Expanded(
                    child: Text(
                      'Post confession',
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.3,
                        color: inkPrimary,
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: Container(
                      width: 32,
                      height: 32,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: <Color>[Color(0xFF3A47A6), Color(0xFF171D42)],
                        ),
                        border: Border.all(
                          color: Colors.white
                              .withValues(alpha: isDark ? 0.25 : 1.0),
                          width: 1,
                        ),
                      ),
                      child: Text(
                        initials,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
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

class _TitlePresetChip extends StatelessWidget {
  const _TitlePresetChip({
    required this.label,
    required this.icon,
    required this.isSelected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final fgColor = isSelected
        ? Colors.white
        : (isDark ? const Color(0xFFC9D1E0) : const Color(0xFF334155));

    return Semantics(
      button: true,
      selected: isSelected,
      label: label,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: AppRadius.fullAll,
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minWidth: AppSpacing.minTouchTarget,
              minHeight: AppSpacing.minTouchTarget,
            ),
            child: Center(
              widthFactor: 1.0,
              child: Container(
                height: 36,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  gradient: isSelected
                      ? ConfessionGlassStyle.activeCrimsonGradient()
                      : null,
                  color: isSelected
                      ? null
                      : (isDark
                          ? Colors.white.withValues(alpha: 0.06)
                          : Colors.white),
                  borderRadius: AppRadius.fullAll,
                  border: Border.all(
                    color: isSelected
                        ? ConfessionGlassStyle.activePillBorder(isDark)
                        : (isDark
                            ? Colors.white.withValues(alpha: 0.12)
                            : const Color(0xFF0B0D14).withValues(alpha: 0.08)),
                    width: 1,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Icon(icon, size: 15, color: fgColor),
                    const SizedBox(width: 6),
                    Text(
                      label,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: fgColor,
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

class _ClueInputRow extends StatelessWidget {
  const _ClueInputRow({
    required this.controller,
    required this.index,
    required this.maxLength,
    required this.errorText,
    required this.onChanged,
    required this.onRemove,
  });

  final TextEditingController controller;
  final int index;
  final int maxLength;
  final String? errorText;
  final VoidCallback onChanged;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final textTheme = Theme.of(context).textTheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final hasError = errorText != null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: TextField(
                key: ValueKey<String>('custom_clue_field_$index'),
                controller: controller,
                maxLength: maxLength,
                buildCounter: (
                  _, {
                  required currentLength,
                  required isFocused,
                  required maxLength,
                }) =>
                    null,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: ConfessionGlassStyle.inkPrimary(isDark),
                ),
                onChanged: (_) => onChanged(),
                decoration: InputDecoration(
                  filled: true,
                  fillColor: hasError
                      ? colors.accentRedTint.withValues(alpha: 0.4)
                      : (isDark
                          ? Colors.white.withValues(alpha: 0.06)
                          : Colors.white),
                  hintText: 'Type a custom clue...',
                  hintStyle: TextStyle(
                    fontSize: 12.5,
                    color: isDark
                        ? const Color(0xFF6E778B)
                        : const Color(0xFF94A3B8),
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  constraints: const BoxConstraints(
                    minHeight: AppSpacing.minTouchTarget,
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(
                      color: hasError
                          ? colors.error
                          : (isDark
                              ? Colors.white.withValues(alpha: 0.14)
                              : const Color(0xFF0B0D14)
                                  .withValues(alpha: 0.10)),
                      width: 1,
                    ),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(
                      color: hasError ? colors.error : const Color(0xFFE5232F),
                      width: 1.2,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            TrashlyIconButton(
              icon: Icons.close,
              semanticLabel: 'Remove clue ${index + 1}',
              iconColor: ConfessionGlassStyle.inkMuted(isDark),
              backgroundColor: isDark
                  ? Colors.white.withValues(alpha: 0.06)
                  : const Color(0xFF0B0D14).withValues(alpha: 0.05),
              borderColor: isDark
                  ? Colors.white.withValues(alpha: 0.12)
                  : const Color(0xFF0B0D14).withValues(alpha: 0.08),
              visualSize: 36,
              iconSize: 16,
              onPressed: onRemove,
            ),
          ],
        ),
        if (hasError)
          Padding(
            padding: const EdgeInsets.only(left: 4, top: 4),
            child: Text(
              errorText!,
              style: textTheme.labelSmall?.copyWith(
                color: colors.error,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
      ],
    );
  }
}
