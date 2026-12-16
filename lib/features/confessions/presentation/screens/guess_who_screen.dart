import 'dart:async' show unawaited;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/router/app_routes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/trashly_button.dart';
import '../../../../core/widgets/trashly_chrome_visibility.dart';
import '../../../../core/widgets/trashly_logo.dart';
import '../../../../core/widgets/trashly_pulse_dot.dart';
import '../../../../core/widgets/trashly_shell_scaffold.dart';
import '../../../../core/widgets/trashly_skeleton.dart';
import '../providers/confession_provider.dart';
import '../widgets/confession_card.dart';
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

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final state = ref.watch(confessionsProvider);
    final notifier = ref.read(confessionsProvider.notifier);
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final bottomListPadding =
        (MediaQuery.sizeOf(context).width < 600.0 ? 112.0 : AppSpacing.xl) +
            bottomInset;

    return Scaffold(
      resizeToAvoidBottomInset: true,
      backgroundColor: colors.canvas,
      body: TrashlyAutoHideChromeHost(
        child: Column(
          children: <Widget>[
            const _GuessWhoStickyHeader(),
            Expanded(
              child: SafeArea(
                top: false,
                bottom: false,
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final horizontalPadding = constraints.maxWidth >= 720
                        ? (constraints.maxWidth - 680) / 2
                        : AppSpacing.screenMargin;

                    return RefreshIndicator(
                      onRefresh: () => notifier.loadConfessions(refresh: true),
                      child: ListView.separated(
                        controller: _scrollController,
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: EdgeInsets.fromLTRB(
                          horizontalPadding,
                          AppSpacing.md,
                          horizontalPadding,
                          bottomListPadding,
                        ),
                      itemCount: state.confessions.isEmpty
                          ? 2
                          : state.confessions.length +
                              1 +
                              (state.hasMore || state.isLoadingMore ? 1 : 0),
                      separatorBuilder: (context, index) =>
                          const SizedBox(height: AppSpacing.md),
                      itemBuilder: (context, index) {
                        if (index == 0) {
                          return _GuessWhoSubHeader(
                            onPostPressed: () => _openNewConfession(context),
                          );
                        }
                        if (state.confessions.isEmpty) {
                          if ((!state.hasInitialized || state.isLoading) &&
                              state.errorMessage == null) {
                            return const TrashlyConfessionsSkeleton();
                          }
                          return Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: AppSpacing.xl,
                            ),
                            child: Column(
                              children: <Widget>[
                                Text(
                                  state.errorMessage ??
                                      'No campus confessions yet. Be the first!',
                                  textAlign: TextAlign.center,
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodyMedium
                                      ?.copyWith(color: colors.inkMuted),
                                ),
                                if (state.errorMessage != null) ...<Widget>[
                                  const SizedBox(height: AppSpacing.sm),
                                  TrashlyButton(
                                    label: 'Retry',
                                    size: TrashlyButtonSize.compact,
                                    onPressed: () => unawaited(
                                      notifier.loadConfessions(refresh: true),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          );
                        }
                        if (index == state.confessions.length + 1) {
                          return Center(
                            child: state.isLoadingMore
                                ? const CircularProgressIndicator(strokeWidth: 2)
                                : TrashlyButton(
                                    label: 'Load more',
                                    variant: TrashlyButtonVariant.subtle,
                                    size: TrashlyButtonSize.compact,
                                    onPressed: () => unawaited(notifier.loadMore()),
                                  ),
                          );
                        }
                        final item = state.confessions[index - 1];
                        return ConfessionCard(
                          key: ValueKey<String>(item.id),
                          item: item,
                          customClues: item.customClues,
                          isDrawerOpen: state.expandedGuessCardId == item.id,
                          onToggleDrawer: () =>
                              notifier.toggleGuessDrawer(item.id),
                          onViewGuesses: () => _openGuesses(context, item.id),
                          onSubmitGuess: (rawGuess) => notifier.submitGuess(
                            confessionId: item.id,
                            rawGuess: rawGuess,
                          ),
                        );
                      },
                    ),
                  );
                },
              ),
              ),
            ),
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
                      'Guess Who Confessions',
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

class _GuessWhoSubHeader extends StatelessWidget {
  const _GuessWhoSubHeader({required this.onPostPressed});

  final VoidCallback onPostPressed;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final textTheme = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xxs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Guess Who',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.headlineSmall?.copyWith(
                    color: colors.inkPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Row(
                  children: <Widget>[
                    TrashlyPulseDot(
                      color: colors.accentGreen,
                      size: 8,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Anonymous Campus Clues',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.labelSmall?.copyWith(
                          color: colors.inkMuted,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          TrashlyButton(
            label: 'Post',
            leadingIcon: Icons.add,
            size: TrashlyButtonSize.compact,
            onPressed: onPostPressed,
          ),
        ],
      ),
    );
  }
}
