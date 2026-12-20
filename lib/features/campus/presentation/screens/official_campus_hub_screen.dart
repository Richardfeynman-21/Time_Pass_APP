import 'dart:async' show unawaited;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/session/session_provider.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/stitch_toast.dart';
import '../../../../core/widgets/trashly_button.dart';
import '../../../../core/widgets/trashly_card.dart';
import '../../../../core/widgets/trashly_chrome_visibility.dart';
import '../../../../core/widgets/trashly_logo.dart';
import '../../../../core/widgets/trashly_pulse_dot.dart';
import '../../../../core/widgets/trashly_shell_scaffold.dart';
import '../../../../core/widgets/trashly_skeleton.dart';
import '../../domain/models/campus_models.dart';
import '../providers/campus_provider.dart';
import '../widgets/ask_alumni_tab.dart';
import '../widgets/campus_event_card.dart';
import '../widgets/campus_segmented_tabs.dart';
import '../widgets/opportunities_tab.dart';

/// Feature 8: Official Campus Hub (`/campus`).
///
/// Replicates Stitch Campus Hub (`00`, `26`–`29`, `31`, `33`–`34`, `58`–`59`)
/// across Events, Ask Alumni, and Opportunities in Light and AMOLED Dark modes.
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
                    TrashlyChromeVisibilityScope.maybeOf(chromeContext)?.show();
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
                  _OfficialHubHeader(
                    activeTab: state.activeTab,
                    onTabSelected: notifier.selectTab,
                    maxWidth: viewportWidth >= 600 ? 680 : double.infinity,
                  ),
                  Expanded(
                    child: Center(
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
                              final opacity = (0.35 + 0.65 * t).clamp(0.0, 1.0);
                              final dx = _tabSlideDirection * 18.0 * (1.0 - t);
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
                                    if (state.isLoading && state.events.isEmpty)
                                      const TrashlyCampusHubSkeleton()
                                    else
                                      _EventsTabBody(
                                        events: state.events,
                                        errorMessage: state.errorMessage,
                                        isEventReminded: state.isEventReminded,
                                        onToggleReminder: (id) => unawaited(
                                          notifier.toggleEventReminder(id),
                                        ),
                                        onRetry: () =>
                                            unawaited(notifier.loadAll()),
                                        onOpenAskAlumni: () => notifier
                                            .selectTab(CampusHubTab.askAlumni),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                            TickerMode(
                              enabled:
                                  state.activeTab == CampusHubTab.askAlumni,
                              child: AskAlumniTab(
                                questions: state.questions,
                                scrollController: _askAlumniScrollController,
                                isOnWishlist: isOnWishlist,
                                bottomPadding: bottomContentPadding,
                                onJoinWishlist: () =>
                                    unawaited(wishlistNotifier.joinWishlist()),
                                onOpenComposer: () {
                                  if (ref.read(sessionProvider).isGenderMissing) {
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
                                      onSubmit: notifier.submitAlumniQuestion,
                                    ),
                                  );
                                },
                              ),
                            ),
                            TickerMode(
                              enabled:
                                  state.activeTab == CampusHubTab.opportunities,
                              child: RefreshIndicator(
                                onRefresh: notifier.loadAll,
                                child: ListView(
                                  controller: _opportunitiesScrollController,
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
                                        opportunities: state.opportunities,
                                        savedOpportunityIds:
                                            state.savedOpportunityIds,
                                        onToggleSave: (id) => unawaited(
                                          notifier.toggleSavedOpportunity(id),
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
    this.errorMessage,
    required this.isEventReminded,
    required this.onToggleReminder,
    required this.onRetry,
    required this.onOpenAskAlumni,
  });

  final List<CampusEvent> events;
  final String? errorMessage;
  final bool Function(String eventId) isEventReminded;
  final ValueChanged<String> onToggleReminder;
  final VoidCallback onRetry;
  final VoidCallback onOpenAskAlumni;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textTheme = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (events.isEmpty)
          TrashlyCard(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: Column(
              children: <Widget>[
                Icon(
                  errorMessage != null
                      ? Icons.cloud_off_outlined
                      : Icons.event_note_outlined,
                  size: 32,
                  color: colors.inkMuted,
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  errorMessage ?? 'No upcoming campus events',
                  textAlign: TextAlign.center,
                  style: textTheme.titleSmall?.copyWith(
                    color: colors.inkPrimary,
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
        else
          for (var i = 0; i < events.length; i++) ...<Widget>[
            CampusEventCard(
              event: events[i],
              isReminded: isEventReminded(events[i].id),
              onToggleReminder: () => onToggleReminder(events[i].id),
            ),
            const SizedBox(height: AppSpacing.md),
          ],
        ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: AppSpacing.minTouchTarget,
          ),
          child: Material(
            color: colors.cardSurface,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: AppRadius.inputAll,
              side: BorderSide(color: colors.border, width: 1),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onOpenAskAlumni,
              borderRadius: AppRadius.inputAll,
              highlightColor: colors.surfacePressed.withValues(alpha: 0.4),
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Row(
                  children: <Widget>[
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: isDark
                            ? AppColors.darkBlueSoft
                            : AppColors.lightBlueSoft,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.diversity_3,
                        size: 22,
                        color: colors.accentBlue,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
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
                                  style: textTheme.titleMedium?.copyWith(
                                    color: colors.inkPrimary,
                                  ),
                                ),
                              ),
                              const SizedBox(width: AppSpacing.xs),
                              TrashlyPulseDot(
                                color: colors.accentGreen,
                                size: 8,
                              ),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.xxs),
                          Text(
                            'Get direct referrals, portfolio critiques, or collaborate on faculty-sponsored projects.',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.bodySmall?.copyWith(
                              color: colors.inkMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Icon(
                      Icons.chevron_right,
                      size: 20,
                      color: colors.inkMuted,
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
              color: colors.inkMuted,
            ),
            const SizedBox(width: AppSpacing.xs),
            Flexible(
              child: Text(
                'Official announcements verified by campus administration',
                textAlign: TextAlign.center,
                style: textTheme.labelMedium?.copyWith(
                  color: colors.inkMuted,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
