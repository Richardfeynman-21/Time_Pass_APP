import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trashly/core/router/app_routes.dart';
import 'package:trashly/core/theme/app_colors.dart';
import 'package:trashly/core/theme/app_spacing.dart';
import 'package:trashly/core/theme/app_theme.dart';
import 'package:trashly/core/widgets/trashly_avatar.dart';
import 'package:trashly/core/widgets/trashly_shell_scaffold.dart';
import 'package:trashly/features/messages/domain/models/messages_models.dart';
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
          expect(find.text('Sparks Match Deck'), findsOneWidget);
          expect(find.text('24 people active on campus now'), findsOneWidget);
          expect(find.text('NEW SPARKS'), findsNothing);
          expect(
            find.byKey(const ValueKey<String>('messages_requests_button')),
            findsOneWidget,
          );
          expect(find.text('CHATS'), findsOneWidget);
          expect(
            find.descendant(
              of: find.byType(ConversationTile),
              matching: find.text('@coffee_at_2am'),
            ),
            findsOneWidget,
          );
          expect(find.text('@botanics_dept'), findsOneWidget);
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

    for (final (viewport, scale) in <(Size, double)>[
      (const Size(360, 640), 1.3),
      (const Size(360, 640), 1.5),
      (const Size(600, 960), 1.3),
    ]) {
      testWidgets(
          'renders cleanly at ${viewport.width.toInt()}x${viewport.height.toInt()} with ${scale}x TextScaler',
          (tester) async {
        await _pumpMessagesScreen(
          tester,
          viewport: viewport,
          textScale: scale,
        );

        expect(tester.takeException(), isNull);
        expect(find.text('Messages'), findsOneWidget);
        final coffeeTileText = find.descendant(
          of: find.byType(ConversationTile),
          matching: find.text('@coffee_at_2am'),
        );
        await tester.scrollUntilVisible(
          coffeeTileText,
          120,
          scrollable: find.byType(Scrollable).first,
        );
        expect(coffeeTileText, findsOneWidget);
        await tester.scrollUntilVisible(
          find.text('@campus_vinyl'),
          120,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('@campus_vinyl'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('interactive targets satisfy >= 48dp height', (tester) async {
      await _pumpMessagesScreen(tester, viewport: const Size(360, 640));

      final matchDeckSize = tester.getSize(find.text('Sparks Match Deck'));
      final matchDeckButton = find.ancestor(
        of: find.text('Sparks Match Deck'),
        matching: find.byType(InkWell),
      );
      expect(matchDeckSize.height, greaterThan(0));
      expect(
        tester.getSize(matchDeckButton.first).height,
        greaterThanOrEqualTo(AppSpacing.minTouchTarget),
      );

      final requestsButton =
          find.byKey(const ValueKey<String>('messages_requests_button'));
      expect(requestsButton, findsOneWidget);
      expect(
        tester.getSize(requestsButton).height,
        greaterThanOrEqualTo(AppSpacing.minTouchTarget),
      );

      final tileTarget = find.ancestor(
        of: find.descendant(
          of: find.byType(ConversationTile),
          matching: find.text('@coffee_at_2am'),
        ),
        matching: find.byType(InkWell),
      );
      expect(
        tester.getSize(tileTarget.first).height,
        greaterThanOrEqualTo(AppSpacing.minTouchTarget),
      );
    });
  });

  group('MessagesScreen filtering & interactions', () {
    testWidgets('search filters conversations and shows empty state recovery',
        (tester) async {
      await _pumpMessagesScreen(tester, viewport: const Size(412, 915));

      await tester.enterText(find.byType(TextField), 'Kabir');
      await tester.pumpAndSettle();

      expect(find.text('@campus_vinyl'), findsOneWidget);
      expect(find.text('@botanics_dept'), findsNothing);
      expect(
        find.text(
          "Kabir V. (EEE '25) · Catching the SAC acoustic set tonight!",
        ),
        findsOneWidget,
      );

      await tester.enterText(find.byType(TextField), 'zzznomatch');
      await tester.pumpAndSettle();

      expect(find.text('No matching conversations'), findsOneWidget);
      await tester.tap(find.text('Clear search'));
      await tester.pumpAndSettle();

      expect(find.text('@botanics_dept'), findsOneWidget);
    });

    testWidgets('tapping @coffee_at_2am clears unread badge and navigates',
        (tester) async {
      String? openedChatId;
      await _pumpMessagesScreen(
        tester,
        viewport: const Size(412, 915),
        onOpenChat: (id) => openedChatId = id,
      );

      expect(
        find.byWidgetPredicate(
          (w) => w is Semantics && w.properties.label == 'Unread',
        ),
        findsOneWidget,
      );

      await tester.tap(
        find.descendant(
          of: find.byType(ConversationTile),
          matching: find.text('@coffee_at_2am'),
        ),
      );
      await tester.pumpAndSettle();

      expect(openedChatId, '1');
      expect(
        find.byWidgetPredicate(
          (w) => w is Semantics && w.properties.label == 'Unread',
        ),
        findsNothing,
      );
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

      final backend = TestBackendBundle();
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
          overrides: backend.overrides,
          child: MaterialApp.router(
            theme: TrashlyTheme.light,
            routerConfig: router,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byWidgetPredicate(
          (w) => w is Semantics && w.properties.label == 'Unread',
        ),
        findsOneWidget,
      );
      await tester.tap(
        find.descendant(
          of: find.byType(ConversationTile),
          matching: find.text('@coffee_at_2am'),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(ChatRevealScreen), findsOneWidget);
      expect(find.text('Today, 23:41'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.arrow_back_ios_new));
      await tester.pumpAndSettle();

      expect(find.byType(MessagesScreen), findsOneWidget);
      expect(
        find.byWidgetPredicate(
          (w) => w is Semantics && w.properties.label == 'Unread',
        ),
        findsNothing,
      );
    });

    testWidgets(
        'tapping Requests button navigates to ConnectRequestsScreen showing Connect & Mutual Reveal requests',
        (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final backend = TestBackendBundle();
      final router = GoRouter(
        initialLocation: AppRoutes.messages,
        routes: <RouteBase>[
          GoRoute(
            path: AppRoutes.messages,
            builder: (_, _) => const MessagesScreen(),
          ),
          GoRoute(
            path: AppRoutes.connectRequests,
            builder: (_, _) => const Scaffold(body: Text('Requests Route')),
          ),
        ],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: backend.overrides,
          child: MaterialApp.router(
            theme: TrashlyTheme.light,
            routerConfig: router,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(
        find.byKey(const ValueKey<String>('messages_requests_button')),
      );
      await tester.pumpAndSettle();

      expect(find.text('Requests Route'), findsOneWidget);
    });

    testWidgets('tapping Sparks Match Deck navigates via GoRouter to /connect',
        (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final backend = TestBackendBundle();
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
          overrides: backend.overrides,
          child: MaterialApp.router(
            theme: TrashlyTheme.light,
            routerConfig: router,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Sparks Match Deck'));
      await tester.pumpAndSettle();

      expect(find.text('Connect Route'), findsOneWidget);
    });

    testWidgets('strict deck gate prompts deck creation before showing profiles or chats',
        (tester) async {
      final backend = TestBackendBundle(onboarded: false);
      await tester.pumpWidget(
        ProviderScope(
          overrides: backend.overrides,
          child: const MaterialApp(
            home: MessagesScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Create your Match Deck first'), findsOneWidget);
      expect(
        find.byKey(const ValueKey<String>('create_deck_gate_cta')),
        findsOneWidget,
      );
      expect(find.text('Sparks Match Deck'), findsNothing);
      expect(find.text('@coffee_at_2am'), findsNothing);
      expect(tester.takeException(), isNull);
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
        timeAgo: '5m ago',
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

    testWidgets('header renders StitchProfileHeaderButton instead of new chat icon',
        (tester) async {
      await _pumpMessagesScreen(tester, viewport: const Size(412, 915));

      expect(find.byType(StitchProfileHeaderButton), findsOneWidget);
      expect(
        find.byKey(const ValueKey<String>('messages_new_chat_button')),
        findsNothing,
      );
      expect(find.byIcon(Icons.edit_square), findsNothing);
    });

    testWidgets(
        'displays gender beside user name and shows Active now dot only for online peers',
        (tester) async {
      await _pumpMessagesScreen(tester, viewport: const Size(412, 915));

      // ConversationTile shows gender beside user name (same vertical center).
      final handleFinder = find.descendant(
        of: find.byType(ConversationTile),
        matching: find.text('@coffee_at_2am'),
      );
      final genderFinder = find.descendant(
        of: find.byType(ConversationTile),
        matching: find.text('♀ Female'),
      );
      expect(handleFinder, findsOneWidget);
      expect(genderFinder, findsAtLeastNWidgets(1));
      final handleRect = tester.getRect(handleFinder);
      final genderRect = tester.getRect(genderFinder.first);
      expect(genderRect.left, greaterThan(handleRect.right));
      expect((genderRect.center.dy - handleRect.center.dy).abs(), lessThan(8.0));

      await tester.scrollUntilVisible(
        find.text('@night_owl_404'),
        120,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.textContaining('♂ Male'), findsAtLeastNWidgets(1));

      // Only the online conversation (@coffee_at_2am) has an Active now dot.
      final activeDots = find.byWidgetPredicate(
        (w) => w is Semantics && w.properties.label == 'Active now',
      );
      expect(activeDots, findsOneWidget);
    });

    testWidgets(
        'Gmail-style partial swipe snaps back without marking read and hides Mute/Delete',
        (tester) async {
      await _pumpMessagesScreen(tester, viewport: const Size(412, 915));

      final tileFinder = find.byWidgetPredicate(
        (w) =>
            w is ConversationTile &&
            w.conversation.handle == '@coffee_at_2am',
      );
      expect(tileFinder, findsOneWidget);
      expect(
        find.descendant(
          of: tileFinder,
          matching: find.byWidgetPredicate(
            (w) => w is Semantics && w.properties.label == 'Unread',
          ),
        ),
        findsOneWidget,
      );

      // Drag partway below commit threshold in smooth steps while holding finger down.
      final gesture =
          await tester.startGesture(tester.getCenter(tileFinder));
      for (var i = 0; i < 5; i++) {
        await gesture.moveBy(const Offset(-18, 0));
        await tester.pump();
      }

      expect(find.byIcon(Icons.mark_chat_read_outlined), findsOneWidget);
      expect(find.text('Mute'), findsNothing);
      expect(find.text('Unmute'), findsNothing);
      expect(find.text('Delete'), findsNothing);

      // Release below threshold -> snaps back closed without clearing unread.
      await gesture.up();
      await tester.pumpAndSettle();

      expect(find.text('Marked as read'), findsNothing);
      expect(
        find.descendant(
          of: tileFinder,
          matching: find.byWidgetPredicate(
            (w) => w is Semantics && w.properties.label == 'Unread',
          ),
        ),
        findsOneWidget,
      );
      expect(find.byIcon(Icons.mark_chat_read_outlined), findsNothing);
    });

    testWidgets(
        'Gmail-style full-fill swipe translates past 96dp, marks unread as read, and snaps back cleanly',
        (tester) async {
      await _pumpMessagesScreen(tester, viewport: const Size(412, 915));

      final unreadTile = find.byWidgetPredicate(
        (w) =>
            w is ConversationTile &&
            w.conversation.handle == '@coffee_at_2am',
      );
      final initialHandleLeft = tester
          .getRect(
            find.descendant(
              of: unreadTile,
              matching: find.text('@coffee_at_2am'),
            ),
          )
          .left;

      final gesture =
          await tester.startGesture(tester.getCenter(unreadTile));
      for (var i = 0; i < 10; i++) {
        await gesture.moveBy(const Offset(-24, 0));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await tester.pumpAndSettle();

      // Foreground row moves freely far past the old 96dp stop.
      final draggedHandleLeft = tester
          .getRect(
            find.descendant(
              of: unreadTile,
              matching: find.text('@coffee_at_2am'),
            ),
          )
          .left;
      expect(initialHandleLeft - draggedHandleLeft, greaterThan(150.0));

      // Background fills full tile width and reveals Mark as read.
      expect(find.text('Mark as read'), findsOneWidget);
      expect(find.text('Mute'), findsNothing);
      expect(find.text('Delete'), findsNothing);

      // Release past threshold -> commits mark as read and springs back closed.
      await gesture.up();
      await tester.pumpAndSettle();

      expect(find.text('Marked as read'), findsOneWidget);
      expect(
        find.descendant(
          of: unreadTile,
          matching: find.byWidgetPredicate(
            (w) => w is Semantics && w.properties.label == 'Unread',
          ),
        ),
        findsNothing,
      );
      expect(find.text('Mark as read'), findsNothing);

      // Swiping an already-read row fills with neutral Read state and springs back.
      final readGesture =
          await tester.startGesture(tester.getCenter(unreadTile));
      for (var i = 0; i < 9; i++) {
        await readGesture.moveBy(const Offset(-24, 0));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await tester.pumpAndSettle();

      expect(find.text('Read'), findsOneWidget);
      expect(find.text('Mute'), findsNothing);
      expect(find.text('Delete'), findsNothing);

      await readGesture.up();
      await tester.pumpAndSettle();
      expect(find.text('Read'), findsNothing);
    });
  });
}
