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
import '../../../../core/widgets/stitch_toast.dart';
import '../../../../core/widgets/trashly_button.dart';
import '../../../../core/widgets/trashly_chrome_visibility.dart';
import '../../../../core/widgets/trashly_logo.dart';
import '../../../../core/widgets/trashly_pulse_dot.dart';
import '../../../../core/widgets/trashly_shell_scaffold.dart';
import '../../../../core/widgets/trashly_skeleton.dart';
import '../../domain/models/campus_models.dart';
import '../providers/campus_provider.dart';
import '../widgets/ask_alumni_tab.dart';
import '../widgets/campus_event_card.dart';
import '../widgets/campus_hub_glass_style.dart';
import '../widgets/campus_segmented_tabs.dart';
import '../widgets/opportunities_tab.dart';

/// Feature 8: Official Campus Hub (`/campus`).
///
/// Keeps the existing top header (`_OfficialHubHeader`) and bottom floating
/// navigation bar (`TrashlyShellScaffold`) untouched while rendering the
/// redesigned liquid-glass Events (filtered by All / Live / Upcoming / Completed)
/// and Opportunities views in Dark and Light modes.
class OfficialCampusHubScreen extends ConsumerStatefulWidget {
  const OfficialCampusHubScreen({super.key});

  @override
  ConsumerState<OfficialCampusHubScreen> createState() =>
      _OfficialCampusHubScreenState();
}

class _OfficialCampusHubScreenState extends ConsumerState<OfficialCampusHubScreen>
    with SingleTickerProviderStateMixin {
  final ScrollController _eventsScrollController = ScrollController();
  final ScrollController _askAlumniScrollController = ScrollController();
  final ScrollController _opportunitiesScrollController = ScrollController();
  late final AnimationController _tabAnimController;
  late final Animation<double> _tabAnimCurve;
  int _tabSlideDirection = 1;

  @override
  void initState() {
    super.initState();
    _tabAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
      value: 1.0,
    );
    _tabAnimCurve = CurvedAnimation(
      parent: _tabAnimController,
      curve: Curves.easeOutCubic,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(ref.read(campusProvider.notifier).ensureLoaded());
      unawaited(ref.read(alumniWishlistProvider.notifier).ensureLoaded());
    });
  }

  @override
  void dispose() {
    _tabAnimController.dispose();
    _eventsScrollController.dispose();
    _askAlumniScrollController.dispose();
    _opportunitiesScrollController.dispose();
    super.dispose();
  }

  void _openEventDetail(CampusEvent event) {
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      unawaited(router.push(AppRoutes.campusEventDetailPath(event.id)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final state = ref.watch(campusProvider);
    final isOnWishlist = ref.watch(alumniWishlistProvider);
    final notifier = ref.read(campusProvider.notifier);
    final wishlistNotifier = ref.read(alumniWishlistProvider.notifier);
    final viewportWidth = MediaQuery.sizeOf(context).width;
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final bottomContentPadding =
        (viewportWidth < 600.0 ? 112.0 : AppSpacing.xl) + bottomInset;

    return Scaffold(
      resizeToAvoidBottomInset: true,
      backgroundColor: colors.canvas,
      body: SafeArea(
        bottom: false,
        child: TrashlyAutoHideChromeHost(
          child: Consumer(
            builder: (chromeContext, childRef, _) {
              childRef.listen<CampusHubTab>(
                campusProvider.select((s) => s.activeTab),
                (previous, next) {
                  if (previous != next) {
                    TrashlyChromeVisibilityScope.readControllerOf(chromeContext)
                        ?.show();
                    _tabSlideDirection =
                        (previous != null && next.index < previous.index)
                            ? -1
                            : 1;
                    if (MediaQuery.disableAnimationsOf(chromeContext)) {
                      _tabAnimController.value = 1.0;
                    } else {
                      unawaited(_tabAnimController.forward(from: 0.0));
                    }
                  }
                },
              );
              return Column(
                children: <Widget>[
                  // Top header intentionally kept unchanged.
                  _OfficialHubHeader(
                    activeTab: state.activeTab,
                    onTabSelected: notifier.selectTab,
                    maxWidth: viewportWidth >= 600 ? 680 : double.infinity,
                  ),
                  Expanded(
                    child: Stack(
                      children: <Widget>[
                        const Positioned.fill(
                          child: CampusHubAmbientBackdrop(),
                        ),
                        Center(
                          child: ConstrainedBox(
                            constraints: BoxConstraints(
                              maxWidth:
                                  viewportWidth >= 600 ? 680 : double.infinity,
                            ),
                            child: RepaintBoundary(
                              child: AnimatedBuilder(
                                animation: _tabAnimCurve,
                                builder: (context, child) {
                                  final t = _tabAnimCurve.value;
                                  final opacity =
                                      (0.35 + 0.65 * t).clamp(0.0, 1.0);
                                  final dx =
                                      _tabSlideDirection * 18.0 * (1.0 - t);
                                  return Opacity(
                                    opacity: opacity,
                                    child: Transform.translate(
                                      offset: Offset(dx, 0),
                                      child: child,
                                    ),
                                  );
                                },
                                child: IndexedStack(
                                  index: state.activeTab.index,
                                  children: <Widget>[
                                    TickerMode(
                                      enabled:
                                          state.activeTab == CampusHubTab.events,
                                      child: RefreshIndicator(
                                        onRefresh: notifier.loadAll,
                                        child: ListView(
                                          controller: _eventsScrollController,
                                          physics:
                                              const AlwaysScrollableScrollPhysics(),
                                          padding: EdgeInsets.fromLTRB(
                                            AppSpacing.md,
                                            AppSpacing.md,
                                            AppSpacing.md,
                                            bottomContentPadding,
                                          ),
                                          children: <Widget>[
                                            if (state.isLoading &&
                                                state.events.isEmpty)
                                              const TrashlyCampusHubSkeleton()
                                            else
                                              _EventsTabBody(
                                                events: state.events,
                                                priorityEvents:
                                                    state.priorityEvents,
                                                priorityEventIds:
                                                    state.priorityEventIds
                                                        .toSet(),
                                                activeFilter:
                                                    state.eventStatusFilter,
                                                isNoticeDismissed:
                                                    state.isNoticeDismissed,
                                                errorMessage: state.errorMessage,
                                                hasMoreEvents:
                                                    state.hasMoreEvents,
                                                isLoadingMoreEvents:
                                                    state.isLoadingMoreEvents,
                                                isEventReminded:
                                                    state.isEventReminded,
                                                onFilterChanged: notifier
                                                    .selectEventStatusFilter,
                                                onDismissNotice:
                                                    notifier.dismissPinnedNotice,
                                                onToggleReminder: (id) =>
                                                    unawaited(
                                                  notifier
                                                      .toggleEventReminder(id),
                                                ),
                                                onOpenEventDetail:
                                                    _openEventDetail,
                                                onLoadMoreEvents: () =>
                                                    unawaited(
                                                  notifier.loadMoreEvents(),
                                                ),
                                                onRetry: () => unawaited(
                                                  notifier.loadAll(),
                                                ),
                                                onOpenAskAlumni: () =>
                                                    notifier.selectTab(
                                                  CampusHubTab.askAlumni,
                                                ),
                                              ),
                                          ],
                                        ),
                                      ),
                                    ),
                                    TickerMode(
                                      enabled: state.activeTab ==
                                          CampusHubTab.askAlumni,
                                      child: AskAlumniTab(
                                        questions: state.questions,
                                        scrollController:
                                            _askAlumniScrollController,
                                        isOnWishlist: isOnWishlist,
                                        bottomPadding: bottomContentPadding,
                                        onJoinWishlist: () => unawaited(
                                          wishlistNotifier.joinWishlist(),
                                        ),
                                        onOpenComposer: () {
                                          if (ref
                                              .read(sessionProvider)
                                              .isGenderMissing) {
                                            showStitchToast(
                                              context,
                                              'Account gender is required to post. View-only mode is active.',
                                              icon: Icons.visibility_outlined,
                                            );
                                            return;
                                          }
                                          unawaited(
                                            showAskAlumniComposerSheet(
                                              context: context,
                                              onSubmit:
                                                  notifier.submitAlumniQuestion,
                                            ),
                                          );
                                        },
                                      ),
                                    ),
                                    TickerMode(
                                      enabled: state.activeTab ==
                                          CampusHubTab.opportunities,
                                      child: RefreshIndicator(
                                        onRefresh: notifier.loadAll,
                                        child: ListView(
                                          controller:
                                              _opportunitiesScrollController,
                                          physics:
                                              const AlwaysScrollableScrollPhysics(),
                                          padding: EdgeInsets.fromLTRB(
                                            AppSpacing.md,
                                            AppSpacing.md,
                                            AppSpacing.md,
                                            bottomContentPadding,
                                          ),
                                          children: <Widget>[
                                            if (state.isLoading &&
                                                state.opportunities.isEmpty)
                                              const TrashlyCampusHubSkeleton()
                                            else
                                              OpportunitiesTab(
                                                opportunities:
                                                    state.opportunities,
                                                savedOpportunityIds:
                                                    state.savedOpportunityIds,
                                                activeFilter:
                                                    state.opportunityFilter,
                                                onFilterChanged: notifier
                                                    .selectOpportunityFilter,
                                                onToggleSave: (id) => unawaited(
                                                  notifier
                                                      .toggleSavedOpportunity(
                                                    id,
                                                  ),
                                                ),
                                              ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _OfficialHubHeader extends StatelessWidget {
  const _OfficialHubHeader({
    required this.activeTab,
    required this.onTabSelected,
    required this.maxWidth,
  });

  final CampusHubTab activeTab;
  final ValueChanged<CampusHubTab> onTabSelected;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textTheme = Theme.of(context).textTheme;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: isDark ? colors.canvas.withValues(alpha: 0.95) : null,
        gradient: isDark
            ? null
            : LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: <Color>[
                  AppColors.lightBlueSoft,
                  colors.surface,
                ],
              ),
        border: Border(
          bottom: BorderSide(
            color: isDark
                ? colors.border
                : AppColors.lightBlue.withValues(alpha: 0.16),
            width: 1,
          ),
        ),
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.xs,
              AppSpacing.md,
              AppSpacing.sm,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                TrashlyAutoHideHeader(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: <Widget>[
                          Flexible(
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                const TrashlyLogoMark(size: 36),
                                const SizedBox(width: AppSpacing.xs),
                                Flexible(
                                  child: Text(
                                    'Official Hub',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: textTheme.headlineSmall?.copyWith(
                                      color: colors.inkPrimary,
                                      fontWeight: FontWeight.w600,
                                      letterSpacing: -0.3,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.xs),
                                Semantics(
                                  label: 'Verified',
                                  child: Container(
                                    width: 20,
                                    height: 20,
                                    decoration: BoxDecoration(
                                      color: isDark
                                          ? AppColors.darkBlueSoft
                                          : AppColors.lightBlueSoft,
                                      shape: BoxShape.circle,
                                    ),
                                    child: Icon(
                                      Icons.verified,
                                      size: 14,
                                      color: colors.accentBlue,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          const StitchProfileHeaderButton(),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.sm),
                    ],
                  ),
                ),
                CampusSegmentedTabs(
                  activeTab: activeTab,
                  onTabSelected: onTabSelected,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _EventsTabBody extends StatelessWidget {
  const _EventsTabBody({
    required this.events,
    required this.priorityEvents,
    required this.priorityEventIds,
    required this.activeFilter,
    required this.isNoticeDismissed,
    this.errorMessage,
    this.hasMoreEvents = false,
    this.isLoadingMoreEvents = false,
    required this.isEventReminded,
    required this.onFilterChanged,
    required this.onDismissNotice,
    required this.onToggleReminder,
    required this.onOpenEventDetail,
    required this.onLoadMoreEvents,
    required this.onRetry,
    required this.onOpenAskAlumni,
  });

  final List<CampusEvent> events;
  final List<CampusEvent> priorityEvents;
  final Set<String> priorityEventIds;
  final CampusEventStatusFilter activeFilter;
  final bool isNoticeDismissed;
  final String? errorMessage;
  final bool hasMoreEvents;
  final bool isLoadingMoreEvents;
  final bool Function(String eventId) isEventReminded;
  final ValueChanged<CampusEventStatusFilter> onFilterChanged;
  final VoidCallback onDismissNotice;
  final ValueChanged<String> onToggleReminder;
  final ValueChanged<CampusEvent> onOpenEventDetail;
  final VoidCallback onLoadMoreEvents;
  final VoidCallback onRetry;
  final VoidCallback onOpenAskAlumni;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final liveEvents = events
        .where((e) => e.lifecycle == CampusEventLifecycle.live)
        .toList(growable: false);
    final filteredEvents = events
        .where((e) => e.matchesFilter(activeFilter))
        .toList(growable: false);
    final visiblePriorityEvents = priorityEvents
        .where((e) => e.matchesFilter(activeFilter))
        .toList(growable: false);
    final totalUpdates = events.fold<int>(
      0,
      (sum, e) => sum + e.updates.length,
    );
    final updatedEvent = events.cast<CampusEvent?>().firstWhere(
          (e) => e != null && e.pinnedNotice != null,
          orElse: () => null,
        );
    final firstUpdateTarget = events.cast<CampusEvent?>().firstWhere(
          (e) => e != null && e.updates.isNotEmpty,
          orElse: () => events.isNotEmpty ? events.first : null,
        );
    final showPriorityCarousel = visiblePriorityEvents.isNotEmpty;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final carouselCardWidth = (screenWidth - 64).clamp(240.0, 332.0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        // Status Filter Chips ONLY: All | Live | Upcoming | Completed
        CampusFilterChipBar(
          labels: CampusEventStatusFilter.values
              .map((f) => f.label)
              .toList(growable: false),
          selectedIndex: activeFilter.index,
          onSelected: (index) =>
              onFilterChanged(CampusEventStatusFilter.values[index]),
        ),
        if (events.isNotEmpty &&
            (visiblePriorityEvents.isNotEmpty ||
                liveEvents.isNotEmpty ||
                totalUpdates > 0)) ...<Widget>[
          const SizedBox(height: 12),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              Wrap(
                spacing: 12,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: <Widget>[
                  if (visiblePriorityEvents.isNotEmpty)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Icon(
                          Icons.star_rounded,
                          size: 16,
                          color: CampusHubGlassStyle.amberRing(isDark),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          visiblePriorityEvents.length == 1
                              ? 'Priority event'
                              : '${visiblePriorityEvents.length} priority events',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: CampusHubGlassStyle.inkBody(isDark),
                          ),
                        ),
                      ],
                    ),
                  if (liveEvents.isNotEmpty)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        const CampusLiveDot(),
                        const SizedBox(width: 8),
                        Text(
                          '${liveEvents.length} happening now',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: CampusHubGlassStyle.inkBody(isDark),
                          ),
                        ),
                      ],
                    ),
                ],
              ),
              if (totalUpdates > 0 && firstUpdateTarget != null)
                Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: AppRadius.fullAll,
                    onTap: () => onOpenEventDetail(firstUpdateTarget),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: isDark
                            ? CampusHubGlassStyle.crimson
                                .withValues(alpha: 0.18)
                            : const Color(0xFFFEE2E2),
                        borderRadius: AppRadius.fullAll,
                        border: Border.all(
                          color: isDark
                              ? CampusHubGlassStyle.crimson
                                  .withValues(alpha: 0.40)
                              : CampusHubGlassStyle.crimson
                                  .withValues(alpha: 0.30),
                          width: 1,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Icon(
                            Icons.arrow_upward,
                            size: 13,
                            color: CampusHubGlassStyle.crimsonText(isDark),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            '$totalUpdates new ${totalUpdates == 1 ? 'update' : 'updates'}',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: CampusHubGlassStyle.crimsonText(isDark),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
        if (showPriorityCarousel) ...<Widget>[
          const SizedBox(height: 14),
          SizedBox(
            height: 316,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none,
              itemCount: visiblePriorityEvents.length,
              separatorBuilder: (_, _) => const SizedBox(width: 12),
              itemBuilder: (context, index) {
                final priority = visiblePriorityEvents[index];
                return CampusLivePosterCard(
                  event: priority,
                  isPriority: true,
                  width: carouselCardWidth,
                  onTap: () => onOpenEventDetail(priority),
                );
              },
            ),
          ),
        ],
        if (updatedEvent != null && !isNoticeDismissed) ...<Widget>[
          const SizedBox(height: 16),
          CampusGlassSurface(
            radius: 18,
            blurSigma: 0,
            urgentAmber: true,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () => onOpenEventDetail(updatedEvent),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(
                          minHeight: AppSpacing.minTouchTarget,
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: Row(
                            children: <Widget>[
                              Container(
                                width: 28,
                                height: 28,
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF59E0B)
                                      .withValues(alpha: isDark ? 0.16 : 0.14),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: const Color(0xFFF59E0B)
                                        .withValues(alpha: 0.35),
                                  ),
                                ),
                                child: Icon(
                                  Icons.campaign_outlined,
                                  size: 16,
                                  color: CampusHubGlassStyle.amberText(isDark),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: RichText(
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  text: TextSpan(
                                    style: TextStyle(
                                      fontSize: 12,
                                      height: 1.35,
                                      fontWeight: FontWeight.w500,
                                      color: CampusHubGlassStyle.inkPrimary(
                                        isDark,
                                      ),
                                    ),
                                    children: <TextSpan>[
                                      TextSpan(
                                        text: '${updatedEvent.pinnedNotice!} ',
                                      ),
                                      TextSpan(
                                        text: 'Read update',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w600,
                                          color: CampusHubGlassStyle.amberText(
                                            isDark,
                                          ),
                                          decoration: TextDecoration.underline,
                                        ),
                                      ),
                                    ],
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
                Semantics(
                  button: true,
                  label: 'Dismiss notice',
                  child: InkWell(
                    onTap: () {
                      unawaited(HapticFeedback.selectionClick());
                      onDismissNotice();
                    },
                    borderRadius: AppRadius.fullAll,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        minWidth: AppSpacing.minTouchTarget,
                        minHeight: AppSpacing.minTouchTarget,
                      ),
                      child: Center(
                        child: Icon(
                          Icons.close,
                          size: 16,
                          color: CampusHubGlassStyle.inkMuted(isDark),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 16),
        if (events.isEmpty)
          CampusGlassSurface(
            radius: 28,
            blurSigma: 0,
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: Column(
              children: <Widget>[
                Icon(
                  errorMessage != null
                      ? Icons.cloud_off_outlined
                      : Icons.event_note_outlined,
                  size: 32,
                  color: CampusHubGlassStyle.inkMuted(isDark),
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  errorMessage ?? 'No upcoming campus events',
                  textAlign: TextAlign.center,
                  style: CampusHubGlassStyle.editorial(
                    fontSize: 20,
                    color: CampusHubGlassStyle.inkPrimary(isDark),
                  ),
                ),
                if (errorMessage != null) ...<Widget>[
                  const SizedBox(height: AppSpacing.md),
                  TrashlyButton(
                    label: 'Retry',
                    size: TrashlyButtonSize.compact,
                    leadingIcon: Icons.refresh,
                    onPressed: onRetry,
                  ),
                ],
              ],
            ),
          )
        else if (filteredEvents.isEmpty)
          CampusGlassSurface(
            radius: 28,
            blurSigma: 0,
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.xl,
              vertical: 40,
            ),
            child: Column(
              children: <Widget>[
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.07)
                        : const Color(0xFF0F172A).withValues(alpha: 0.05),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: isDark
                          ? Colors.white.withValues(alpha: 0.12)
                          : const Color(0xFF0F172A).withValues(alpha: 0.08),
                    ),
                  ),
                  child: Icon(
                    Icons.event_busy_outlined,
                    size: 26,
                    color: CampusHubGlassStyle.inkMuted(isDark),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Nothing planned. Check tomorrow',
                  textAlign: TextAlign.center,
                  style: CampusHubGlassStyle.editorial(
                    fontSize: 20,
                    color: CampusHubGlassStyle.inkPrimary(isDark),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'No ${activeFilter.label.toLowerCase()} events right now.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12,
                    color: CampusHubGlassStyle.inkMuted(isDark),
                  ),
                ),
              ],
            ),
          )
        else ...<Widget>[
          for (var i = 0; i < filteredEvents.length; i++) ...<Widget>[
            CampusEventCard(
              event: filteredEvents[i],
              isReminded: isEventReminded(filteredEvents[i].id),
              isPriority: priorityEventIds.contains(filteredEvents[i].id),
              onToggleReminder: () => onToggleReminder(filteredEvents[i].id),
              onOpenDetail: () => onOpenEventDetail(filteredEvents[i]),
            ),
            const SizedBox(height: 16),
          ],
          if (hasMoreEvents || isLoadingMoreEvents) ...<Widget>[
            Center(
              child: isLoadingMoreEvents
                  ? const SizedBox.square(
                      dimension: 22,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : TrashlyButton(
                      label: 'Load more events',
                      variant: TrashlyButtonVariant.subtle,
                      size: TrashlyButtonSize.compact,
                      onPressed: onLoadMoreEvents,
                    ),
            ),
            const SizedBox(height: 16),
          ],
        ],
        // Liquid-glass Ask NITW Alumni CTA card
        ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: AppSpacing.minTouchTarget,
          ),
          child: Material(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(24),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onOpenAskAlumni,
              borderRadius: BorderRadius.circular(24),
              child: CampusGlassSurface(
                radius: 24,
                blurSigma: 0,
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: <Widget>[
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: isDark
                            ? const Color(0xFF14B8A6).withValues(alpha: 0.14)
                            : const Color(0xFFCCFBF1),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: isDark
                              ? const Color(0xFF2DD4BF).withValues(alpha: 0.30)
                              : const Color(0xFF14B8A6).withValues(alpha: 0.30),
                        ),
                      ),
                      child: Icon(
                        Icons.diversity_3,
                        size: 22,
                        color: CampusHubGlassStyle.tealText(isDark),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Row(
                            children: <Widget>[
                              Flexible(
                                child: Text(
                                  'Ask NITW Alumni',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: CampusHubGlassStyle.editorial(
                                    fontSize: 17,
                                    color: CampusHubGlassStyle.inkPrimary(
                                      isDark,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              TrashlyPulseDot(
                                color: CampusHubGlassStyle.tealIcon(isDark),
                                size: 8,
                              ),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Get direct referrals, portfolio critiques, or collaborate on faculty-sponsored projects.',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12.5,
                              color: CampusHubGlassStyle.inkMuted(isDark),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 6),
                    Icon(
                      Icons.chevron_right,
                      size: 20,
                      color: CampusHubGlassStyle.inkMuted(isDark),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Icon(
              Icons.verified_user_outlined,
              size: 14,
              color: CampusHubGlassStyle.inkMuted(isDark),
            ),
            const SizedBox(width: AppSpacing.xs),
            Flexible(
              child: Text(
                'Official announcements verified by campus administration',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12,
                  color: CampusHubGlassStyle.inkMuted(isDark),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
