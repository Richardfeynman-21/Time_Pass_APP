import 'dart:async' show unawaited;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/stitch_toast.dart';
import '../../../../core/widgets/trashly_avatar.dart';
import '../../../../core/widgets/trashly_badge.dart';
import '../../../../core/widgets/trashly_button.dart';
import '../../../../core/widgets/trashly_card.dart';
import '../../../../core/widgets/trashly_text_field.dart';
import '../../domain/models/confession_models.dart';

/// Callback invoked when the user submits a guess from the inline drawer.
/// Returns `null` on success or a validation error message if rejected.
typedef SubmitGuessCallback = Future<String?> Function(String rawGuess);

/// Guess Who confession card replicating Stitch 03 (Light) and 47 (Dark)
/// with avatar initials, handle, confession number badge, quoted text,
/// decryption clues, safety guard banner, guess count bar, and inline drawer.
class ConfessionCard extends StatefulWidget {
  const ConfessionCard({
    super.key,
    required this.item,
    required this.isDrawerOpen,
    required this.onToggleDrawer,
    required this.onViewGuesses,
    required this.onSubmitGuess,
    this.customClues,
  });

  final ConfessionItem item;
  final bool isDrawerOpen;
  final VoidCallback onToggleDrawer;
  final VoidCallback onViewGuesses;
  final SubmitGuessCallback onSubmitGuess;
  final List<String>? customClues;

  @override
  State<ConfessionCard> createState() => _ConfessionCardState();
}

class _ConfessionCardState extends State<ConfessionCard> {
  late final TextEditingController _guessController;
  String? _guessError;

  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _guessController = TextEditingController();
  }

  @override
  void didUpdateWidget(covariant ConfessionCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isDrawerOpen && !widget.isDrawerOpen && _guessError != null) {
      _guessError = null;
    }
  }

  @override
  void dispose() {
    _guessController.dispose();
    super.dispose();
  }

  Future<void> _handleSubmit() async {
    if (_isSubmitting) return;
    setState(() => _isSubmitting = true);
    final error = await widget.onSubmitGuess(_guessController.text);
    if (!mounted) return;
    if (error != null) {
      unawaited(HapticFeedback.heavyImpact());
      setState(() {
        _isSubmitting = false;
        _guessError = error;
      });
      return;
    }

    unawaited(HapticFeedback.lightImpact());
    _guessController.clear();
    setState(() {
      _isSubmitting = false;
      _guessError = null;
    });
    showStitchToast(
      context,
      'Guess added anonymously.',
      icon: Icons.check_circle,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final textTheme = Theme.of(context).textTheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final item = widget.item;

    final customClues = widget.customClues;
    final hasStandardClues = customClues == null &&
        (item.hostelClue.isNotEmpty ||
            item.firstLetterClue.isNotEmpty ||
            item.branchClue.isNotEmpty);
    final hasCustomClues = customClues != null && customClues.isNotEmpty;
    final hasAnyClues = hasStandardClues || hasCustomClues;

    final quoteText = _formatQuotedBody(item.body);

    return TrashlyCard(
      backgroundColor: isDark ? AppColors.darkCardSurface : colors.surface,
      borderColor: colors.border,
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          LayoutBuilder(
            builder: (context, constraints) {
              final textScale = MediaQuery.textScalerOf(context).scale(1.0);
              final stackBadge = constraints.maxWidth < 300 && textScale > 1.1;
              final badge = TrashlyBadge(
                label: 'Confession #${item.number}',
                tone: item.isFeatured
                    ? TrashlyBadgeTone.purge
                    : TrashlyBadgeTone.neutral,
              );

              final authorRow = Row(
                children: <Widget>[
                  TrashlyAvatar(
                    initials: _initialsForHandle(item.authorHandle),
                    size: 32,
                    backgroundColor: isDark
                        ? AppColors.darkPillBg
                        : colors.surfaceControl,
                    borderColor: colors.border,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          item.authorHandle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.labelMedium?.copyWith(
                            color: colors.inkPrimary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          '${item.genderLabel} · ${item.timeAgo}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.labelSmall?.copyWith(
                            color: colors.inkMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (!stackBadge) ...<Widget>[
                    const SizedBox(width: AppSpacing.xs),
                    Flexible(flex: 0, child: badge),
                  ],
                ],
              );

              if (!stackBadge) {
                return authorRow;
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  authorRow,
                  const SizedBox(height: AppSpacing.xs),
                  badge,
                ],
              );
            },
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            quoteText,
            style: (item.isFeatured
                    ? textTheme.titleMedium
                    : textTheme.bodyLarge)
                ?.copyWith(
              color: colors.inkPrimary,
              fontWeight:
                  item.isFeatured ? FontWeight.w500 : FontWeight.w400,
              height: 1.5,
            ),
          ),
          if (hasAnyClues) ...<Widget>[
            const SizedBox(height: AppSpacing.md),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                Flexible(
                  child: Text(
                    'DECRYPTION CLUES',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.labelSmall?.copyWith(
                      color: colors.inkMuted,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.6,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                Text(
                  hasCustomClues
                      ? '${customClues.length} ${customClues.length == 1 ? 'clue' : 'clues'}'
                      : (item.isFeatured ? '3/3 Unlocked' : 'Public'),
                  style: textTheme.labelSmall?.copyWith(
                    color: item.isFeatured
                        ? (isDark ? colors.roseAccent : colors.accentBlue)
                        : colors.inkMuted,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            if (hasCustomClues)
              Wrap(
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xs,
                children: <Widget>[
                  for (final clue in customClues)
                    _CustomCluePill(text: clue),
                ],
              )
            else
              Wrap(
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xs,
                children: <Widget>[
                  if (item.hostelClue.isNotEmpty)
                    _KeyValueCluePill(
                      icon: Icons.apartment,
                      label: 'Hostel:',
                      value: item.hostelClue,
                    ),
                  if (item.firstLetterClue.isNotEmpty)
                    _KeyValueCluePill(
                      icon: Icons.sort_by_alpha,
                      label: item.isFeatured ? 'Initial:' : 'First Letter:',
                      value: item.firstLetterClue,
                    ),
                  if (item.branchClue.isNotEmpty)
                    _KeyValueCluePill(
                      icon: Icons.school,
                      label: 'Branch:',
                      value: item.branchClue,
                    ),
                ],
              ),
          ],
          if (item.isFeatured) ...<Widget>[
            const SizedBox(height: AppSpacing.sm),
            DecoratedBox(
              decoration: BoxDecoration(
                color: isDark
                    ? AppColors.darkSurfaceElevated
                    : colors.surfaceRecessed,
                borderRadius: AppRadius.mdAll,
                border: Border.all(color: colors.border, width: 1),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm,
                  vertical: AppSpacing.xs,
                ),
                child: Row(
                  children: <Widget>[
                    Icon(
                      Icons.verified_user,
                      size: 18,
                      color: isDark ? colors.roseAccent : colors.accentBlue,
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Expanded(
                      child: Text(
                        'Names, phone numbers & roll IDs are auto-blocked by safety guards.',
                        style: textTheme.labelSmall?.copyWith(
                          color: colors.inkMuted,
                          height: 1.3,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          Divider(height: 1, thickness: 1, color: colors.borderSubtle),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: <Widget>[
              Icon(
                Icons.forum_outlined,
                size: 18,
                color: item.isFeatured
                    ? (isDark ? colors.roseAccent : colors.accentBlue)
                    : colors.inkMuted,
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 180),
                  child: Align(
                    key: ValueKey<int>(item.guessCount),
                    alignment: Alignment.centerLeft,
                    child: Text.rich(
                      TextSpan(
                        children: <InlineSpan>[
                          TextSpan(
                            text: '${item.guessCount}',
                            style: AppTypography.tabular(
                              (textTheme.bodySmall ?? const TextStyle())
                                  .copyWith(
                                color: colors.inkPrimary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          TextSpan(
                            text: ' guesses dropped',
                            style: textTheme.bodySmall?.copyWith(
                              color: colors.inkMuted,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Align(
            alignment: Alignment.centerRight,
            child: Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              alignment: WrapAlignment.end,
              children: <Widget>[
                TrashlyButton(
                  label: 'View guesses (${item.guessCount})',
                  variant: TrashlyButtonVariant.subtle,
                  size: TrashlyButtonSize.compact,
                  onPressed: widget.onViewGuesses,
                ),
                TrashlyButton(
                  label: 'Drop a guess',
                  variant: TrashlyButtonVariant.primary,
                  size: TrashlyButtonSize.compact,
                  trailingIcon: widget.isDrawerOpen
                      ? Icons.expand_less
                      : Icons.arrow_forward,
                  onPressed: widget.onToggleDrawer,
                ),
              ],
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: widget.isDrawerOpen
                ? Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.md),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: isDark
                            ? AppColors.darkSurfaceElevated
                            : colors.surfaceRecessed,
                        borderRadius: AppRadius.mdAll,
                        border: Border.all(color: colors.border, width: 1),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            SizedBox(
                              width: double.infinity,
                              child: Wrap(
                                spacing: AppSpacing.xs,
                                runSpacing: AppSpacing.xxs,
                                alignment: WrapAlignment.spaceBetween,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: <Widget>[
                                  Text(
                                    'YOUR ANONYMIZED GUESS',
                                    style: textTheme.labelSmall?.copyWith(
                                      color: colors.inkPrimary,
                                      fontWeight: FontWeight.w600,
                                      letterSpacing: 0.6,
                                    ),
                                  ),
                                  Text(
                                    'Masked with auto-assigned alias',
                                    style: textTheme.labelSmall?.copyWith(
                                      color: colors.inkMuted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Expanded(
                                  child: TrashlyTextField(
                                    key: ValueKey<String>(
                                      'inline_guess_field_${item.id}',
                                    ),
                                    controller: _guessController,
                                    hintText:
                                        'Tag someone like @aarav_k or clue...',
                                    errorText: _guessError,
                                    textInputAction: TextInputAction.send,
                                    onChanged: (_) {
                                      if (_guessError != null) {
                                        setState(() {
                                          _guessError = null;
                                        });
                                      }
                                    },
                                    onSubmitted: (_) =>
                                        unawaited(_handleSubmit()),
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.xs),
                                TrashlyButton(
                                  label: 'Send',
                                  size: TrashlyButtonSize.compact,
                                  isLoading: _isSubmitting,
                                  onPressed: () => unawaited(_handleSubmit()),
                                ),
                              ],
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
    );
  }
}

class _KeyValueCluePill extends StatelessWidget {
  const _KeyValueCluePill({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final textTheme = Theme.of(context).textTheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkPillPressed : colors.surfaceControl,
        borderRadius: AppRadius.fullAll,
        border: Border.all(color: colors.border, width: 1),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: AppSpacing.xs,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(icon, size: 15, color: colors.inkMuted),
            const SizedBox(width: 6),
            Flexible(
              child: Text.rich(
                TextSpan(
                  children: <InlineSpan>[
                    TextSpan(
                      text: '$label ',
                      style: textTheme.labelMedium?.copyWith(
                        color: colors.inkMuted,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    TextSpan(
                      text: value,
                      style: textTheme.labelMedium?.copyWith(
                        color: colors.inkPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CustomCluePill extends StatelessWidget {
  const _CustomCluePill({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final textTheme = Theme.of(context).textTheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkPillPressed : colors.surfaceControl,
        borderRadius: AppRadius.fullAll,
        border: Border.all(color: colors.border, width: 1),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: AppSpacing.xs,
        ),
        child: Text(
          text,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: textTheme.labelMedium?.copyWith(
            color: colors.inkPrimary,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
    );
  }
}

String _formatQuotedBody(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) {
    return trimmed;
  }
  if ((trimmed.startsWith('“') && trimmed.endsWith('”')) ||
      (trimmed.startsWith('"') && trimmed.endsWith('"'))) {
    return trimmed;
  }
  return '“$trimmed”';
}

String _initialsForHandle(String handle) {
  final stripped = handle.replaceAll('@', '').trim();
  if (stripped.isEmpty) {
    return '?';
  }
  final parts =
      stripped.split('_').where((part) => part.isNotEmpty).toList();
  if (parts.length >= 2) {
    final first = String.fromCharCodes(parts[0].runes.take(1));
    final second = String.fromCharCodes(parts[1].runes.take(1));
    return '$first$second'.toUpperCase();
  }
  return String.fromCharCodes(stripped.runes.take(2)).toUpperCase();
}
