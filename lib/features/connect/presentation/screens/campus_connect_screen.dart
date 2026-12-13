import 'dart:async' show unawaited;
import 'dart:io' show Platform;
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/router/app_routes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/stitch_toast.dart';
import '../../../../core/widgets/trashly_chrome_visibility.dart';
import '../../../../core/widgets/trashly_logo.dart';
import '../../../../core/widgets/trashly_shell_scaffold.dart';
import '../../domain/models/connect_models.dart';
import '../providers/connect_provider.dart';
import '../widgets/connect_action_dock.dart';
import '../widgets/connect_empty_state.dart';
import '../widgets/connect_profile_card.dart';
import '../widgets/connect_sheets.dart';

bool get _isFlutterTest =>
    !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');

/// Campus Connect match discovery screen (`/connect`), strictly replicating
/// Stitch `09_campus_dating_match_polished` (Light) and `01_campus_dating_match_amoled_red` (Dark).
class CampusConnectScreen extends ConsumerStatefulWidget {
  const CampusConnectScreen({super.key});

  @override
  ConsumerState<CampusConnectScreen> createState() =>
      _CampusConnectScreenState();
}

class _CampusConnectScreenState extends ConsumerState<CampusConnectScreen>
    with TickerProviderStateMixin {
  late final AnimationController _swipeController;
  late final AnimationController _waveController;
  late final AnimationController _snapBackController;
  double _swipeDirection = 0; // -1 left (pass), +1 right (like)
  double _dragOffset = 0;
  double _snapStartOffset = 0;
  bool _isAnimatingOut = false;

  @override
  void initState() {
    super.initState();
    _swipeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 240),
    );
    _waveController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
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
      unawaited(ref.read(connectProvider.notifier).ensureLoaded());
    });
  }

  @override
  void dispose() {
    _swipeController.dispose();
    _waveController.dispose();
    _snapBackController.dispose();
    super.dispose();
  }

  void _clearSnackBars(BuildContext context) {
    ScaffoldMessenger.maybeOf(context)?.clearSnackBars();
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

  Future<void> _openFilterSheet(
    BuildContext context,
    ConnectAudienceFilter currentFilter,
  ) async {
    final selected = await showConnectFilterSheet(
      context,
      currentFilter: currentFilter,
    );
    if (!context.mounted) return;
    if (selected != null && selected != currentFilter) {
      ref.read(connectProvider.notifier).setFilter(selected);
    }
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
      case ConnectProfileOption.wave:
        final waved = await notifier.waveActiveProfile();
        if (!context.mounted) return;
        if (waved != null) {
          _triggerWaveBounce();
          showStitchToast(
            context,
            'Waved at ${waved.handle}',
            icon: Icons.waving_hand,
          );
        }
      case ConnectProfileOption.hide:
        final hidden = await notifier.hideActiveProfile();
        if (!context.mounted) return;
        if (hidden != null) {
          showStitchToast(context, 'Hidden ${hidden.handle} from your deck');
        }
      case ConnectProfileOption.report:
        final reported = await notifier.reportActiveProfile();
        if (!context.mounted) return;
        if (reported != null) {
          showStitchToast(
            context,
            'Reported ${reported.handle} for review',
            icon: Icons.flag_outlined,
          );
        }
    }
  }

  void _triggerWaveBounce() {
    if (_isFlutterTest) return;
    _waveController
      ..reset()
      ..forward();
  }

  Future<void> _handlePass() async {
    if (_isAnimatingOut) return;
    if (!_isFlutterTest) {
      setState(() {
        _isAnimatingOut = true;
        _swipeDirection = -1;
      });
      await _swipeController.forward();
      if (!mounted) return;
    }

    final passed = await ref.read(connectProvider.notifier).passActiveProfile();
    _swipeController.reset();
    if (mounted) {
      setState(() {
        _isAnimatingOut = false;
        _swipeDirection = 0;
        _dragOffset = 0;
      });
      if (passed != null) {
        showStitchToast(context, 'Passed on ${passed.handle}');
      }
    }
  }

  Future<void> _handleWave() async {
    final waved = await ref.read(connectProvider.notifier).waveActiveProfile();
    if (!mounted) return;
    if (waved != null) {
      _triggerWaveBounce();
      showStitchToast(
        context,
        'Waved at ${waved.handle}',
        icon: Icons.waving_hand,
      );
    }
  }

  Future<void> _handleLike() async {
    if (_isAnimatingOut) return;
    if (!_isFlutterTest) {
      setState(() {
        _isAnimatingOut = true;
        _swipeDirection = 1;
      });
      await _swipeController.forward();
      if (!mounted) return;
    }

    final result = await ref.read(connectProvider.notifier).likeActiveProfile();
    _swipeController.reset();
    if (!mounted) return;
    setState(() {
      _isAnimatingOut = false;
      _swipeDirection = 0;
      _dragOffset = 0;
    });

    final liked = result.profile;
    if (liked == null) return;

    if (result.isMutualMatch) {
      unawaited(
        showMutualMatchSheet(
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
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final canvasColor =
        isDark ? AppColors.darkCanvas : AppColors.lightConnectCanvas;
    final state = ref.watch(connectProvider);
    final activeProfile = state.activeProfile;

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
                TrashlyAutoHideHeader(
                  child: _ConnectTopBar(
                    isDark: isDark,
                    canvasColor: canvasColor,
                    onBack: () => _handleBack(context),
                  ),
                ),
                Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    AppSpacing.lg,
                    AppSpacing.md,
                    AppSpacing.xxl,
                  ),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 360),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          // Sub-header row: Connect + Verified Students filter pill
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            child: Row(
                              children: <Widget>[
                                Expanded(
                                  child: Text(
                                    'Connect',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTypography.plusJakarta(
                                      fontSize: 24,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: -0.6,
                                      color: isDark
                                          ? AppColors.darkInkPrimary
                                          : AppColors.lightConnectInk,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.xs),
                                Flexible(
                                  child: _AudienceFilterButton(
                                    key: const ValueKey<String>(
                                      'connect_filter_button',
                                    ),
                                    filter: state.selectedFilter,
                                    isDark: isDark,
                                    onPressed: () => _openFilterSheet(
                                      context,
                                      state.selectedFilter,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 14),
                          // Stacked Peeking Deck + Active Profile Card
                          if (state.isLoading && activeProfile == null)
                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: AppSpacing.xxl),
                              child: Center(child: CircularProgressIndicator()),
                            )
                          else if (activeProfile != null)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: Stack(
                                clipBehavior: Clip.none,
                                children: <Widget>[
                                  // Layer 2 (Bottom peeking silhouette, +1.5 deg)
                                  Positioned(
                                    left: 20,
                                    right: 20,
                                    bottom: -10,
                                    height: 80,
                                    child: IgnorePointer(
                                      child: Transform.rotate(
                                        angle: 1.5 * math.pi / 180,
                                        child: Container(
                                          decoration: BoxDecoration(
                                            color: isDark
                                                ? AppColors.darkSurface
                                                : const Color(0x99E7E5E4),
                                            borderRadius:
                                                BorderRadius.circular(28),
                                            border: isDark
                                                ? Border.all(
                                                    color: AppColors.darkBorder
                                                        .withValues(alpha: 0.6),
                                                  )
                                                : null,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  // Layer 1 (Mid peeking silhouette, -1 deg)
                                  Positioned(
                                    left: 10,
                                    right: 10,
                                    bottom: -4,
                                    height: 80,
                                    child: IgnorePointer(
                                      child: Transform.rotate(
                                        angle: -1.0 * math.pi / 180,
                                        child: Container(
                                          decoration: BoxDecoration(
                                            color: isDark
                                                ? AppColors.darkSurface
                                                : Colors.white
                                                    .withValues(alpha: 0.80),
                                            borderRadius:
                                                BorderRadius.circular(28),
                                            border: Border.all(
                                              color: isDark
                                                  ? AppColors.darkBorder
                                                  : const Color(0xB3E7E5E4),
                                            ),
                                            boxShadow: isDark
                                                ? null
                                                : const <BoxShadow>[
                                                    BoxShadow(
                                                      color: Color(0x0A000000),
                                                      blurRadius: 6,
                                                      offset: Offset(0, 2),
                                                    ),
                                                  ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  // Active Profile Card with drag, slide, tilt & bounce
                                  AnimatedBuilder(
                                    animation: Listenable.merge(<Listenable>[
                                      _swipeController,
                                      _waveController,
                                    ]),
                                    builder: (context, child) {
                                      final t = Curves.easeOut
                                          .transform(_swipeController.value);
                                      final dx = _dragOffset +
                                          (_swipeDirection * 280 * t);
                                      final rot = ((_dragOffset / 300.0) *
                                              (10 * math.pi / 180)) +
                                          (_swipeDirection *
                                              (12 * math.pi / 180) *
                                              t);
                                      final bounceY = _waveController.isAnimating
                                          ? -math.sin(_waveController.value *
                                                  math.pi *
                                                  2) *
                                              8
                                          : 0.0;
                                      return Opacity(
                                        opacity: (1.0 - t).clamp(0.0, 1.0),
                                        child: Transform.translate(
                                          offset: Offset(dx, bounceY),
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
                                      onHorizontalDragEnd: _handleCardDragEnd,
                                      child: Stack(
                                        children: <Widget>[
                                          AnimatedSwitcher(
                                            duration: const Duration(
                                              milliseconds: 220,
                                            ),
                                            child: KeyedSubtree(
                                              key: ValueKey<String>(
                                                activeProfile.id,
                                              ),
                                              child: ConnectProfileCard(
                                                profile: activeProfile,
                                                hasWaved: state.hasWavedAt(
                                                  activeProfile.id,
                                                ),
                                                onMorePressed: () =>
                                                    _openOptionsSheet(
                                                  context,
                                                  activeProfile,
                                                ),
                                              ),
                                            ),
                                          ),
                                          if (_dragOffset.abs() > 14)
                                            Positioned(
                                              top: 20,
                                              left: _dragOffset > 0 ? 20 : null,
                                              right:
                                                  _dragOffset < 0 ? 20 : null,
                                              child: IgnorePointer(
                                                child: Opacity(
                                                  opacity: (_dragOffset.abs() /
                                                          90.0)
                                                      .clamp(0.0, 1.0),
                                                  child: Container(
                                                    padding: const EdgeInsets
                                                        .symmetric(
                                                      horizontal: 12,
                                                      vertical: 6,
                                                    ),
                                                    decoration: BoxDecoration(
                                                      color: _dragOffset > 0
                                                          ? (isDark
                                                              ? AppColors
                                                                  .darkPrimaryAccent
                                                              : AppColors
                                                                  .lightBlueAccent)
                                                          : (isDark
                                                              ? AppColors
                                                                  .darkSurfaceElevated
                                                              : Colors.black87),
                                                      borderRadius:
                                                          AppRadius.fullAll,
                                                    ),
                                                    child: Text(
                                                      _dragOffset > 0
                                                          ? 'LIKE'
                                                          : 'PASS',
                                                      style: const TextStyle(
                                                        color: Colors.white,
                                                        fontWeight:
                                                            FontWeight.w700,
                                                        fontSize: 12,
                                                        letterSpacing: 1.0,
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
                                ],
                              ),
                            )
                          else
                            KeyedSubtree(
                              key: const ValueKey<String>(
                                'connect_empty_state',
                              ),
                              child: ConnectEmptyState(
                                selectedFilter: state.selectedFilter,
                                onReviewProfiles: () => unawaited(
                                  ref.read(connectProvider.notifier).resetDeck(),
                                ),
                                onOpenMessages: () =>
                                    _handleOpenMessages(context),
                              ),
                            ),
                          if (activeProfile != null) ...<Widget>[
                            const SizedBox(height: AppSpacing.lg),
                            ConnectActionDock(
                              hasWaved: state.hasWavedAt(activeProfile.id),
                              onPass: () => unawaited(_handlePass()),
                              onWave: () => unawaited(_handleWave()),
                              onLike: () => unawaited(_handleLike()),
                            ),
                            const SizedBox(height: AppSpacing.md),
                            _LiveCampusPulseFooter(
                              isDark: isDark,
                              matchesTonight: state.matchesTonight,
                            ),
                          ],
                        ],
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
    final borderColor =
        isDark ? AppColors.darkBorder : const Color(0x99E7E5E4);
    final inkColor =
        isDark ? AppColors.darkInkPrimary : AppColors.lightConnectInk;

    return Container(
      height: 52,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
      decoration: BoxDecoration(
        color: canvasColor.withValues(alpha: 0.94),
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
                          const TrashlyLogoMark(size: 20),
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

class _AudienceFilterButton extends StatelessWidget {
  const _AudienceFilterButton({
    super.key,
    required this.filter,
    required this.isDark,
    required this.onPressed,
  });

  final ConnectAudienceFilter filter;
  final bool isDark;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final bg = isDark ? AppColors.darkSurfaceRecessed : AppColors.lightSurface;
    final border = isDark ? AppColors.darkBorder : const Color(0xE6E7E5E4);
    final iconAccent =
        isDark ? AppColors.darkPrimaryAccent : AppColors.lightBlueAccent;
    final textColor =
        isDark ? AppColors.darkInkPrimary : AppColors.lightConnectInk;
    final chevronColor =
        isDark ? AppColors.darkInkMuted : const Color(0xFFA8A29E);

    return Semantics(
      button: true,
      label: 'Filter profiles: ${filter.label}',
      excludeSemantics: true,
      onTap: onPressed,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {
            unawaited(HapticFeedback.selectionClick());
            onPressed();
          },
          borderRadius: AppRadius.fullAll,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minWidth: AppSpacing.minTouchTarget,
              minHeight: AppSpacing.minTouchTarget,
            ),
            child: Center(
              widthFactor: 1.0,
              heightFactor: 1.0,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: bg,
                  borderRadius: AppRadius.fullAll,
                  border: Border.all(color: border, width: 1),
                  boxShadow: isDark
                      ? null
                      : const <BoxShadow>[
                          BoxShadow(
                            color: Color(0x0A000000),
                            blurRadius: 4,
                            offset: Offset(0, 1),
                          ),
                        ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Icon(Icons.school, size: 15, color: iconAccent),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        filter.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.plusJakarta(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: textColor,
                        ),
                      ),
                    ),
                    const SizedBox(width: 2),
                    Icon(Icons.expand_more, size: 16, color: chevronColor),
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

class _LiveCampusPulseFooter extends StatefulWidget {
  const _LiveCampusPulseFooter({
    required this.isDark,
    required this.matchesTonight,
  });

  final bool isDark;
  final int matchesTonight;

  @override
  State<_LiveCampusPulseFooter> createState() => _LiveCampusPulseFooterState();
}

class _LiveCampusPulseFooterState extends State<_LiveCampusPulseFooter>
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
    final dotColor = widget.isDark
        ? AppColors.darkPrimaryAccent
        : AppColors.lightBlueAccent;
    final countColor =
        widget.isDark ? AppColors.darkInkPrimary : AppColors.lightConnectInk;
    final bodyColor =
        widget.isDark ? AppColors.darkInkSecondary : const Color(0xFF78716C);

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        SizedBox(
          width: 12,
          height: 12,
          child: Stack(
            alignment: Alignment.center,
            children: <Widget>[
              if (_pulseController != null)
                AnimatedBuilder(
                  animation: _pulseController!,
                  builder: (context, _) {
                    final v = _pulseController!.value;
                    return Transform.scale(
                      scale: 0.75 + v * 0.9,
                      child: Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: dotColor.withValues(alpha: (1.0 - v) * 0.6),
                          shape: BoxShape.circle,
                        ),
                      ),
                    );
                  },
                ),
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: dotColor,
                  shape: BoxShape.circle,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Text.rich(
            TextSpan(
              children: <InlineSpan>[
                TextSpan(
                  text: '${widget.matchesTonight}',
                  style: AppTypography.plusJakarta(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: countColor,
                  ),
                ),
                TextSpan(
                  text: ' anonymous matches sparked tonight',
                  style: AppTypography.plusJakarta(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: bodyColor,
                  ),
                ),
              ],
            ),
            textAlign: TextAlign.center,
          ),
        ),
      ],
    );
  }
}
