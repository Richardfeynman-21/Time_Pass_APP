import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../features/auth/presentation/screens/identity_setup_screen.dart';
import '../../features/auth/presentation/screens/sign_in_screen.dart';
import '../../features/campus/presentation/screens/event_detail_screen.dart';
import '../../features/campus/presentation/screens/official_campus_hub_screen.dart';
import '../../features/campus/presentation/screens/opportunity_detail_screen.dart';
import '../../features/campus_map/presentation/screens/campus_map_screen.dart';
import '../../features/confessions/presentation/screens/guess_who_screen.dart';
import '../../features/confessions/presentation/screens/guesses_screen.dart';
import '../../features/confessions/presentation/screens/new_confession_screen.dart';
import '../../features/connect/presentation/screens/campus_connect_screen.dart';
import '../../features/connect/presentation/screens/connect_requests_screen.dart';
import '../../features/feed/presentation/screens/campus_feed_screen.dart';
import '../../features/feed/presentation/screens/feed_search_screen.dart';
import '../../features/feed/presentation/screens/new_post_screen.dart';
import '../../features/messages/presentation/screens/chat_reveal_screen.dart';
import '../../features/messages/presentation/screens/messages_screen.dart';
import '../../features/profile/domain/models/my_activity_models.dart';
import '../../features/profile/presentation/screens/about_me_screen.dart';
import '../../features/profile/presentation/screens/account_security_screen.dart';
import '../../features/profile/presentation/screens/change_deck_screen.dart';
import '../../features/profile/presentation/screens/help_feedback_screen.dart';
import '../../features/profile/presentation/screens/my_activity_screen.dart';
import '../../features/profile/presentation/screens/privacy_anonymity_screen.dart';
import '../../features/profile/presentation/screens/profile_settings_screen.dart';
import '../../features/thread/presentation/screens/thread_detail_screen.dart';
import '../notifications/push_notification_service.dart';
import '../session/session_provider.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../widgets/trashly_badge.dart';
import '../widgets/trashly_button.dart';
import '../widgets/trashly_card.dart';
import '../widgets/trashly_icon_button.dart';
import '../widgets/trashly_logo.dart';
import '../widgets/trashly_shell_scaffold.dart';
import 'app_routes.dart';

/// Global router provider for [TrashlyApp], guarded by [sessionProvider].
final appRouterProvider = Provider<GoRouter>((ref) {
  final refreshNotifier = ValueNotifier<int>(0);
  ref.listen<SessionStatus>(
    sessionProvider.select((s) => s.status),
    (_, _) => refreshNotifier.value++,
  );

  final initialStatus = ref.read(sessionProvider).status;
  final initialLocation = switch (initialStatus) {
    SessionStatus.authenticated => AppRoutes.feed,
    SessionStatus.onboarding => AppRoutes.onboardingIdentity,
    SessionStatus.unauthenticated || SessionStatus.unknown => AppRoutes.signIn,
  };

  final router = createAppRouter(
    initialLocation: initialLocation,
    refreshListenable: refreshNotifier,
    redirect: (context, state) {
      final status = ref.read(sessionProvider).status;
      if (status == SessionStatus.unknown) {
        return null;
      }
      final loc = state.matchedLocation;
      final isAuthRoute = loc == AppRoutes.signIn ||
          loc == '/callback' ||
          loc == '/auth/callback' ||
          loc == '/';
      final isOnboarding = loc == AppRoutes.onboardingIdentity;

      if (status == SessionStatus.unauthenticated) {
        return isAuthRoute ? null : AppRoutes.signIn;
      }
      if (status == SessionStatus.onboarding) {
        return (isOnboarding || isAuthRoute)
            ? null
            : AppRoutes.onboardingIdentity;
      }
      if (status == SessionStatus.authenticated &&
          (isAuthRoute || isOnboarding)) {
        return AppRoutes.feed;
      }
      return null;
    },
  );

  ref.onDispose(() {
    refreshNotifier.dispose();
    router.dispose();
  });
  return router;
});

const List<String> _kShellTabTitles = <String>[
  'Campus Feed',
  'Guess Who',
  'Official Hub',
  'Messages',
];

CustomTransitionPage<void> _buildTransitionPage({
  required GoRouterState state,
  required Widget child,
  bool modalVertical = false,
}) {
  return CustomTransitionPage<void>(
    key: state.pageKey,
    child: child,
    transitionDuration: const Duration(milliseconds: 240),
    reverseTransitionDuration: const Duration(milliseconds: 200),
    transitionsBuilder: (context, animation, secondaryAnimation, pageChild) {
      if (MediaQuery.disableAnimationsOf(context)) {
        return pageChild;
      }
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      final beginOffset =
          modalVertical ? const Offset(0, 0.05) : const Offset(0.05, 0);
      return FadeTransition(
        opacity: curved,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: beginOffset,
            end: Offset.zero,
          ).animate(curved),
          child: pageChild,
        ),
      );
    },
  );
}

/// Builds the [GoRouter] wiring all Stitch screens and the 4-tab floating capsule shell.
GoRouter createAppRouter({
  String initialLocation = AppRoutes.signIn,
  GlobalKey<NavigatorState>? navigatorKey,
  GoRouterRedirect? redirect,
  Listenable? refreshListenable,
}) {
  GoRouter.optionURLReflectsImperativeAPIs = true;
  return GoRouter(
    navigatorKey: navigatorKey,
    initialLocation: initialLocation,
    redirect: (context, state) {
      final incomingUri = state.uri;
      if (incomingUri.scheme == 'trashly' ||
          ((incomingUri.scheme == 'http' || incomingUri.scheme == 'https') &&
              (incomingUri.host.toLowerCase() == 'trashly.app' ||
                  incomingUri.host.toLowerCase().endsWith('.trashly.app')))) {
        final mapped = PushNotificationService.normalizeNotificationRoute(
          incomingUri.toString(),
        );
        if (mapped != null) return mapped;
      } else if (incomingUri.path.length > 1 && incomingUri.path.endsWith('/')) {
        final trimmedPath = incomingUri.path.replaceFirst(RegExp(r'/+$'), '');
        if (trimmedPath.isNotEmpty) {
          return incomingUri.hasQuery
              ? '$trimmedPath?${incomingUri.query}'
              : trimmedPath;
        }
      }
      return redirect?.call(context, state);
    },
    refreshListenable: refreshListenable,
    routes: <RouteBase>[
      GoRoute(
        path: '/',
        redirect: (_, _) => AppRoutes.signIn,
      ),
      GoRoute(
        path: '/home',
        redirect: (_, _) => AppRoutes.feed,
      ),
      GoRoute(
        path: '/login',
        redirect: (_, _) => AppRoutes.signIn,
      ),
      GoRoute(
        path: '/callback',
        redirect: (_, _) => AppRoutes.signIn,
      ),
      GoRoute(
        path: '/auth/callback',
        redirect: (_, _) => AppRoutes.signIn,
      ),
      GoRoute(
        path: '/onboarding',
        redirect: (_, _) => AppRoutes.onboardingIdentity,
      ),
      GoRoute(
        path: '/onboarding/handle',
        redirect: (_, _) => AppRoutes.onboardingIdentity,
      ),
      GoRoute(
        path: '/onboarding/deck',
        redirect: (_, _) => AppRoutes.onboardingIdentity,
      ),
      GoRoute(
        path: AppRoutes.signIn,
        builder: (context, state) => const SignInScreen(),
      ),
      GoRoute(
        path: AppRoutes.onboardingIdentity,
        pageBuilder: (context, state) => _buildTransitionPage(
          state: state,
          child: const IdentitySetupScreen(),
        ),
      ),
      GoRoute(
        path: AppRoutes.feedSearch,
        pageBuilder: (context, state) => _buildTransitionPage(
          state: state,
          child: const FeedSearchScreen(),
        ),
      ),
      GoRoute(
        path: AppRoutes.createPost,
        pageBuilder: (context, state) => _buildTransitionPage(
          state: state,
          modalVertical: true,
          child: const NewPostScreen(),
        ),
      ),
      GoRoute(
        path: AppRoutes.threadDetail,
        pageBuilder: (context, state) {
          final id = state.pathParameters['id'] ?? '1';
          return _buildTransitionPage(
            state: state,
            child: ThreadDetailScreen(threadId: id),
          );
        },
      ),
      GoRoute(
        path: '/threads/:id',
        redirect: (_, state) =>
            AppRoutes.threadDetailPath(state.pathParameters['id'] ?? '1'),
      ),
      GoRoute(
        path: '/post/:id',
        redirect: (_, state) =>
            AppRoutes.threadDetailPath(state.pathParameters['id'] ?? '1'),
      ),
      GoRoute(
        path: '/posts/:id',
        redirect: (_, state) =>
            AppRoutes.threadDetailPath(state.pathParameters['id'] ?? '1'),
      ),
      GoRoute(
        path: AppRoutes.campusEventDetail,
        pageBuilder: (context, state) {
          final id = state.pathParameters['id'] ?? 'ev_1';
          return _buildTransitionPage(
            state: state,
            child: EventDetailScreen(eventId: id),
          );
        },
      ),
      GoRoute(
        path: AppRoutes.campusOpportunityDetail,
        pageBuilder: (context, state) {
          final id = state.pathParameters['id'] ?? '';
          return _buildTransitionPage(
            state: state,
            child: OpportunityDetailScreen(opportunityId: id),
          );
        },
      ),
      GoRoute(
        path: AppRoutes.campusMap,
        pageBuilder: (context, state) => _buildTransitionPage(
          state: state,
          child: CampusMapScreen(
            venueId: state.uri.queryParameters['venueId'],
            eventTitle: state.uri.queryParameters['eventTitle'],
          ),
        ),
      ),
      GoRoute(
        path: AppRoutes.confessionNew,
        pageBuilder: (context, state) => _buildTransitionPage(
          state: state,
          modalVertical: true,
          child: const NewConfessionScreen(),
        ),
      ),
      GoRoute(
        path: AppRoutes.confessionGuesses,
        pageBuilder: (context, state) {
          final id = state.pathParameters['id'] ?? 'conf_203';
          final autoFocusReply = state.uri.queryParameters['reply'] == '1';
          return _buildTransitionPage(
            state: state,
            child: GuessesScreen(
              confessionId: id,
              autoFocusReply: autoFocusReply,
            ),
          );
        },
      ),
      GoRoute(
        path: '/confessions/:id',
        redirect: (_, state) {
          final id = state.pathParameters['id'] ?? 'conf_203';
          return id == 'new'
              ? AppRoutes.confessionNew
              : AppRoutes.confessionGuessesPath(id);
        },
      ),
      GoRoute(
        path: AppRoutes.connect,
        pageBuilder: (context, state) => _buildTransitionPage(
          state: state,
          modalVertical: true,
          child: const CampusConnectScreen(),
        ),
      ),
      GoRoute(
        path: AppRoutes.connectRequests,
        pageBuilder: (context, state) => _buildTransitionPage(
          state: state,
          child: const ConnectRequestsScreen(),
        ),
      ),
      GoRoute(
        path: '/requests',
        redirect: (_, _) => AppRoutes.connectRequests,
      ),
      GoRoute(
        path: '/matches',
        redirect: (_, _) => AppRoutes.messages,
      ),
      GoRoute(
        path: '/sparks',
        redirect: (_, _) => AppRoutes.messages,
      ),
      GoRoute(
        path: AppRoutes.chatReveal,
        pageBuilder: (context, state) {
          final id = state.pathParameters['id'] ?? '1';
          return _buildTransitionPage(
            state: state,
            child: ChatRevealScreen(chatId: id),
          );
        },
      ),
      GoRoute(
        path: '/chat/:id',
        redirect: (_, state) =>
            AppRoutes.chatRevealPath(state.pathParameters['id'] ?? '1'),
      ),
      GoRoute(
        path: '/chats/:id',
        redirect: (_, state) =>
            AppRoutes.chatRevealPath(state.pathParameters['id'] ?? '1'),
      ),
      GoRoute(
        path: '/chats/:id/reveal',
        redirect: (_, state) =>
            AppRoutes.chatRevealPath(state.pathParameters['id'] ?? '1'),
      ),
      GoRoute(
        path: '/messages/:id',
        redirect: (_, state) =>
            AppRoutes.chatRevealPath(state.pathParameters['id'] ?? '1'),
      ),
      GoRoute(
        path: AppRoutes.profile,
        pageBuilder: (context, state) => _buildTransitionPage(
          state: state,
          child: const ProfileSettingsScreen(),
        ),
      ),
      GoRoute(
        path: AppRoutes.profileChangeDeck,
        pageBuilder: (context, state) => _buildTransitionPage(
          state: state,
          child: const ChangeDeckScreen(),
        ),
      ),
      GoRoute(
        path: AppRoutes.profileAccount,
        pageBuilder: (context, state) => _buildTransitionPage(
          state: state,
          child: const AccountSecurityScreen(),
        ),
      ),
      GoRoute(
        path: AppRoutes.profilePrivacy,
        pageBuilder: (context, state) => _buildTransitionPage(
          state: state,
          child: const PrivacyAnonymityScreen(),
        ),
      ),
      GoRoute(
        path: AppRoutes.profileAbout,
        pageBuilder: (context, state) => _buildTransitionPage(
          state: state,
          child: const AboutMeScreen(),
        ),
      ),
      GoRoute(
        path: AppRoutes.profileHelp,
        pageBuilder: (context, state) => _buildTransitionPage(
          state: state,
          child: const HelpFeedbackScreen(),
        ),
      ),
      GoRoute(
        path: AppRoutes.profileActivity,
        pageBuilder: (context, state) => _buildTransitionPage(
          state: state,
          child: MyActivityScreen(
            initialFilter: ActivityFilter.fromQuery(
              state.uri.queryParameters['filter'],
            ),
          ),
        ),
      ),
      StatefulShellRoute(
        navigatorContainerBuilder: (context, navigationShell, children) {
          return TrashlyShellPageView(
            currentIndex: navigationShell.currentIndex,
            onPageChanged: (index) {
              navigationShell.goBranch(index);
            },
            children: children,
          );
        },
        builder: (context, state, navigationShell) {
          final index = navigationShell.currentIndex;
          final title = (index >= 0 && index < _kShellTabTitles.length)
              ? _kShellTabTitles[index]
              : 'Trashly';
          return Consumer(
            builder: (context, ref, _) {
              final hasUnread = ref.watch(
                sessionProvider.select((s) => s.unreadConnectCount > 0),
              );
              return TrashlyShellScaffold(
                selectedIndex: index,
                title: title,
                hasUnreadConnect: hasUnread,
                animateBodyTransitions: false,
                onDestinationSelected: (targetIndex) {
                  navigationShell.goBranch(
                    targetIndex,
                    initialLocation:
                        targetIndex == navigationShell.currentIndex,
                  );
                },
                body: navigationShell,
              );
            },
          );
        },
        branches: <StatefulShellBranch>[
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: AppRoutes.feed,
                builder: (context, state) =>
                    const CampusFeedScreen(embeddedInShell: true),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: AppRoutes.confessions,
                builder: (context, state) => const GuessWhoScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: AppRoutes.campus,
                builder: (context, state) => const OfficialCampusHubScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: AppRoutes.messages,
                builder: (context, state) => MessagesScreen(
                  embeddedInShell: true,
                  onOpenMatchDeck: () => context.push(AppRoutes.connect),
                  onOpenChat: (id) =>
                      context.push(AppRoutes.chatRevealPath(id)),
                ),
              ),
            ],
          ),
        ],
      ),
    ],
    errorBuilder: (context, state) => TrashlyPlaceholderScreen(
      title: 'Page Not Found',
      badgeLabel: '404',
      badgeTone: TrashlyBadgeTone.purge,
      description:
          'We could not locate "${state.uri}". Return to the main campus feed.',
      actions: <TrashlyPlaceholderAction>[
        TrashlyPlaceholderAction(
          label: 'Return to Campus Feed',
          variant: TrashlyButtonVariant.primary,
          onPressed: () => context.go(AppRoutes.feed),
        ),
      ],
    ),
  );
}

class TrashlyPlaceholderAction {
  const TrashlyPlaceholderAction({
    required this.label,
    required this.onPressed,
    this.variant = TrashlyButtonVariant.primary,
  });

  final String label;
  final VoidCallback onPressed;
  final TrashlyButtonVariant variant;
}

/// Clean error/fallback screen wired by [createAppRouter].
class TrashlyPlaceholderScreen extends StatelessWidget {
  const TrashlyPlaceholderScreen({
    super.key,
    required this.title,
    required this.description,
    this.badgeLabel,
    this.badgeTone = TrashlyBadgeTone.neutral,
    this.embeddedInShell = false,
    this.onBack,
    this.actions = const <TrashlyPlaceholderAction>[],
  });

  final String title;
  final String description;
  final String? badgeLabel;
  final TrashlyBadgeTone badgeTone;
  final bool embeddedInShell;
  final VoidCallback? onBack;
  final List<TrashlyPlaceholderAction> actions;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final textTheme = Theme.of(context).textTheme;

    final Widget bodyContent = SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.screenMargin),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (!embeddedInShell) ...<Widget>[
            Row(
              children: <Widget>[
                if (onBack != null) ...<Widget>[
                  TrashlyIconButton(
                    icon: Icons.arrow_back_ios_new,
                    semanticLabel: 'Back',
                    onPressed: onBack,
                  ),
                  const SizedBox(width: AppSpacing.xs),
                ],
                const Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: TrashlyBrandWordmark(markSize: 34, fontSize: 20),
                  ),
                ),
                const TrashlyThemeToggleButton(),
              ],
            ),
            const SizedBox(height: AppSpacing.xl),
          ],
          TrashlyCard(
            backgroundColor: colors.cardSurface,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                if (badgeLabel != null) ...<Widget>[
                  TrashlyBadge(
                    label: badgeLabel!,
                    tone: badgeTone,
                    showDot: badgeTone == TrashlyBadgeTone.live,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                ],
                Text(
                  title,
                  style: textTheme.headlineMedium,
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  description,
                  style: textTheme.bodyMedium?.copyWith(
                    color: colors.inkMuted,
                  ),
                ),
                if (actions.isNotEmpty) ...<Widget>[
                  const SizedBox(height: AppSpacing.xl),
                  for (var i = 0; i < actions.length; i++) ...<Widget>[
                    TrashlyButton(
                      label: actions[i].label,
                      variant: actions[i].variant,
                      isExpanded: true,
                      onPressed: actions[i].onPressed,
                    ),
                    if (i < actions.length - 1)
                      const SizedBox(height: AppSpacing.sm),
                  ],
                ],
              ],
            ),
          ),
        ],
      ),
    );

    if (embeddedInShell) {
      return bodyContent;
    }

    return Scaffold(
      resizeToAvoidBottomInset: true,
      backgroundColor: colors.canvas,
      body: SafeArea(child: bodyContent),
    );
  }
}
