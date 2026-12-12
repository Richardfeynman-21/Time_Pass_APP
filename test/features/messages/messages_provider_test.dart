import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trashly/core/network/realtime_service.dart';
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
        isExpiring: false,
        timeAgo: '1m ago',
        countdownLabel: '10:00',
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
      expect(state.expiringCount, 1);
      expect(state.filteredConversations.length, 4);

      final chat1 = state.conversationById('1');
      expect(chat1, isNotNull);
      expect(chat1!.handle, '@coffee_at_2am');
      expect(chat1.unreadCount, 1);
      expect(chat1.countdownLabel, '18:42');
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

      notifier.setFilter(MessagesFilter.expiring);
      final expiring = container.read(messagesProvider).filteredConversations;
      expect(expiring.length, 1);
      expect(expiring.first.id, '3');
      expect(expiring.first.handle, '@night_owl_404');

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
      expect(updated.messages.last.text, 'See you at the terrace!');
      expect(updated.messages.last.isOutbound, isTrue);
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
      notifier.setFilter(MessagesFilter.expiring);
      expect(container.read(messagesProvider).filteredConversations, isEmpty);
      expect(container.read(messagesProvider).activeCount, 3);
    });
  });
}
