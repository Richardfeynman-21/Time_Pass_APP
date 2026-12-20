import 'dart:async' show unawaited;
import 'dart:ui';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../router/app_routes.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/theme_provider.dart';
import 'trashly_chrome_visibility.dart';
import 'trashly_icon_button.dart';
import 'trashly_pulse_dot.dart';

/// Canonical destination descriptors for the Stitch 4-tab floating capsule shell.
class _ShellDestinationSpec {
  const _ShellDestinationSpec({
    required this.label,
    required this.icon,
    this.hasDot = false,
  });

  final String label;
  final IconData icon;
  final bool hasDot;
}

const List<_ShellDestinationSpec> _kShellDestinations = <_ShellDestinationSpec>[
  _ShellDestinationSpec(label: 'Feed', icon: Icons.dynamic_feed),
  _ShellDestinationSpec(label: 'Confess', icon: Icons.theater_comedy),
  _ShellDestinationSpec(label: 'Campus', icon: Icons.school),
  _ShellDestinationSpec(
    label: 'Connect',
    icon: Icons.chat_bubble,
    hasDot: true,
  ),
];

/// Theme toggle button (>= 48x48dp) connected to [themeModeProvider].
class TrashlyThemeToggleButton extends ConsumerWidget {
  const TrashlyThemeToggleButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(themeModeProvider);
    final platformBrightness = MediaQuery.platformBrightnessOf(context);
    final isDark = mode == ThemeMode.dark ||
        (mode == ThemeMode.system && platformBrightness == Brightness.dark);
    final colors = context.trashlyColors;

    return TrashlyIconButton(
      icon: isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
      semanticLabel: isDark ? 'Switch to light theme' : 'Switch to dark theme',
      backgroundColor:
          isDark ? colors.surfaceRecessed : AppColors.lightBlueSoft,
      borderColor: isDark
          ? colors.border
          : AppColors.lightBlueAccent.withValues(alpha: 0.22),
      iconColor: isDark ? null : AppColors.lightBlueAccent,
      visualSize: 36,
      iconSize: 18,
      onPressed: () {
        ref.read(themeModeProvider.notifier).toggle(platformBrightness);
      },
    );
  }
}

/// Circular top-right profile avatar button matching Stitch tab headers.
class StitchProfileHeaderButton extends StatelessWidget {
  const StitchProfileHeaderButton({
    super.key,
    this.onPressed,
    this.isActive = false,
  });

  final VoidCallback? onPressed;
  final bool isActive;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    void handleTap() {
      unawaited(HapticFeedback.selectionClick());
      if (onPressed != null) {
        onPressed!.call();
        return;
      }
      final router = GoRouter.maybeOf(context);
      if (router != null) {
        unawaited(router.push(AppRoutes.profile));
      }
    }

    final bgColor = isDark
        ? (isActive ? colors.inkPrimary : colors.roseAccent)
        : colors.inkPrimary;
    final iconColor = isDark && isActive ? colors.canvas : AppColors.darkInkPrimary;
    final ringColor =
        isDark ? AppColors.darkPrimaryAccent : AppColors.lightBrandRed;

    return Tooltip(
      message: 'Open Profile & Settings',
      child: Semantics(
        button: true,
        label: 'Open Profile & Settings',
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: handleTap,
            customBorder: const CircleBorder(),
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minWidth: AppSpacing.minTouchTarget,
                minHeight: AppSpacing.minTouchTarget,
              ),
              child: Center(
                widthFactor: 1.0,
                heightFactor: 1.0,
                child: Container(
                  width: 40,
                  height: 40,
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: ringColor,
                      width: isActive ? 2.4 : 2.0,
                    ),
                  ),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: bgColor,
                      shape: BoxShape.circle,
                    ),
                    child: Center(
                      child: Icon(
                        Icons.person,
                        size: 18,
                        color: iconColor,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Floating pill capsule navigation bar matching the Stitch designs
/// (`40_modern_navigation_bar_samples`, `12_campus_feed_home`, `42_campus_feed_home_dark`).
class StitchFloatingNavBar extends StatelessWidget {
  const StitchFloatingNavBar({
    super.key,
    required this.selectedIndex,
    required this.onDestinationSelected,
    this.hasUnreadConnect = false,
  });

  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;
  final bool hasUnreadConnect;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final capsuleBg = isDark
        ? AppColors.darkCardSurface.withValues(alpha: 0.95)
        : AppColors.lightSurface.withValues(alpha: 0.94);
    final capsuleBorder = isDark
        ? Colors.white.withValues(alpha: 0.10)
        : AppColors.lightRose.withValues(alpha: 0.14);
    final capsuleShadow = isDark
        ? Colors.black.withValues(alpha: 0.65)
        : AppColors.lightBlue.withValues(alpha: 0.08);

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.only(
          left: AppSpacing.md,
          right: AppSpacing.md,
          bottom: AppSpacing.sm,
        ),
        child: Center(
          heightFactor: 1.0,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: capsuleBg,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: capsuleBorder, width: 1),
                  boxShadow: <BoxShadow>[
                    BoxShadow(
                      color: capsuleShadow,
                      blurRadius: isDark ? 30 : 28,
                      offset: Offset(0, isDark ? 10 : 8),
                    ),
                  ],
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      for (var i = 0; i < _kShellDestinations.length; i++) ...<Widget>[
                        _NavCapsuleItem(
                          spec: _kShellDestinations[i],
                          isSelected: selectedIndex == i,
                          isDark: isDark,
                          showDot: _kShellDestinations[i].hasDot &&
                              hasUnreadConnect &&
                              selectedIndex != i,
                          onTap: () {
                            unawaited(HapticFeedback.selectionClick());
                            onDestinationSelected(i);
                          },
                        ),
                        if (i < _kShellDestinations.length - 1)
                          const SizedBox(width: 8),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NavCapsuleItem extends StatefulWidget {
  const _NavCapsuleItem({
    required this.spec,
    required this.isSelected,
    required this.isDark,
    required this.showDot,
    required this.onTap,
  });

  final _ShellDestinationSpec spec;
  final bool isSelected;
  final bool isDark;
  final bool showDot;
  final VoidCallback onTap;

  @override
  State<_NavCapsuleItem> createState() => _NavCapsuleItemState();
}

class _NavCapsuleItemState extends State<_NavCapsuleItem> {
  bool _isPressed = false;

  void _setPressed(bool pressed) {
    if (_isPressed == pressed) return;
    setState(() {
      _isPressed = pressed;
    });
  }

  @override
  Widget build(BuildContext context) {
    final activeBg = widget.isDark ? AppColors.darkRose : AppColors.lightRose;
    final inactiveColor =
        widget.isDark ? AppColors.darkInkNavMuted : AppColors.lightInkNavMuted;
    final dotColor = widget.isDark ? AppColors.darkRoseDot : AppColors.lightRose;
    final ringColor =
        widget.isDark ? AppColors.darkCardSurface : AppColors.lightSurface;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final pillDuration =
        reduceMotion ? Duration.zero : const Duration(milliseconds: 260);
    final labelDuration =
        reduceMotion ? Duration.zero : const Duration(milliseconds: 220);

    return Semantics(
      button: true,
      selected: widget.isSelected,
      excludeSemantics: true,
      label: widget.spec.label,
      onTap: widget.onTap,
      child: RepaintBoundary(
        child: AnimatedScale(
          scale: _isPressed ? 0.93 : 1.0,
          duration: reduceMotion
              ? Duration.zero
              : const Duration(milliseconds: 120),
          curve: Curves.easeOutCubic,
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () {
                _setPressed(false);
                widget.onTap();
              },
              onTapDown: (_) => _setPressed(true),
              onTapUp: (_) => _setPressed(false),
              onTapCancel: () => _setPressed(false),
              borderRadius: BorderRadius.circular(999),
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  minWidth: 54,
                  minHeight: 54,
                ),
                child: Center(
                  widthFactor: 1.0,
                  heightFactor: 1.0,
                  child: AnimatedContainer(
                    duration: pillDuration,
                    curve: Curves.easeOutCubic,
                    height: 54,
                    padding: EdgeInsets.symmetric(
                      horizontal: widget.isSelected ? 20 : 16,
                    ),
                    decoration: BoxDecoration(
                      color: widget.isSelected ? activeBg : Colors.transparent,
                      borderRadius: BorderRadius.circular(999),
                      boxShadow: widget.isSelected
                          ? <BoxShadow>[
                              BoxShadow(
                                color: activeBg.withValues(
                                  alpha: widget.isDark ? 0.40 : 0.26,
                                ),
                                blurRadius: widget.isDark ? 16 : 14,
                                offset: const Offset(0, 4),
                              ),
                            ]
                          : null,
                    ),
                    child: Stack(
                      clipBehavior: Clip.none,
                      alignment: Alignment.center,
                      children: <Widget>[
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            AnimatedScale(
                              scale: widget.isSelected ? 1.06 : 1.0,
                              duration: pillDuration,
                              curve: Curves.easeOutBack,
                              child: Icon(
                                widget.spec.icon,
                                size: 24,
                                color: widget.isSelected
                                    ? Colors.white
                                    : inactiveColor,
                              ),
                            ),
                            AnimatedSize(
                              duration: pillDuration,
                              curve: Curves.easeOutCubic,
                              alignment: Alignment.centerLeft,
                              clipBehavior: Clip.hardEdge,
                              child: AnimatedSwitcher(
                                duration: labelDuration,
                                switchInCurve: Curves.easeOutCubic,
                                switchOutCurve: Curves.easeInCubic,
                                transitionBuilder: (child, animation) {
                                  return FadeTransition(
                                    opacity: animation,
                                    child: SlideTransition(
                                      position: Tween<Offset>(
                                        begin: const Offset(-0.12, 0),
                                        end: Offset.zero,
                                      ).animate(animation),
                                      child: child,
                                    ),
                                  );
                                },
                                child: widget.isSelected
                                    ? Row(
                                        key: const ValueKey<bool>(true),
                                        mainAxisSize: MainAxisSize.min,
                                        children: <Widget>[
                                          const SizedBox(width: 8),
                                          Text(
                                            widget.spec.label,
                                            style: const TextStyle(
                                              fontSize: 13.5,
                                              fontWeight: FontWeight.w600,
                                              letterSpacing: -0.2,
                                              color: Colors.white,
                                            ),
                                          ),
                                        ],
                                      )
                                    : const SizedBox.shrink(
                                        key: ValueKey<bool>(false),
                                      ),
                              ),
                            ),
                          ],
                        ),
                        Positioned(
                          top: 6,
                          right: -2,
                          child: IgnorePointer(
                            child: AnimatedOpacity(
                              opacity: widget.showDot ? 1.0 : 0.0,
                              duration: reduceMotion
                                  ? Duration.zero
                                  : const Duration(milliseconds: 180),
                              child: AnimatedScale(
                                scale: widget.showDot ? 1.0 : 0.0,
                                duration: reduceMotion
                                    ? Duration.zero
                                    : const Duration(milliseconds: 220),
                                curve: Curves.easeOutBack,
                                child: TrashlyPulseDot(
                                  color: dotColor,
                                  size: 8,
                                  ringBorderColor: ringColor,
                                  ringBorderWidth: 1.5,
                                  maxScale: 2.0,
                                  duration: const Duration(milliseconds: 1600),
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
          ),
        ),
      ),
    );
  }
}

/// SafeArea + adaptive 4-tab shell (<600dp floating pill capsule, >=600dp NavigationRail).
/// Screens inside the shell own their custom Stitch top headers.
class TrashlyShellScaffold extends StatefulWidget {
  const TrashlyShellScaffold({
    super.key,
    required this.selectedIndex,
    required this.onDestinationSelected,
    required this.body,
    this.title,
    this.actions,
    this.floatingActionButton,
    this.showThemeToggle = false,
    this.hasUnreadConnect = false,
    this.animateBodyTransitions = true,
  });

  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;
  final Widget body;
  final String? title;
  final List<Widget>? actions;
  final Widget? floatingActionButton;
  final bool showThemeToggle;
  final bool hasUnreadConnect;
  final bool animateBodyTransitions;

  @override
  State<TrashlyShellScaffold> createState() => _TrashlyShellScaffoldState();
}

class _TrashlyShellScaffoldState extends State<TrashlyShellScaffold>
    with SingleTickerProviderStateMixin {
  late final AnimationController _tabTransitionController;
  late final Animation<double> _tabTransitionCurve;
  final TrashlyChromeVisibilityController _chromeVisibilityController =
      TrashlyChromeVisibilityController();
  int _slideDirection = 1;

  @override
  void initState() {
    super.initState();
    _tabTransitionController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 240),
      value: 1.0,
    );
    _tabTransitionCurve = CurvedAnimation(
      parent: _tabTransitionController,
      curve: Curves.easeOutCubic,
    );
  }

  @override
  void didUpdateWidget(covariant TrashlyShellScaffold oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.selectedIndex != oldWidget.selectedIndex) {
      _chromeVisibilityController.show();
      _slideDirection = widget.selectedIndex > oldWidget.selectedIndex ? 1 : -1;
      if (!widget.animateBodyTransitions ||
          MediaQuery.disableAnimationsOf(context)) {
        _tabTransitionController.value = 1.0;
      } else {
        unawaited(_tabTransitionController.forward(from: 0.0));
      }
    }
  }

  @override
  void dispose() {
    _chromeVisibilityController.dispose();
    _tabTransitionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final width = MediaQuery.sizeOf(context).width;
    final isCompact = width < 600.0;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    final Widget animatedBody = TrashlyChromeVisibilityScope(
      controller: _chromeVisibilityController,
      child: NotificationListener<ScrollNotification>(
        onNotification: _chromeVisibilityController.handleScrollNotification,
        child: RepaintBoundary(
          child: widget.animateBodyTransitions
              ? AnimatedBuilder(
                  animation: _tabTransitionCurve,
                  builder: (context, child) {
                    final progress = _tabTransitionCurve.value;
                    final opacity = 0.35 + (0.65 * progress);
                    final dx = _slideDirection * 16.0 * (1.0 - progress);
                    return Opacity(
                      opacity: opacity.clamp(0.0, 1.0),
                      child: Transform.translate(
                        offset: Offset(dx, 0),
                        child: child,
                      ),
                    );
                  },
                  child: widget.body,
                )
              : widget.body,
        ),
      ),
    );

    if (isCompact) {
      return Scaffold(
        resizeToAvoidBottomInset: true,
        backgroundColor: colors.canvas,
        floatingActionButton: widget.floatingActionButton,
        body: SafeArea(
          top: false,
          child: Stack(
            children: <Widget>[
              Positioned.fill(child: animatedBody),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: AnimatedBuilder(
                  animation: _chromeVisibilityController,
                  builder: (context, child) {
                    final visible = _chromeVisibilityController.isVisible;
                    return IgnorePointer(
                      ignoring: !visible,
                      child: AnimatedSlide(
                        offset: visible ? Offset.zero : const Offset(0, 1.35),
                        duration: reduceMotion
                            ? Duration.zero
                            : const Duration(milliseconds: 220),
                        curve: Curves.easeOutCubic,
                        child: AnimatedOpacity(
                          opacity: visible ? 1.0 : 0.0,
                          duration: reduceMotion
                              ? Duration.zero
                              : const Duration(milliseconds: 160),
                          curve: Curves.easeOut,
                          child: child,
                        ),
                      ),
                    );
                  },
                  child: StitchFloatingNavBar(
                    selectedIndex: widget.selectedIndex,
                    onDestinationSelected: widget.onDestinationSelected,
                    hasUnreadConnect: widget.hasUnreadConnect,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      resizeToAvoidBottomInset: true,
      backgroundColor: colors.canvas,
      floatingActionButton: widget.floatingActionButton,
      body: SafeArea(
        child: Row(
          children: <Widget>[
            LayoutBuilder(
              builder: (context, constraints) {
                return SingleChildScrollView(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: constraints.maxHeight,
                    ),
                    child: IntrinsicHeight(
                      child: NavigationRail(
                        selectedIndex: widget.selectedIndex,
                        onDestinationSelected: widget.onDestinationSelected,
                        labelType: NavigationRailLabelType.all,
                        trailing: const Padding(
                          padding: EdgeInsets.only(bottom: AppSpacing.md),
                          child: TrashlyThemeToggleButton(),
                        ),
                        destinations: _kShellDestinations
                            .map(
                              (d) => NavigationRailDestination(
                                icon: Icon(d.icon),
                                selectedIcon: Icon(d.icon),
                                label: Text(d.label),
                              ),
                            )
                            .toList(growable: false),
                      ),
                    ),
                  ),
                );
              },
            ),
            VerticalDivider(
              width: 1,
              thickness: 1,
              color: colors.border,
            ),
            Expanded(child: animatedBody),
          ],
        ),
      ),
    );
  }
}

/// Interactive horizontal [PageView] container for [StatefulShellRoute] branches.
///
/// Keeps visited tabs alive with preserved scroll positions, gates offscreen
/// tickers when idle, and syncs tab changes smoothly in both directions
/// (finger swipe -> route branch, nav pill tap -> page animation).
class TrashlyShellPageView extends StatefulWidget {
  const TrashlyShellPageView({
    super.key,
    required this.currentIndex,
    required this.children,
    required this.onPageChanged,
  });

  final int currentIndex;
  final List<Widget> children;
  final ValueChanged<int> onPageChanged;

  @override
  State<TrashlyShellPageView> createState() => _TrashlyShellPageViewState();
}

class _TrashlyShellPageViewState extends State<TrashlyShellPageView> {
  late final PageController _pageController;
  late int _lastReportedPageIndex;
  bool _isProgrammaticTransition = false;
  bool _isScrolling = false;

  @override
  void initState() {
    super.initState();
    _lastReportedPageIndex = widget.currentIndex;
    _pageController = PageController(initialPage: widget.currentIndex);
  }

  @override
  void didUpdateWidget(covariant TrashlyShellPageView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.currentIndex == oldWidget.currentIndex) return;
    if (widget.currentIndex == _lastReportedPageIndex) return;

    final previous = _lastReportedPageIndex;
    final target = widget.currentIndex;
    _lastReportedPageIndex = target;

    if (!_pageController.hasClients) return;

    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final isAdjacent = (target - previous).abs() == 1;
    if (reduceMotion || !isAdjacent) {
      _isProgrammaticTransition = true;
      _pageController.jumpToPage(target);
      _isProgrammaticTransition = false;
      return;
    }

    _isProgrammaticTransition = true;
    setState(() => _isScrolling = true);
    unawaited(
      _pageController
          .animateToPage(
            target,
            duration: const Duration(milliseconds: 280),
            curve: Curves.easeOutCubic,
          )
          .whenComplete(() {
        _isProgrammaticTransition = false;
        if (mounted && _isScrolling) {
          setState(() => _isScrolling = false);
        }
      }),
    );
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  bool _handleScrollNotification(ScrollNotification notification) {
    if (notification.depth != 0) return false;
    if (notification is ScrollStartNotification) {
      if (!_isScrolling && mounted) {
        setState(() => _isScrolling = true);
      }
    } else if (notification is ScrollEndNotification) {
      if (_isScrolling && !_isProgrammaticTransition && mounted) {
        setState(() => _isScrolling = false);
      }
    }
    return false;
  }

  void _handlePageChanged(int index) {
    if (_isProgrammaticTransition) return;
    if (index == _lastReportedPageIndex) return;
    _lastReportedPageIndex = index;
    unawaited(HapticFeedback.selectionClick());
    widget.onPageChanged(index);
  }

  @override
  Widget build(BuildContext context) {
    return NotificationListener<ScrollNotification>(
      onNotification: _handleScrollNotification,
      child: PageView.builder(
        controller: _pageController,
        physics: const PageScrollPhysics(parent: ClampingScrollPhysics()),
        itemCount: widget.children.length,
        onPageChanged: _handlePageChanged,
        itemBuilder: (context, index) {
          final isTickerEnabled = index == widget.currentIndex || _isScrolling;
          return _KeepAliveShellBranch(
            enabled: isTickerEnabled,
            child: widget.children[index],
          );
        },
      ),
    );
  }
}

class _KeepAliveShellBranch extends StatefulWidget {
  const _KeepAliveShellBranch({
    required this.enabled,
    required this.child,
  });

  final bool enabled;
  final Widget child;

  @override
  State<_KeepAliveShellBranch> createState() => _KeepAliveShellBranchState();
}

class _KeepAliveShellBranchState extends State<_KeepAliveShellBranch>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return RepaintBoundary(
      child: TickerMode(
        enabled: widget.enabled,
        child: widget.child,
      ),
    );
  }
}
