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
import '../../../../core/widgets/trashly_badge.dart';
import '../../../../core/widgets/trashly_button.dart';
import '../../../../core/widgets/trashly_card.dart';
import '../../../../core/widgets/trashly_logo.dart';
import '../../../../core/widgets/trashly_shell_scaffold.dart';

class _TourOptionItem {
  const _TourOptionItem({
    required this.icon,
    required this.label,
    required this.meaning,
  });

  final IconData icon;
  final String label;
  final String meaning;
}

class _TourStepSpec {
  const _TourStepSpec({
    required this.whereBadge,
    required this.badgeTone,
    required this.heroIcon,
    required this.title,
    required this.summary,
    required this.accentColor,
    required this.accentTint,
    required this.highlightedTabIndex,
    required this.options,
    this.ruleCallout,
  });

  final String whereBadge;
  final TrashlyBadgeTone badgeTone;
  final IconData heroIcon;
  final String title;
  final String summary;
  final Color Function(TrashlyColors colors) accentColor;
  final Color Function(TrashlyColors colors) accentTint;

  /// `0..3` highlights a bottom navigation destination; `null` highlights the
  /// top-right Profile Ring or general controls.
  final int? highlightedTabIndex;
  final List<_TourOptionItem> options;
  final String? ruleCallout;
}

List<_TourStepSpec> _buildTourSteps(String formattedHandle) {
  final greetingHandle =
      formattedHandle.isEmpty ? '@campus_member' : formattedHandle;
  return <_TourStepSpec>[
    _TourStepSpec(
      whereBadge: 'Home Layout · Navigation Bar',
      badgeTone: TrashlyBadgeTone.purge,
      heroIcon: Icons.explore_outlined,
      title: 'Welcome, $greetingHandle',
      summary:
          'Everything in Trashly lives cleanly across four bottom tabs and your top-right Profile Ring.',
      accentColor: (c) => c.roseAccent,
      accentTint: (c) => c.accentRedTint,
      highlightedTabIndex: null,
      options: const <_TourOptionItem>[
        _TourOptionItem(
          icon: Icons.view_carousel_outlined,
          label: 'Bottom Capsule Tabs',
          meaning:
              'Switch anytime between Feed, Confess, Campus, and Connect (Messages).',
        ),
        _TourOptionItem(
          icon: Icons.person_outline,
          label: 'Profile Ring (Top Right)',
          meaning:
              'Tap your avatar ring on any tab to edit your emoji, bio, privacy, or Match Deck.',
        ),
        _TourOptionItem(
          icon: Icons.palette_outlined,
          label: 'Light & Dark Mode',
          meaning:
              'Switch themes cleanly from the header button or Profile → Appearance.',
        ),
      ],
    ),
    _TourStepSpec(
      whereBadge: 'Bottom Tab 1 · Feed',
      badgeTone: TrashlyBadgeTone.purge,
      heroIcon: Icons.dynamic_feed_outlined,
      title: 'Campus Feed & Posts',
      summary:
          'Your live campus stream for discussions, polls, voice-masked whispers, memes, and quick updates.',
      accentColor: (c) => c.brandRed,
      accentTint: (c) => c.accentRedTint,
      highlightedTabIndex: 0,
      options: const <_TourOptionItem>[
        _TourOptionItem(
          icon: Icons.filter_list_outlined,
          label: 'Top Filter Tabs',
          meaning:
              'Narrow posts to All, Confessions, Polls, Whisper, Memes, or Campus announcements.',
        ),
        _TourOptionItem(
          icon: Icons.add_circle_outline,
          label: '+ Compose Button',
          meaning:
              'Create normal or anonymous posts, photo carousels, Polls, or voice-masked Whisper audio.',
        ),
        _TourOptionItem(
          icon: Icons.bookmark_border,
          label: 'Vote, Save & Search',
          meaning:
              'Heart/upvote posts, tap Bookmark to save for later, or Search topics in the header.',
        ),
      ],
    ),
    _TourStepSpec(
      whereBadge: 'Bottom Tab 2 · Confess',
      badgeTone: TrashlyBadgeTone.purple,
      heroIcon: Icons.theater_comedy_outlined,
      title: 'Guess Who Confessions',
      summary:
          'Share anonymous campus confessions with clues and let others try guessing who posted them.',
      accentColor: (c) => c.accentPurple,
      accentTint: (c) => c.accentPurpleTint,
      highlightedTabIndex: 1,
      options: const <_TourOptionItem>[
        _TourOptionItem(
          icon: Icons.lightbulb_outline,
          label: 'Clue Chips',
          meaning:
              'Each card lists clues like Year, Hostel, Branch, or custom hints without naming anyone.',
        ),
        _TourOptionItem(
          icon: Icons.question_answer_outlined,
          label: 'Drop a Guess',
          meaning:
              'Submit a guess inline—your guesses stay private and only the author can view all guesses.',
        ),
        _TourOptionItem(
          icon: Icons.shield_outlined,
          label: 'Anti-Doxx Guard',
          meaning:
              'Phone numbers and roll IDs are automatically blocked to protect student privacy.',
        ),
      ],
    ),
    _TourStepSpec(
      whereBadge: 'Bottom Tab 3 · Campus',
      badgeTone: TrashlyBadgeTone.info,
      heroIcon: Icons.school_outlined,
      title: 'Official Campus Hub',
      summary:
          'Stay updated with verified campus events, alumni Q&As, and curated student opportunities.',
      accentColor: (c) => c.accentBlue,
      accentTint: (c) => c.accentBlueTint,
      highlightedTabIndex: 2,
      options: const <_TourOptionItem>[
        _TourOptionItem(
          icon: Icons.event_available_outlined,
          label: 'Events · Remind Me',
          meaning:
              'See upcoming NITW talks, workshops, and fests; tap Remind Me to track events.',
        ),
        _TourOptionItem(
          icon: Icons.forum_outlined,
          label: 'Ask Alumni',
          meaning:
              'Browse verified alumni advice or join the alumni Q&A wishlist.',
        ),
        _TourOptionItem(
          icon: Icons.work_outline,
          label: 'Opportunities',
          meaning:
              'Find internships, hackathons, and campus programs—save any listing for later.',
        ),
      ],
    ),
    _TourStepSpec(
      whereBadge: 'Bottom Tab 4 · Connect & Messages',
      badgeTone: TrashlyBadgeTone.live,
      heroIcon: Icons.chat_bubble_outline,
      title: 'Campus Connect & Requests',
      summary:
          'Match with fellow students anonymously using interest prompts, requests, and double-blind chats.',
      accentColor: (c) => c.accentGreen,
      accentTint: (c) => c.accentGreenTint,
      highlightedTabIndex: 3,
      ruleCallout:
          'Strict rule: Build your Match Deck (2 prompts + vibe) before viewing profiles, Requests, or Messages.',
      options: const <_TourOptionItem>[
        _TourOptionItem(
          icon: Icons.favorite_outline,
          label: 'Like & Pass',
          meaning:
              'Swiping or tapping Like sends a Request to that user; mutual likes open a chat right away.',
        ),
        _TourOptionItem(
          icon: Icons.mark_chat_unread_outlined,
          label: 'Requests Button',
          meaning:
              'Review incoming likes in one place and tap Accept or Pass before chatting.',
        ),
        _TourOptionItem(
          icon: Icons.visibility_outlined,
          label: 'Double-Blind Reveal',
          meaning:
              'Your real identity stays hidden inside chat until both people choose to reveal.',
        ),
      ],
    ),
    _TourStepSpec(
      whereBadge: 'Top Right · Profile Settings',
      badgeTone: TrashlyBadgeTone.warning,
      heroIcon: Icons.manage_accounts_outlined,
      title: 'Profile, My Activity & Safety',
      summary:
          'Customize your anonymous persona, review your saved posts, or replay this guide anytime.',
      accentColor: (c) => c.accentOrange,
      accentTint: (c) => c.accentOrangeTint,
      highlightedTabIndex: null,
      options: const <_TourOptionItem>[
        _TourOptionItem(
          icon: Icons.history_outlined,
          label: 'My Activity',
          meaning:
              'View every post, confession, reply, upvote, and saved bookmark from your Profile stats.',
        ),
        _TourOptionItem(
          icon: Icons.style_outlined,
          label: 'Edit My Deck & Privacy',
          meaning:
              'Pause your Connect card anytime, toggle Whisper defaults, or update your bio and avatar emoji.',
        ),
        _TourOptionItem(
          icon: Icons.replay_outlined,
          label: 'Campus Guide (Replay Anytime)',
          meaning:
              'Open Profile → Preferences → Campus guide whenever you want to revisit this walkthrough.',
        ),
      ],
    ),
  ];
}

/// Dedicated, non-overlapping walkthrough shown after first-time account creation
/// (or replayed from Profile → Preferences → Campus guide).
class CampusTourScreen extends ConsumerStatefulWidget {
  const CampusTourScreen({
    super.key,
    this.isReplay = false,
  });

  final bool isReplay;

  @override
  ConsumerState<CampusTourScreen> createState() => _CampusTourScreenState();
}

class _CampusTourScreenState extends ConsumerState<CampusTourScreen> {
  late final PageController _pageController;
  int _currentPage = 0;
  bool _isFinishing = false;

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _goToPage(int index, int total) async {
    if (index < 0 || index >= total) return;
    unawaited(HapticFeedback.selectionClick());
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (reduceMotion) {
      _pageController.jumpToPage(index);
      return;
    }
    await _pageController.animateToPage(
      index,
      duration: const Duration(milliseconds: 240),
      curve: Curves.easeOutCubic,
    );
  }

  Future<void> _finishTour() async {
    if (_isFinishing) return;
    setState(() => _isFinishing = true);
    unawaited(HapticFeedback.mediumImpact());
    await ref.read(sessionProvider.notifier).completeAppTour();
    if (!mounted) return;
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      router.go(AppRoutes.feed);
      return;
    }
    if (widget.isReplay) {
      unawaited(Navigator.of(context).maybePop());
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final textTheme = Theme.of(context).textTheme;
    final handle = ref.watch(sessionProvider.select((s) => s.formattedHandle));
    final steps = _buildTourSteps(handle);
    final total = steps.length;
    final isLast = _currentPage == total - 1;

    return Scaffold(
      backgroundColor: colors.canvas,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            // Clean non-overlapping header row
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.screenMargin,
                AppSpacing.xs,
                AppSpacing.screenMargin,
                AppSpacing.xs,
              ),
              child: Row(
                children: <Widget>[
                  const TrashlyLogoMark(size: 32),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Text(
                          'Campus Guide',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.titleMedium?.copyWith(
                            color: colors.inkPrimary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          'Step ${_currentPage + 1} of $total',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.labelSmall?.copyWith(
                            color: colors.inkMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const TrashlyThemeToggleButton(),
                  const SizedBox(width: AppSpacing.xxs),
                  TextButton(
                    key: const ValueKey<String>('onboarding_tour_skip'),
                    onPressed: _isFinishing ? null : () => unawaited(_finishTour()),
                    style: TextButton.styleFrom(
                      minimumSize: const Size(
                        AppSpacing.minTouchTarget,
                        AppSpacing.minTouchTarget,
                      ),
                      foregroundColor: colors.inkMuted,
                    ),
                    child: const Text('Skip'),
                  ),
                ],
              ),
            ),

            // Segmented progress bar
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.screenMargin,
                vertical: AppSpacing.xxs,
              ),
              child: Row(
                children: <Widget>[
                  for (var i = 0; i < total; i++) ...<Widget>[
                    Expanded(
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        height: 4,
                        decoration: BoxDecoration(
                          color: i <= _currentPage
                              ? steps[_currentPage].accentColor(colors)
                              : colors.border,
                          borderRadius: AppRadius.fullAll,
                        ),
                      ),
                    ),
                    if (i < total - 1) const SizedBox(width: 6),
                  ],
                ],
              ),
            ),

            // Dedicated scrollable step content (zero overlays)
            Expanded(
              child: PageView.builder(
                controller: _pageController,
                itemCount: total,
                onPageChanged: (index) {
                  setState(() => _currentPage = index);
                },
                itemBuilder: (context, index) {
                  final step = steps[index];
                  return _TourStepPage(step: step);
                },
              ),
            ),

            // Dedicated bottom dock (outside Expanded PageView so never overlaps content)
            Container(
              decoration: BoxDecoration(
                color: colors.surface,
                border: Border(
                  top: BorderSide(color: colors.border, width: 1),
                ),
              ),
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.screenMargin,
                AppSpacing.sm,
                AppSpacing.screenMargin,
                AppSpacing.md,
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 520),
                  child: Row(
                    children: <Widget>[
                      if (_currentPage > 0) ...<Widget>[
                        TrashlyButton(
                          key: const ValueKey<String>('onboarding_tour_back'),
                          label: 'Back',
                          variant: TrashlyButtonVariant.subtle,
                          size: TrashlyButtonSize.compact,
                          leadingIcon: Icons.arrow_back,
                          onPressed: _isFinishing
                              ? null
                              : () => unawaited(_goToPage(_currentPage - 1, total)),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                      ],
                      Expanded(
                        child: TrashlyButton(
                          key: const ValueKey<String>('onboarding_tour_next'),
                          label: isLast ? 'Start Exploring' : 'Next',
                          isExpanded: true,
                          isLoading: _isFinishing,
                          trailingIcon: isLast
                              ? Icons.check_circle_outline
                              : Icons.arrow_forward,
                          onPressed: _isFinishing
                              ? null
                              : () => unawaited(
                                    isLast
                                        ? _finishTour()
                                        : _goToPage(_currentPage + 1, total),
                                  ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TourStepPage extends StatelessWidget {
  const _TourStepPage({required this.step});

  final _TourStepSpec step;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final textTheme = Theme.of(context).textTheme;
    final accent = step.accentColor(colors);
    final accentTint = step.accentTint(colors);

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screenMargin,
        AppSpacing.sm,
        AppSpacing.screenMargin,
        AppSpacing.lg,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              // Hero overview card
              TrashlyCard(
                backgroundColor: colors.surface,
                borderColor: accent.withValues(alpha: 0.25),
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: <Widget>[
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: accentTint,
                            borderRadius: AppRadius.mdAll,
                            border: Border.all(
                              color: accent.withValues(alpha: 0.28),
                              width: 1,
                            ),
                          ),
                          child: Icon(step.heroIcon, color: accent, size: 22),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: TrashlyBadge(
                              label: step.whereBadge,
                              tone: step.badgeTone,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      step.title,
                      style: textTheme.headlineSmall?.copyWith(
                        color: colors.inkPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      step.summary,
                      style: textTheme.bodyMedium?.copyWith(
                        color: colors.inkMuted,
                        height: 1.45,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    _MiniMapPreview(
                      highlightedTabIndex: step.highlightedTabIndex,
                      accentColor: accent,
                      accentTint: accentTint,
                    ),
                  ],
                ),
              ),

              const SizedBox(height: AppSpacing.md),

              // Options breakdown card
              TrashlyCard(
                backgroundColor: colors.surface,
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'WHAT EACH OPTION MEANS',
                      style: textTheme.labelSmall?.copyWith(
                        color: colors.inkMuted,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.7,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    for (var i = 0; i < step.options.length; i++) ...<Widget>[
                      _OptionMeaningRow(
                        item: step.options[i],
                        accent: accent,
                        accentTint: accentTint,
                      ),
                      if (i < step.options.length - 1) ...<Widget>[
                        const SizedBox(height: AppSpacing.sm),
                        Divider(color: colors.divider, height: 1),
                        const SizedBox(height: AppSpacing.sm),
                      ],
                    ],
                  ],
                ),
              ),

              if (step.ruleCallout != null) ...<Widget>[
                const SizedBox(height: AppSpacing.md),
                Container(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color: accentTint,
                    borderRadius: AppRadius.inputAll,
                    border: Border.all(
                      color: accent.withValues(alpha: 0.3),
                      width: 1,
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Icon(Icons.info_outline, size: 18, color: accent),
                      const SizedBox(width: AppSpacing.xs),
                      Expanded(
                        child: Text(
                          step.ruleCallout!,
                          style: textTheme.bodySmall?.copyWith(
                            color: colors.inkPrimary,
                            fontWeight: FontWeight.w600,
                            height: 1.4,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _OptionMeaningRow extends StatelessWidget {
  const _OptionMeaningRow({
    required this.item,
    required this.accent,
    required this.accentTint,
  });

  final _TourOptionItem item;
  final Color accent;
  final Color accentTint;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final textTheme = Theme.of(context).textTheme;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: accentTint,
            borderRadius: AppRadius.smAll,
          ),
          child: Icon(item.icon, size: 18, color: accent),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                item.label,
                style: textTheme.titleSmall?.copyWith(
                  color: colors.inkPrimary,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                item.meaning,
                style: textTheme.bodySmall?.copyWith(
                  color: colors.inkMuted,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Non-interactive visual map showing which bottom capsule tab or top-right
/// Profile Ring the step is explaining, without overlapping anything.
class _MiniMapPreview extends StatelessWidget {
  const _MiniMapPreview({
    required this.highlightedTabIndex,
    required this.accentColor,
    required this.accentTint,
  });

  final int? highlightedTabIndex;
  final Color accentColor;
  final Color accentTint;

  static const List<({String label, IconData icon})> _tabs =
      <({String label, IconData icon})>[
    (label: 'Feed', icon: Icons.dynamic_feed),
    (label: 'Confess', icon: Icons.theater_comedy),
    (label: 'Campus', icon: Icons.school),
    (label: 'Connect', icon: Icons.chat_bubble),
  ];

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final textTheme = Theme.of(context).textTheme;
    final isProfileStep = highlightedTabIndex == null;

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: colors.surfaceRecessed,
        borderRadius: AppRadius.inputAll,
        border: Border.all(color: colors.borderSubtle, width: 1),
      ),
      child: Row(
        children: <Widget>[
          for (var i = 0; i < _tabs.length; i++) ...<Widget>[
            Expanded(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 4,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: highlightedTabIndex == i
                      ? accentColor
                      : Colors.transparent,
                  borderRadius: AppRadius.fullAll,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Icon(
                      _tabs[i].icon,
                      size: 15,
                      color: highlightedTabIndex == i
                          ? AppColors.darkInkPrimary
                          : colors.inkMuted,
                    ),
                    const SizedBox(height: 2),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        _tabs[i].label,
                        maxLines: 1,
                        style: textTheme.labelSmall?.copyWith(
                          fontSize: 10,
                          fontWeight: highlightedTabIndex == i
                              ? FontWeight.w700
                              : FontWeight.w500,
                          color: highlightedTabIndex == i
                              ? AppColors.darkInkPrimary
                              : colors.inkMuted,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
          Container(
            width: 1,
            height: 28,
            margin: const EdgeInsets.symmetric(horizontal: 6),
            color: colors.divider,
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            decoration: BoxDecoration(
              color: isProfileStep ? accentColor : accentTint,
              borderRadius: AppRadius.fullAll,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Icon(
                  Icons.person,
                  size: 15,
                  color: isProfileStep
                      ? AppColors.darkInkPrimary
                      : accentColor,
                ),
                const SizedBox(height: 2),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    'Profile',
                    maxLines: 1,
                    style: textTheme.labelSmall?.copyWith(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: isProfileStep
                          ? AppColors.darkInkPrimary
                          : accentColor,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
