import 'dart:async' show unawaited;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trashly/core/network/realtime_service.dart';
import 'package:trashly/core/router/app_routes.dart';
import 'package:trashly/core/theme/app_colors.dart';
import 'package:trashly/core/theme/app_spacing.dart';
import 'package:trashly/core/theme/app_theme.dart';
import 'package:trashly/features/messages/domain/models/messages_models.dart';
import 'package:trashly/features/messages/presentation/providers/messages_provider.dart';
import 'package:trashly/features/messages/presentation/screens/chat_reveal_screen.dart';
import 'package:trashly/features/messages/presentation/widgets/chat_composer_bar.dart';
import 'package:trashly/features/messages/presentation/widgets/mutual_reveal_sheet.dart';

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
  Future<String?> loadConversationDetail(
    String chatId, {
    bool markRead = false,
    bool forceMetadata = false,
  }) async =>
      null;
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
    timeAgo: '2m ago',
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
          expect(find.byIcon(Icons.call), findsOneWidget);
          expect(find.byIcon(Icons.videocam), findsOneWidget);
          expect(find.byIcon(Icons.more_horiz), findsOneWidget);
          expect(find.text('Today, 23:41'), findsOneWidget);
          expect(find.byIcon(Icons.mic), findsOneWidget);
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
      expect(find.byIcon(Icons.mic), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'peerRequested does not overflow at 360x640, 1.3x TextScaler, realistic keyboard (padding.bottom=0, viewInsets.bottom=300), and 4-line composer',
        (tester) async {
      final capturedErrors = <FlutterErrorDetails>[];
      final previousOnError = FlutterError.onError;
      FlutterError.onError = capturedErrors.add;

      try {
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
        expect(find.text('Send'), findsOneWidget);

        // Reveal status strip is visible and opens MutualRevealSheet on tap.
        const peerStripText =
            '@coffee_at_2am requested a mutual reveal · Tap to respond';
        expect(find.text(peerStripText), findsOneWidget);
        await tester.tap(find.text(peerStripText));
        await tester.pumpAndSettle();

        expect(find.text('Reveal Real Identity?'), findsOneWidget);
        final revealTarget = find.ancestor(
          of: find.text('Request Mutual Reveal'),
          matching: find.byType(InkWell),
        );
        expect(
          tester.getSize(revealTarget.first).height,
          greaterThanOrEqualTo(AppSpacing.minTouchTarget),
        );

        await tester.ensureVisible(find.text('Stay Anonymous'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Stay Anonymous'));
        await tester.pumpAndSettle();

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
      } finally {
        FlutterError.onError = previousOnError;
      }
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

        try {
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
        } finally {
          FlutterError.onError = previousOnError;
        }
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

      unawaited(
        showMutualRevealSheet(
          tester.element(find.byType(ChatRevealScreen)),
          chatId: '1',
        ),
      );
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

    testWidgets('all header, stream reveal, and composer targets satisfy >= 48dp height',
        (tester) async {
      await _pumpChatRevealScreen(tester, viewport: const Size(360, 640));

      for (final icon in <IconData>[
        Icons.arrow_back_ios_new,
        Icons.call,
        Icons.videocam,
      ]) {
        final target = find.ancestor(
          of: find.byIcon(icon),
          matching: find.byType(InkWell),
        );
        final size = tester.getSize(target.first);
        expect(size.width, greaterThanOrEqualTo(AppSpacing.minTouchTarget));
        expect(size.height, greaterThanOrEqualTo(AppSpacing.minTouchTarget));
      }

      final moreSize = tester.getSize(find.byIcon(Icons.more_horiz));
      final moreTarget = find.ancestor(
        of: find.byIcon(Icons.more_horiz),
        matching: find.byType(InkWell),
      );
      expect(moreSize.width, greaterThan(0));
      expect(
        tester.getSize(moreTarget.first).width,
        greaterThanOrEqualTo(AppSpacing.minTouchTarget),
      );
      expect(
        tester.getSize(moreTarget.first).height,
        greaterThanOrEqualTo(AppSpacing.minTouchTarget),
      );

      await tester.enterText(find.byType(TextFormField), 'Hi');
      await tester.pumpAndSettle();
      final sendTarget = find.ancestor(
        of: find.text('Send'),
        matching: find.byType(InkWell),
      );
      final sendSize = tester.getSize(sendTarget.first);
      expect(sendSize.width, greaterThanOrEqualTo(AppSpacing.minTouchTarget));
      expect(sendSize.height, greaterThanOrEqualTo(AppSpacing.minTouchTarget));

      await tester.tap(find.byIcon(Icons.more_horiz));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Mutual Reveal'));
      await tester.pumpAndSettle();

      final revealTarget = find.ancestor(
        of: find.text('Request Mutual Reveal'),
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
        'selfRequested banner and all visible interactive controls satisfy >= 48dp height at 360x640 and 1.3x TextScaler',
        (tester) async {
      await _pumpChatRevealScreen(
        tester,
        viewport: const Size(360, 640),
        textScale: 1.3,
      );

      unawaited(
        showMutualRevealSheet(
          tester.element(find.byType(ChatRevealScreen)),
          chatId: '1',
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Request Mutual Reveal'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Return to Conversation'));
      await tester.pumpAndSettle();

      expect(
        find.text('Mutual reveal request sent · Waiting for @coffee_at_2am'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);

      for (final icon in <IconData>[
        Icons.arrow_back_ios_new,
        Icons.call,
        Icons.videocam,
      ]) {
        final target = find.ancestor(
          of: find.byIcon(icon),
          matching: find.byType(InkWell),
        );
        final size = tester.getSize(target.first);
        expect(size.width, greaterThanOrEqualTo(AppSpacing.minTouchTarget));
        expect(size.height, greaterThanOrEqualTo(AppSpacing.minTouchTarget));
      }

      for (final icon in <IconData>[
        Icons.photo_camera,
        Icons.mic,
        Icons.image_outlined,
        Icons.sentiment_satisfied_outlined,
      ]) {
        final target = find.ancestor(
          of: find.byIcon(icon),
          matching: find.byType(InkWell),
        );
        expect(
          tester.getSize(target.first).height,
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

      final backend = TestBackendBundle();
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

      expect(find.text('Send'), findsNothing);
      await tester.testTextInput.receiveAction(TextInputAction.send);
      await tester.pumpAndSettle();
      expect(
        container.read(messagesProvider).conversationById('1')!.messages.length,
        initialLength,
      );

      await tester.enterText(find.byType(TextFormField), 'Meet at 8 PM?');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Send'));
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

      // Open modal sheet from header more_horiz menu.
      await tester.tap(find.byIcon(Icons.more_horiz));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Mutual Reveal'));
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

      // Re-open via more_horiz menu and tap Request Mutual Reveal.
      await tester.tap(find.byIcon(Icons.more_horiz));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Mutual Reveal'));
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
      expect(
        find.text('Mutual reveal request sent · Waiting for @coffee_at_2am'),
        findsOneWidget,
      );
      expect(find.textContaining('Ananya S.'), findsNothing);
    });

    testWidgets(
        'more_horiz menu toggles mute, Leave chat and back button navigate to /messages',
        (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final backend = TestBackendBundle();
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
          overrides: backend.overrides,
          child: MaterialApp.router(
            theme: TrashlyTheme.light,
            routerConfig: router,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.more_horiz));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Mute messages'));
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.more_horiz));
      await tester.pumpAndSettle();
      expect(find.text('Unmute messages'), findsOneWidget);
      await tester.tap(find.text('Leave chat'));
      await tester.pumpAndSettle();

      expect(find.text('Messages Route'), findsOneWidget);

      // Navigate to another chat and verify back arrow navigates back to /messages.
      router.go(AppRoutes.chatRevealPath('2'));
      await tester.pumpAndSettle();
      expect(find.text('@botanics_dept'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.arrow_back_ios_new));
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
          timeAgo: '1m ago',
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
          timeAgo: '2m ago',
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

    testWidgets(
        'plays and pauses voice note messages in ChatBubble cleanly',
        (tester) async {
      const voiceConversation = ChatConversation(
        id: 'c_voice',
        handle: '@voice_peer',
        initials: 'VP',
        isVerified: true,
        isEncrypted: true,
        timeAgo: '1m ago',
        unreadCount: 0,
        isReadReceiptShown: true,
        isMuted: false,
        revealStatus: MutualRevealStatus.anonymous,
        messages: <ChatMessage>[
          ChatMessage(
            id: 'mv1',
            senderLabel: '@voice_peer',
            isOutbound: false,
            text: '',
            timestampLabel: '21:10',
            audioMediaId: 'aud_msg_1',
            audioUrl: '/media/audio/aud_msg_1',
            audioDurationLabel: '0:07',
          ),
        ],
      );

      final backend = TestBackendBundle();
      await tester.pumpWidget(
        ProviderScope(
          overrides: <Override>[
            ...backend.overrides,
            messagesProvider.overrideWith(
              () => _SeededMessagesNotifier(<ChatConversation>[voiceConversation]),
            ),
          ],
          child: MaterialApp(
            theme: TrashlyTheme.light,
            home: const ChatRevealScreen(chatId: 'c_voice'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Voice note (0:07)'), findsOneWidget);
      final playButton = find.byTooltip('Play voice note');
      expect(playButton, findsOneWidget);

      await tester.tap(playButton);
      await tester.pumpAndSettle();

      expect(
        backend.audioPlayback.lastUrl,
        'https://test.trashly.local/media/audio/aud_msg_1',
      );
      expect(
        backend.audioPlayback.lastHeaders?['Authorization'],
        'Bearer test-access-token',
      );
      expect(find.text('Playing · 0:07'), findsOneWidget);

      await tester.tap(find.byTooltip('Pause voice note'));
      await tester.pumpAndSettle();
      expect(find.text('Voice note (0:07)'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'displays gender beside user handle and hides Active now when peer is offline',
        (tester) async {
      const onlinePeer = ChatConversation(
        id: 'c_on',
        handle: '@online_peer',
        initials: 'OP',
        genderLabel: 'Female',
        genderSymbol: '♀',
        isOnline: true,
        hasPresenceField: true,
        isVerified: true,
        isEncrypted: true,
        timeAgo: '1m ago',
        unreadCount: 0,
        isReadReceiptShown: false,
        isMuted: false,
        revealStatus: MutualRevealStatus.anonymous,
        messages: <ChatMessage>[],
      );
      const offlinePeer = ChatConversation(
        id: 'c_off',
        handle: '@offline_peer',
        initials: 'OF',
        genderLabel: 'Male',
        genderSymbol: '♂',
        isOnline: false,
        hasPresenceField: true,
        isVerified: true,
        isEncrypted: true,
        timeAgo: '10m ago',
        unreadCount: 0,
        isReadReceiptShown: false,
        isMuted: false,
        revealStatus: MutualRevealStatus.anonymous,
        messages: <ChatMessage>[],
      );

      await _pumpChatRevealScreen(
        tester,
        chatId: 'c_on',
        viewport: const Size(600, 960),
        conversationsOverride: const <ChatConversation>[onlinePeer, offlinePeer],
      );
      final onlineHandleRect = tester.getRect(find.text('@online_peer'));
      final onlineGenderRect = tester.getRect(find.text('♀ Female'));
      expect(onlineGenderRect.left, greaterThan(onlineHandleRect.right));
      expect(
        (onlineGenderRect.center.dy - onlineHandleRect.center.dy).abs(),
        lessThan(8.0),
      );
      expect(find.textContaining('Active now'), findsOneWidget);
      expect(
        find.byWidgetPredicate(
          (w) => w is Semantics && w.properties.label == 'Active now',
        ),
        findsOneWidget,
      );

      await _pumpChatRevealScreen(
        tester,
        chatId: 'c_off',
        viewport: const Size(600, 960),
        conversationsOverride: const <ChatConversation>[onlinePeer, offlinePeer],
      );
      final offlineHandleRect = tester.getRect(find.text('@offline_peer'));
      final offlineGenderRect = tester.getRect(find.text('♂ Male'));
      expect(offlineGenderRect.left, greaterThan(offlineHandleRect.right));
      expect(
        (offlineGenderRect.center.dy - offlineHandleRect.center.dy).abs(),
        lessThan(8.0),
      );
      expect(find.textContaining('Active now'), findsNothing);
      expect(
        find.byWidgetPredicate(
          (w) => w is Semantics && w.properties.label == 'Active now',
        ),
        findsNothing,
      );
    });

    testWidgets(
        'swipe right on bubble opens reply banner and sends quoted reply message',
        (tester) async {
      await _pumpChatRevealScreen(tester, viewport: const Size(412, 915));

      final incomingBubble = find.text(
        'Hey! Saw you also obsess over Dune and library marathons.',
      );
      expect(incomingBubble, findsOneWidget);

      await tester.drag(incomingBubble, const Offset(90, 0));
      await tester.pumpAndSettle();

      expect(find.text('Replying to @coffee_at_2am'), findsOneWidget);

      await tester.enterText(find.byType(TextFormField), 'Count me in!');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Send'));
      await tester.pumpAndSettle();

      expect(find.text('Replying to @coffee_at_2am'), findsNothing);
      expect(find.text('You replied to @coffee_at_2am'), findsOneWidget);
      expect(find.text('Count me in!'), findsOneWidget);
    });

    testWidgets(
        'swipe left reveals message timeline timestamps and snaps back on release',
        (tester) async {
      await _pumpChatRevealScreen(tester, viewport: const Size(412, 915));

      expect(find.text('23:41'), findsNothing);
      expect(find.text('23:42'), findsNothing);

      final gesture = await tester.startGesture(
        tester.getCenter(find.text('Yeah! The IMAX sound design was unforgettable.')),
      );
      await gesture.moveBy(const Offset(-25, 0));
      await tester.pump();
      await gesture.moveBy(const Offset(-70, 0));
      await tester.pump();

      expect(find.text('23:41'), findsOneWidget);
      expect(find.text('23:42'), findsOneWidget);

      await gesture.up();
      await tester.pumpAndSettle();

      expect(find.text('23:41'), findsNothing);
      expect(find.text('23:42'), findsNothing);
    });

    testWidgets('double tap on message bubble toggles Instagram heart reaction',
        (tester) async {
      await _pumpChatRevealScreen(tester, viewport: const Size(412, 915));

      final bubble = find.text(
        'Hey! Saw you also obsess over Dune and library marathons.',
      );
      await tester.tap(bubble);
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tap(bubble);
      await tester.pumpAndSettle();

      expect(find.text('❤️'), findsOneWidget);
    });

    testWidgets('shows Instagram sending icon for outbound sending messages',
        (tester) async {
      const sendingConversation = ChatConversation(
        id: 'c_send',
        handle: '@sending_peer',
        initials: 'SP',
        genderLabel: 'Female',
        genderSymbol: '♀',
        isOnline: false,
        hasPresenceField: true,
        isVerified: true,
        isEncrypted: false,
        timeAgo: 'Just now',
        unreadCount: 0,
        isReadReceiptShown: false,
        isMuted: false,
        revealStatus: MutualRevealStatus.anonymous,
        messages: <ChatMessage>[
          ChatMessage(
            id: 'm_sending',
            senderLabel: 'You',
            isOutbound: true,
            text: 'On my way!',
            timestampLabel: 'Now',
            deliveryStatus: MessageDeliveryStatus.sending,
          ),
          ChatMessage(
            id: 'm_sent',
            senderLabel: 'You',
            isOutbound: true,
            text: 'Reached earlier',
            timestampLabel: '23:40',
            deliveryStatus: MessageDeliveryStatus.sent,
          ),
        ],
      );

      await _pumpChatRevealScreen(
        tester,
        chatId: 'c_send',
        conversationsOverride: const <ChatConversation>[sendingConversation],
      );

      expect(
        find.byKey(const ValueKey<String>('chat_bubble_sending_icon')),
        findsOneWidget,
      );
      expect(find.text('Sending...'), findsOneWidget);
    });

    testWidgets(
        'peer typing event auto-scrolls thread to pop typing bubble into view',
        (tester) async {
      final longConversation = ChatConversation(
        id: 'c_typing',
        handle: '@typing_peer',
        initials: 'TP',
        genderLabel: 'Female',
        genderSymbol: '♀',
        isOnline: true,
        hasPresenceField: true,
        isVerified: true,
        isEncrypted: false,
        timeAgo: 'Now',
        unreadCount: 0,
        isReadReceiptShown: false,
        isMuted: false,
        revealStatus: MutualRevealStatus.anonymous,
        messages: List<ChatMessage>.generate(
          14,
          (i) => ChatMessage(
            id: 'mt_$i',
            senderLabel: i.isEven ? '@typing_peer' : 'You',
            isOutbound: i.isOdd,
            text: 'Thread line #$i for scroll verification',
            timestampLabel: '23:${10 + i}',
          ),
        ),
      );

      final backend = TestBackendBundle();
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        ProviderScope(
          overrides: <Override>[
            ...backend.overrides,
            messagesProvider.overrideWith(
              () => _SeededMessagesNotifier(<ChatConversation>[longConversation]),
            ),
          ],
          child: const MaterialApp(
            home: ChatRevealScreen(chatId: 'c_typing'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Emit chat.typing so thread auto-scrolls down to pop the typing bubble into view.
      backend.realtimeService.emit(
        const RealtimeEvent(
          type: 'chat.typing',
          payload: <String, dynamic>{
            'chat_id': 'c_typing',
            'is_typing': true,
          },
        ),
      );
      await tester.pumpAndSettle();

      final typingFinder =
          find.byKey(const ValueKey<String>('chat_typing_indicator'));
      expect(typingFinder, findsOneWidget);
      final typingRect = tester.getRect(typingFinder);
      expect(typingRect.bottom, lessThanOrEqualTo(640.0));
    });

    testWidgets(
        'renders messages bottom-to-top with newest anchored closest to composer',
        (tester) async {
      const shortConversation = ChatConversation(
        id: 'c_bottom_up',
        handle: '@bottom_up',
        initials: 'BU',
        isVerified: true,
        isEncrypted: false,
        timeAgo: 'Now',
        unreadCount: 0,
        isReadReceiptShown: true,
        isMuted: false,
        revealStatus: MutualRevealStatus.anonymous,
        messages: <ChatMessage>[
          ChatMessage(
            id: 'm_newest',
            senderLabel: 'You',
            isOutbound: true,
            text: 'Newest message at bottom',
            timestampLabel: '23:45',
            deliveryStatus: MessageDeliveryStatus.sent,
          ),
          ChatMessage(
            id: 'm_middle',
            senderLabel: '@bottom_up',
            isOutbound: false,
            text: 'Middle message above newest',
            timestampLabel: '23:42',
          ),
          ChatMessage(
            id: 'm_oldest',
            senderLabel: '@bottom_up',
            isOutbound: false,
            text: 'Oldest message highest up',
            timestampLabel: '23:40',
          ),
        ],
      );

      await _pumpChatRevealScreen(
        tester,
        chatId: 'c_bottom_up',
        conversationsOverride: const <ChatConversation>[shortConversation],
      );

      final scrollView = tester.widget<CustomScrollView>(
        find.byType(CustomScrollView),
      );
      expect(scrollView.reverse, isTrue);

      final newestRect = tester.getRect(find.text('Newest message at bottom'));
      final middleRect = tester.getRect(find.text('Middle message above newest'));
      final oldestRect = tester.getRect(find.text('Oldest message highest up'));
      final composerRect = tester.getRect(find.byType(ChatComposerBar));

      expect(oldestRect.top, lessThan(middleRect.top));
      expect(middleRect.top, lessThan(newestRect.top));
      expect(newestRect.bottom, lessThanOrEqualTo(composerRect.top));
      // Even with 3 messages, content is anchored near the bottom composer.
      expect(composerRect.top - newestRect.bottom, lessThan(100));
    });
  });
}
