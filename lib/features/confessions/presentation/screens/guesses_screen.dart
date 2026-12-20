import 'dart:async' show unawaited;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/router/app_routes.dart';
import '../../../../core/session/session_provider.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/gender_required_notice.dart';
import '../../../../core/widgets/trashly_avatar.dart';
import '../../../../core/widgets/trashly_button.dart';
import '../../../../core/widgets/trashly_icon_button.dart';
import '../../../../core/widgets/trashly_skeleton.dart';
import '../../domain/models/confession_models.dart';
import '../providers/confession_provider.dart';
import '../widgets/confession_glass_style.dart';

/// View Replies / Guesses detail screen matching the Liquid Glass Dark & Light
/// View Replies templates for a single confession.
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
    final textTheme = Theme.of(context).textTheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final canvasColor = ConfessionGlassStyle.canvasColor(isDark);
    final isGenderMissing = ref.watch(
      sessionProvider.select((s) => s.isGenderMissing),
    );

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
    final showStickyCta = item != null && !isGenderMissing;
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return Scaffold(
      resizeToAvoidBottomInset: true,
      backgroundColor: canvasColor,
      body: Stack(
        children: <Widget>[
          const Positioned.fill(child: ConfessionsAmbientBackdrop()),
          Column(
            children: <Widget>[
              _GuessesGlassHeader(
                confessionNumber: item?.number,
                guessCount: item?.guessCount ?? 0,
                onBack: () => _handleBack(context),
              ),
              Expanded(
                child: SafeArea(
                  top: false,
                  bottom: !showStickyCta,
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
                                        color: ConfessionGlassStyle.inkPrimary(
                                          isDark,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: AppSpacing.md),
                                    TrashlyButton(
                                      label: _errorMessage != null
                                          ? 'Retry'
                                          : 'Back to Confessions',
                                      gradient: ConfessionGlassStyle
                                          .activeCrimsonGradient(),
                                      foregroundColor: Colors.white,
                                      borderColor:
                                          ConfessionGlassStyle.activePillBorder(
                                        isDark,
                                      ),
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
                            final horizontalPadding =
                                constraints.maxWidth >= 720
                                    ? (constraints.maxWidth - 680) / 2
                                    : AppSpacing.md;

                            return ListView(
                              padding: EdgeInsets.fromLTRB(
                                horizontalPadding,
                                AppSpacing.sm,
                                horizontalPadding,
                                (showStickyCta ? 104.0 : AppSpacing.xl) +
                                    bottomInset,
                              ),
                              children: <Widget>[
                                _ConfessionRecapCard(
                                  item: item,
                                  customClues: customClues,
                                ),
                                const SizedBox(height: 18),
                                if (item.guesses.isEmpty)
                                  isGenderMissing
                                      ? const ReadOnlyGenderBanner(
                                          message:
                                              'No guesses yet · Account gender required to drop a guess',
                                        )
                                      : _GuessesEmptyState(
                                          onDropGuess: () => _handleDropGuess(
                                            context,
                                            ref,
                                            item.id,
                                          ),
                                        )
                                else ...<Widget>[
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: <Widget>[
                                      Text(
                                        '${item.guessCount} ${item.guessCount == 1 ? 'reply' : 'replies'}',
                                        style: AppTypography.tabular(
                                          TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w700,
                                            color:
                                                ConfessionGlassStyle.inkPrimary(
                                              isDark,
                                            ),
                                          ),
                                        ),
                                      ),
                                      Text(
                                        'RECENT GUESSES',
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                          letterSpacing: 0.7,
                                          color: ConfessionGlassStyle.inkMuted(
                                            isDark,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 12),
                                  for (var i = 0;
                                      i < item.guesses.length;
                                      i++) ...<Widget>[
                                    _LiquidReplyCard(
                                      guess: item.guesses[i],
                                      paletteIndex: i,
                                    ),
                                    if (i < item.guesses.length - 1)
                                      const SizedBox(height: 12),
                                  ],
                                ],
                              ],
                            );
                          },
                        ),
                ),
              ),
            ],
          ),
          if (showStickyCta)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Container(
                padding: EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  18,
                  AppSpacing.md,
                  16 + bottomInset,
                ),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.bottomCenter,
                    end: Alignment.topCenter,
                    stops: const <double>[0.0, 0.7, 1.0],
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
                      label: 'Reply to #${item.number}',
                      isExpanded: true,
                      gradient: ConfessionGlassStyle.activeCrimsonGradient(),
                      foregroundColor: Colors.white,
                      borderColor:
                          ConfessionGlassStyle.activePillBorder(isDark),
                      trailingIcon: Icons.arrow_forward,
                      onPressed: () =>
                          _handleDropGuess(context, ref, item.id),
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

class _GuessesGlassHeader extends StatelessWidget {
  const _GuessesGlassHeader({
    required this.confessionNumber,
    required this.guessCount,
    required this.onBack,
  });

  final int? confessionNumber;
  final int guessCount;
  final VoidCallback onBack;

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
                    icon: Icons.arrow_back_ios_new,
                    semanticLabel: 'Back to Confessions',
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
                    onPressed: onBack,
                  ),
                  Expanded(
                    child: Text(
                      'Guesses',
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
                  if (confessionNumber != null) ...<Widget>[
                    ConfessionNumberPill(
                      label: '#$confessionNumber',
                      highlighted: true,
                    ),
                    const SizedBox(width: 4),
                  ],
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: isDark
                            ? Colors.white.withValues(alpha: 0.08)
                            : const Color(0xFF0B0D14).withValues(alpha: 0.06),
                        borderRadius: AppRadius.fullAll,
                        border: Border.all(
                          color: isDark
                              ? Colors.white.withValues(alpha: 0.12)
                              : Colors.transparent,
                          width: 1,
                        ),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        child: Text(
                          '$guessCount',
                          style: AppTypography.tabular(
                            TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: guessCount > 0
                                  ? inkPrimary
                                  : ConfessionGlassStyle.inkMuted(isDark),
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
      ),
    );
  }
}

class _ConfessionRecapCard extends StatelessWidget {
  const _ConfessionRecapCard({
    required this.item,
    this.customClues,
  });

  final ConfessionItem item;
  final List<String>? customClues;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final inkPrimary = ConfessionGlassStyle.inkPrimary(isDark);
    final inkMuted = ConfessionGlassStyle.inkMuted(isDark);
    final hasClues = (customClues != null && customClues!.isNotEmpty) ||
        item.firstLetterClue.isNotEmpty ||
        item.branchClue.isNotEmpty;

    return DecoratedBox(
      decoration: ConfessionGlassStyle.cardDecoration(
        isDark: isDark,
        category: item.category,
        radius: 28,
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                ConfessionAvatarCircle(
                  itemKey: 'confession:${item.id}',
                  handle: item.authorHandle,
                  initials: confessionInitials(item.authorHandle),
                  avatarEmoji: item.authorAvatarEmoji,
                  size: 36,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        item.displayHeading,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: inkPrimary,
                        ),
                      ),
                      Text(
                        '${item.genderLabel} · ${item.timeAgo}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.tabular(
                          TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                            color: inkMuted,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                ConfessionNumberPill(
                  label: 'Confession #${item.number}',
                  highlighted: item.isFeatured,
                ),
              ],
            ),
            const SizedBox(height: 14),
            if (!item.isAnonymousAuthor &&
                ConfessionTitleChip.shouldDisplay(
                  item.confessionTitle,
                )) ...<Widget>[
              ConfessionTitleChip(
                title: item.confessionTitle,
                category: item.category,
              ),
              const SizedBox(height: 10),
            ],
            Text(
              formatConfessionQuote(item.body),
              style: AppTypography.playfairQuote(
                fontSize: 18,
                color: inkPrimary,
              ).copyWith(height: 1.38, fontWeight: FontWeight.w500),
            ),
            if (hasClues) ...<Widget>[
              const SizedBox(height: 14),
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: <Widget>[
                  Text(
                    'CLUES',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.8,
                      color: inkMuted,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              ConfessionCluesWrap(item: item, customClues: customClues),
            ],
          ],
        ),
      ),
    );
  }
}

class _LiquidReplyCard extends StatelessWidget {
  const _LiquidReplyCard({
    required this.guess,
    required this.paletteIndex,
  });

  final ConfessionGuess guess;
  final int paletteIndex;

  static const List<List<Color>> _avatarGradients = <List<Color>>[
    <Color>[Color(0xFF3A47A6), Color(0xFF171D42)],
    <Color>[Color(0xFFD91E2A), Color(0xFF4F5FD9)],
    <Color>[Color(0xFF0F766E), Color(0xFF1E3A8A)],
  ];

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final inkPrimary = ConfessionGlassStyle.inkPrimary(isDark);
    final inkMuted = ConfessionGlassStyle.inkMuted(isDark);
    final inkBody = ConfessionGlassStyle.inkBody(isDark);
    final gradient = _avatarGradients[paletteIndex % _avatarGradients.length];
    final initials = _initialsForAlias(guess.alias);

    return DecoratedBox(
      decoration: ConfessionGlassStyle.cardDecoration(
        isDark: isDark,
        radius: 24,
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Container(
                  width: 32,
                  height: 32,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: gradient,
                    ),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: isDark ? 0.2 : 0.9),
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
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        guess.alias,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: inkPrimary,
                        ),
                      ),
                      Text(
                        guess.timeAgo,
                        style: AppTypography.tabular(
                          TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                            color: inkMuted,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text.rich(
              TextSpan(
                children: <InlineSpan>[
                  TextSpan(
                    text: 'Guessed ',
                    style: TextStyle(
                      fontSize: 13.5,
                      height: 1.45,
                      color: inkMuted,
                    ),
                  ),
                  TextSpan(
                    text: guess.guessText,
                    style: TextStyle(
                      fontSize: 13.5,
                      height: 1.45,
                      fontWeight: FontWeight.w600,
                      color: inkBody,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GuessesEmptyState extends StatelessWidget {
  const _GuessesEmptyState({required this.onDropGuess});

  final VoidCallback onDropGuess;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return DecoratedBox(
      decoration: ConfessionGlassStyle.cardDecoration(
        isDark: isDark,
        radius: 28,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.xl,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            TrashlyAvatar(
              initials: '?',
              size: 56,
              backgroundColor: isDark
                  ? const Color(0xFFE5232F).withValues(alpha: 0.16)
                  : const Color(0xFFFFE4E6),
              borderColor: isDark
                  ? const Color(0xFFFF5A65).withValues(alpha: 0.35)
                  : const Color(0xFFFDA4AF),
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              'No guesses yet',
              textAlign: TextAlign.center,
              style: AppTypography.playfairQuote(
                fontSize: 20,
                color: ConfessionGlassStyle.inkPrimary(isDark),
              ).copyWith(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: AppSpacing.xs),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 240),
              child: Text(
                'Be the first to drop a guess on this confession.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  color: ConfessionGlassStyle.inkMuted(isDark),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            TrashlyButton(
              label: 'Drop a guess',
              size: TrashlyButtonSize.compact,
              gradient: ConfessionGlassStyle.activeCrimsonGradient(),
              foregroundColor: Colors.white,
              borderColor: ConfessionGlassStyle.activePillBorder(isDark),
              onPressed: onDropGuess,
            ),
          ],
        ),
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
