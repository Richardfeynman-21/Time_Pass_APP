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
import '../../../../core/theme/theme_provider.dart';
import '../../../../core/widgets/stitch_toast.dart';
import '../../../../core/widgets/trashly_chrome_visibility.dart';
import '../../../../core/widgets/trashly_icon_button.dart';
import '../../../auth/domain/models/auth_models.dart';
import '../../../auth/presentation/screens/campus_tour_screen.dart';
import '../../domain/models/my_activity_models.dart';
import '../../domain/models/profile_models.dart';
import '../providers/profile_provider.dart';
import '../widgets/profile_header.dart';
import '../widgets/profile_settings_widgets.dart';
import '../widgets/profile_shared_widgets.dart';
import '../widgets/profile_sheets.dart';
import 'about_me_screen.dart';
import 'account_security_screen.dart';
import 'change_deck_screen.dart';
import 'help_feedback_screen.dart';
import 'my_activity_screen.dart';
import 'privacy_anonymity_screen.dart';

/// Main Profile & Settings screen (`/profile`) matching Stitch designs.
class ProfileSettingsScreen extends ConsumerStatefulWidget {
  const ProfileSettingsScreen({super.key});

  @override
  ConsumerState<ProfileSettingsScreen> createState() =>
      _ProfileSettingsScreenState();
}

class _ProfileSettingsScreenState extends ConsumerState<ProfileSettingsScreen> {
  bool _isEditingHandle = false;
  bool _isSavingHandle = false;
  bool _isLoggingOut = false;
  late final TextEditingController _handleController;
  late final FocusNode _handleFocusNode;

  @override
  void initState() {
    super.initState();
    _handleController = TextEditingController(
      text: ref.read(profileProvider).formattedHandle,
    );
    _handleFocusNode = FocusNode();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(ref.read(profileProvider.notifier).refreshProfile());
      unawaited(ref.read(deckPresetsProvider.notifier).loadPresets());
    });
  }

  @override
  void dispose() {
    _handleController.dispose();
    _handleFocusNode.dispose();
    super.dispose();
  }

  void _startHandleEdit(String currentFormattedHandle) {
    setState(() {
      _handleController.text = currentFormattedHandle;
      _isEditingHandle = true;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _handleFocusNode.requestFocus();
    });
  }

  void _cancelHandleEdit() {
    setState(() {
      _isEditingHandle = false;
    });
  }

  Future<void> _submitHandleEdit() async {
    if (_isSavingHandle) return;
    final raw = _handleController.text.trim();
    if (raw.isEmpty) {
      setState(() => _isEditingHandle = false);
      return;
    }
    setState(() => _isSavingHandle = true);
    try {
      final error = await ref.read(profileProvider.notifier).updateHandle(raw);
      if (!mounted) return;
      if (error != null) {
        showStitchToast(
          context,
          error,
          icon: Icons.error_outline,
          iconColor: context.trashlyColors.error,
        );
        return;
      }
      showStitchToast(
        context,
        'Anonymous handle saved',
        icon: Icons.check_circle,
      );
      setState(() {
        _isEditingHandle = false;
      });
    } finally {
      if (mounted) {
        setState(() => _isSavingHandle = false);
      }
    }
  }

  void _pushRoute(String route, Widget fallback) {
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      unawaited(router.push(route));
      return;
    }
    unawaited(
      Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => fallback),
      ),
    );
  }

  Future<void> _handleLogout() async {
    if (_isLoggingOut) return;
    setState(() => _isLoggingOut = true);
    try {
      await ref.read(sessionProvider.notifier).logout();
      if (!mounted) return;
      showStitchToast(
        context,
        'Logged out of Trashly',
        icon: Icons.check_circle,
      );
      final router = GoRouter.maybeOf(context);
      if (router != null) {
        router.go(AppRoutes.signIn);
      }
    } finally {
      if (mounted) {
        setState(() => _isLoggingOut = false);
      }
    }
  }

  String _notificationsSummary(UserProfileState profile) {
    final active = <String>[
      if (profile.notifMatches) 'Matches',
      if (profile.notifMessages) 'Messages',
      if (profile.notifConfessions) 'Confessions',
    ];
    if (active.length == 3) return 'Matches, messages & confession replies';
    if (active.isEmpty) return 'All muted';
    return active.join(', ');
  }

  String _aboutSummary(UserProfileState profile) {
    final previewInterests = profile.interests.take(3).join(', ');
    return previewInterests.isEmpty ? 'Add your interests' : previewInterests;
  }

  String _deckSummary(UserProfileState profile, MatchDeckPreset preset) {
    if (!profile.hasConfiguredDeck) {
      return 'Not created yet';
    }
    final name = preset.title.isNotEmpty ? preset.title : 'Custom Deck';
    final status = profile.isDeckLive ? 'Live' : 'Paused';
    return '$name · $status';
  }

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(profileProvider);
    final presetsBundle = ref.watch(deckPresetsProvider);
    final session = ref.watch(sessionProvider);
    final preset = profile.activeDeckId.isEmpty
        ? const MatchDeckPreset.empty()
        : presetsBundle.presets.firstWhere(
            (d) => d.id == profile.activeDeckId,
            orElse: () => const MatchDeckPreset.empty(),
          );
    final verifiedBadgeLabel = session.verifiedProfile?.mode ==
            AuthPortalMode.alumni
        ? 'Verified NITW alumni'
        : 'Verified NITW student';
    final colors = context.trashlyColors;
    final textTheme = Theme.of(context).textTheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = ProfileStyleTokens.accentSolid(context);
    final accentFg = ProfileStyleTokens.accentText(context);
    final accentSoft = ProfileStyleTokens.accentSoftFill(context);

    return Scaffold(
      resizeToAvoidBottomInset: true,
      backgroundColor: colors.canvas,
      body: TrashlyAutoHideChromeHost(
        child: Column(
          children: <Widget>[
            const ProfileHeader(
              title: 'Profile',
              backLabel: 'Trashly',
              isBrandBackLabel: true,
              showProfileAction: true,
              fallbackRoute: AppRoutes.feed,
            ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: () async {
                await Future.wait(<Future<void>>[
                  ref.read(profileProvider.notifier).refreshProfile(),
                  ref.read(deckPresetsProvider.notifier).loadPresets(force: true),
                ]);
              },
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  AppSpacing.lg,
                  AppSpacing.md,
                  AppSpacing.xl,
                ),
                child: SafeArea(
                  top: false,
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 448),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          // Top profile section
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: <Widget>[
                              ProfileAvatarHeader(
                                emoji: profile.avatarEmoji,
                                handle: profile.formattedHandle.isEmpty
                                    ? '@anonymous'
                                    : profile.formattedHandle,
                                onTapEdit: () => unawaited(
                                  showAvatarPickerSheet(
                                    context,
                                    ref,
                                    profile.avatarEmoji,
                                  ),
                                ),
                              ),
                              const SizedBox(height: AppSpacing.sm),
                              if (!_isEditingHandle)
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  mainAxisSize: MainAxisSize.min,
                                  children: <Widget>[
                                    Flexible(
                                      child: Text(
                                        profile.formattedHandle.isEmpty
                                            ? '@anonymous'
                                            : profile.formattedHandle,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: textTheme.headlineSmall?.copyWith(
                                          color: colors.inkPrimary,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: AppSpacing.xs),
                                    TrashlyIconButton(
                                      icon: Icons.edit_outlined,
                                      semanticLabel: 'Edit anonymous handle',
                                      backgroundColor:
                                          ProfileStyleTokens.subtleSurface(
                                        context,
                                      ),
                                      borderColor: colors.border,
                                      iconColor: colors.inkMuted,
                                      visualSize: 32,
                                      iconSize: 16,
                                      onPressed: () => _startHandleEdit(
                                        profile.formattedHandle,
                                      ),
                                    ),
                                  ],
                                )
                            else
                              ConstrainedBox(
                                constraints: const BoxConstraints(maxWidth: 320),
                                child: Row(
                                  children: <Widget>[
                                    Expanded(
                                      child: TextField(
                                        controller: _handleController,
                                        focusNode: _handleFocusNode,
                                        maxLength: 20,
                                        textInputAction: TextInputAction.done,
                                        onSubmitted: (_) =>
                                            unawaited(_submitHandleEdit()),
                                        style: textTheme.bodySmall?.copyWith(
                                          color: colors.inkPrimary,
                                        ),
                                        decoration: InputDecoration(
                                          counterText: '',
                                          isDense: true,
                                          filled: true,
                                          fillColor: colors.cardSurface,
                                          contentPadding:
                                              const EdgeInsets.symmetric(
                                            horizontal: AppSpacing.md,
                                            vertical: AppSpacing.sm,
                                          ),
                                          enabledBorder: OutlineInputBorder(
                                            borderRadius: AppRadius.mdAll,
                                            borderSide: BorderSide(
                                              color: accent,
                                              width: 1,
                                            ),
                                          ),
                                          focusedBorder: OutlineInputBorder(
                                            borderRadius: AppRadius.mdAll,
                                            borderSide: BorderSide(
                                              color: accent,
                                              width: 1.5,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: AppSpacing.xs),
                                    SizedBox(
                                      height: AppSpacing.minTouchTarget,
                                      child: Material(
                                        color: accent,
                                        borderRadius: AppRadius.mdAll,
                                        clipBehavior: Clip.antiAlias,
                                        child: InkWell(
                                          onTap: _isSavingHandle
                                              ? null
                                              : () => unawaited(
                                                    _submitHandleEdit(),
                                                  ),
                                          borderRadius: AppRadius.mdAll,
                                          child: Padding(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: AppSpacing.md,
                                            ),
                                            child: Center(
                                              child: Text(
                                                'Save',
                                                style: textTheme.labelMedium
                                                    ?.copyWith(
                                                  color: AppColors
                                                      .darkInkPrimary,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: AppSpacing.xxs),
                                    TrashlyIconButton(
                                      icon: Icons.close,
                                      semanticLabel: 'Cancel',
                                      backgroundColor:
                                          ProfileStyleTokens.subtleSurface(
                                        context,
                                      ),
                                      borderColor: colors.border,
                                      iconColor: colors.inkMuted,
                                      visualSize: 40,
                                      iconSize: 18,
                                      onPressed: _cancelHandleEdit,
                                    ),
                                  ],
                                ),
                              ),
                            const SizedBox(height: AppSpacing.xs),
                            Wrap(
                              alignment: WrapAlignment.center,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              spacing: AppSpacing.xs,
                              runSpacing: AppSpacing.xs,
                              children: <Widget>[
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: <Widget>[
                                    Icon(
                                      Icons.visibility_off_outlined,
                                      size: 14,
                                      color: colors.inkMuted,
                                    ),
                                    const SizedBox(width: AppSpacing.xxs),
                                    Text(
                                      'Real name hidden',
                                      style: textTheme.bodySmall?.copyWith(
                                        color: colors.inkMuted,
                                      ),
                                    ),
                                  ],
                                ),
                                if (profile.campusTag.trim().isNotEmpty)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: AppSpacing.xs,
                                      vertical: AppSpacing.xxs,
                                    ),
                                    decoration: BoxDecoration(
                                      color: accentSoft,
                                      borderRadius: AppRadius.fullAll,
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: <Widget>[
                                        Icon(
                                          Icons.school,
                                          size: 13,
                                          color: accentFg,
                                        ),
                                        const SizedBox(width: AppSpacing.xxs),
                                        Text(
                                          profile.campusTag,
                                          style: textTheme.labelSmall?.copyWith(
                                            color: accentFg,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            ConstrainedBox(
                              constraints: const BoxConstraints(
                                maxWidth: 320,
                                minHeight: AppSpacing.minTouchTarget,
                              ),
                              child: Material(
                                color: Colors.transparent,
                                borderRadius: AppRadius.mdAll,
                                clipBehavior: Clip.antiAlias,
                                child: InkWell(
                                  onTap: () {
                                    unawaited(HapticFeedback.selectionClick());
                                    unawaited(
                                      showEditBioSheet(
                                        context,
                                        ref,
                                        profile.bio,
                                      ),
                                    );
                                  },
                                  borderRadius: AppRadius.mdAll,
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: AppSpacing.md,
                                      vertical: AppSpacing.xs,
                                    ),
                                    child: Text(
                                      profile.bio.trim().isEmpty
                                          ? 'Tap to add a short bio...'
                                          : profile.bio,
                                      textAlign: TextAlign.center,
                                      style: textTheme.bodySmall?.copyWith(
                                        color: profile.bio.trim().isEmpty
                                            ? colors.inkMuted
                                            : colors.inkPrimary,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: AppSpacing.md),
                            ProfileStatsRow(
                              matchesCount: profile.matchesCount,
                              postsCount: profile.postsCount,
                              confessionsCount: profile.confessionsCount,
                              onTapPosts: () => _pushRoute(
                                AppRoutes.profileActivityPath(filter: 'posts'),
                                const MyActivityScreen(
                                  initialFilter: ActivityFilter.posts,
                                ),
                              ),
                              onTapConfessions: () => _pushRoute(
                                AppRoutes.profileActivityPath(
                                  filter: 'confessions',
                                ),
                                const MyActivityScreen(
                                  initialFilter: ActivityFilter.confessions,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.xl),
                        // My Deck card
                        ProfileDeckPreviewCard(
                          profile: profile,
                          preset: preset,
                          onChangeDeck: () => _pushRoute(
                            AppRoutes.profileChangeDeck,
                            const ChangeDeckScreen(),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xl),
                        // Group 1: Profile & Safety
                        const ProfileSectionLabel(label: 'Profile & Safety'),
                        const SizedBox(height: AppSpacing.xs),
                        ProfileGroupedListCard(
                          children: <Widget>[
                            ProfileSettingsTile(
                              icon: Icons.style_outlined,
                              title: profile.hasConfiguredDeck
                                  ? 'Edit my deck'
                                  : 'Create my deck',
                              subtitle: _deckSummary(profile, preset),
                              onTap: () => _pushRoute(
                                AppRoutes.profileChangeDeck,
                                const ChangeDeckScreen(),
                              ),
                            ),
                            ProfileSettingsTile(
                              icon: Icons.manage_accounts_outlined,
                              title: 'Account',
                              subtitle:
                                  '${profile.formattedHandle.isEmpty ? '@anonymous' : profile.formattedHandle} · $verifiedBadgeLabel',
                              onTap: () => _pushRoute(
                                AppRoutes.profileAccount,
                                const AccountSecurityScreen(),
                              ),
                            ),
                            ProfileSettingsTile(
                              icon: Icons.interests_outlined,
                              title: 'About me',
                              subtitle: _aboutSummary(profile),
                              onTap: () => _pushRoute(
                                AppRoutes.profileAbout,
                                const AboutMeScreen(),
                              ),
                            ),
                            ProfileSettingsTile(
                              icon: Icons.admin_panel_settings_outlined,
                              title: 'Privacy',
                              subtitle:
                                  '${profile.visibilityMode.title} · ${profile.mutualRevealEnabled ? 'Mutual reveal enabled' : 'Open profile'}',
                              onTap: () => _pushRoute(
                                AppRoutes.profilePrivacy,
                                const PrivacyAnonymityScreen(),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.md),
                        // Group 2: Preferences
                        const ProfileSectionLabel(label: 'Preferences'),
                        const SizedBox(height: AppSpacing.xs),
                        ProfileGroupedListCard(
                          children: <Widget>[
                            ProfileSettingsTile(
                              icon: Icons.notifications_outlined,
                              title: 'Notifications',
                              subtitle: _notificationsSummary(profile),
                              onTap: () => unawaited(
                                showNotificationsSheet(
                                  context,
                                  ref,
                                  initialMatches: profile.notifMatches,
                                  initialMessages: profile.notifMessages,
                                  initialConfessions: profile.notifConfessions,
                                ),
                              ),
                            ),
                            ProfileSettingsTile(
                              icon: Icons.palette_outlined,
                              title: 'Appearance',
                              subtitle: switch (ref.watch(themeModeProvider)) {
                                ThemeMode.system =>
                                  'System (${isDark ? 'AMOLED Dark' : 'Light'})',
                                ThemeMode.dark => 'AMOLED Dark mode',
                                ThemeMode.light => 'Light mode',
                              },
                              onTap: () => unawaited(
                                showAppearanceSheet(context, ref),
                              ),
                            ),
                            ProfileSettingsTile(
                              icon: Icons.explore_outlined,
                              title: 'Campus guide',
                              subtitle:
                                  'Quick tour of what is where and what options mean',
                              onTap: () {
                                ref
                                    .read(sessionProvider.notifier)
                                    .startAppTour();
                                final router = GoRouter.maybeOf(context);
                                if (router != null) {
                                  router.go(AppRoutes.onboardingTour);
                                } else {
                                  unawaited(
                                    Navigator.of(context).push(
                                      MaterialPageRoute<void>(
                                        builder: (_) =>
                                            const CampusTourScreen(
                                          isReplay: true,
                                        ),
                                      ),
                                    ),
                                  );
                                }
                              },
                            ),
                            ProfileSettingsTile(
                              icon: Icons.help_outline,
                              title: 'Help & feedback',
                              subtitle: 'FAQs, admin contacts, feedback & account',
                              onTap: () => _pushRoute(
                                AppRoutes.profileHelp,
                                const HelpFeedbackScreen(),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.md),
                        ProfileAccountFooter(
                          onLogout: () => unawaited(_handleLogout()),
                        ),
                      ],
                    ),
                  ),
                ),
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
