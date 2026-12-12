import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trashly/core/router/app_routes.dart';
import 'package:trashly/core/theme/app_colors.dart';
import 'package:trashly/core/theme/app_spacing.dart';
import 'package:trashly/core/theme/app_theme.dart';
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
      reason: 'Found forbidden copy "$forbidden" in ChatRevealScreen',
    );
  }
  expect(
    RegExp(r'\btp\b', caseSensitive: false).hasMatch(texts),
    isFalse,
    reason: 'Found forbidden TP monogram copy in ChatRevealScreen',
  );
}

Future<void> _pumpChatRevealScreen(
  WidgetTester tester, {
  String chatId = '1',
  Size viewport = const Size(360, 640),
  ThemeMode themeMode = ThemeMode.light,
  double textScale = 1.0,
  double? bottomViewInset,
  FakeViewPadding? viewPadding,
  FakeViewPadding? padding,
  FakeViewPadding? viewInsets,
  List<ChatConversation>? conversationsOverride,
}) async {
  tester.view.physicalSize = viewport;
  tester.view.devicePixelRatio = 1.0;
  if (viewPadding != null) {
    tester.view.viewPadding = viewPadding;
  }
  if (padding != null) {
    tester.view.padding = padding;
  }
  if (viewInsets != null) {
    tester.view.viewInsets = viewInsets;
  }
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
    if (viewPadding != null) {
      tester.view.resetViewPadding();
    }
    if (padding != null) {
      tester.view.resetPadding();
    }
    if (viewInsets != null) {
      tester.view.resetViewInsets();
    }
  });

  final backend = TestBackendBundle();
  await tester.pumpWidget(
    ProviderScope(
      overrides: <Override>[
        ...backend.overrides,
        if (conversationsOverride != null)
          messagesProvider.overrideWith(
            () => _SeededMessagesNotifier(conversationsOverride),
          ),
      ],
      child: MaterialApp(
        theme: TrashlyTheme.light,
        darkTheme: TrashlyTheme.dark,
        themeMode: themeMode,
        builder: (context, child) {
          final mq = MediaQuery.of(context);
          return MediaQuery(
            data: mq.copyWith(
              textScaler: TextScaler.linear(textScale),
              viewInsets: bottomViewInset == null
                  ? mq.viewInsets
                  : EdgeInsets.only(bottom: bottomViewInset),
            ),
            child: child!,
          );
        },
        home: ChatRevealScreen(chatId: chatId),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

ChatConversation _buildRevealTestConversation(MutualRevealStatus status) {
  return ChatConversation(
    id: 'test-reveal',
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
    revealStatus: status,
    revealedIdentity: const RevealedIdentity(
      realName: 'Ananya S.',
      branch: "CSE '25",
    ),
    messages: const <ChatMessage>[
      ChatMessage(
        id: 'm_1',
        senderLabel: '@coffee_at_2am',
        isOutbound: false,
        text:
            'Hey! Saw you also obsess over Dune and late-night library marathons.',
        timestampLabel: '23:41',
      ),
      ChatMessage(
        id: 'm_2',
        senderLabel: 'You',
        isOutbound: true,
        text: 'Yeah! The sound design in IMAX was genuinely insane.',
        timestampLabel: '23:42',
      ),
      ChatMessage(
        id: 'm_3',
        senderLabel: '@coffee_at_2am',
        isOutbound: false,
        text: 'Are you 3rd year ECE by any chance?',
        timestampLabel: '23:43',
      ),
    ],
  );
}

void main() {
  group('ChatRevealScreen layout, theme & responsiveness', () {
    for (final viewport in <Size>[
      const Size(360, 640),
      const Size(412, 915),
      const Size(600, 960),
    ]) {
      for (final mode in <ThemeMode>[ThemeMode.light, ThemeMode.dark]) {
        testWidgets(
            'renders cleanly at ${viewport.width.toInt()}x${viewport.height.toInt()} in $mode',
            (tester) async {
          await _pumpChatRevealScreen(
            tester,
            viewport: viewport,
            themeMode: mode,
          );

          final expectedCanvas = mode == ThemeMode.dark
              ? AppColors.darkCanvas
              : AppColors.lightCanvas;
          expect(
            Theme.of(tester.element(find.byType(ChatRevealScreen)))
                .scaffoldBackgroundColor,
            expectedCanvas,
          );
          final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
          expect(scaffold.resizeToAvoidBottomInset, isTrue);
          expect(find.byType(SafeArea), findsAtLeastNWidgets(1));

          expect(find.text('@coffee_at_2am'), findsOneWidget);
          expect(find.byIcon(Icons.verified_user), findsOneWidget);
          expect(find.text('18:42'), findsOneWidget);
          expect(find.byIcon(Icons.send_rounded), findsOneWidget);
          expect(tester.takeException(), isNull);
          _assertNoForbiddenCopy(tester);
        });
      }
    }

    for (final viewport in <Size>[
      const Size(360, 640),
      const Size(600, 960),
    ]) {
      testWidgets(
          'renders cleanly at ${viewport.width.toInt()}x${viewport.height.toInt()} with 1.3x TextScaler',
          (tester) async {
        await _pumpChatRevealScreen(
          tester,
          viewport: viewport,
          textScale: 1.3,
        );

        expect(find.text('@coffee_at_2am'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets(
        'keeps composer visible with viewInsets.bottom = 300 and 1.3x TextScaler at 360x640',
        (tester) async {
      await _pumpChatRevealScreen(
        tester,
        viewport: const Size(360, 640),
        textScale: 1.3,
        bottomViewInset: 300.0,
      );

      expect(find.byType(TextFormField), findsOneWidget);
      expect(find.byIcon(Icons.send_rounded), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'peerRequested does not overflow at 360x640, 1.3x TextScaler, realistic keyboard (padding.bottom=0, viewInsets.bottom=300), and 4-line composer',
        (tester) async {
      final capturedErrors = <FlutterErrorDetails>[];
      final previousOnError = FlutterError.onError;
      FlutterError.onError = capturedErrors.add;
      addTearDown(() => FlutterError.onError = previousOnError);

      await _pumpChatRevealScreen(
        tester,
        chatId: 'test-reveal',
        viewport: const Size(360, 640),
        textScale: 1.3,
        viewPadding: const FakeViewPadding(top: 24, bottom: 24),
        padding: const FakeViewPadding(top: 24, bottom: 0),
        viewInsets: const FakeViewPadding(bottom: 300),
        conversationsOverride: <ChatConversation>[
          _buildRevealTestConversation(MutualRevealStatus.peerRequested),
        ],
      );

      await tester.enterText(
        find.byType(TextFormField),
        'Line 1\nLine 2\nLine 3\nLine 4',
      );
      await tester.pumpAndSettle();

      expect(capturedErrors, isEmpty);
      expect(tester.takeException(), isNull);
      expect(find.text('@coffee_at_2am'), findsOneWidget);
      expect(find.byType(TextFormField), findsOneWidget);
      expect(find.byIcon(Icons.send_rounded), findsOneWidget);

      // Scrollable region remains operable and banner/messages can be scrolled to.
      await tester.ensureVisible(find.text('Reveal Real Identity'));
      await tester.pumpAndSettle();
      expect(find.text('@coffee_at_2am requested a mutual reveal'), findsOneWidget);

      final revealTarget = find.ancestor(
        of: find.text('Reveal Real Identity'),
        matching: find.byType(InkWell),
      );
      expect(
        tester.getSize(revealTarget.first).height,
        greaterThanOrEqualTo(AppSpacing.minTouchTarget),
      );

      await tester.scrollUntilVisible(
        find.text('Are you 3rd year ECE by any chance?'),
        80,
        scrollable: find.byType(Scrollable).first,
      );
      expect(
        find.text('Are you 3rd year ECE by any chance?'),
        findsOneWidget,
      );
      expect(capturedErrors, isEmpty);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'peerRequested does not overflow at 360x640 with padding.bottom=24, viewInsets.bottom=300 at 1.3x (1 & 4 lines) and 1.0x (4 lines)',
        (tester) async {
      for (final scale in <double>[1.3, 1.0]) {
        final capturedErrors = <FlutterErrorDetails>[];
        final previousOnError = FlutterError.onError;
        FlutterError.onError = capturedErrors.add;

        try {
          await _pumpChatRevealScreen(
            tester,
            chatId: 'test-reveal',
            viewport: const Size(360, 640),
            textScale: scale,
            viewPadding: const FakeViewPadding(top: 24, bottom: 24),
            padding: const FakeViewPadding(top: 24, bottom: 24),
            viewInsets: const FakeViewPadding(bottom: 300),
            conversationsOverride: <ChatConversation>[
              _buildRevealTestConversation(MutualRevealStatus.peerRequested),
            ],
          );

          expect(capturedErrors, isEmpty);
          expect(tester.takeException(), isNull);

          await tester.enterText(
            find.byType(TextFormField),
            'Line 1\nLine 2\nLine 3\nLine 4',
          );
          await tester.pumpAndSettle();

          expect(capturedErrors, isEmpty);
          expect(tester.takeException(), isNull);
          expect(find.byType(TextFormField), findsOneWidget);
        } finally {
          FlutterError.onError = previousOnError;
        }
      }
    });

    for (final status in MutualRevealStatus.values) {
      testWidgets(
          '${status.name} renders cleanly at 360x640, 1.3x TextScaler, viewInsets.bottom=300, and 4-line composer',
          (tester) async {
        final capturedErrors = <FlutterErrorDetails>[];
        final previousOnError = FlutterError.onError;
        FlutterError.onError = capturedErrors.add;
        addTearDown(() => FlutterError.onError = previousOnError);

        await _pumpChatRevealScreen(
          tester,
          chatId: 'test-reveal',
          viewport: const Size(360, 640),
          textScale: 1.3,
          viewPadding: const FakeViewPadding(top: 24, bottom: 24),
          padding: const FakeViewPadding(top: 24, bottom: 0),
          viewInsets: const FakeViewPadding(bottom: 300),
          conversationsOverride: <ChatConversation>[
            _buildRevealTestConversation(status),
          ],
        );

        await tester.enterText(
          find.byType(TextFormField),
          'Line 1\nLine 2\nLine 3\nLine 4',
        );
        await tester.pumpAndSettle();

        expect(capturedErrors, isEmpty);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets(
        'MutualRevealSheet renders cleanly at 360x640 with 1.3x TextScaler without overflow',
        (tester) async {
      await _pumpChatRevealScreen(
        tester,
        viewport: const Size(360, 640),
        textScale: 1.3,
      );

      await tester.ensureVisible(find.text('Reveal Real Identity'));
      await tester.tap(find.text('Reveal Real Identity'));
      await tester.pumpAndSettle();

      expect(find.text('Reveal Real Identity?'), findsOneWidget);
      expect(find.text('Request Mutual Reveal'), findsOneWidget);
      expect(find.text('Stay Anonymous'), findsOneWidget);
      expect(tester.takeException(), isNull);

      for (final buttonLabel in <String>[
        'Request Mutual Reveal',
        'Stay Anonymous',
      ]) {
        final target = find.ancestor(
          of: find.text(buttonLabel),
          matching: find.byType(InkWell),
        );
        expect(
          tester.getSize(target.first).height,
          greaterThanOrEqualTo(AppSpacing.minTouchTarget),
        );
      }
    });

    testWidgets('all header, stream reveal, and composer targets satisfy >= 48x48dp',
        (tester) async {
      await _pumpChatRevealScreen(tester, viewport: const Size(360, 640));

      for (final icon in <IconData>[
        Icons.arrow_back,
        Icons.more_vert,
        Icons.send_rounded,
      ]) {
        final target = find.ancestor(
          of: find.byIcon(icon),
          matching: find.byType(InkWell),
        );
        final size = tester.getSize(target.first);
        expect(size.width, greaterThanOrEqualTo(AppSpacing.minTouchTarget));
        expect(size.height, greaterThanOrEqualTo(AppSpacing.minTouchTarget));
      }

      final revealTarget = find.ancestor(
        of: find.text('Reveal Real Identity'),
        matching: find.byType(InkWell),
      );
      final revealSize = tester.getSize(revealTarget.first);
      expect(revealSize.width, greaterThanOrEqualTo(AppSpacing.minTouchTarget));
      expect(
        revealSize.height,
        greaterThanOrEqualTo(AppSpacing.minTouchTarget),
      );
    });

    testWidgets(
        'selfRequested banner and all visible interactive controls satisfy >= 48x48dp at 360x640 and 1.3x TextScaler',
        (tester) async {
      await _pumpChatRevealScreen(
        tester,
        viewport: const Size(360, 640),
        textScale: 1.3,
      );

      await tester.ensureVisible(find.text('Reveal Real Identity'));
      await tester.tap(find.text('Reveal Real Identity'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Request Mutual Reveal'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Return to Conversation'));
      await tester.pumpAndSettle();

      expect(find.text('Request Dispatched'), findsOneWidget);
      expect(tester.takeException(), isNull);

      for (final icon in <IconData>[
        Icons.arrow_back,
        Icons.more_vert,
        Icons.send_rounded,
      ]) {
        final target = find.ancestor(
          of: find.byIcon(icon),
          matching: find.byType(InkWell),
        );
        final size = tester.getSize(target.first);
        expect(size.width, greaterThanOrEqualTo(AppSpacing.minTouchTarget));
        expect(size.height, greaterThanOrEqualTo(AppSpacing.minTouchTarget));
      }

      final dispatchedInkWell = find.ancestor(
        of: find.text('Request Dispatched'),
        matching: find.byType(InkWell),
      );
      expect(dispatchedInkWell, findsOneWidget);
      final dispatchedSize = tester.getSize(dispatchedInkWell);
      expect(
        dispatchedSize.width,
        greaterThanOrEqualTo(AppSpacing.minTouchTarget),
      );
      expect(
        dispatchedSize.height,
        greaterThanOrEqualTo(AppSpacing.minTouchTarget),
      );

      // Verify every visible InkWell on screen meets >= 48x48dp.
      for (final element in find.byType(InkWell).evaluate()) {
        final box = element.renderObject as RenderBox?;
        if (box == null || !box.hasSize) continue;
        expect(box.size.width, greaterThanOrEqualTo(AppSpacing.minTouchTarget));
        expect(
          box.size.height,
          greaterThanOrEqualTo(AppSpacing.minTouchTarget),
        );
      }
    });
  });

  group('ChatRevealScreen messaging, menu, unknown ID & double-blind reveal',
      () {
    testWidgets('handles unknown chatId gracefully and navigates back',
        (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final router = GoRouter(
        initialLocation: AppRoutes.chatRevealPath('unknown-999'),
        routes: <RouteBase>[
          GoRoute(
            path: AppRoutes.messages,
            builder: (_, _) => const Scaffold(body: Text('Messages Route')),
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

      expect(find.text('Conversation unavailable'), findsOneWidget);
      expect(find.text('Back to Messages'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('Back to Messages'));
      await tester.pumpAndSettle();
      expect(find.text('Messages Route'), findsOneWidget);
    });

    testWidgets('composer blocks empty/whitespace sends and appends valid text',
        (tester) async {
      await _pumpChatRevealScreen(tester, viewport: const Size(412, 915));

      final container = ProviderScope.containerOf(
        tester.element(find.byType(ChatRevealScreen)),
      );
      final initialLength =
          container.read(messagesProvider).conversationById('1')!.messages.length;

      await tester.enterText(find.byType(TextFormField), '   \n  ');
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.send_rounded));
      await tester.pumpAndSettle();
      expect(
        container.read(messagesProvider).conversationById('1')!.messages.length,
        initialLength,
      );

      await tester.enterText(find.byType(TextFormField), 'Meet at 8 PM?');
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.send_rounded));
      await tester.pumpAndSettle();

      expect(find.text('Meet at 8 PM?'), findsOneWidget);
      expect(
        container.read(messagesProvider).conversationById('1')!.messages.length,
        initialLength + 1,
      );
      final field = tester.widget<TextFormField>(find.byType(TextFormField));
      expect(field.controller?.text, isEmpty);
    });

    testWidgets(
        'Reveal Real Identity sheet enforces double-blind privacy and dispatches without PII leakage',
        (tester) async {
      await _pumpChatRevealScreen(tester, viewport: const Size(412, 915));

      // Open modal sheet from chat stream CTA button.
      await tester.tap(find.text('Reveal Real Identity'));
      await tester.pumpAndSettle();

      expect(find.text('Reveal Real Identity?'), findsOneWidget);
      expect(find.text('Request Mutual Reveal'), findsOneWidget);
      expect(find.text('Stay Anonymous'), findsOneWidget);

      // Stay Anonymous dismisses without changing revealStatus.
      await tester.tap(find.text('Stay Anonymous'));
      await tester.pumpAndSettle();

      final container = ProviderScope.containerOf(
        tester.element(find.byType(ChatRevealScreen)),
      );
      expect(
        container.read(messagesProvider).conversationById('1')!.revealStatus,
        MutualRevealStatus.anonymous,
      );

      // Re-open via more_vert menu and tap Request Mutual Reveal.
      await tester.tap(find.byIcon(Icons.more_vert));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Reveal Real Identity').last);
      await tester.pumpAndSettle();

      await tester.tap(find.text('Request Mutual Reveal'));
      await tester.pumpAndSettle();

      expect(find.text('Request Dispatched'), findsWidgets);
      expect(find.text('Return to Conversation'), findsOneWidget);

      // CRITICAL: Double-blind privacy — one-sided request MUST NOT leak real PII.
      expect(find.textContaining('Ananya S.'), findsNothing);
      expect(find.textContaining("CSE '25"), findsNothing);
      expect(
        container.read(messagesProvider).conversationById('1')!.revealStatus,
        MutualRevealStatus.selfRequested,
      );

      await tester.tap(find.text('Return to Conversation'));
      await tester.pumpAndSettle();
      expect(find.text('Request Dispatched'), findsOneWidget);
      expect(find.textContaining('Ananya S.'), findsNothing);
    });

    testWidgets(
        'more_vert menu toggles mute, Leave Chat and back button navigate to /messages',
        (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final router = GoRouter(
        initialLocation: AppRoutes.chatRevealPath('1'),
        routes: <RouteBase>[
          GoRoute(
            path: AppRoutes.messages,
            builder: (_, _) => const Scaffold(body: Text('Messages Route')),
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

      await tester.tap(find.byIcon(Icons.more_vert));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Mute Notifications'));
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.more_vert));
      await tester.pumpAndSettle();
      expect(find.text('Unmute Notifications'), findsOneWidget);
      await tester.tap(find.text('Leave Chat'));
      await tester.pumpAndSettle();

      expect(find.text('Messages Route'), findsOneWidget);

      // Navigate to another chat and verify back arrow navigates back to /messages.
      router.go(AppRoutes.chatRevealPath('2'));
      await tester.pumpAndSettle();
      expect(find.text('@neon_cipher'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.arrow_back));
      await tester.pumpAndSettle();
      expect(find.text('Messages Route'), findsOneWidget);
    });

    testWidgets(
        'didUpdateWidget marks newly selected chatId as read when State is reused',
        (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final chatIdNotifier = ValueNotifier<String>('c1');
      addTearDown(chatIdNotifier.dispose);

      final customConversations = <ChatConversation>[
        const ChatConversation(
          id: 'c1',
          handle: '@first_unread',
          initials: 'FU',
          isVerified: true,
          isEncrypted: true,
          isExpiring: false,
          timeAgo: '1m ago',
          countdownLabel: '18:00',
          unreadCount: 2,
          isReadReceiptShown: false,
          isMuted: false,
          revealStatus: MutualRevealStatus.anonymous,
          messages: <ChatMessage>[
            ChatMessage(
              id: 'm1',
              senderLabel: '@first_unread',
              isOutbound: false,
              text: 'First unread chat',
              timestampLabel: '21:00',
            ),
          ],
        ),
        const ChatConversation(
          id: 'c2',
          handle: '@second_unread',
          initials: 'SU',
          isVerified: true,
          isEncrypted: true,
          isExpiring: false,
          timeAgo: '2m ago',
          countdownLabel: '17:00',
          unreadCount: 5,
          isReadReceiptShown: false,
          isMuted: false,
          revealStatus: MutualRevealStatus.anonymous,
          messages: <ChatMessage>[
            ChatMessage(
              id: 'm2',
              senderLabel: '@second_unread',
              isOutbound: false,
              text: 'Second unread chat',
              timestampLabel: '21:05',
            ),
          ],
        ),
      ];

      final backend = TestBackendBundle();
      await tester.pumpWidget(
        ProviderScope(
          overrides: <Override>[
            ...backend.overrides,
            messagesProvider.overrideWith(
              () => _SeededMessagesNotifier(customConversations),
            ),
          ],
          child: MaterialApp(
            theme: TrashlyTheme.light,
            home: ValueListenableBuilder<String>(
              valueListenable: chatIdNotifier,
              builder: (_, chatId, _) => ChatRevealScreen(chatId: chatId),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final initialState = tester.state(find.byType(ChatRevealScreen));
      final container = ProviderScope.containerOf(
        tester.element(find.byType(ChatRevealScreen)),
      );
      expect(find.text('@first_unread'), findsOneWidget);
      expect(container.read(messagesProvider).conversationById('c1')?.unreadCount, 0);
      expect(container.read(messagesProvider).conversationById('c2')?.unreadCount, 5);

      chatIdNotifier.value = 'c2';
      await tester.pumpAndSettle();

      expect(tester.state(find.byType(ChatRevealScreen)), same(initialState));
      expect(find.text('@second_unread'), findsOneWidget);
      expect(container.read(messagesProvider).conversationById('c2')?.unreadCount, 0);
    });
  });
}
