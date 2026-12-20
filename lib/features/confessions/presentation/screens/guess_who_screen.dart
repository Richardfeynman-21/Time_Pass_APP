import 'dart:async' show unawaited;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/router/app_routes.dart';
import '../../../../core/session/session_provider.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/gender_required_notice.dart';
import '../../../../core/widgets/stitch_toast.dart';
import '../../../../core/widgets/trashly_action_sheet.dart';
import '../../../../core/widgets/trashly_button.dart';
import '../../../../core/widgets/trashly_chrome_visibility.dart';
import '../../../../core/widgets/trashly_logo.dart';
import '../../../../core/widgets/trashly_shell_scaffold.dart';
import '../../../../core/widgets/trashly_skeleton.dart';
import '../../domain/models/confession_models.dart';
import '../providers/confession_provider.dart';
import '../widgets/confession_card.dart';
import '../widgets/confession_glass_style.dart';
import 'guesses_screen.dart';
import 'new_confession_screen.dart';

/// Feature 7: Guess Who Confessions stream replicating Stitch 03 (Light) and
/// 47 (Dark) with sticky header, decryption pool sub-header, clue cards,
/// inline anonymized guess drawers, and routes to Guesses & New Confession.
class GuessWhoScreen extends ConsumerStatefulWidget {
  const GuessWhoScreen({super.key});

  @override
  ConsumerState<GuessWhoScreen> createState() => _GuessWhoScreenState();
}

class _GuessWhoScreenState extends ConsumerState<GuessWhoScreen> {
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(ref.read(confessionsProvider.notifier).ensureLoaded());
    });
  }

  @override
  void dispose() {
    _scrollController
      ..removeListener(_onScroll)
      ..dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final position = _scrollController.position;
    if (position.pixels >= position.maxScrollExtent - 240) {
      unawaited(ref.read(confessionsProvider.notifier).loadMore());
    }
  }

  void _openNewConfession(BuildContext context) {
    if (ref.read(sessionProvider).isGenderMissing) {
      showStitchToast(
        context,
        'Account gender is required to post confessions. View-only mode is active.',
        icon: Icons.visibility_outlined,
      );
      return;
    }
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      unawaited(router.push(AppRoutes.confessionNew));
      return;
    }
    unawaited(
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => const NewConfessionScreen(),
        ),
      ),
    );
  }

  void _openGuesses(BuildContext context, String confessionId) {
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      unawaited(router.push(AppRoutes.confessionGuessesPath(confessionId)));
      return;
    }
    unawaited(
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => GuessesScreen(confessionId: confessionId),
        ),
      ),
    );
  }

  void _copyConfessionLink(BuildContext context, ConfessionItem item) {
    final shareUrl =
        'https://trashly.app${AppRoutes.confessionGuessesPath(item.id)}';
    unawaited(Clipboard.setData(ClipboardData(text: shareUrl)));
    showStitchToast(
      context,
      'Confession link copied to clipboard',
      icon: Icons.link,
    );
  }

  Future<void> _showReportConfessionSheet(
    BuildContext context,
    ConfessionItem item,
  ) async {
    const reasons = <(String, String, String, IconData)>[
      (
        'harassment',
        'Harassment or bullying',
        'Targeted abuse, threats, or hate speech',
        Icons.gpp_maybe_outlined,
      ),
      (
        'doxxing',
        'Doxxing / personal information',
        'Real names, phone numbers, or roll IDs',
        Icons.visibility_off_outlined,
      ),
      (
        'spam',
        'Spam or misleading',
        'Scams, repetition, or promo links',
        Icons.report_gmailerrorred_outlined,
      ),
      (
        'other',
        'Other campus guideline violation',
        'Something else that needs review',
        Icons.flag_outlined,
      ),
    ];
    final selected = await showTrashlySheet<String>(
      context: context,
      title: 'Report Confession',
      subtitle: 'Select why confession #${item.number} should be reviewed',
      builder: (sheetContext) {
        return TrashlyActionSheetContent(
          actions: <TrashlyActionItem>[
            for (final (code, label, subtitle, icon) in reasons)
              TrashlyActionItem(
                icon: icon,
                label: label,
                subtitle: subtitle,
                tone: TrashlyActionTone.destructive,
                showChevron: true,
                onTap: () => Navigator.of(sheetContext).pop(code),
              ),
          ],
        );
      },
    );
    if (selected == null || !context.mounted) return;
    final err = await ref
        .read(confessionsProvider.notifier)
        .reportConfession(item.id, reason: selected);
    if (!context.mounted) return;
    showStitchToast(
      context,
      err ?? 'Report submitted for campus review',
      icon: err != null ? Icons.error_outline : Icons.flag_outlined,
      iconColor: err != null ? context.trashlyColors.error : null,
    );
  }

  void _showConfessionOptions(BuildContext context, ConfessionItem item) {
    unawaited(
      showTrashlyActionSheet<void>(
        context: context,
        title: 'Confession Options',
        subtitle: 'Confession #${item.number}',
        actions: <TrashlyActionItem>[
          TrashlyActionItem(
            icon: Icons.chat_bubble_outline_rounded,
            label: 'View Replies',
            subtitle:
                '${item.guessCount} ${item.guessCount == 1 ? 'guess' : 'guesses'} dropped',
            onTap: () {
              Navigator.of(context, rootNavigator: true).pop();
              _openGuesses(context, item.id);
            },
          ),
          TrashlyActionItem(
            icon: Icons.link_rounded,
            label: 'Copy Confession Link',
            subtitle: 'Copy shareable link to clipboard',
            onTap: () {
              Navigator.of(context, rootNavigator: true).pop();
              _copyConfessionLink(context, item);
            },
          ),
        ],
        destructiveActions: <TrashlyActionItem>[
          TrashlyActionItem(
            icon: Icons.flag_outlined,
            label: 'Report Confession',
            subtitle: 'Flag for campus moderation',
            tone: TrashlyActionTone.destructive,
            showChevron: true,
            onTap: () {
              Navigator.of(context, rootNavigator: true).pop();
              unawaited(_showReportConfessionSheet(context, item));
            },
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final state = ref.watch(confessionsProvider);
    final filteredConfessions = state.filteredConfessions;
    final notifier = ref.read(confessionsProvider.notifier);
    final isGenderMissing = ref.watch(
      sessionProvider.select((s) => s.isGenderMissing),
    );
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final hasFloatingNav =
        MediaQuery.sizeOf(context).width < 600.0 &&
            context.findAncestorWidgetOfExactType<TrashlyShellScaffold>() !=
                null;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final bottomListPadding =
        (hasFloatingNav ? 172.0 : 96.0) + bottomInset;
    final fabBg =
        isDark ? AppColors.darkPrimaryAccent : AppColors.lightBrandRed;

    final Widget postFab = Semantics(
      button: true,
      label: 'Post confession',
      child: SizedBox(
        width: 56,
        height: 56,
        child: FloatingActionButton(
          heroTag: 'confessions_post_fab',
          elevation: 2,
          focusElevation: 2,
          hoverElevation: 2,
          highlightElevation: 4,
          backgroundColor: fabBg,
          foregroundColor: Colors.white,
          tooltip: 'Post confession',
          shape: const CircleBorder(),
          onPressed: () => _openNewConfession(context),
          child: const Icon(Icons.add, size: 28),
        ),
      ),
    );

    return Scaffold(
      resizeToAvoidBottomInset: true,
      backgroundColor: ConfessionGlassStyle.canvasColor(isDark),
      body: TrashlyAutoHideChromeHost(
        child: Stack(
          children: <Widget>[
            Positioned.fill(
              child: Column(
                children: <Widget>[
                  const _GuessWhoStickyHeader(),
                  Expanded(
                    child: Stack(
                      children: <Widget>[
                        const Positioned.fill(
                          child: ConfessionsAmbientBackdrop(),
                        ),
                        SafeArea(
                          top: false,
                          bottom: false,
                          child: LayoutBuilder(
                            builder: (context, constraints) {
                              final horizontalPadding =
                                  constraints.maxWidth >= 720
                                      ? (constraints.maxWidth - 680) / 2
                                      : AppSpacing.screenMargin;

                              return RefreshIndicator(
                                onRefresh: () =>
                                    notifier.loadConfessions(refresh: true),
                                child: CustomScrollView(
                                  controller: _scrollController,
                                  scrollCacheExtent:
                                      const ScrollCacheExtent.pixels(600),
                                  physics:
                                      const AlwaysScrollableScrollPhysics(),
                                  slivers: <Widget>[
                                    if (isGenderMissing)
                                      SliverPadding(
                                        padding: EdgeInsets.fromLTRB(
                                          horizontalPadding,
                                          AppSpacing.sm,
                                          horizontalPadding,
                                          AppSpacing.xxs,
                                        ),
                                        sliver: const SliverToBoxAdapter(
                                          child: ReadOnlyGenderBanner(
                                            message:
                                                'View-only mode · Account gender required to post confessions',
                                          ),
                                        ),
                                      ),
                                    SliverPadding(
                                      padding: const EdgeInsets.only(
                                        top: AppSpacing.xs,
                                      ),
                                      sliver: SliverToBoxAdapter(
                                        child: ConfessionCategoryFilterBar(
                                          activeCategory: state.activeCategory,
                                          horizontalPadding: horizontalPadding,
                                          onSelected: notifier.setCategory,
                                        ),
                                      ),
                                    ),
                                    SliverPadding(
                                      padding: EdgeInsets.fromLTRB(
                                        horizontalPadding,
                                        AppSpacing.sm,
                                        horizontalPadding,
                                        bottomListPadding,
                                      ),
                                      sliver: filteredConfessions.isEmpty
                                          ? SliverToBoxAdapter(
                                              child: state.confessions.isEmpty
                                                  ? ((!state.hasInitialized ||
                                                              state.isLoading) &&
                                                          state.errorMessage ==
                                                              null
                                                      ? const TrashlyConfessionsSkeleton()
                                                      : Padding(
                                                          padding:
                                                              const EdgeInsets
                                                                  .symmetric(
                                                            vertical:
                                                                AppSpacing.xl,
                                                          ),
                                                          child: Column(
                                                            children: <Widget>[
                                                              Text(
                                                                state.errorMessage ??
                                                                    'No campus confessions yet. Be the first!',
                                                                textAlign:
                                                                    TextAlign
                                                                        .center,
                                                                style: Theme.of(
                                                                        context)
                                                                    .textTheme
                                                                    .bodyMedium
                                                                    ?.copyWith(
                                                                  color:
                                                                      ConfessionGlassStyle
                                                                          .inkMuted(
                                                                    isDark,
                                                                  ),
                                                                ),
                                                              ),
                                                              if (state
                                                                      .errorMessage !=
                                                                  null) ...<Widget>[
                                                                const SizedBox(
                                                                  height:
                                                                      AppSpacing
                                                                          .sm,
                                                                ),
                                                                TrashlyButton(
                                                                  label: 'Retry',
                                                                  size: TrashlyButtonSize
                                                                      .compact,
                                                                  onPressed: () =>
                                                                      unawaited(
                                                                    notifier
                                                                        .loadConfessions(
                                                                      refresh:
                                                                          true,
                                                                    ),
                                                                  ),
                                                                ),
                                                              ],
                                                            ],
                                                          ),
                                                        ))
                                                  : _ConfessionsCategoryEmptyCard(
                                                      categoryLabel: state
                                                          .activeCategory.label,
                                                      showPostAction:
                                                          !isGenderMissing,
                                                      onActionPressed: () =>
                                                          _openNewConfession(
                                                        context,
                                                      ),
                                                    ),
                                            )
                                          : SliverList.separated(
                                              itemCount:
                                                  filteredConfessions.length +
                                                      (state.hasMore ||
                                                              state.isLoadingMore
                                                          ? 1
                                                          : 0),
                                              separatorBuilder:
                                                  (context, index) =>
                                                      const SizedBox(
                                                height: AppSpacing.md,
                                              ),
                                              itemBuilder: (context, index) {
                                                if (index ==
                                                    filteredConfessions
                                                        .length) {
                                                  return Center(
                                                    child: state.isLoadingMore
                                                        ? const CircularProgressIndicator(
                                                            strokeWidth: 2,
                                                          )
                                                        : TrashlyButton(
                                                            label: 'Load more',
                                                            variant:
                                                                TrashlyButtonVariant
                                                                    .subtle,
                                                            size:
                                                                TrashlyButtonSize
                                                                    .compact,
                                                            backgroundColor:
                                                                ConfessionGlassStyle
                                                                    .subtlePillBg(
                                                              isDark,
                                                            ),
                                                            foregroundColor:
                                                                ConfessionGlassStyle
                                                                    .inkPrimary(
                                                              isDark,
                                                            ),
                                                            borderColor:
                                                                ConfessionGlassStyle
                                                                    .subtlePillBorder(
                                                              isDark,
                                                            ),
                                                            onPressed: () =>
                                                                unawaited(
                                                              notifier
                                                                  .loadMore(),
                                                            ),
                                                          ),
                                                  );
                                                }
                                                final item =
                                                    filteredConfessions[index];
                                                return ConfessionCard(
                                                  key: ValueKey<String>(item.id),
                                                  item: item,
                                                  customClues: item.customClues,
                                                  canDropGuess:
                                                      !isGenderMissing,
                                                  isDrawerOpen:
                                                      !isGenderMissing &&
                                                          state
                                                                  .expandedGuessCardId ==
                                                              item.id,
                                                  onToggleDrawer: () =>
                                                      notifier
                                                          .toggleGuessDrawer(
                                                    item.id,
                                                  ),
                                                  onViewGuesses: () =>
                                                      _openGuesses(
                                                    context,
                                                    item.id,
                                                  ),
                                                  onSubmitGuess: (rawGuess) =>
                                                      notifier.submitGuess(
                                                    confessionId: item.id,
                                                    rawGuess: rawGuess,
                                                  ),
                                                  onMoreOptions: () =>
                                                      _showConfessionOptions(
                                                    context,
                                                    item,
                                                  ),
                                                );
                                              },
                                            ),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (!isGenderMissing)
              Builder(
                builder: (chromeContext) {
                  final isChromeVisible =
                      TrashlyChromeVisibilityScope.isVisibleOf(chromeContext);
                  final fabBottom =
                      (hasFloatingNav && isChromeVisible
                              ? 94.0
                              : AppSpacing.lg) +
                          bottomInset;
                  return AnimatedPositioned(
                    duration: reduceMotion
                        ? Duration.zero
                        : const Duration(milliseconds: 220),
                    curve: Curves.easeOutCubic,
                    right: AppSpacing.md,
                    bottom: fabBottom,
                    child: postFab,
                  );
                },
              ),
          ],
        ),
      ),
    );
  }
}

class _ConfessionsCategoryEmptyCard extends StatelessWidget {
  const _ConfessionsCategoryEmptyCard({
    required this.categoryLabel,
    required this.showPostAction,
    required this.onActionPressed,
  });

  final String categoryLabel;
  final bool showPostAction;
  final VoidCallback onActionPressed;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return DecoratedBox(
      decoration: ConfessionGlassStyle.cardDecoration(
        isDark: isDark,
        radius: 28,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isDark
                    ? const Color(0xFFE5232F).withValues(alpha: 0.16)
                    : const Color(0xFFFFE4E6),
                border: Border.all(
                  color: isDark
                      ? const Color(0xFFFF5A65).withValues(alpha: 0.35)
                      : const Color(0xFFFDA4AF),
                  width: 1,
                ),
              ),
              child: Icon(
                Icons.theater_comedy,
                size: 28,
                color: isDark
                    ? const Color(0xFFFF6B74)
                    : const Color(0xFFB91C1C),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Quiet night in $categoryLabel',
              textAlign: TextAlign.center,
              style: AppTypography.playfairQuote(
                fontSize: 21,
                color: ConfessionGlassStyle.inkPrimary(isDark),
              ).copyWith(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 6),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 260),
              child: Text(
                'No confessions here yet tonight. Start the wave anonymously.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13.5,
                  height: 1.45,
                  color: ConfessionGlassStyle.inkMuted(isDark),
                ),
              ),
            ),
            if (showPostAction) ...<Widget>[
              const SizedBox(height: 14),
              TrashlyButton(
                label: 'Confess',
                size: TrashlyButtonSize.compact,
                gradient: ConfessionGlassStyle.activeCrimsonGradient(),
                foregroundColor: Colors.white,
                borderColor: ConfessionGlassStyle.activePillBorder(isDark),
                onPressed: onActionPressed,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _GuessWhoStickyHeader extends StatelessWidget {
  const _GuessWhoStickyHeader();

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textTheme = Theme.of(context).textTheme;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: isDark ? colors.canvas : null,
        gradient: isDark
            ? null
            : LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: <Color>[
                  AppColors.lightPurpleTint,
                  colors.surface,
                ],
              ),
        border: Border(
          bottom: BorderSide(
            color: isDark
                ? colors.border
                : AppColors.lightPurple.withValues(alpha: 0.22),
            width: 1,
          ),
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: TrashlyAutoHideHeader(
          child: SizedBox(
            height: 56,
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.screenMargin,
              ),
              child: Row(
                children: <Widget>[
                  const TrashlyLogoMark(size: 36),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: Text(
                      'Confessions',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.titleMedium?.copyWith(
                        color: colors.inkPrimary,
                        fontWeight: FontWeight.w600,
                        letterSpacing: -0.2,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  const StitchProfileHeaderButton(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
