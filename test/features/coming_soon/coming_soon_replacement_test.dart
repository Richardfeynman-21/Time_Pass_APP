import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trashly/core/theme/app_spacing.dart';
import 'package:trashly/core/theme/app_theme.dart';
import 'package:trashly/features/auth/domain/models/auth_models.dart';
import 'package:trashly/features/auth/presentation/providers/auth_provider.dart';
import 'package:trashly/features/auth/presentation/screens/sign_in_screen.dart';
import 'package:trashly/features/campus/presentation/screens/official_campus_hub_screen.dart';
import 'package:trashly/features/messages/domain/models/messages_models.dart';
import 'package:trashly/features/messages/presentation/providers/messages_provider.dart';
import 'package:trashly/features/messages/presentation/screens/chat_reveal_screen.dart';

import '../../helpers/fake_api_client.dart';

class _SeededMessagesNotifier extends MessagesNotifier {
  _SeededMessagesNotifier(this._seeded);

  final List<ChatConversation> _seeded;

  @override
  MessagesState build() {
    final base = super.build();
    return base.copyWith(
      conversations: List<ChatConversation>.unmodifiable(_seeded),
      hasInitialized: true,
    );
  }

  @override
  Future<String?> loadConversationDetail(String chatId) async => null;
}

ChatConversation _sampleConversation() {
  return const ChatConversation(
    id: '1',
    handle: '@coffee_at_2am',
    initials: 'CA',
    emoji: '☕',
    isVerified: true,
    isEncrypted: true,
    isExpiring: false,
    timeAgo: '2m ago',
    countdownLabel: '18:42',
    unreadCount: 0,
    isReadReceiptShown: false,
    isMuted: false,
    revealStatus: MutualRevealStatus.anonymous,
    messages: <ChatMessage>[
      ChatMessage(
        id: 'm_1',
        senderLabel: '@coffee_at_2am',
        isOutbound: false,
        text: 'Hey! Ready for midnight maggi?',
        timestampLabel: '23:41',
      ),
    ],
  );
}

Future<void> _pumpWithViewport(
  WidgetTester tester, {
  required Widget home,
  List<Override> overrides = const <Override>[],
  Size viewport = const Size(412, 915),
  ThemeMode themeMode = ThemeMode.light,
  double textScale = 1.0,
}) async {
  tester.view.physicalSize = viewport;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  await tester.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
      overrides: overrides,
      child: MaterialApp(
        theme: TrashlyTheme.light,
        darkTheme: TrashlyTheme.dark,
        themeMode: themeMode,
        builder: (context, child) {
          final mq = MediaQuery.of(context);
          return MediaQuery(
            data: mq.copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          );
        },
        home: home,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('Alumni Login Coming Soon replacement on SignInScreen', () {
    for (final viewport in <Size>[
      const Size(360, 640),
      const Size(412, 915),
      const Size(600, 960),
    ]) {
      for (final mode in <ThemeMode>[ThemeMode.light, ThemeMode.dark]) {
        testWidgets(
            'renders Alumni Portal coming soon cleanly at ${viewport.width.toInt()}x${viewport.height.toInt()} in $mode',
            (tester) async {
          final backend = TestBackendBundle(authenticated: false, onboarded: false);
          await _pumpWithViewport(
            tester,
            home: const SignInScreen(),
            overrides: backend.overrides,
            viewport: viewport,
            themeMode: mode,
          );

          expect(find.text('Trashly'), findsOneWidget);
          expect(find.text('Continue with NITW Google'), findsOneWidget);

          await tester.tap(find.text('Alumni Portal'));
          await tester.pumpAndSettle();

          expect(find.text('Alumni login is coming soon'), findsOneWidget);
          expect(find.text('WIP'), findsOneWidget);
          expect(find.text('Notify me / I want this'), findsOneWidget);
          expect(find.text("Suggest what you'd like to see"), findsOneWidget);
          expect(find.text('Degree Verify'), findsOneWidget);
          expect(find.text('1:1 Mentorship'), findsOneWidget);
          expect(find.text('Job Referrals'), findsOneWidget);
          expect(find.text('Alumni AMAs'), findsOneWidget);

          // Alumni Google login CTA and gateway card must be completely replaced.
          expect(find.text('Continue with Google'), findsNothing);
          expect(find.text('Continue with NITW Google'), findsNothing);
          expect(find.text('NITW ALUMNI & MENTORS'), findsNothing);
          expect(tester.takeException(), isNull);
        });
      }
    }

    testWidgets(
        'renders cleanly at 1.3x and 1.5x text scale on 360x640 in Alumni mode',
        (tester) async {
      for (final scale in <double>[1.3, 1.5]) {
        final backend = TestBackendBundle(authenticated: false, onboarded: false);
        await _pumpWithViewport(
          tester,
          home: const SignInScreen(),
          overrides: backend.overrides,
          viewport: const Size(360, 640),
          textScale: scale,
        );

        await tester.tap(find.text('Alumni Portal'));
        await tester.pumpAndSettle();

        expect(find.text('Alumni login is coming soon'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets(
        'persists alumni login wishlist toggle and submits suggestion sheet cleanly',
        (tester) async {
      final backend = TestBackendBundle(authenticated: false, onboarded: false);
      await _pumpWithViewport(
        tester,
        home: const SignInScreen(),
        overrides: backend.overrides,
      );

      await tester.tap(find.text('Alumni Portal'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Notify me / I want this'));
      await tester.tap(find.text('Notify me / I want this'));
      await tester.pumpAndSettle();

      expect(find.text("You're on the list"), findsOneWidget);
      expect(find.text("You're on the alumni login wishlist!"), findsOneWidget);

      // Switching back to Student Access and returning keeps wishlist state.
      await tester.tap(find.text('Student Access'));
      await tester.pumpAndSettle();
      expect(find.text('Continue with NITW Google'), findsOneWidget);

      await tester.tap(find.text('Alumni Portal'));
      await tester.pumpAndSettle();
      expect(find.text("You're on the list"), findsOneWidget);

      // Open suggestion sheet, verify validation and submission.
      await tester.ensureVisible(find.text("Suggest what you'd like to see"));
      await tester.tap(find.text("Suggest what you'd like to see"));
      await tester.pumpAndSettle();

      expect(find.text('Submit Suggestion'), findsOneWidget);
      await tester.tap(find.text('Submit Suggestion'));
      await tester.pump();
      expect(find.text('Please enter your suggestion.'), findsOneWidget);

      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(2), 'Verify alumni via LinkedIn');
      await tester.tap(find.text('Submit Suggestion'));
      await tester.pumpAndSettle();

      expect(find.text('Submit Suggestion'), findsNothing);
      expect(
        find.text('Suggestion submitted! Thanks for your feedback.'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });

    test('AuthNotifier blocks Google OAuth when selectedMode is alumni',
        () async {
      final backend = TestBackendBundle(authenticated: false, onboarded: false);
      final container = ProviderContainer(overrides: backend.overrides);
      addTearDown(container.dispose);

      final notifier = container.read(authProvider.notifier);
      notifier.selectMode(AuthPortalMode.alumni);

      final ok = await notifier.authenticateWithGoogleOAuth();
      expect(ok, isFalse);
      expect(container.read(authProvider).isAuthenticated, isFalse);
      expect(
        container.read(authProvider).errorMessage,
        'Alumni login is coming soon.',
      );
    });
  });

  group('Voice Call & Video Call Coming Soon replacements on ChatRevealScreen',
      () {
    testWidgets(
        'Voice call icon navigates to Voice Call Coming Soon page, supports wishlist + suggestion, and pops back',
        (tester) async {
      final backend = TestBackendBundle();
      await _pumpWithViewport(
        tester,
        home: const ChatRevealScreen(chatId: '1'),
        overrides: <Override>[
          ...backend.overrides,
          messagesProvider.overrideWith(
            () => _SeededMessagesNotifier(<ChatConversation>[
              _sampleConversation(),
            ]),
          ),
        ],
      );

      await tester.tap(find.byIcon(Icons.call));
      await tester.pumpAndSettle();

      expect(find.text('Voice Call'), findsOneWidget);
      expect(find.text('Voice calling is coming soon'), findsOneWidget);
      expect(find.text('WIP'), findsOneWidget);
      expect(find.text('Encrypted Audio'), findsOneWidget);
      expect(find.text('Voice Masking'), findsOneWidget);
      expect(find.text('Zero-Trace Calls'), findsOneWidget);
      expect(find.text('Mutual Consent'), findsOneWidget);

      // Touch targets on ComingSoonScreen satisfy >= 48dp.
      final notifyTarget = find.ancestor(
        of: find.text('Notify me / I want this'),
        matching: find.byType(InkWell),
      );
      expect(
        tester.getSize(notifyTarget.first).height,
        greaterThanOrEqualTo(AppSpacing.minTouchTarget),
      );

      await tester.tap(find.text('Notify me / I want this'));
      await tester.pumpAndSettle();
      expect(find.text("You're on the list"), findsOneWidget);
      expect(find.text("You're on the voice call wishlist!"), findsOneWidget);

      await tester.tap(find.text("Suggest what you'd like to see"));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byType(TextFormField).at(2),
        'Add voice mask presets for anonymous calls',
      );
      await tester.tap(find.text('Submit Suggestion'));
      await tester.pumpAndSettle();
      expect(
        find.text('Suggestion submitted! Thanks for your feedback.'),
        findsOneWidget,
      );

      // Navigate back to chat and verify wishlist state persisted on reopen.
      await tester.tap(find.bySemanticsLabel('Back'));
      await tester.pumpAndSettle();
      expect(find.text('@coffee_at_2am'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.call));
      await tester.pumpAndSettle();
      expect(find.text("You're on the list"), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'Video call icon navigates to Video Call Coming Soon page across light/dark and small viewports without overflow',
        (tester) async {
      for (final mode in <ThemeMode>[ThemeMode.light, ThemeMode.dark]) {
        final backend = TestBackendBundle();
        await _pumpWithViewport(
          tester,
          home: const ChatRevealScreen(chatId: '1'),
          overrides: <Override>[
            ...backend.overrides,
            messagesProvider.overrideWith(
              () => _SeededMessagesNotifier(<ChatConversation>[
                _sampleConversation(),
              ]),
            ),
          ],
          viewport: const Size(360, 640),
          themeMode: mode,
          textScale: 1.3,
        );

        await tester.tap(find.byIcon(Icons.videocam));
        await tester.pumpAndSettle();

        expect(find.text('Video Call'), findsOneWidget);
        expect(find.text('Video calling is coming soon'), findsOneWidget);
        expect(find.text('WIP'), findsOneWidget);
        expect(find.text('HD Video'), findsOneWidget);
        expect(find.text('Blur & Masks'), findsOneWidget);
        expect(find.text('E2E Encrypted'), findsOneWidget);
        expect(find.text('Mutual Consent'), findsOneWidget);

        await tester.ensureVisible(find.text('Notify me / I want this'));
        await tester.tap(find.text('Notify me / I want this'));
        await tester.pumpAndSettle();
        expect(find.text("You're on the list"), findsOneWidget);
        expect(find.text("You're on the video call wishlist!"), findsOneWidget);

        await tester.tap(find.bySemanticsLabel('Back'));
        await tester.pumpAndSettle();
        expect(find.text('@coffee_at_2am'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    });
  });

  group('Alumni Connect (AskAlumniTab) regression check', () {
    testWidgets(
        'AskAlumniTab continues to render and work via shared ComingSoonView',
        (tester) async {
      final backend = TestBackendBundle();
      await _pumpWithViewport(
        tester,
        home: const OfficialCampusHubScreen(),
        overrides: backend.overrides,
      );

      await tester.tap(find.text('Ask Alumni'));
      await tester.pumpAndSettle();

      expect(find.text('Alumni network is coming soon'), findsOneWidget);
      expect(find.text('WIP'), findsOneWidget);
      expect(find.text('1:1 Mentorship'), findsOneWidget);
      expect(find.text('Referrals'), findsOneWidget);
      expect(find.text('Coffee Chats'), findsOneWidget);
      expect(find.text('Verified Alumni'), findsOneWidget);

      await tester.tap(find.text('Notify me / I want this'));
      await tester.pumpAndSettle();
      expect(find.text("You're on the list"), findsOneWidget);
      expect(find.text("You're on the alumni wishlist!"), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
