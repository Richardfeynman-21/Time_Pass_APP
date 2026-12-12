import 'dart:async' show unawaited;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trashly/core/router/app_routes.dart';
import 'package:trashly/core/theme/app_colors.dart';
import 'package:trashly/core/theme/app_spacing.dart';
import 'package:trashly/core/theme/app_theme.dart';
import 'package:trashly/core/widgets/trashly_avatar.dart';
import 'package:trashly/features/messages/domain/models/messages_models.dart';
import 'package:trashly/features/messages/presentation/providers/messages_provider.dart';
import 'package:trashly/features/messages/presentation/screens/chat_reveal_screen.dart';
import 'package:trashly/features/messages/presentation/screens/messages_screen.dart';
import 'package:trashly/features/messages/presentation/widgets/conversation_tile.dart';

import '../../helpers/fake_api_client.dart';

const List<String> _forbiddenSlopStrings = <String>[
  'timepass',
  'time pass',
  '9:41',
  'why 9:41',
  'nitw mesh net',
  'p2p encrypted',
  'zero-trace campus discretion',
  'ephemeral campus whispers & verified relays',
  'plus jakarta sans',
  'playfair display',
];

void _assertNoForbiddenCopy(WidgetTester tester) {
  final texts = tester
      .widgetList<Text>(find.byType(Text))
      .map((t) => (t.data ?? '').toLowerCase())
      .join('\n');
  for (final forbidden in _forbiddenSlopStrings) {
    expect(
      texts.contains(forbidden),
      isFalse,
      reason: 'Found forbidden copy "$forbidden" in MessagesScreen',
    );
  }
  expect(
    RegExp(r'\btp\b', caseSensitive: false).hasMatch(texts),
    isFalse,
    reason: 'Found forbidden TP monogram copy in MessagesScreen',
  );
}

Future<void> _pumpMessagesScreen(
  WidgetTester tester, {
  Size viewport = const Size(360, 640),
  ThemeMode themeMode = ThemeMode.light,
  double textScale = 1.0,
  bool embeddedInShell = false,
  VoidCallback? onOpenMatchDeck,
  ValueChanged<String>? onOpenChat,
}) async {
  tester.view.physicalSize = viewport;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  final screen = MessagesScreen(
    embeddedInShell: embeddedInShell,
    onOpenMatchDeck: onOpenMatchDeck,
    onOpenChat: onOpenChat,
  );

  final backend = TestBackendBundle();
  await tester.pumpWidget(
    ProviderScope(
      overrides: backend.overrides,
      child: MaterialApp(
        theme: TrashlyTheme.light,
        darkTheme: TrashlyTheme.dark,
        themeMode: themeMode,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(textScale),
          ),
          child: child!,
        ),
        home: embeddedInShell ? Scaffold(body: screen) : screen,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('MessagesScreen layout, theme & responsiveness', () {
    for (final viewport in <Size>[
      const Size(360, 640),
      const Size(412, 915),
      const Size(600, 960),
    ]) {
      for (final mode in <ThemeMode>[ThemeMode.light, ThemeMode.dark]) {
        testWidgets(
            'renders cleanly at ${viewport.width.toInt()}x${viewport.height.toInt()} in $mode',
            (tester) async {
          await _pumpMessagesScreen(
            tester,
            viewport: viewport,
            themeMode: mode,
          );

          final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
          final expectedCanvas = mode == ThemeMode.dark
              ? AppColors.darkCanvas
              : AppColors.lightCanvas;
          expect(
            Theme.of(tester.element(find.byType(MessagesScreen)))
                .scaffoldBackgroundColor,
            expectedCanvas,
          );
          expect(scaffold.resizeToAvoidBottomInset, isTrue);
          expect(find.byType(SafeArea), findsAtLeastNWidgets(1));

          expect(tester.takeException(), isNull);
          expect(find.text('Messages'), findsOneWidget);
          expect(find.text('4 Active'), findsOneWidget);
          expect(find.text('Match Deck'), findsOneWidget);
          expect(find.text('@coffee_at_2am'), findsOneWidget);
          expect(find.text('@neon_cipher'), findsOneWidget);
          await tester.scrollUntilVisible(
            find.text('@night_owl_404'),
            120,
            scrollable: find.byType(Scrollable).first,
          );
          expect(find.text('@night_owl_404'), findsOneWidget);
          await tester.scrollUntilVisible(
            find.text('@campus_vinyl'),
            120,
            scrollable: find.byType(Scrollable).first,
          );
          expect(find.text('@campus_vinyl'), findsOneWidget);
          expect(tester.takeException(), isNull);
          _assertNoForbiddenCopy(tester);
        });
      }
    }

    testWidgets('supports embeddedInShell: true without nested Scaffold',
        (tester) async {
      await _pumpMessagesScreen(
        tester,
        viewport: const Size(360, 640),
        embeddedInShell: true,
      );

      expect(find.byType(Scaffold), findsOneWidget);
      expect(find.text('Messages'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    for (final viewport in <Size>[
      const Size(360, 640),
      const Size(600, 960),
    ]) {
      testWidgets(
          'renders cleanly at ${viewport.width.toInt()}x${viewport.height.toInt()} with 1.3x TextScaler',
          (tester) async {
        await _pumpMessagesScreen(
          tester,
          viewport: viewport,
          textScale: 1.3,
        );

        expect(tester.takeException(), isNull);
        expect(find.text('Messages'), findsOneWidget);
        await tester.scrollUntilVisible(
          find.text('@coffee_at_2am'),
          120,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('@coffee_at_2am'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('interactive targets satisfy >= 48dp height', (tester) async {
      await _pumpMessagesScreen(tester, viewport: const Size(360, 640));

      final matchDeckSize = tester.getSize(find.text('Match Deck'));
      final matchDeckButton = find.ancestor(
        of: find.text('Match Deck'),
        matching: find.byType(InkWell),
      );
      expect(matchDeckSize.height, greaterThan(0));
      expect(
        tester.getSize(matchDeckButton.first).height,
        greaterThanOrEqualTo(AppSpacing.minTouchTarget),
      );

      for (final chipLabel in <String>[
        'All Chats (4)',
        'Mutual Reveals (1)',
        'Expiring (1)',
      ]) {
        final chipTarget = find.ancestor(
          of: find.text(chipLabel),
          matching: find.byType(InkWell),
        );
        expect(
          tester.getSize(chipTarget.first).height,
          greaterThanOrEqualTo(AppSpacing.minTouchTarget),
        );
      }

      final tileTarget = find.ancestor(
        of: find.text('@coffee_at_2am'),
        matching: find.byType(InkWell),
      );
      expect(
        tester.getSize(tileTarget.first).height,
        greaterThanOrEqualTo(AppSpacing.minTouchTarget),
      );
    });
  });

  group('MessagesScreen filtering & interactions', () {
    testWidgets('filter chips filter conversations and show empty state recovery',
        (tester) async {
      await _pumpMessagesScreen(tester, viewport: const Size(412, 915));

      await tester.tap(find.text('Mutual Reveals (1)'));
      await tester.pumpAndSettle();

      expect(find.text('@campus_vinyl'), findsOneWidget);
      expect(find.text('@coffee_at_2am'), findsNothing);
      expect(find.text("Identity Revealed: Kabir V. (EEE '25)"), findsOneWidget);

      await tester.tap(find.text('Expiring (1)'));
      await tester.pumpAndSettle();

      expect(find.text('@night_owl_404'), findsOneWidget);
      expect(find.text('@campus_vinyl'), findsNothing);

      // Remove the only expiring conversation to test empty filter recovery.
      final container = ProviderScope.containerOf(
        tester.element(find.byType(MessagesScreen)),
      );
      unawaited(container.read(messagesProvider.notifier).leaveConversation('3'));
      await tester.pumpAndSettle();

      expect(find.text('No conversations in this filter'), findsOneWidget);
      expect(find.text('Show All Chats'), findsOneWidget);

      await tester.tap(find.text('Show All Chats'));
      await tester.pumpAndSettle();

      expect(find.text('@coffee_at_2am'), findsOneWidget);
    });

    testWidgets('tapping @coffee_at_2am clears unread badge and navigates',
        (tester) async {
      String? openedChatId;
      await _pumpMessagesScreen(
        tester,
        viewport: const Size(412, 915),
        onOpenChat: (id) => openedChatId = id,
      );

      expect(find.text('1'), findsOneWidget);

      await tester.tap(find.text('@coffee_at_2am'));
      await tester.pumpAndSettle();

      expect(openedChatId, '1');
      expect(find.text('1'), findsNothing);
    });

    testWidgets(
        'tapping conversation navigates to ChatRevealScreen and back via GoRouter',
        (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final router = GoRouter(
        initialLocation: AppRoutes.messages,
        routes: <RouteBase>[
          GoRoute(
            path: AppRoutes.messages,
            builder: (_, _) => const MessagesScreen(),
          ),
          GoRoute(
            path: AppRoutes.chatReveal,
            builder: (_, state) =>
                ChatRevealScreen(chatId: state.pathParameters['id'] ?? '1'),
          ),
        ],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp.router(
            theme: TrashlyTheme.light,
            routerConfig: router,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('1'), findsOneWidget);
      await tester.tap(find.text('@coffee_at_2am'));
      await tester.pumpAndSettle();

      expect(find.byType(ChatRevealScreen), findsOneWidget);
      expect(find.text('18:42'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.arrow_back));
      await tester.pumpAndSettle();

      expect(find.byType(MessagesScreen), findsOneWidget);
      expect(find.text('1'), findsNothing);
    });

    testWidgets('tapping Match Deck navigates via GoRouter to /connect',
        (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final router = GoRouter(
        initialLocation: AppRoutes.messages,
        routes: <RouteBase>[
          GoRoute(
            path: AppRoutes.messages,
            builder: (_, _) => const MessagesScreen(),
          ),
          GoRoute(
            path: AppRoutes.connect,
            builder: (_, _) => const Scaffold(body: Text('Connect Route')),
          ),
          GoRoute(
            path: AppRoutes.chatReveal,
            builder: (_, state) => Scaffold(
              body: Text('Reveal Route ${state.pathParameters['id']}'),
            ),
          ),
        ],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp.router(
            theme: TrashlyTheme.light,
            routerConfig: router,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Match Deck'));
      await tester.pumpAndSettle();

      expect(find.text('Connect Route'), findsOneWidget);
    });

    testWidgets(
        'TrashlyAvatar and ConversationTile fall back cleanly on failed network image URL',
        (tester) async {
      const sample = ChatConversation(
        id: 'offline-1',
        handle: '@offline_peer',
        initials: 'OP',
        emoji: '☕',
        imageUrl: 'https://invalid.example.invalid/avatar.png',
        isVerified: true,
        isEncrypted: true,
        isExpiring: false,
        timeAgo: '5m ago',
        countdownLabel: '12:00',
        unreadCount: 0,
        isReadReceiptShown: false,
        isMuted: false,
        revealStatus: MutualRevealStatus.anonymous,
        messages: <ChatMessage>[
          ChatMessage(
            id: 'm1',
            senderLabel: '@offline_peer',
            isOutbound: false,
            text: 'Testing offline avatar resilience.',
            timestampLabel: '22:00',
          ),
        ],
      );

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: TrashlyTheme.light,
            home: Scaffold(
              body: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    const TrashlyAvatar(
                      imageUrl: 'https://invalid.example.invalid/avatar.png',
                      initials: 'CA',
                      emoji: '☕',
                      size: 48,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Padding(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      child: ConversationTile(
                        conversation: sample,
                        onTap: () {},
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('☕'), findsNWidgets(2));
      expect(tester.takeException(), isNull);
    });
  });
}
