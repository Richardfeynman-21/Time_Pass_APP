import 'dart:async' show unawaited;
import 'dart:io' show Platform;
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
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
import '../../../../core/widgets/trashly_chrome_visibility.dart';
import '../../../../core/widgets/trashly_logo.dart';
import '../../../../core/widgets/trashly_shell_scaffold.dart';
import '../../../profile/presentation/providers/profile_provider.dart';
import '../../domain/models/connect_models.dart';
import '../providers/connect_provider.dart';
import '../widgets/connect_action_dock.dart';
import '../widgets/connect_deck_gate_view.dart';
import '../widgets/connect_deck_loading_view.dart';
import '../widgets/connect_empty_state.dart';
import '../widgets/connect_profile_card.dart';
import '../widgets/connect_sheets.dart';
import 'connect_requests_screen.dart';
import 'mutual_match_screen.dart';

bool get _isFlutterTest =>
    !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');

/// Campus Connect match discovery screen (`/connect`) styled with Stitch
/// Liquid Glass Light & Dark cards while keeping the existing top header bar.
class CampusConnectScreen extends ConsumerStatefulWidget {
  const CampusConnectScreen({super.key});

  @override
  ConsumerState<CampusConnectScreen> createState() =>
      _CampusConnectScreenState();
}

class _CampusConnectScreenState extends ConsumerState<CampusConnectScreen>
    with TickerProviderStateMixin {
  late final AnimationController _swipeController;
  late final AnimationController _snapBackController;
  double _swipeDirection = 0; // -1 left (pass), +1 right (like)
  double _dragOffset = 0;
  double _snapStartOffset = 0;
  bool _isAnimatingOut = false;
  bool _coachVisible = true;

  @override
  void initState() {
    super.initState();
    _swipeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 240),
    );
    _snapBackController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 180),
    )..addListener(() {
        if (!mounted) return;
        final t = Curves.easeOutCubic.transform(_snapBackController.value);
        setState(() {
          _dragOffset = _snapStartOffset * (1.0 - t);
        });
      });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(() async {
        if (ref.read(sessionProvider).status == SessionStatus.unknown) {
          await ref.read(profileProvider.notifier).refreshProfile();
          if (!mounted) return;
        }
        if (!ref.read(sessionProvider).isGenderMissing &&
            ref.read(profileProvider).hasConfiguredDeck) {
          await ref.read(connectProvider.notifier).ensureLoaded();
        }
      }());
    });
  }

  @override
  void dispose() {
    _swipeController.dispose();
    _snapBackController.dispose();
    super.dispose();
  }

  void _clearSnackBars(BuildContext context) {
    ScaffoldMessenger.maybeOf(context)?.clearSnackBars();
  }

  void _dismissCoach() {
    if (_coachVisible && mounted) {
      setState(() => _coachVisible = false);
    }
  }

  void _handleBack(BuildContext context) {
    _clearSnackBars(context);
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      if (router.canPop()) {
        router.pop();
      } else {
        router.go(AppRoutes.messages);
      }
      return;
    }
    Navigator.maybePop(context);
  }

  void _handleOpenMessages(BuildContext context, {String? chatId}) {
    _clearSnackBars(context);
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      if (chatId != null) {
        unawaited(router.push(AppRoutes.chatRevealPath(chatId)));
      } else {
        router.go(AppRoutes.messages);
      }
      return;
    }
    unawaited(showConnectPreferencesSheet(context));
  }

  void _openRequestsScreen(BuildContext context) {
    _clearSnackBars(context);
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      unawaited(router.push(AppRoutes.connectRequests));
      return;
    }
    unawaited(
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => const ConnectRequestsScreen(),
        ),
      ),
    );
  }

  Future<void> _openOptionsSheet(
    BuildContext context,
    ConnectProfile profile,
  ) async {
    final action = await showConnectOptionsSheet(
      context,
      profile: profile,
    );
    if (action == null || !context.mounted) return;

    final notifier = ref.read(connectProvider.notifier);
    switch (action) {
      case ConnectProfileOption.hide:
        final hidden = await notifier.hideActiveProfile();
        if (hidden != null && context.mounted) {
          showStitchToast(context, 'Hidden ${hidden.handle} from your deck');
        }
      case ConnectProfileOption.report:
        final reported = await notifier.reportActiveProfile();
        if (reported != null && context.mounted) {
          showStitchToast(
            context,
            'Reported ${reported.handle} for review',
            icon: Icons.flag_outlined,
          );
        }
    }
  }

  Future<void> _handlePass() async {
    if (_isAnimatingOut) return;
    _dismissCoach();
    if (!_isFlutterTest) {
      setState(() {
        _isAnimatingOut = true;
        _swipeDirection = -1;
      });
      await _swipeController.forward(from: 0);
      if (!mounted) return;
    }

    final passed = await ref.read(connectProvider.notifier).passActiveProfile();
    _swipeController.reset();
    if (!mounted) return;
    setState(() {
      _isAnimatingOut = false;
      _dragOffset = 0;
      _swipeDirection = 0;
    });

    if (passed != null) {
      showStitchToast(context, 'Passed on ${passed.handle}');
    }
  }

  Future<void> _handleLike() async {
    if (_isAnimatingOut) return;
    _dismissCoach();
    if (!_isFlutterTest) {
      setState(() {
        _isAnimatingOut = true;
        _swipeDirection = 1;
      });
      await _swipeController.forward(from: 0);
      if (!mounted) return;
    }

    final result = await ref.read(connectProvider.notifier).likeActiveProfile();
    _swipeController.reset();
    if (!mounted) return;
    setState(() {
      _isAnimatingOut = false;
      _dragOffset = 0;
      _swipeDirection = 0;
    });

    final liked = result.profile;
    if (liked == null) return;

    if (result.isMutualMatch) {
      unawaited(
        showMutualMatchScreen(
          context,
          profile: liked,
          onMessagePressed: () =>
              _handleOpenMessages(context, chatId: result.conversation?.id),
        ),
      );
    } else {
      showStitchToast(
        context,
        'Liked ${liked.handle}',
        icon: Icons.favorite,
      );
    }
  }

  void _handleCardDragUpdate(DragUpdateDetails details) {
    if (_isAnimatingOut) return;
    _dismissCoach();
    _snapBackController.stop();
    setState(() {
      _dragOffset = (_dragOffset + details.delta.dx).clamp(-180.0, 180.0);
    });
  }

  void _handleCardDragEnd(DragEndDetails details) {
    if (_isAnimatingOut) return;
    final vx = details.primaryVelocity ?? 0.0;
    if (_dragOffset > 90 || vx > 380) {
      unawaited(HapticFeedback.mediumImpact());
      unawaited(_handleLike());
      return;
    }
    if (_dragOffset < -90 || vx < -380) {
      unawaited(HapticFeedback.lightImpact());
      unawaited(_handlePass());
      return;
    }
    _snapStartOffset = _dragOffset;
    _snapBackController
      ..reset()
      ..forward();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<bool>(
      profileProvider.select((p) => p.hasConfiguredDeck),
      (previous, next) {
        if (previous != true &&
            next == true &&
            !ref.read(sessionProvider).isGenderMissing &&
            ref.read(connectProvider).profiles.isEmpty &&
            !ref.read(connectProvider).isLoading) {
          unawaited(ref.read(connectProvider.notifier).loadDeck());
        }
      },
    );

    final isGenderMissing = ref.watch(
      sessionProvider.select((s) => s.isGenderMissing),
    );
    final hasConfiguredDeck = ref.watch(
      profileProvider.select((p) => p.hasConfiguredDeck),
    );
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final canvasColor =
        isDark ? const Color(0xFF07080D) : const Color(0xFFF4F5F9);
    final state = ref.watch(connectProvider);
    final activeProfile = state.activeProfile;
    final deckProfiles = state.visibleDeck;
    final peekingMid = deckProfiles.length > 1 ? deckProfiles[1] : null;
    final peekingBack = deckProfiles.length > 2 ? deckProfiles[2] : null;

    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) {
          _clearSnackBars(context);
        }
      },
      child: Scaffold(
        backgroundColor: canvasColor,
        resizeToAvoidBottomInset: true,
        body: SafeArea(
          child: TrashlyAutoHideChromeHost(
            child: Column(
              children: <Widget>[
                // Keep existing top header bar intact.
                TrashlyAutoHideHeader(
                  child: _ConnectTopBar(
                    isDark: isDark,
                    canvasColor: canvasColor,
                    onBack: () => _handleBack(context),
                  ),
                ),
                Expanded(
                  child: Stack(
                    children: <Widget>[
                      Positioned.fill(
                        child: _ConnectAmbientOrbs(isDark: isDark),
                      ),
                      SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(
                          AppSpacing.md,
                          AppSpacing.md,
                          AppSpacing.md,
                          AppSpacing.xxl,
                        ),
                        child: Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 380),
                            child: isGenderMissing
                                ? GenderRequiredGateView(
                                    featureTitle: 'Campus Connect Deck',
                                    actionLabel: 'Back to Campus Feed',
                                    onAction: () {
                                      final router = GoRouter.maybeOf(context);
                                      if (router != null) {
                                        router.go(AppRoutes.feed);
                                      } else {
                                        Navigator.of(context).maybePop();
                                      }
                                    },
                                  )
                                : !hasConfiguredDeck
                                ? const ConnectDeckGateView(
                                    featureTitle: 'Campus Connect',
                                    description:
                                        'Create your Match Deck with a lead prompt and vibe chips before viewing other campus profiles.',
                                  )
                                : Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: <Widget>[
                                      // Sub-header row: Connect + Sparks tonight chip
                                      Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 4,
                                        ),
                                        child: Row(
                                          children: <Widget>[
                                            Expanded(
                                              child: Text(
                                                'Connect',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style:
                                                    AppTypography.plusJakarta(
                                                  fontSize: 24,
                                                  fontWeight: FontWeight.w800,
                                                  letterSpacing: -0.6,
                                                  color: isDark
                                                      ? const Color(0xFFF5F7FA)
                                                      : const Color(0xFF0E1117),
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: AppSpacing.xs),
                                            _LiveSparksGlassBadge(
                                              isDark: isDark,
                                              matchesTonight:
                                                  state.matchesTonight,
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(height: 10),
                                      _ConnectRequestsPillButton(
                                        key: const ValueKey<String>(
                                          'connect_requests_button',
                                        ),
                                        requestsCount: state.requestsCount,
                                        isDark: isDark,
                                        onPressed: () =>
                                            _openRequestsScreen(context),
                                      ),
                                      const SizedBox(height: 14),

                                      // Stacked Peeking Deck + Active Card
                                      if (state.isLoading &&
                                          activeProfile == null)
                                        const ConnectDeckLoadingView()
                                      else if (activeProfile != null)
                                        Padding(
                                          padding: const EdgeInsets.only(
                                            bottom: 18,
                                          ),
                                          child: Stack(
                                            clipBehavior: Clip.none,
                                            children: <Widget>[
                                              if (peekingBack != null)
                                                Positioned(
                                                  left: 18,
                                                  right: 18,
                                                  bottom: -16,
                                                  height: 90,
                                                  child: IgnorePointer(
                                                    child: Transform.rotate(
                                                      angle: -2.0 *
                                                          math.pi /
                                                          180,
                                                      child: _PeekingDeckLayer(
                                                        isDark: isDark,
                                                        opacity: 0.55,
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                              if (peekingMid != null ||
                                                  deckProfiles.length == 1)
                                                Positioned(
                                                  left: 9,
                                                  right: 9,
                                                  bottom: -8,
                                                  height: 90,
                                                  child: IgnorePointer(
                                                    child: Transform.rotate(
                                                      angle: 1.8 *
                                                          math.pi /
                                                          180,
                                                      child: _PeekingDeckLayer(
                                                        isDark: isDark,
                                                        opacity: 0.84,
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                              AnimatedBuilder(
                                                animation: _swipeController,
                                                builder: (context, child) {
                                                  final t = Curves.easeOut
                                                      .transform(
                                                    _swipeController.value,
                                                  );
                                                  final dx = _dragOffset +
                                                      (_swipeDirection *
                                                          280 *
                                                          t);
                                                  final rot = ((_dragOffset /
                                                              300.0) *
                                                          (10 * math.pi / 180)) +
                                                      (_swipeDirection *
                                                          (12 * math.pi / 180) *
                                                          t);
                                                  return Opacity(
                                                    opacity: (1.0 - t)
                                                        .clamp(0.0, 1.0),
                                                    child: Transform.translate(
                                                      offset: Offset(dx, 0),
                                                      child: Transform.rotate(
                                                        angle: rot,
                                                        child: child,
                                                      ),
                                                    ),
                                                  );
                                                },
                                                child: GestureDetector(
                                                  onHorizontalDragUpdate:
                                                      _handleCardDragUpdate,
                                                  onHorizontalDragEnd:
                                                      _handleCardDragEnd,
                                                  child: Stack(
                                                    children: <Widget>[
                                                      AnimatedSwitcher(
                                                        duration:
                                                            const Duration(
                                                          milliseconds: 220,
                                                        ),
                                                        child: KeyedSubtree(
                                                          key: ValueKey<String>(
                                                            activeProfile.id,
                                                          ),
                                                          child:
                                                              ConnectProfileCard(
                                                            profile:
                                                                activeProfile,
                                                            onMorePressed: () =>
                                                                _openOptionsSheet(
                                                              context,
                                                              activeProfile,
                                                            ),
                                                          ),
                                                        ),
                                                      ),
                                                      if (_dragOffset.abs() >
                                                          14)
                                                        Positioned(
                                                          top: 24,
                                                          left: _dragOffset > 0
                                                              ? 22
                                                              : null,
                                                          right: _dragOffset < 0
                                                              ? 22
                                                              : null,
                                                          child: IgnorePointer(
                                                            child: Opacity(
                                                              opacity:
                                                                  (_dragOffset
                                                                              .abs() /
                                                                          90.0)
                                                                      .clamp(
                                                                0.0,
                                                                1.0,
                                                              ),
                                                              child:
                                                                  _SwipeStampBadge(
                                                                isLike:
                                                                    _dragOffset >
                                                                        0,
                                                                isDark: isDark,
                                                              ),
                                                            ),
                                                          ),
                                                        ),
                                                    ],
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        )
                                      else
                                        KeyedSubtree(
                                          key: const ValueKey<String>(
                                            'connect_empty_state',
                                          ),
                                          child: ConnectEmptyState(
                                            selectedFilter:
                                                state.selectedFilter,
                                            onReviewProfiles: () => unawaited(
                                              ref
                                                  .read(
                                                    connectProvider.notifier,
                                                  )
                                                  .resetDeck(),
                                            ),
                                            onOpenMessages: () =>
                                                _handleOpenMessages(context),
                                          ),
                                        ),

                                      if (activeProfile != null) ...<Widget>[
                                        if (_coachVisible) ...<Widget>[
                                          const SizedBox(height: 6),
                                          Center(
                                            child: Semantics(
                                              button: true,
                                              label:
                                                  'Dismiss swipe hint: Swipe right to like, left to pass',
                                              child: Material(
                                                color: Colors.transparent,
                                                child: InkWell(
                                                  onTap: _dismissCoach,
                                                  borderRadius:
                                                      AppRadius.fullAll,
                                                  child: ConstrainedBox(
                                                    constraints:
                                                        const BoxConstraints(
                                                      minWidth: AppSpacing
                                                          .minTouchTarget,
                                                      minHeight: AppSpacing
                                                          .minTouchTarget,
                                                    ),
                                                    child: Center(
                                                      widthFactor: 1.0,
                                                      heightFactor: 1.0,
                                                      child: Container(
                                                        padding:
                                                            const EdgeInsets
                                                                .symmetric(
                                                          horizontal: 14,
                                                          vertical: 7,
                                                        ),
                                                        decoration:
                                                            BoxDecoration(
                                                          color: const Color(
                                                            0xE60E111B,
                                                          ),
                                                          borderRadius:
                                                              AppRadius.fullAll,
                                                          border: Border.all(
                                                            color: Colors.white
                                                                .withValues(
                                                              alpha: 0.18,
                                                            ),
                                                            width: 1,
                                                          ),
                                                        ),
                                                        child: const Row(
                                                          mainAxisSize:
                                                              MainAxisSize.min,
                                                          children: <Widget>[
                                                            Icon(
                                                              Icons.swipe,
                                                              size: 16,
                                                              color: Color(
                                                                0xFFFF5A65,
                                                              ),
                                                            ),
                                                            SizedBox(width: 8),
                                                            Flexible(
                                                              child: Text(
                                                                'Swipe right to like · left to pass',
                                                                maxLines: 1,
                                                                overflow:
                                                                    TextOverflow
                                                                        .ellipsis,
                                                                style:
                                                                    TextStyle(
                                                                  fontSize: 12,
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .w600,
                                                                  color: Colors
                                                                      .white,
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
                                            ),
                                          ),
                                        ],
                                        const SizedBox(height: AppSpacing.md),
                                        ConnectActionDock(
                                          onPass: () => unawaited(_handlePass()),
                                          onLike: () => unawaited(_handleLike()),
                                        ),
                                      ],
                                    ],
                                  ),
                          ),
                        ),
                      ),
                    ],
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

class _ConnectAmbientOrbs extends StatelessWidget {
  const _ConnectAmbientOrbs({required this.isDark});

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
                          .withValues(alpha: isDark ? 0.22 : 0.14),
                      const Color(0xFFE5232F).withValues(alpha: 0.0),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            top: 180,
            right: -95,
            child: Container(
              width: 280,
              height: 280,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: <Color>[
                    const Color(0xFF4F5FD9)
                        .withValues(alpha: isDark ? 0.24 : 0.12),
                    const Color(0xFF4F5FD9).withValues(alpha: 0.0),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            bottom: 80,
            left: -95,
            child: Container(
              width: 260,
              height: 260,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: <Color>[
                    const Color(0xFFF59E0B)
                        .withValues(alpha: isDark ? 0.15 : 0.12),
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

class _PeekingDeckLayer extends StatelessWidget {
  const _PeekingDeckLayer({
    required this.isDark,
    required this.opacity,
  });

  final bool isDark;
  final double opacity;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: opacity,
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: isDark
                ? const <Color>[Color(0xEB161926), Color(0xF20C0E16)]
                : const <Color>[Color(0xF2FFFFFF), Color(0xD6FFFFFF)],
          ),
          borderRadius: BorderRadius.circular(32),
          border: Border.all(
            color: isDark
                ? Colors.white.withValues(alpha: 0.14)
                : const Color(0x1A0F172A),
            width: 1,
          ),
          boxShadow: isDark
              ? null
              : const <BoxShadow>[
                  BoxShadow(
                    color: Color(0x0F0F172A),
                    blurRadius: 10,
                    offset: Offset(0, 3),
                  ),
                ],
        ),
      ),
    );
  }
}

class _SwipeStampBadge extends StatelessWidget {
  const _SwipeStampBadge({
    required this.isLike,
    required this.isDark,
  });

  final bool isLike;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final borderColor = isLike
        ? (isDark ? const Color(0xFFFF4754) : const Color(0xFFE5232F))
        : (isDark ? const Color(0xFF9CA6BA) : const Color(0xFF5B6478));
    final fillColor = isLike
        ? const Color(0xFFE5232F).withValues(alpha: isDark ? 0.20 : 0.15)
        : (isDark
            ? Colors.white.withValues(alpha: 0.10)
            : Colors.black.withValues(alpha: 0.06));
    final textColor = isLike
        ? (isDark ? const Color(0xFFFF6B74) : const Color(0xFFC81E29))
        : (isDark ? const Color(0xFFDCE2EE) : const Color(0xFF3D4556));

    return Transform.rotate(
      angle: (isLike ? -12 : 12) * math.pi / 180,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
        decoration: BoxDecoration(
          color: fillColor,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: borderColor, width: 2),
        ),
        child: Text(
          isLike ? 'LIKE' : 'PASS',
          style: TextStyle(
            color: textColor,
            fontWeight: FontWeight.w800,
            fontSize: 16,
            letterSpacing: 1.8,
          ),
        ),
      ),
    );
  }
}

class _ConnectTopBar extends StatelessWidget {
  const _ConnectTopBar({
    required this.isDark,
    required this.canvasColor,
    required this.onBack,
  });

  final bool isDark;
  final Color canvasColor;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final borderColor = isDark
        ? AppColors.darkBorder
        : AppColors.lightRose.withValues(alpha: 0.16);
    final inkColor =
        isDark ? AppColors.darkInkPrimary : AppColors.lightConnectInk;

    return Container(
      height: 52,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
      decoration: BoxDecoration(
        color: isDark ? canvasColor.withValues(alpha: 0.94) : null,
        gradient: isDark
            ? null
            : LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: <Color>[
                  AppColors.lightRedTint,
                  canvasColor,
                ],
              ),
        border: Border(
          bottom: BorderSide(color: borderColor, width: 1),
        ),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: <Widget>[
          Align(
            alignment: Alignment.centerLeft,
            child: Semantics(
              button: true,
              label: 'Back',
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  key: const ValueKey<String>('connect_back_button'),
                  onTap: () {
                    unawaited(HapticFeedback.selectionClick());
                    onBack();
                  },
                  borderRadius: AppRadius.fullAll,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      minWidth: AppSpacing.minTouchTarget,
                      minHeight: AppSpacing.minTouchTarget,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Icon(
                            Icons.chevron_left,
                            size: 20,
                            color: inkColor,
                          ),
                          const TrashlyLogoMark(size: 26),
                          const SizedBox(width: 4),
                          Text(
                            'Trashly',
                            style: AppTypography.nunitoWordmark(
                              fontSize: 14,
                              color: inkColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          IgnorePointer(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 108),
              child: Text(
                'Campus Connect',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: AppTypography.plusJakarta(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.3,
                  color: inkColor,
                ),
              ),
            ),
          ),
          const Align(
            alignment: Alignment.centerRight,
            child: StitchProfileHeaderButton(),
          ),
        ],
      ),
    );
  }
}

class _ConnectRequestsPillButton extends StatelessWidget {
  const _ConnectRequestsPillButton({
    super.key,
    required this.requestsCount,
    required this.isDark,
    required this.onPressed,
  });

  final int requestsCount;
  final bool isDark;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final border = isDark
        ? Colors.white.withValues(alpha: 0.14)
        : const Color(0x140F172A);
    final inkColor =
        isDark ? const Color(0xFFF5F7FA) : const Color(0xFF0E1117);
    final accent =
        isDark ? const Color(0xFFFF5A65) : const Color(0xFFC81E29);
    final badgeBg = isDark
        ? const Color(0xFFE5232F).withValues(alpha: 0.22)
        : const Color(0xFFFFE4E6);

    return Semantics(
      button: true,
      label: requestsCount > 0
          ? 'View Connect Requests ($requestsCount pending)'
          : 'View Connect Requests',
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          onTap: () {
            unawaited(HapticFeedback.selectionClick());
            onPressed();
          },
          borderRadius: BorderRadius.circular(20),
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: AppSpacing.minTouchTarget,
            ),
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: 10,
              ),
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
                          Colors.white.withValues(alpha: 0.85),
                          Colors.white.withValues(alpha: 0.65),
                        ],
                ),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: border, width: 1),
              ),
              child: Row(
                children: <Widget>[
                  Icon(Icons.mail_outline, size: 18, color: accent),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: Text(
                      'Connect Requests',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.plusJakarta(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: inkColor,
                      ),
                    ),
                  ),
                  if (requestsCount > 0) ...<Widget>[
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: badgeBg,
                        borderRadius: AppRadius.fullAll,
                      ),
                      child: Text(
                        '$requestsCount new',
                        style: AppTypography.plusJakarta(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: accent,
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xxs),
                  ],
                  Icon(
                    Icons.chevron_right,
                    size: 18,
                    color: isDark
                        ? const Color(0xFF9CA6BA)
                        : const Color(0xFF5B6478),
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

class _LiveSparksGlassBadge extends StatefulWidget {
  const _LiveSparksGlassBadge({
    required this.isDark,
    required this.matchesTonight,
  });

  final bool isDark;
  final int matchesTonight;

  @override
  State<_LiveSparksGlassBadge> createState() => _LiveSparksGlassBadgeState();
}

class _LiveSparksGlassBadgeState extends State<_LiveSparksGlassBadge>
    with SingleTickerProviderStateMixin {
  AnimationController? _pulseController;

  @override
  void initState() {
    super.initState();
    if (!_isFlutterTest) {
      _pulseController = AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 1400),
      )..repeat();
    }
  }

  @override
  void dispose() {
    _pulseController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const dotColor = Color(0xFFE5232F);
    final textColor =
        widget.isDark ? const Color(0xFFF5F7FA) : const Color(0xFF0E1117);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: widget.isDark
            ? Colors.white.withValues(alpha: 0.06)
            : Colors.black.withValues(alpha: 0.04),
        borderRadius: AppRadius.fullAll,
        border: Border.all(
          color: widget.isDark
              ? Colors.white.withValues(alpha: 0.12)
              : Colors.black.withValues(alpha: 0.07),
          width: 1,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          SizedBox(
            width: 10,
            height: 10,
            child: Stack(
              alignment: Alignment.center,
              children: <Widget>[
                if (_pulseController != null)
                  AnimatedBuilder(
                    animation: _pulseController!,
                    builder: (context, _) {
                      final v = _pulseController!.value;
                      return Transform.scale(
                        scale: 0.8 + v * 1.1,
                        child: Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: dotColor.withValues(alpha: (1.0 - v) * 0.6),
                            shape: BoxShape.circle,
                          ),
                        ),
                      );
                    },
                  ),
                Container(
                  width: 7,
                  height: 7,
                  decoration: const BoxDecoration(
                    color: dotColor,
                    shape: BoxShape.circle,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          Text(
            '${widget.matchesTonight} sparks tonight',
            style: AppTypography.plusJakarta(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: textColor,
            ),
          ),
        ],
      ),
    );
  }
}
