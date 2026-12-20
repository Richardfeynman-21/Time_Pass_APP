import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trashly/core/router/app_router.dart';
import 'package:trashly/core/router/app_routes.dart';
import 'package:trashly/core/theme/app_colors.dart';
import 'package:trashly/core/theme/theme_provider.dart';
import 'package:trashly/core/widgets/trashly_shell_scaffold.dart';
import 'package:trashly/features/auth/presentation/screens/identity_setup_screen.dart';
import 'package:trashly/features/auth/presentation/screens/sign_in_screen.dart';
import 'package:trashly/features/campus/presentation/screens/official_campus_hub_screen.dart';
import 'package:trashly/features/confessions/presentation/screens/guess_who_screen.dart';
import 'package:trashly/features/confessions/presentation/screens/guesses_screen.dart';
import 'package:trashly/features/confessions/presentation/screens/new_confession_screen.dart';
import 'package:trashly/features/connect/presentation/screens/campus_connect_screen.dart';
import 'package:trashly/features/connect/presentation/screens/connect_requests_screen.dart';
import 'package:trashly/features/feed/presentation/screens/campus_feed_screen.dart';
import 'package:trashly/features/feed/presentation/screens/feed_search_screen.dart';
import 'package:trashly/features/feed/presentation/screens/new_post_screen.dart';
import 'package:trashly/features/messages/presentation/screens/chat_reveal_screen.dart';
import 'package:trashly/features/messages/presentation/screens/messages_screen.dart';
import 'package:trashly/features/profile/presentation/screens/about_me_screen.dart';
import 'package:trashly/features/profile/presentation/screens/account_security_screen.dart';
import 'package:trashly/features/profile/presentation/screens/change_deck_screen.dart';
import 'package:trashly/features/profile/presentation/screens/help_feedback_screen.dart';
import 'package:trashly/features/profile/presentation/screens/my_activity_screen.dart';
import 'package:trashly/features/profile/presentation/screens/privacy_anonymity_screen.dart';
import 'package:trashly/features/profile/presentation/screens/profile_settings_screen.dart';
import 'package:trashly/features/thread/presentation/screens/thread_detail_screen.dart';
import 'package:trashly/main.dart';

import '../../helpers/fake_api_client.dart';

void main() {
  group('AppRoutes', () {
    test('defines exact routes and builds parameterized paths', () {
      expect(AppRoutes.signIn, '/sign-in');
      expect(AppRoutes.onboardingIdentity, '/onboarding/identity');
      expect(AppRoutes.feed, '/feed');
      expect(AppRoutes.feedSearch, '/feed/search');
      expect(AppRoutes.createPost, '/create-post');
      expect(AppRoutes.threadDetail, '/thread/:id');
      expect(AppRoutes.threadDetailPath('42'), '/thread/42');
      expect(AppRoutes.confessions, '/confessions');
      expect(AppRoutes.confessionNew, '/confessions/new');
      expect(AppRoutes.confessionGuesses, '/confessions/:id/guesses');
      expect(AppRoutes.confessionGuessesPath('c_203'), '/confessions/c_203/guesses');
      expect(AppRoutes.campus, '/campus');
      expect(AppRoutes.connect, '/connect');
      expect(AppRoutes.connectRequests, '/connect/requests');
      expect(AppRoutes.messages, '/messages');
      expect(AppRoutes.chatReveal, '/chat/:id/reveal');
      expect(AppRoutes.chatRevealPath('7'), '/chat/7/reveal');
      expect(AppRoutes.profile, '/profile');
      expect(AppRoutes.profileChangeDeck, '/profile/change-deck');
      expect(AppRoutes.profileAccount, '/profile/account');
      expect(AppRoutes.profilePrivacy, '/profile/privacy');
      expect(AppRoutes.profileAbout, '/profile/about');
      expect(AppRoutes.profileHelp, '/profile/help');
      expect(AppRoutes.profileActivity, '/profile/activity');
      expect(
        AppRoutes.profileActivityPath(filter: 'posts'),
        '/profile/activity?filter=posts',
      );
    });
  });

  group('createAppRouter', () {
    final routeCases = <(String path, Type expectedScreen)>[
      (AppRoutes.signIn, SignInScreen),
      (AppRoutes.onboardingIdentity, IdentitySetupScreen),
      (AppRoutes.feed, CampusFeedScreen),
      (AppRoutes.feedSearch, FeedSearchScreen),
      (AppRoutes.createPost, NewPostScreen),
      (AppRoutes.threadDetailPath('1'), ThreadDetailScreen),
      (AppRoutes.confessions, GuessWhoScreen),
      (AppRoutes.confessionNew, NewConfessionScreen),
      (AppRoutes.confessionGuessesPath('c_203'), GuessesScreen),
      (AppRoutes.campus, OfficialCampusHubScreen),
      (AppRoutes.connect, CampusConnectScreen),
      (AppRoutes.connectRequests, ConnectRequestsScreen),
      (AppRoutes.messages, MessagesScreen),
      (AppRoutes.chatRevealPath('1'), ChatRevealScreen),
      (AppRoutes.profile, ProfileSettingsScreen),
      (AppRoutes.profileChangeDeck, ChangeDeckScreen),
      (AppRoutes.profileAccount, AccountSecurityScreen),
      (AppRoutes.profilePrivacy, PrivacyAnonymityScreen),
      (AppRoutes.profileAbout, AboutMeScreen),
      (AppRoutes.profileHelp, HelpFeedbackScreen),
      (AppRoutes.profileActivity, MyActivityScreen),
    ];

    for (final viewport in <Size>[
      const Size(360, 640),
      const Size(412, 915),
    ]) {
      for (final mode in <ThemeMode>[ThemeMode.light, ThemeMode.dark]) {
        testWidgets(
            'all 20 routes render cleanly without overflow at ${viewport.width.toInt()}x${viewport.height.toInt()} ($mode)',
            (tester) async {
          tester.view.physicalSize = viewport;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(() {
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
          });

          for (final (path, expectedScreen) in routeCases) {
            final backend = TestBackendBundle();
            final router = createAppRouter(initialLocation: path);
            addTearDown(router.dispose);

            await tester.pumpWidget(
              ProviderScope(
                overrides: <Override>[
                  themeModeProvider.overrideWith(() => _FixedThemeMode(mode)),
                  ...backend.overrides,
                ],
                child: TrashlyApp(routerOverride: router),
              ),
            );
            await tester.pump(const Duration(milliseconds: 100));

            expect(find.byType(expectedScreen), findsOneWidget);
            expect(tester.takeException(), isNull, reason: 'Route $path failed');
          }
        });
      }
    }

    testWidgets('root path redirects to sign-in and unknown route renders 404',
        (tester) async {
      final backend = TestBackendBundle();
      final rootRouter = createAppRouter(initialLocation: '/');
      addTearDown(rootRouter.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: backend.overrides,
          child: TrashlyApp(routerOverride: rootRouter),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(SignInScreen), findsOneWidget);

      final missingRouter = createAppRouter(initialLocation: '/does-not-exist');
      addTearDown(missingRouter.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: backend.overrides,
          child: TrashlyApp(routerOverride: missingRouter),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Page Not Found'), findsOneWidget);

      final callbackRouter = createAppRouter(
        initialLocation: '/callback?session_id=test-session-123',
      );
      addTearDown(callbackRouter.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: backend.overrides,
          child: TrashlyApp(routerOverride: callbackRouter),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(SignInScreen), findsOneWidget);
      expect(find.text('Page Not Found'), findsNothing);
    });

    testWidgets(
        'notification route aliases (/chat/:id, /posts/:id, /confessions/:id, trashly://) resolve without 404',
        (tester) async {
      final aliasCases = <(String path, Type expectedScreen)>[
        ('/chat/1', ChatRevealScreen),
        ('/chats/1', ChatRevealScreen),
        ('/posts/1', ThreadDetailScreen),
        ('/threads/1', ThreadDetailScreen),
        ('/confessions/conf_203', GuessesScreen),
        ('/requests', ConnectRequestsScreen),
        ('/matches', MessagesScreen),
        ('/thread/1/', ThreadDetailScreen),
        ('trashly://chat/1', ChatRevealScreen),
        ('https://trashly.app/thread/1', ThreadDetailScreen),
      ];

      for (final (path, expectedScreen) in aliasCases) {
        final backend = TestBackendBundle();
        final router = createAppRouter(initialLocation: path);
        addTearDown(router.dispose);

        await tester.pumpWidget(
          ProviderScope(
            overrides: backend.overrides,
            child: TrashlyApp(routerOverride: router),
          ),
        );
        await tester.pump(const Duration(milliseconds: 100));

        expect(
          find.byType(expectedScreen),
          findsOneWidget,
          reason: 'Expected $path to resolve to $expectedScreen',
        );
        expect(
          find.text('Page Not Found'),
          findsNothing,
          reason: 'Route $path unexpectedly hit 404',
        );
      }
    });

    testWidgets('4-tab Stitch capsule shell switches across all 4 branches cleanly',
        (tester) async {
      final backend = TestBackendBundle();
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final router = createAppRouter(initialLocation: AppRoutes.feed);
      addTearDown(router.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: backend.overrides,
          child: TrashlyApp(routerOverride: router),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(CampusFeedScreen), findsOneWidget);
      expect(find.byType(StitchFloatingNavBar), findsOneWidget);

      await tester.tap(find.bySemanticsLabel('Confess'));
      await tester.pumpAndSettle();
      expect(find.byType(GuessWhoScreen), findsOneWidget);

      await tester.tap(find.bySemanticsLabel('Campus'));
      await tester.pumpAndSettle();
      expect(find.byType(OfficialCampusHubScreen), findsOneWidget);

      await tester.tap(find.bySemanticsLabel('Connect'));
      await tester.pumpAndSettle();
      expect(find.byType(MessagesScreen), findsOneWidget);

      await tester.tap(find.bySemanticsLabel('Feed'));
      await tester.pumpAndSettle();
      expect(find.byType(CampusFeedScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'swiping horizontally switches shell pages and hands off right swipe on Messages',
        (tester) async {
      final backend = TestBackendBundle();
      final router = createAppRouter(initialLocation: AppRoutes.feed);
      addTearDown(router.dispose);
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        ProviderScope(
          overrides: backend.overrides,
          child: TrashlyApp(routerOverride: router),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(CampusFeedScreen), findsOneWidget);

      // Swipe left: Feed -> Confess -> Campus -> Messages.
      await tester.fling(
        find.byType(TrashlyShellPageView),
        const Offset(-280, 0),
        1200,
      );
      await tester.pumpAndSettle();
      expect(find.byType(GuessWhoScreen), findsOneWidget);

      await tester.fling(
        find.byType(TrashlyShellPageView),
        const Offset(-280, 0),
        1200,
      );
      await tester.pumpAndSettle();
      expect(find.byType(OfficialCampusHubScreen), findsOneWidget);

      await tester.fling(
        find.byType(TrashlyShellPageView),
        const Offset(-280, 0),
        1200,
      );
      await tester.pumpAndSettle();
      expect(find.byType(MessagesScreen), findsOneWidget);

      // Right swipe directly on a conversation row hands off to shell -> Campus Hub.
      await tester.fling(
        find.text('@coffee_at_2am'),
        const Offset(280, 0),
        1200,
      );
      await tester.pumpAndSettle();
      expect(find.byType(OfficialCampusHubScreen), findsOneWidget);

      expect(tester.takeException(), isNull);
    });

    testWidgets('tapping theme toggle on Profile switches TrashlyApp light/dark mode',
        (tester) async {
      final backend = TestBackendBundle();
      final router = createAppRouter(initialLocation: AppRoutes.profile);
      addTearDown(router.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: backend.overrides,
          child: TrashlyApp(routerOverride: router),
        ),
      );
      await tester.pumpAndSettle();

      final element = tester.element(find.byType(TrashlyApp));
      final container = ProviderScope.containerOf(element);
      expect(container.read(themeModeProvider), ThemeMode.system);

      expect(
        Theme.of(tester.element(find.byType(Scaffold).first))
            .scaffoldBackgroundColor,
        AppColors.lightCanvas,
      );

      await tester.tap(find.byType(TrashlyThemeToggleButton));
      await tester.pumpAndSettle();

      expect(container.read(themeModeProvider), ThemeMode.dark);
      expect(
        Theme.of(tester.element(find.byType(Scaffold).first))
            .scaffoldBackgroundColor,
        AppColors.darkCanvas,
      );
    });
  });
}

class _FixedThemeMode extends ThemeModeNotifier {
  _FixedThemeMode(this._mode);

  final ThemeMode _mode;

  @override
  ThemeMode build() => _mode;
}
