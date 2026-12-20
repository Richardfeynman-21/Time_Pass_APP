import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:trashly/core/network/api_client.dart';
import 'package:trashly/core/network/realtime_service.dart';
import 'package:trashly/core/session/session_provider.dart';
import 'package:trashly/core/storage/token_storage.dart';
import 'package:trashly/features/messages/domain/models/messages_models.dart';
import 'package:trashly/features/messages/presentation/providers/messages_provider.dart';

import '../../helpers/fake_api_client.dart';

void main() {
  group('ChatConversation double-blind privacy', () {
    test('visibleRealIdentity is null unless mutuallyRevealed', () {
      const base = ChatConversation(
        id: 'test',
        handle: '@test_user',
        initials: 'TU',
        isVerified: true,
        isEncrypted: true,
        timeAgo: '1m ago',
        unreadCount: 0,
        isReadReceiptShown: false,
        isMuted: false,
        revealStatus: MutualRevealStatus.anonymous,
        revealedIdentity: RevealedIdentity(
          realName: 'Priya N.',
          branch: "CSE '26",
        ),
        messages: <ChatMessage>[],
      );

      expect(base.visibleRealIdentity, isNull);
      expect(
        base
            .copyWith(revealStatus: MutualRevealStatus.peerRequested)
            .visibleRealIdentity,
        isNull,
      );
      expect(
        base
            .copyWith(revealStatus: MutualRevealStatus.selfRequested)
            .visibleRealIdentity,
        isNull,
      );
      expect(
        base
            .copyWith(revealStatus: MutualRevealStatus.mutuallyRevealed)
            .visibleRealIdentity,
        "Priya N. (CSE '26)",
      );
    });
  });

  group('MessagesNotifier', () {
    Future<(ProviderContainer, TestBackendBundle)> createLoadedContainer() async {
      final backend = TestBackendBundle();
      final container = ProviderContainer(overrides: backend.overrides);
      addTearDown(container.dispose);
      await container.read(messagesProvider.notifier).loadInbox();
      return (container, backend);
    }

    test('loads expected conversations and filter counts from backend',
        () async {
      final (container, _) = await createLoadedContainer();

      final state = container.read(messagesProvider);
      expect(state.activeFilter, MessagesFilter.all);
      expect(state.activeCount, 4);
      expect(state.mutualRevealsCount, 1);
      expect(state.filteredConversations.length, 4);

      final chat1 = state.conversationById('1');
      expect(chat1, isNotNull);
      expect(chat1!.handle, '@coffee_at_2am');
      expect(chat1.unreadCount, 1);
      expect(chat1.revealStatus, MutualRevealStatus.anonymous);
      expect(chat1.visibleRealIdentity, isNull);
      expect(state.conversationById('unknown-id'), isNull);
    });

    test('setFilter filters conversations accurately', () async {
      final (container, _) = await createLoadedContainer();
      final notifier = container.read(messagesProvider.notifier);

      notifier.setFilter(MessagesFilter.mutualReveals);
      final reveals = container.read(messagesProvider).filteredConversations;
      expect(reveals.length, 1);
      expect(reveals.first.id, '4');
      expect(reveals.first.visibleRealIdentity, isNotNull);

      notifier.setFilter(MessagesFilter.all);
      expect(container.read(messagesProvider).filteredConversations.length, 4);
    });

    test('markConversationRead clears unreadCount to zero', () async {
      final (container, _) = await createLoadedContainer();
      final notifier = container.read(messagesProvider.notifier);

      expect(
        container.read(messagesProvider).conversationById('1')?.unreadCount,
        1,
      );
      await notifier.markConversationRead('1');
      expect(
        container.read(messagesProvider).conversationById('1')?.unreadCount,
        0,
      );
    });

    test('sendMessage blocks empty/whitespace input and appends trimmed text',
        () async {
      final (container, _) = await createLoadedContainer();
      final notifier = container.read(messagesProvider.notifier);

      final initialCount =
          container.read(messagesProvider).conversationById('1')!.messages.length;

      await notifier.sendMessage('1', '');
      await notifier.sendMessage('1', '   \n\t  ');
      expect(
        container.read(messagesProvider).conversationById('1')!.messages.length,
        initialCount,
      );

      await notifier.sendMessage('1', '  See you at the terrace!  ');
      final updated = container.read(messagesProvider).conversationById('1')!;
      expect(updated.messages.length, initialCount + 1);
      expect(updated.messages.first.text, 'See you at the terrace!');
      expect(updated.messages.first.isOutbound, isTrue);
      expect(updated.unreadCount, 0);
    });

    test('double-blind mutual reveal requires both sides to agree', () async {
      final (container, backend) = await createLoadedContainer();
      final notifier = container.read(messagesProvider.notifier);

      // One-sided self request never exposes real identity.
      await notifier.requestMutualReveal('1');
      var chat1 = container.read(messagesProvider).conversationById('1')!;
      expect(chat1.revealStatus, MutualRevealStatus.selfRequested);
      expect(chat1.visibleRealIdentity, isNull);

      // Simulate server push when peer requests reveal on chat 2.
      backend.realtimeService.emit(
        const RealtimeEvent(
          type: 'chat.reveal.updated',
          payload: <String, dynamic>{
            'chat_id': '2',
            'reveal_status': 'peerRequested',
          },
        ),
      );
      await Future<void>.delayed(Duration.zero);
      final chat2 = container.read(messagesProvider).conversationById('2')!;
      expect(chat2.revealStatus, MutualRevealStatus.peerRequested);
      expect(chat2.visibleRealIdentity, isNull);

      // Only when server confirms mutuallyRevealed does visibleRealIdentity expose PII.
      backend.realtimeService.emit(
        const RealtimeEvent(
          type: 'chat.reveal.updated',
          payload: <String, dynamic>{
            'chat_id': '1',
            'reveal_status': 'mutuallyRevealed',
            'revealed_identity': <String, dynamic>{
              'real_name': 'Diya M.',
              'branch': "CSE '25",
            },
          },
        ),
      );
      await Future<void>.delayed(Duration.zero);
      chat1 = container.read(messagesProvider).conversationById('1')!;
      expect(chat1.revealStatus, MutualRevealStatus.mutuallyRevealed);
      expect(chat1.visibleRealIdentity, "Diya M. (CSE '25)");
    });

    test('toggleMute and leaveConversation update state cleanly', () async {
      final (container, _) = await createLoadedContainer();
      final notifier = container.read(messagesProvider.notifier);

      expect(
        container.read(messagesProvider).conversationById('1')!.isMuted,
        isFalse,
      );
      await notifier.toggleMute('1');
      expect(
        container.read(messagesProvider).conversationById('1')!.isMuted,
        isTrue,
      );

      await notifier.leaveConversation('3');
      expect(container.read(messagesProvider).activeCount, 3);
    });

    test('parses gender and presence safely and defaults isOnline to false', () {
      final minimal = ChatConversation.fromJson(const <String, dynamic>{
        'id': 'c_min',
        'handle': '@minimal',
        'initials': 'MN',
      });
      expect(minimal.isOnline, isFalse);
      expect(minimal.hasGenderLabel, isFalse);

      final nested = ChatConversation.fromJson(const <String, dynamic>{
        'id': 'c_nested',
        'handle': '@nested_peer',
        'initials': 'NP',
        'peer': <String, dynamic>{
          'id': 'peer_99',
          'gender': 'Male',
          'is_online': true,
        },
      });
      expect(nested.peerId, 'peer_99');
      expect(nested.genderLabel, 'Male');
      expect(nested.genderSymbol, '♂');
      expect(nested.formattedGender, '♂ Male');
      expect(nested.isOnline, isTrue);
    });

    test('updates peer presence on chat.presence and user.presence events',
        () async {
      final (container, backend) = await createLoadedContainer();

      expect(container.read(messagesProvider).conversationById('1')!.isOnline,
          isTrue);
      expect(container.read(messagesProvider).conversationById('2')!.isOnline,
          isFalse);

      backend.realtimeService.emit(
        const RealtimeEvent(
          type: 'chat.presence',
          payload: <String, dynamic>{
            'chat_id': '1',
            'is_online': false,
            'last_active_label': 'Active 2m ago',
          },
        ),
      );
      await Future<void>.delayed(Duration.zero);

      final chat1 = container.read(messagesProvider).conversationById('1')!;
      expect(chat1.isOnline, isFalse);
      expect(chat1.presenceLabel, 'Active 2m ago');

      backend.realtimeService.emit(
        const RealtimeEvent(
          type: 'user.presence',
          payload: <String, dynamic>{
            'user_id': 'p2',
            'is_online': true,
          },
        ),
      );
      await Future<void>.delayed(Duration.zero);

      final chat2 = container.read(messagesProvider).conversationById('2')!;
      expect(chat2.isOnline, isTrue);
      expect(chat2.presenceLabel, isNull);
    });

    test(
        'mutual reveal requests do not insert system messages as chat bubbles and support accept/decline',
        () async {
      final (container, backend) = await createLoadedContainer();
      final notifier = container.read(messagesProvider.notifier);

      final beforeCount =
          container.read(messagesProvider).conversationById('1')!.messages.length;
      await notifier.requestMutualReveal('1');
      expect(
        container.read(messagesProvider).conversationById('1')!.messages.length,
        beforeCount,
      );

      // Simulate realtime reveal update that includes a system_message field.
      backend.realtimeService.emit(
        const RealtimeEvent(
          type: 'chat.reveal.updated',
          payload: <String, dynamic>{
            'chat_id': '2',
            'reveal_status': 'peerRequested',
            'system_message': <String, dynamic>{
              'id': 'sys_rev_1',
              'sender_label': '@botanics_dept',
              'is_outbound': false,
              'text': 'Mutual reveal requested',
              'timestamp_label': 'Now',
            },
          },
        ),
      );
      await Future<void>.delayed(Duration.zero);

      final incoming = container.read(messagesProvider).incomingRevealRequests;
      expect(incoming.any((c) => c.id == '2'), isTrue);
      expect(
        container
            .read(messagesProvider)
            .conversationById('2')!
            .messages
            .any((m) => m.id == 'sys_rev_1'),
        isFalse,
      );

      // Decline removes incoming reveal status cleanly.
      final declineErr = await notifier.declineMutualReveal('2');
      expect(declineErr, isNull);
      expect(
        container.read(messagesProvider).conversationById('2')!.revealStatus,
        MutualRevealStatus.anonymous,
      );
    });

    test(
        'updates Seen receipt via WebSocket events and sends read receipt for live messages in active chat',
        () async {
      final (container, backend) = await createLoadedContainer();
      final notifier = container.read(messagesProvider.notifier);

      expect(
        container
            .read(messagesProvider)
            .conversationById('1')!
            .isReadReceiptShown,
        isFalse,
      );

      // Ignore self-read echo when reader_id != peerId ('p1').
      backend.realtimeService.emit(
        const RealtimeEvent(
          type: 'chat.read',
          payload: <String, dynamic>{
            'chat_id': '1',
            'reader_id': 'self_u1',
          },
        ),
      );
      await Future<void>.delayed(Duration.zero);
      expect(
        container
            .read(messagesProvider)
            .conversationById('1')!
            .isReadReceiptShown,
        isFalse,
      );

      // Peer read event (matching conversation_id + peer reader_id) updates Seen immediately.
      backend.realtimeService.emit(
        const RealtimeEvent(
          type: 'chat.seen',
          payload: <String, dynamic>{
            'conversation_id': '1',
            'reader_id': 'p1',
          },
        ),
      );
      await Future<void>.delayed(Duration.zero);
      expect(
        container
            .read(messagesProvider)
            .conversationById('1')!
            .isReadReceiptShown,
        isTrue,
      );

      // Sending a new message resets isReadReceiptShown until peer reads it.
      await notifier.sendMessage('1', 'Are you free?');
      expect(
        container
            .read(messagesProvider)
            .conversationById('1')!
            .isReadReceiptShown,
        isFalse,
      );

      // When user is actively viewing chat '2', incoming WS message automatically posts /chats/2/read.
      backend.adapter.conversations[1]['unread_count'] = 3;
      container.read(sessionProvider.notifier).setActiveChatId('2');
      backend.realtimeService.emit(
        const RealtimeEvent(
          type: 'chat.message.created',
          payload: <String, dynamic>{
            'chat_id': '2',
            'message': <String, dynamic>{
              'id': 'm_live_2',
              'sender_label': '@botanics_dept',
              'is_outbound': false,
              'text': 'Just reached!',
              'timestamp_label': 'Now',
            },
          },
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 30));

      expect(backend.adapter.conversations[1]['unread_count'], 0);
      expect(
        container.read(messagesProvider).conversationById('2')!.unreadCount,
        0,
      );
    });

    test(
        'opening inbox chat uses single messages?mark_read=true call without duplicate GET /chats/:id or POST /read',
        () async {
      final backend = TestBackendBundle();
      final recorded = <String>[];
      final dio = Dio(BaseOptions(baseUrl: 'https://test.trashly.local/api/v1'));
      dio.httpClientAdapter = backend.adapter;
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            recorded.add(
              '${options.method} ${options.uri.path}${options.uri.query.isEmpty ? '' : '?${options.uri.query}'}',
            );
            handler.next(options);
          },
        ),
      );
      final recordingApi = ApiClient(
        tokenStorage: backend.tokenStorage,
        baseUrl: 'https://test.trashly.local/api/v1',
        dioOverride: dio,
        rawDioOverride: Dio()..httpClientAdapter = backend.adapter,
      );
      final container = ProviderContainer(
        overrides: <Override>[
          tokenStorageProvider.overrideWithValue(backend.tokenStorage),
          apiClientProvider.overrideWithValue(recordingApi),
          realtimeServiceProvider.overrideWithValue(backend.realtimeService),
        ],
      );
      addTearDown(container.dispose);

      final notifier = container.read(messagesProvider.notifier);
      await notifier.loadInbox();
      recorded.clear();

      // Simulate tapping chat '1' (unreadCount == 1) in MessagesScreen.
      notifier.clearLocalUnread('1');
      expect(
        container.read(messagesProvider).conversationById('1')!.unreadCount,
        0,
      );
      expect(recorded, isEmpty);

      // ChatRevealScreen enters chat with markRead: true.
      await notifier.loadConversationDetail('1', markRead: true);

      expect(recorded, hasLength(1));
      expect(recorded.single, startsWith('GET /api/v1/chats/1/messages'));
      expect(recorded.single, contains('mark_read=true'));
      expect(backend.adapter.conversations[0]['unread_count'], 0);
    });

    test(
        'loadInbox refresh preserves already-loaded messages and WS moves chat to top',
        () async {
      final (container, backend) = await createLoadedContainer();
      final notifier = container.read(messagesProvider.notifier);

      // Append an extra message so chat '1' has richer history than a 1-item preview.
      await notifier.loadConversationDetail('1');
      await notifier.sendMessage('1', 'Keep me after inbox refresh!');
      final loadedCount =
          container.read(messagesProvider).conversationById('1')!.messages.length;

      // Shrink server /chats preview to 1 message to simulate real backend inbox payload.
      final fullMsgs = List<Map<String, dynamic>>.from(
        backend.adapter.conversations[0]['messages'] as List<Map<String, dynamic>>,
      );
      backend.adapter.conversations[0]['messages'] = <Map<String, dynamic>>[
        fullMsgs.last,
      ];

      await notifier.loadInbox(refresh: true);
      expect(
        container.read(messagesProvider).conversationById('1')!.messages.length,
        loadedCount,
      );

      // Restore adapter list cleanly.
      backend.adapter.conversations[0]['messages'] = fullMsgs;

      // Incoming WS message for chat '3' moves it to index 0 and prepends message.
      backend.realtimeService.emit(
        const RealtimeEvent(
          type: 'chat.message.created',
          payload: <String, dynamic>{
            'chat_id': '3',
            'message': <String, dynamic>{
              'id': 'm_ws_top_3',
              'sender_label': '@peer3',
              'is_outbound': false,
              'text': 'Ping!',
              'timestamp_label': 'Now',
            },
          },
        ),
      );
      await Future<void>.delayed(Duration.zero);
      expect(container.read(messagesProvider).conversations.first.id, '3');
      expect(
        container.read(messagesProvider).conversations.first.messages.first.id,
        'm_ws_top_3',
      );
    });

    test(
        'loadConversationDetail requests limit=20 and returns latest messages newest-to-oldest with pagination',
        () async {
      final backend = TestBackendBundle();
      final recorded = <String>[];
      final dio = Dio(BaseOptions(baseUrl: 'https://test.trashly.local/api/v1'));
      dio.httpClientAdapter = backend.adapter;
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            recorded.add(
              '${options.method} ${options.uri.path}${options.uri.query.isEmpty ? '' : '?${options.uri.query}'}',
            );
            handler.next(options);
          },
        ),
      );
      final recordingApi = ApiClient(
        tokenStorage: backend.tokenStorage,
        baseUrl: 'https://test.trashly.local/api/v1',
        dioOverride: dio,
        rawDioOverride: Dio()..httpClientAdapter = backend.adapter,
      );
      final container = ProviderContainer(
        overrides: <Override>[
          tokenStorageProvider.overrideWithValue(backend.tokenStorage),
          apiClientProvider.overrideWithValue(recordingApi),
          realtimeServiceProvider.overrideWithValue(backend.realtimeService),
        ],
      );
      addTearDown(container.dispose);

      // Seed 25 chronological messages (m01 oldest .. m25 newest) in chat '1'.
      final seeded = List<Map<String, dynamic>>.generate(
        25,
        (i) => <String, dynamic>{
          'id': 'm_${i + 1}',
          'sender_label': i.isEven ? '@coffee_at_2am' : 'You',
          'is_outbound': i.isOdd,
          'text': 'Message #${i + 1}',
          'timestamp_label': '10:${(i + 10).toString().padLeft(2, '0')}',
          'created_at':
              DateTime.utc(2026, 12, 19, 10, i).toIso8601String(),
        },
      );
      backend.adapter.conversations[0]['messages'] = seeded;
      backend.adapter.conversations[0]['last_message_preview'] = 'Message #25';

      final notifier = container.read(messagesProvider.notifier);
      await notifier.loadInbox();
      recorded.clear();

      await notifier.loadConversationDetail('1', markRead: true);
      expect(recorded.single, contains('limit=20'));

      final afterFirst = container.read(messagesProvider).conversationById('1')!;
      expect(afterFirst.messages, hasLength(20));
      expect(afterFirst.messages.first.id, 'm_25');
      expect(afterFirst.messages.last.id, 'm_6');
      expect(afterFirst.lastMessage?.text, 'Message #25');
      expect(afterFirst.nextMessagesCursor, '20');

      recorded.clear();
      await notifier.loadMoreMessages('1');
      expect(recorded.single, contains('limit=20'));
      expect(recorded.single, contains('cursor=20'));

      final afterSecond = container.read(messagesProvider).conversationById('1')!;
      expect(afterSecond.messages, hasLength(25));
      expect(afterSecond.messages.first.id, 'm_25');
      expect(afterSecond.messages.last.id, 'm_1');
      expect(afterSecond.nextMessagesCursor, isNull);
    });

    test(
        'fewer than 20 messages load newest-to-oldest with no next cursor',
        () async {
      final (container, backend) = await createLoadedContainer();
      final seeded = List<Map<String, dynamic>>.generate(
        10,
        (i) => <String, dynamic>{
          'id': 's_${i + 1}',
          'sender_label': i.isEven ? '@coffee_at_2am' : 'You',
          'is_outbound': i.isOdd,
          'text': 'Short #${i + 1}',
          'timestamp_label': '11:${(i + 10).toString().padLeft(2, '0')}',
          'created_at':
              DateTime.utc(2026, 12, 19, 11, i).toIso8601String(),
        },
      );
      backend.adapter.conversations[0]['messages'] = seeded;
      backend.adapter.conversations[0]['last_message_preview'] = 'Short #10';

      final notifier = container.read(messagesProvider.notifier);
      await notifier.loadConversationDetail('1');

      final chat = container.read(messagesProvider).conversationById('1')!;
      expect(chat.messages, hasLength(10));
      expect(chat.messages.first.id, 's_10');
      expect(chat.messages.last.id, 's_1');
      expect(chat.nextMessagesCursor, isNull);
    });

    test(
        'normalizes ascending API message pages to newest-to-oldest via created_at or preview fallback',
        () async {
      final backend = TestBackendBundle();
      final dio = Dio(BaseOptions(baseUrl: 'https://test.trashly.local/api/v1'));
      var serveWithoutTimestamps = false;
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            if (options.path.endsWith('/chats/1/messages')) {
              final items = serveWithoutTimestamps
                  ? <Map<String, dynamic>>[
                      <String, dynamic>{
                        'id': 'p_1',
                        'sender_label': '@coffee_at_2am',
                        'is_outbound': false,
                        'text': 'Oldest without ts',
                        'timestamp_label': '09:00',
                      },
                      <String, dynamic>{
                        'id': 'p_2',
                        'sender_label': 'You',
                        'is_outbound': true,
                        'text': 'Newest without ts',
                        'timestamp_label': '09:05',
                      },
                    ]
                  : <Map<String, dynamic>>[
                      <String, dynamic>{
                        'id': 't_1',
                        'sender_label': '@coffee_at_2am',
                        'is_outbound': false,
                        'text': 'Oldest with ts',
                        'timestamp_label': '09:00',
                        'created_at': '2026-12-19T09:00:00Z',
                      },
                      <String, dynamic>{
                        'id': 't_2',
                        'sender_label': 'You',
                        'is_outbound': true,
                        'text': 'Newest with ts',
                        'timestamp_label': '09:05',
                        'created_at': '2026-12-19T09:05:00Z',
                      },
                    ];
              handler.resolve(
                Response<Map<String, dynamic>>(
                  requestOptions: options,
                  statusCode: 200,
                  data: <String, dynamic>{
                    'items': items,
                    'next_cursor': null,
                  },
                ),
              );
              return;
            }
            handler.next(options);
          },
        ),
      );
      dio.httpClientAdapter = backend.adapter;
      final api = ApiClient(
        tokenStorage: backend.tokenStorage,
        baseUrl: 'https://test.trashly.local/api/v1',
        dioOverride: dio,
        rawDioOverride: Dio()..httpClientAdapter = backend.adapter,
      );
      final container = ProviderContainer(
        overrides: <Override>[
          tokenStorageProvider.overrideWithValue(backend.tokenStorage),
          apiClientProvider.overrideWithValue(api),
          realtimeServiceProvider.overrideWithValue(backend.realtimeService),
        ],
      );
      addTearDown(container.dispose);

      backend.adapter.conversations[0]['last_message_preview'] =
          'Newest without ts';
      final notifier = container.read(messagesProvider.notifier);
      await notifier.loadInbox();

      await notifier.loadConversationDetail('1');
      var chat = container.read(messagesProvider).conversationById('1')!;
      expect(chat.messages.first.id, 't_2');
      expect(chat.messages.last.id, 't_1');

      serveWithoutTimestamps = true;
      await notifier.loadConversationDetail('1');
      chat = container.read(messagesProvider).conversationById('1')!;
      expect(chat.messages.first.id, 'p_2');
      expect(chat.messages.last.id, 'p_1');
    });
  });
}
