import 'dart:async' show unawaited;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/router/app_routes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/trashly_avatar.dart';
import '../../../../core/widgets/trashly_button.dart';
import '../../../../core/widgets/trashly_card.dart';
import '../../../../core/widgets/trashly_icon_button.dart';
import '../../../../core/widgets/trashly_skeleton.dart';
import '../../domain/models/confession_models.dart';
import '../providers/confession_provider.dart';

/// Guesses detail and empty-state screen replicating Stitch 35/36 (Light) and
/// 48/49 (Dark) for a single confession.
class GuessesScreen extends ConsumerStatefulWidget {
  const GuessesScreen({
    super.key,
    required this.confessionId,
  });

  final String confessionId;

  @override
  ConsumerState<GuessesScreen> createState() => _GuessesScreenState();
}

class _GuessesScreenState extends ConsumerState<GuessesScreen> {
  bool _isLoading = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(_fetchDetail());
    });
  }

  Future<void> _fetchDetail() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    final err = await ref
        .read(confessionsProvider.notifier)
        .loadConfessionDetail(widget.confessionId);
    if (!mounted) return;
    setState(() {
      _isLoading = false;
      _errorMessage = err;
    });
  }

  void _handleBack(BuildContext context) {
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

  void _handleDropGuess(BuildContext context, WidgetRef ref, String id) {
    ref.read(confessionsProvider.notifier).openGuessDrawer(id);
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      router.go(AppRoutes.confessions);
      return;
    }
    Navigator.maybeOf(context)?.maybePop();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final textTheme = Theme.of(context).textTheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final ConfessionItem? item = ref.watch(
      confessionsProvider.select((state) {
        for (final entry in state.confessions) {
          if (entry.id == widget.confessionId) {
            return entry;
          }
        }
        return null;
      }),
    );

    final customClues = item?.customClues;

    return Scaffold(
      resizeToAvoidBottomInset: true,
      backgroundColor: colors.canvas,
      body: Column(
        children: <Widget>[
          _GuessesHeader(
            guessCount: item?.guessCount ?? 0,
            onBack: () => _handleBack(context),
          ),
          Expanded(
            child: SafeArea(
              top: false,
              child: item == null
                  ? (_isLoading
                      ? const SingleChildScrollView(
                          padding: EdgeInsets.all(AppSpacing.md),
                          child: TrashlyConfessionsSkeleton(itemCount: 2),
                        )
                      : Center(
                          child: Padding(
                            padding: const EdgeInsets.all(AppSpacing.xl),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                Text(
                                  _errorMessage ?? 'Confession not found',
                                  textAlign: TextAlign.center,
                                  style: textTheme.titleMedium?.copyWith(
                                    color: colors.inkPrimary,
                                  ),
                                ),
                                const SizedBox(height: AppSpacing.md),
                                TrashlyButton(
                                  label: _errorMessage != null
                                      ? 'Retry'
                                      : 'Back to Confessions',
                                  onPressed: _errorMessage != null
                                      ? () => unawaited(_fetchDetail())
                                      : () => _handleBack(context),
                                ),
                              ],
                            ),
                          ),
                        ))
                  : LayoutBuilder(
                      builder: (context, constraints) {
                        final horizontalPadding = constraints.maxWidth >= 720
                            ? (constraints.maxWidth - 680) / 2
                            : AppSpacing.md;

                        return ListView(
                          padding: EdgeInsets.fromLTRB(
                            horizontalPadding,
                            AppSpacing.md,
                            horizontalPadding,
                            AppSpacing.xl,
                          ),
                        children: <Widget>[
                          _ConfessionSummaryCard(
                            item: item,
                            customClues: customClues,
                          ),
                          const SizedBox(height: AppSpacing.md),
                          if (item.guesses.isEmpty)
                            _GuessesEmptyState(
                              onDropGuess: () =>
                                  _handleDropGuess(context, ref, item.id),
                            )
                          else ...<Widget>[
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: <Widget>[
                                Flexible(
                                  child: Text(
                                    'RECENT GUESSES',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: textTheme.labelMedium?.copyWith(
                                      color: colors.inkMuted,
                                      fontWeight: FontWeight.w600,
                                      letterSpacing: 0.6,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.xs),
                                Text(
                                  '${item.guessCount} total',
                                  style: AppTypography.tabular(
                                    (textTheme.labelSmall ?? const TextStyle())
                                        .copyWith(color: colors.inkMuted),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            TrashlyCard(
                              backgroundColor: isDark
                                  ? AppColors.darkCardSurface
                                  : colors.surface,
                              borderColor: colors.border,
                              borderRadius: AppRadius.input,
                              padding: EdgeInsets.zero,
                              child: Column(
                                children: <Widget>[
                                  for (var i = 0;
                                      i < item.guesses.length;
                                      i++) ...<Widget>[
                                    _GuessRow(
                                      guess: item.guesses[i],
                                      highlightAvatar: i == 0,
                                    ),
                                    if (i < item.guesses.length - 1)
                                      Divider(
                                        height: 1,
                                        thickness: 1,
                                        color: colors.divider,
                                      ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ],
                      );
                    },
                  ),
              ),
          ),
        ],
      ),
    );
  }
}

class _GuessesHeader extends StatelessWidget {
  const _GuessesHeader({
    required this.guessCount,
    required this.onBack,
  });

  final int guessCount;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final textTheme = Theme.of(context).textTheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.canvas,
        border: Border(
          bottom: BorderSide(color: colors.border, width: 1),
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: SizedBox(
          height: 56,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
            child: Row(
              children: <Widget>[
                TrashlyIconButton(
                  icon: Icons.arrow_back_ios_new,
                  semanticLabel: 'Back to Confessions',
                  iconSize: 20,
                  visualSize: 40,
                  onPressed: onBack,
                ),
                Expanded(
                  child: Text(
                    'Guesses',
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.titleMedium?.copyWith(
                      color: colors.inkPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(right: AppSpacing.xs),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: isDark
                          ? AppColors.darkSurfaceElevated
                          : colors.surfaceControl,
                      borderRadius: AppRadius.fullAll,
                      border: Border.all(color: colors.border, width: 1),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      child: Text(
                        '$guessCount',
                        style: AppTypography.tabular(
                          (textTheme.labelSmall ?? const TextStyle()).copyWith(
                            color: guessCount > 0
                                ? colors.inkPrimary
                                : colors.inkMuted,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ConfessionSummaryCard extends StatelessWidget {
  const _ConfessionSummaryCard({
    required this.item,
    this.customClues,
  });

  final ConfessionItem item;
  final List<String>? customClues;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final textTheme = Theme.of(context).textTheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final clueLabels = <String>[];
    if (customClues != null) {
      clueLabels.addAll(customClues!);
    } else {
      if (item.firstLetterClue.isNotEmpty) {
        clueLabels.add('First Letter: ${item.firstLetterClue}');
      }
      if (item.branchClue.isNotEmpty) {
        clueLabels.add('Branch: ${item.branchClue}');
      }
    }

    final trimmed = item.body.trim();
    final quoted = (trimmed.startsWith('“') && trimmed.endsWith('”')) ||
            (trimmed.startsWith('"') && trimmed.endsWith('"'))
        ? trimmed
        : '“$trimmed”';

    return TrashlyCard(
      backgroundColor: isDark ? AppColors.darkCardSurface : colors.surface,
      borderColor: colors.border,
      borderRadius: AppRadius.input,
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  item.authorHandle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.labelSmall?.copyWith(
                    color: colors.inkMuted,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              DecoratedBox(
                decoration: BoxDecoration(
                  color: isDark
                      ? AppColors.darkSurfaceElevated
                      : colors.surfaceControl,
                  borderRadius: AppRadius.fullAll,
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 3,
                  ),
                  child: Text(
                    'Confession #${item.number}',
                    style: textTheme.labelSmall?.copyWith(
                      color: colors.inkMuted,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            quoted,
            style: textTheme.bodyMedium?.copyWith(
              color: colors.inkPrimary,
              height: 1.5,
            ),
          ),
          if (clueLabels.isNotEmpty) ...<Widget>[
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: <Widget>[
                for (final clue in clueLabels)
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: isDark
                          ? AppColors.darkSurfaceElevated
                          : colors.surfaceControl,
                      borderRadius: AppRadius.fullAll,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      child: Text(
                        clue,
                        style: textTheme.labelSmall?.copyWith(
                          color: colors.inkPrimary,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _GuessRow extends StatelessWidget {
  const _GuessRow({
    required this.guess,
    required this.highlightAvatar,
  });

  final ConfessionGuess guess;
  final bool highlightAvatar;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final textTheme = Theme.of(context).textTheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accentColor =
        isDark ? const Color(0xFFFB7185) : colors.roseAccent;

    return Padding(
      padding: const EdgeInsets.all(14),
      child: Row(
        children: <Widget>[
          TrashlyAvatar(
            initials: _initialsForAlias(guess.alias),
            size: 40,
            backgroundColor: highlightAvatar
                ? colors.accentRedTint
                : (isDark
                    ? AppColors.darkSurfaceElevated
                    : colors.surfaceControl),
            borderColor:
                highlightAvatar ? colors.accentRedBorder : colors.border,
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        guess.alias,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.bodySmall?.copyWith(
                          color: colors.inkPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Text(
                      guess.timeAgo,
                      style: textTheme.labelSmall?.copyWith(
                        color: colors.inkMuted,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text.rich(
                  TextSpan(
                    children: <InlineSpan>[
                      TextSpan(
                        text: 'Guessed ',
                        style: textTheme.bodySmall?.copyWith(
                          color: colors.inkMuted,
                        ),
                      ),
                      TextSpan(
                        text: guess.guessText,
                        style: textTheme.bodySmall?.copyWith(
                          color: accentColor,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _GuessesEmptyState extends StatelessWidget {
  const _GuessesEmptyState({required this.onDropGuess});

  final VoidCallback onDropGuess;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final textTheme = Theme.of(context).textTheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.xxl,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: isDark
                  ? AppColors.darkSurfaceElevated
                  : colors.surfaceControl,
              shape: BoxShape.circle,
              border: Border.all(color: colors.border, width: 1),
            ),
            child: Icon(
              Icons.help_outline,
              size: 28,
              color: colors.inkMuted,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            'No guesses yet',
            textAlign: TextAlign.center,
            style: textTheme.titleMedium?.copyWith(
              color: colors.inkPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 240),
            child: Text(
              'Be the first to drop a guess on this confession.',
              textAlign: TextAlign.center,
              style: textTheme.bodySmall?.copyWith(
                color: colors.inkMuted,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          TrashlyButton(
            label: 'Drop a guess',
            size: TrashlyButtonSize.compact,
            onPressed: onDropGuess,
          ),
        ],
      ),
    );
  }
}

String _initialsForAlias(String alias) {
  final cleaned = alias.replaceAll('#', '').trim();
  if (cleaned.isEmpty) {
    return '?';
  }
  final digits = cleaned.replaceAll(RegExp(r'\D'), '');
  if (digits.isNotEmpty) {
    return digits.length >= 2 ? digits.substring(0, 2) : digits;
  }
  return String.fromCharCodes(cleaned.runes.take(2)).toUpperCase();
}
