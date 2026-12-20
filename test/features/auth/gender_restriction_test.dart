import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trashly/core/session/session_provider.dart';
import 'package:trashly/core/storage/token_storage.dart';
import 'package:trashly/core/theme/app_theme.dart';
import 'package:trashly/core/widgets/gender_required_notice.dart';
import 'package:trashly/features/auth/domain/models/auth_models.dart';
import 'package:trashly/features/confessions/presentation/providers/confession_provider.dart';
import 'package:trashly/features/confessions/presentation/screens/guess_who_screen.dart';
import 'package:trashly/features/confessions/presentation/screens/new_confession_screen.dart';
import 'package:trashly/features/connect/presentation/providers/connect_provider.dart';
import 'package:trashly/features/connect/presentation/screens/campus_connect_screen.dart';
import 'package:trashly/features/feed/domain/models/feed_models.dart';
import 'package:trashly/features/feed/presentation/providers/feed_provider.dart';
import 'package:trashly/features/feed/presentation/screens/campus_feed_screen.dart';
import 'package:trashly/features/feed/presentation/screens/new_post_screen.dart';
import 'package:trashly/features/profile/domain/models/profile_models.dart';
import 'package:trashly/features/profile/presentation/providers/profile_provider.dart';
import 'package:trashly/features/profile/presentation/screens/change_deck_screen.dart';
import 'package:trashly/features/thread/presentation/providers/thread_provider.dart';

import '../../helpers/fake_api_client.dart';

Future<TestBackendBundle> _createBundleWithoutGender({
  bool onboarded = true,
}) async {
  final backend = TestBackendBundle(onboarded: onboarded);
  backend.adapter.verifiedProfileJson['gender_label'] = 'Not shared by Google';
  (backend.adapter.userJson['about_me'] as Map<String, dynamic>)['gender'] = '';
  return backend;
}

Future<void> _seedSessionWithoutGender(
  ProviderContainer container,
  TestBackendBundle backend,
) async {
  await container.read(sessionProvider.notifier).onOAuthAuthenticated(
        verifiedProfile:
            VerifiedCampusProfile.fromJson(backend.adapter.verifiedProfileJson),
        tokens: const AuthTokens(
          accessToken: 'test-access-token',
          refreshToken: 'test-refresh-token',
        ),
        onboarded: true,
        user: UserProfileState.fromJson(backend.adapter.userJson),
      );
}

void main() {
  group('SessionState.isGenderMissing', () {
    test('detects missing vs specified gender on loaded sessions', () {
      const unbootstrapped = SessionState();
      expect(unbootstrapped.isGenderMissing, isFalse);

      final missingGender = SessionState(
        status: SessionStatus.authenticated,
        user: const UserProfileState.empty().copyWith(handle: 'no_gender_user'),
        verifiedProfile: const VerifiedCampusProfile(
          genderLabel: 'Not shared by Google',
          domainLabel: '@student.nitw.ac.in',
          cohortBadge: 'Permanently locked',
          mode: AuthPortalMode.student,
        ),
      );
      expect(missingGender.isGenderMissing, isTrue);

      final withUserGender = missingGender.copyWith(
        user: missingGender.user.copyWith(gender: 'Female'),
      );
      expect(withUserGender.isGenderMissing, isFalse);

      final withVerifiedGender = SessionState(
        status: SessionStatus.authenticated,
        user: const UserProfileState.empty().copyWith(handle: 'male_user'),
        verifiedProfile: const VerifiedCampusProfile(
          genderLabel: 'Male',
          domainLabel: '@student.nitw.ac.in',
          cohortBadge: 'Permanently locked',
          mode: AuthPortalMode.student,
        ),
      );
      expect(withVerifiedGender.isGenderMissing, isFalse);
    });
  });

  group('Provider guards when gender is not specified', () {
    test('blocks deck, posting, replies, confessions, and guesses', () async {
      final backend = await _createBundleWithoutGender();
      final container = ProviderContainer(overrides: backend.overrides);
      addTearDown(container.dispose);

      await _seedSessionWithoutGender(container, backend);
      expect(container.read(sessionProvider).isGenderMissing, isTrue);

      final deckErr =
          await container.read(profileProvider.notifier).saveDeckCustomization(
                activeDeckId: 'coffee_chill',
                promptLabel: 'Currently Watching',
                promptAnswer: 'Dune',
                chips: const <String>['Night Owl'],
                showInConnect: true,
              );
      expect(deckErr, isNotNull);

      await container.read(connectProvider.notifier).loadDeck();
      expect(container.read(connectProvider).profiles, isEmpty);
      expect(container.read(connectProvider).errorMessage, isNotNull);

      final postErr = await container.read(feedProvider.notifier).createPost(
            title: 'Blocked post',
            body: 'Should not publish',
            kind: FeedPostKind.standard,
          );
      expect(postErr, isNotNull);

      final replyErr = await container
          .read(threadDirectoryProvider.notifier)
          .submitReply('1', 'Blocked reply');
      expect(replyErr, isNotNull);

      final confessionErr = await container
          .read(confessionsProvider.notifier)
          .publishConfession(body: 'Blocked confession', postWithoutClues: true);
      expect(confessionErr, isNotNull);

      final guessErr = await container
          .read(confessionsProvider.notifier)
          .submitGuess(confessionId: 'conf_204', rawGuess: 'Some clue');
      expect(guessErr, isNotNull);
    });
  });

  group('View-only UI when gender is not specified', () {
    testWidgets(
        'CampusFeedScreen allows viewing posts while hiding post composer & FAB',
        (tester) async {
      final backend = await _createBundleWithoutGender();
      await tester.pumpWidget(
        ProviderScope(
          overrides: backend.overrides,
          child: MaterialApp(
            theme: TrashlyTheme.light,
            home: const CampusFeedScreen(),
          ),
        ),
      );
      final container = ProviderScope.containerOf(
        tester.element(find.byType(CampusFeedScreen)),
      );
      await _seedSessionWithoutGender(container, backend);
      await tester.pumpAndSettle();

      // Can still view posts in feed.
      expect(find.textContaining('Interstellar IMAX'), findsOneWidget);
      // Cannot post: FAB & compose bar hidden, read-only banner shown.
      expect(find.byType(FloatingActionButton), findsNothing);
      expect(find.text("What's on your mind?"), findsNothing);
      expect(find.byType(ReadOnlyGenderBanner), findsOneWidget);
    });

    testWidgets(
        'GuessWhoScreen allows viewing confessions while hiding Post & Drop a guess',
        (tester) async {
      final backend = await _createBundleWithoutGender();
      await tester.pumpWidget(
        ProviderScope(
          overrides: backend.overrides,
          child: MaterialApp(
            theme: TrashlyTheme.light,
            home: const GuessWhoScreen(),
          ),
        ),
      );
      final container = ProviderScope.containerOf(
        tester.element(find.byType(GuessWhoScreen)),
      );
      await _seedSessionWithoutGender(container, backend);
      await tester.pumpAndSettle();

      // Can still view confessions and View replies buttons.
      expect(find.textContaining('Guess Who'), findsWidgets);
      expect(find.text('View replies'), findsWidgets);
      // Cannot post confessions or reply.
      expect(find.text('Post'), findsNothing);
      expect(find.byType(FloatingActionButton), findsNothing);
      expect(find.text('Reply'), findsNothing);
      expect(find.byType(ReadOnlyGenderBanner), findsOneWidget);
    });

    testWidgets(
        'CampusConnectScreen, ChangeDeckScreen, NewPostScreen, and NewConfessionScreen show GenderRequiredGateView',
        (tester) async {
      final backend = await _createBundleWithoutGender();

      for (final screen in const <Widget>[
        CampusConnectScreen(),
        ChangeDeckScreen(),
        NewPostScreen(),
        NewConfessionScreen(),
      ]) {
        await tester.pumpWidget(
          ProviderScope(
            key: UniqueKey(),
            overrides: backend.overrides,
            child: MaterialApp(
              theme: TrashlyTheme.light,
              home: screen,
            ),
          ),
        );
        final container = ProviderScope.containerOf(
          tester.element(find.byWidget(screen)),
        );
        await _seedSessionWithoutGender(container, backend);
        await tester.pumpAndSettle();

        expect(
          find.byType(GenderRequiredGateView),
          findsOneWidget,
          reason: 'Expected GenderRequiredGateView on ${screen.runtimeType}',
        );
      }
    });
  });
}
