import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/cache/local_cache_store.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/network/api_exception.dart';
import '../../../../core/network/paginated_result.dart';
import '../../../../core/network/realtime_service.dart';
import '../../../../core/session/session_provider.dart';
import '../../domain/models/messages_models.dart';

/// Immutable Riverpod state for active conversations, sparks, and 1-on-1 reveal flows.
@immutable
class MessagesState {
  const MessagesState({
    required this.conversations,
    required this.activeFilter,
    required this.hasInitialized,
    this.sparks = const <SparkItem>[],
    this.activeUsersNow = 0,
    this.typingChatIds = const <String>{},
    this.nextCursor,
    this.isLoading = false,
    this.errorMessage,
  });

  final List<ChatConversation> conversations;
  final MessagesFilter activeFilter;
  final bool hasInitialized;
  final List<SparkItem> sparks;
  final int activeUsersNow;
  final Set<String> typingChatIds;
  final String? nextCursor;
  final bool isLoading;
  final String? errorMessage;

  bool get hasMore => nextCursor != null && nextCursor!.isNotEmpty;

  List<ChatConversation> get filteredConversations {
    return switch (activeFilter) {
      MessagesFilter.all => conversations,
      MessagesFilter.mutualReveals => conversations
          .where((c) => c.revealStatus == MutualRevealStatus.mutuallyRevealed)
          .toList(growable: false),
    };
  }

  int get activeCount => conversations.length;

  int get mutualRevealsCount => conversations
      .where((c) => c.revealStatus == MutualRevealStatus.mutuallyRevealed)
      .length;

  List<ChatConversation> get incomingRevealRequests => conversations
      .where((c) => c.revealStatus == MutualRevealStatus.peerRequested)
      .toList(growable: false);

  int get incomingRevealRequestsCount => incomingRevealRequests.length;

  int get totalUnreadCount =>
      conversations.fold<int>(0, (sum, c) => sum + c.unreadCount);

  bool isPeerTyping(String chatId) => typingChatIds.contains(chatId);

  ChatConversation? conversationById(String id) {
    for (final conversation in conversations) {
      if (conversation.id == id) {
        return conversation;
      }
    }
    return null;
  }

  static const Object _unset = Object();

  MessagesState copyWith({
    List<ChatConversation>? conversations,
    MessagesFilter? activeFilter,
    bool? hasInitialized,
    List<SparkItem>? sparks,
    int? activeUsersNow,
    Set<String>? typingChatIds,
    Object? nextCursor = _unset,
    bool? isLoading,
    String? errorMessage,
    bool clearErrorMessage = false,
  }) {
    return MessagesState(
      conversations: conversations ?? this.conversations,
      activeFilter: activeFilter ?? this.activeFilter,
      hasInitialized: hasInitialized ?? this.hasInitialized,
      sparks: sparks ?? this.sparks,
      activeUsersNow: activeUsersNow ?? this.activeUsersNow,
      typingChatIds: typingChatIds ?? this.typingChatIds,
      nextCursor: identical(nextCursor, _unset)
          ? this.nextCursor
          : nextCursor as String?,
      isLoading: isLoading ?? this.isLoading,
      errorMessage:
          clearErrorMessage ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

/// Manages active 1-on-1 conversations, WebSocket events, reactions, and double-blind reveals.
class MessagesNotifier extends Notifier<MessagesState> {
  static const Duration _inboxFreshnessWindow = Duration(seconds: 45);
  static const Duration _sparksPulseFreshnessWindow = Duration(minutes: 2);
  static const Duration _chatDetailFreshnessWindow = Duration(seconds: 20);

  StreamSubscription<RealtimeEvent>? _realtimeSub;
  bool _hasAttemptedLoad = false;
  int _inboxLoadSeq = 0;
  MessagesFilter? _inFlightRefreshFilter;
  DateTime? _lastInboxFetchedAt;
  DateTime? _lastSparksPulseFetchedAt;
  final Map<String, DateTime> _lastChatFetchedAt = <String, DateTime>{};
  final Map<String, Future<String?>> _detailFutures =
      <String, Future<String?>>{};
  final Set<String> _loadingMoreChatIds = <String>{};
  final Set<String> _markingReadChatIds = <String>{};
  final Set<String> _needsServerReadAck = <String>{};
  final Set<String> _detailInFlightWithMarkRead = <String>{};
  final Set<String> _chatsWithLiveUpdates = <String>{};
  final Set<String> _inFlightReactionKeys = <String>{};
  final Set<String> _forwardingKeys = <String>{};
  final Set<String> _revealingChatIds = <String>{};
  final Set<String> _mutingChatIds = <String>{};
  final Set<String> _leavingChatIds = <String>{};
  final Set<String> _reportingKeys = <String>{};

  @override
  MessagesState build() {
    ref.listen<SessionStatus>(
      sessionProvider.select((s) => s.status),
      (prev, next) {
        if (next == SessionStatus.unauthenticated &&
            prev != null &&
            prev != SessionStatus.unauthenticated) {
          ref.invalidateSelf();
        }
      },
    );
    _realtimeSub?.cancel();
    _realtimeSub =
        ref.read(realtimeServiceProvider).events.listen(_handleRealtimeEvent);
    ref.onDispose(() => unawaited(_realtimeSub?.cancel()));

    return const MessagesState(
      conversations: <ChatConversation>[],
      activeFilter: MessagesFilter.all,
      hasInitialized: false,
    );
  }

  void _handleRealtimeEvent(RealtimeEvent event) {
    final payload = event.payload;
    switch (event.type) {
      case 'chat.message.created':
        final chatId =
            (payload['chat_id'] ?? payload['conversation_id'])?.toString();
        final msgJson = payload['message'] as Map<String, dynamic>?;
        if (chatId == null || msgJson == null) return;
        final message = ChatMessage.fromJson(msgJson);
        if (message.isSystemNotice) return;
        final activeChatId = ref.read(sessionProvider).activeChatId;
        final isViewingChat = activeChatId == chatId;

        var foundChat = false;
        var didAddMessage = false;
        final nextConversations = <ChatConversation>[];
        ChatConversation? movedToTop;
        for (final c in state.conversations) {
          if (c.id != chatId) {
            nextConversations.add(c);
            continue;
          }
          foundChat = true;
          if (c.messages.any((m) => m.id == message.id)) {
            nextConversations.add(c);
            continue;
          }
          didAddMessage = true;
          final incrementUnread = !message.isOutbound && !isViewingChat ? 1 : 0;
          movedToTop = c.copyWith(
            unreadCount: c.unreadCount + incrementUnread,
            timeAgo: 'Just now',
            isReadReceiptShown: message.isOutbound ? false : c.isReadReceiptShown,
            messages: <ChatMessage>[message, ...c.messages],
          );
        }
        if (movedToTop != null) {
          nextConversations.insert(0, movedToTop);
          _chatsWithLiveUpdates.add(chatId);
        }
        var nextTyping = state.typingChatIds;
        if (!message.isOutbound && nextTyping.contains(chatId)) {
          nextTyping = Set<String>.from(nextTyping)..remove(chatId);
        }
        state = state.copyWith(
          conversations: nextConversations,
          typingChatIds: nextTyping,
        );

        if (!foundChat) {
          _lastInboxFetchedAt = null;
          unawaited(loadInbox(refresh: true));
        } else if (didAddMessage && !message.isOutbound && isViewingChat) {
          unawaited(
            markConversationRead(
              chatId,
              force: true,
              lastReadMessageId: message.id,
            ),
          );
        } else if (didAddMessage && !message.isOutbound && !isViewingChat) {
          ref.read(sessionProvider.notifier).incrementUnreadConnect();
        }
      case 'chat.typing':
      case 'user.typing':
      case 'typing.start':
      case 'typing.stop':
        final chatId =
            (payload['chat_id'] ?? payload['conversation_id'])?.toString();
        final isTyping = event.type == 'typing.start'
            ? true
            : (event.type == 'typing.stop'
                ? false
                : (payload['is_typing'] as bool? ?? false));
        if (chatId == null || chatId.isEmpty) return;
        final nextTyping = Set<String>.from(state.typingChatIds);
        if (isTyping) {
          nextTyping.add(chatId);
        } else {
          nextTyping.remove(chatId);
        }
        var nextConversations = state.conversations;
        if (isTyping) {
          nextConversations = state.conversations.map((c) {
            if (c.id != chatId || c.isOnline) return c;
            return c.copyWith(isOnline: true, hasPresenceField: true);
          }).toList(growable: false);
        }
        state = state.copyWith(
          typingChatIds: nextTyping,
          conversations: nextConversations,
        );
      case 'chat.presence':
      case 'chat.presence.updated':
      case 'user.presence':
      case 'presence.updated':
      case 'presence':
        final chatId =
            (payload['chat_id'] ?? payload['conversation_id'])?.toString();
        final peerId =
            (payload['peer_id'] ?? payload['user_id'])?.toString();
        if ((chatId == null || chatId.isEmpty) &&
            (peerId == null || peerId.isEmpty)) {
          return;
        }
        final statusStr =
            (payload['presence_status'] ?? payload['status']) as String?;
        final isOnline = (payload['is_online'] as bool?) ??
            (payload['online'] as bool?) ??
            (payload['is_active'] as bool?) ??
            (payload['active_now'] as bool?) ??
            (statusStr != null &&
                (statusStr.toLowerCase() == 'online' ||
                    statusStr.toLowerCase() == 'active'));
        final rawPresenceLabel = (payload['presence_label'] ??
                payload['last_active_label'] ??
                payload['status_label'])
            as String?;
        final presenceLabel =
            rawPresenceLabel != null && rawPresenceLabel.trim().isNotEmpty
                ? rawPresenceLabel.trim()
                : null;
        final updated = state.conversations.map((c) {
          final matchesChat = chatId != null && chatId.isNotEmpty && c.id == chatId;
          final matchesPeer =
              peerId != null && peerId.isNotEmpty && c.peerId == peerId;
          if (!matchesChat && !matchesPeer) return c;
          return c.copyWith(
            isOnline: isOnline,
            hasPresenceField: true,
            presenceLabel: isOnline ? null : presenceLabel,
          );
        }).toList(growable: false);
        state = state.copyWith(conversations: updated);
      case 'chat.read':
      case 'chat.read.updated':
      case 'chat.seen':
      case 'chat.message.read':
      case 'message.read':
      case 'messages.read':
      case 'read_receipt':
      case 'read':
        final chatId = (payload['chat_id'] ??
                payload['conversation_id'] ??
                payload['thread_id'])
            ?.toString();
        if (chatId == null || chatId.isEmpty) return;

        final readerHandle =
            (payload['reader_handle'] ?? payload['handle'])
                ?.toString()
                .trim()
                .toLowerCase();
        final myHandle =
            ref.read(sessionProvider).user.handle.trim().toLowerCase();
        if (myHandle.isNotEmpty &&
            readerHandle != null &&
            readerHandle.isNotEmpty &&
            readerHandle == myHandle) {
          return;
        }

        final readerId = (payload['reader_id'] ??
                payload['user_id'] ??
                payload['actor_id'])
            ?.toString();
        final nextReadShown = (payload['is_read_receipt_shown'] ??
                payload['is_read_by_peer'] ??
                payload['read_receipt'] ??
                payload['seen'] ??
                payload['is_seen'])
            as bool? ??
            true;

        final updated = state.conversations.map((c) {
          if (c.id != chatId) return c;
          if (readerId != null &&
              readerId.isNotEmpty &&
              c.peerId != null &&
              c.peerId!.isNotEmpty &&
              readerId != c.peerId &&
              payload['is_peer'] != true) {
            return c;
          }
          return c.copyWith(isReadReceiptShown: nextReadShown);
        }).toList(growable: false);
        state = state.copyWith(conversations: updated);
      case 'chat.reaction.updated':
        final chatId = payload['chat_id']?.toString();
        final messageId = payload['message_id']?.toString();
        final rawReactions = payload['reactions'] as Map<String, dynamic>?;
        if (chatId == null || messageId == null || rawReactions == null) return;
        final parsed = <String, int>{};
        for (final entry in rawReactions.entries) {
          final count = (entry.value as num?)?.toInt() ?? 0;
          if (count > 0) parsed[entry.key] = count;
        }
        final updated = state.conversations.map((c) {
          if (c.id != chatId) return c;
          return c.copyWith(
            messages: c.messages
                .map((m) =>
                    m.id == messageId ? m.copyWith(reactions: parsed) : m)
                .toList(growable: false),
          );
        }).toList(growable: false);
        state = state.copyWith(conversations: updated);
      case 'chat.reveal.updated':
        final chatId = payload['chat_id']?.toString();
        if (chatId == null) return;
        final statusStr = payload['reveal_status'] as String?;
        final nextStatus = MutualRevealStatus.values.firstWhere(
          (s) => s.name == statusStr,
          orElse: () => MutualRevealStatus.anonymous,
        );
        final revealedJson =
            payload['revealed_identity'] as Map<String, dynamic>?;

        final updated = state.conversations.map((c) {
          if (c.id != chatId) return c;
          return c.copyWith(
            revealStatus: nextStatus,
            revealedIdentity: nextStatus == MutualRevealStatus.mutuallyRevealed &&
                    revealedJson != null
                ? RevealedIdentity.fromJson(revealedJson)
                : c.revealedIdentity,
          );
        }).toList(growable: false);
        state = state.copyWith(conversations: updated);
      case 'connect.match.created':
        final convJson = payload['conversation'] as Map<String, dynamic>?;
        if (convJson == null) return;
        upsertMatchConversation(ChatConversation.fromJson(convJson));
        ref.read(sessionProvider.notifier).incrementUnreadConnect();
    }
  }

  Future<void> ensureLoaded() async {
    if (_hasAttemptedLoad) return;
    _hasAttemptedLoad = true;
    _hydrateInboxFromCache(state.activeFilter);
    await loadInbox(refresh: true);
  }

  void _hydrateInboxFromCache(MessagesFilter filter) {
    final cache = ref.read(localCacheStoreProvider);
    final chatsEntry = cache.readJson<Map<String, dynamic>>(
      'chats_inbox_${filter.name}',
      parser: (data) => Map<String, dynamic>.from(data as Map),
    );
    final sparksEntry = cache.readJson<Map<String, dynamic>>(
      'connect_sparks_v1',
      parser: (data) => Map<String, dynamic>.from(data as Map),
    );
    if (chatsEntry == null && sparksEntry == null) return;

    final conversations = chatsEntry != null
        ? PaginatedResult<ChatConversation>.fromJson(
            chatsEntry.value,
            ChatConversation.fromJson,
          )
            .items
            // Strip transient online flags until live HTTP/WS presence arrives.
            .map(
              (c) => c.copyWith(
                isOnline: false,
                hasPresenceField: false,
                presenceLabel: null,
              ),
            )
            .toList(growable: false)
        : state.conversations;

    final sparks = sparksEntry != null
        ? (sparksEntry.value['sparks'] as List<dynamic>? ?? const <dynamic>[])
            .whereType<Map<String, dynamic>>()
            .map(SparkItem.fromJson)
            .toList(growable: false)
        : state.sparks;

    state = state.copyWith(
      conversations: conversations,
      nextCursor: chatsEntry != null
          ? PaginatedResult<ChatConversation>.fromJson(
              chatsEntry.value,
              ChatConversation.fromJson,
            ).nextCursor
          : state.nextCursor,
      sparks: sparks,
      hasInitialized: true,
      clearErrorMessage: true,
    );
  }

  /// Refreshes the inbox on app resume only when WebSocket is disconnected or
  /// the last inbox fetch is older than [maxAge].
  Future<void> refreshIfStale({
    Duration maxAge = _inboxFreshnessWindow,
  }) async {
    final socketConnected = ref.read(realtimeServiceProvider).isConnected;
    final lastFetched = _lastInboxFetchedAt;
    if (socketConnected &&
        lastFetched != null &&
        DateTime.now().difference(lastFetched) < maxAge) {
      return;
    }
    await loadInbox(refresh: true);
  }

  /// Fetches `GET /chats`, and refreshes `/connect/sparks` + `/connect/pulse`
  /// only when stale (> 2m) or [force] is true.
  Future<void> loadInbox({bool refresh = true, bool force = false}) async {
    final filter = state.activeFilter;
    if (refresh) {
      if (state.isLoading && _inFlightRefreshFilter == filter) return;
      _hasAttemptedLoad = true;
      if (state.conversations.isEmpty) {
        _hydrateInboxFromCache(filter);
      }
      _inFlightRefreshFilter = filter;
      state = state.copyWith(isLoading: true, clearErrorMessage: true);
    } else {
      if (!state.hasMore || state.isLoading) return;
      state = state.copyWith(isLoading: true, clearErrorMessage: true);
    }

    final seq = ++_inboxLoadSeq;
    final api = ref.read(apiClientProvider);
    final cache = ref.read(localCacheStoreProvider);
    try {
      final chatsFuture = api.getJson(
        '/chats',
        queryParameters: <String, dynamic>{
          'filter': filter.name,
          if (!refresh && state.nextCursor != null) 'cursor': state.nextCursor,
        },
      );

      if (refresh) {
        final shouldFetchSparksPulse = force ||
            _lastSparksPulseFetchedAt == null ||
            DateTime.now().difference(_lastSparksPulseFetchedAt!) >=
                _sparksPulseFreshnessWindow;

        final results =
            await Future.wait<Map<String, dynamic>>(<Future<Map<String, dynamic>>>[
          chatsFuture,
          if (shouldFetchSparksPulse) ...<Future<Map<String, dynamic>>>[
            api.getJson('/connect/sparks').catchError(
                  (_) => const <String, dynamic>{'sparks': <dynamic>[]},
                ),
            api.getJson('/connect/pulse').catchError(
                  (_) => const <String, dynamic>{'active_users_now': 0},
                ),
          ],
        ]);
        if (!ref.mounted || seq != _inboxLoadSeq) return;

        final now = DateTime.now();
        _lastInboxFetchedAt = now;
        unawaited(cache.writeJson('chats_inbox_${filter.name}', results[0]));
        if (shouldFetchSparksPulse) {
          _lastSparksPulseFetchedAt = now;
          unawaited(cache.writeJson('connect_sparks_v1', results[1]));
        }

        final chatsPage = PaginatedResult<ChatConversation>.fromJson(
          results[0],
          ChatConversation.fromJson,
        );
        final sparks = shouldFetchSparksPulse
            ? (results[1]['sparks'] as List<dynamic>? ?? const <dynamic>[])
                .whereType<Map<String, dynamic>>()
                .map(SparkItem.fromJson)
                .toList(growable: false)
            : state.sparks;
        final activeUsers = shouldFetchSparksPulse
            ? ((results[2]['active_users_now'] ??
                        results[2]['online_users_now'] ??
                        results[2]['active_count'] ??
                        results[2]['active_users']) as num?)
                    ?.toInt() ??
                0
            : state.activeUsersNow;

        final mergedConversations = _mergeInboxConversations(
          existing: state.conversations,
          incoming: chatsPage.items,
        );
        state = state.copyWith(
          conversations: mergedConversations,
          nextCursor: chatsPage.nextCursor,
          sparks: sparks,
          activeUsersNow: activeUsers,
          hasInitialized: true,
          isLoading: false,
          clearErrorMessage: true,
        );
      } else {
        final chatsJson = await chatsFuture;
        if (!ref.mounted || seq != _inboxLoadSeq) return;
        final chatsPage = PaginatedResult<ChatConversation>.fromJson(
          chatsJson,
          ChatConversation.fromJson,
        );
        state = state.copyWith(
          conversations: <ChatConversation>[
            ...state.conversations,
            ...chatsPage.items,
          ],
          nextCursor: chatsPage.nextCursor,
          hasInitialized: true,
          isLoading: false,
          clearErrorMessage: true,
        );
      }

      ref
          .read(sessionProvider.notifier)
          .setUnreadConnectCount(state.totalUnreadCount);
    } on ApiException catch (error) {
      if (!ref.mounted || seq != _inboxLoadSeq) return;
      state = state.copyWith(
        hasInitialized: true,
        isLoading: false,
        errorMessage: error.message,
      );
    } catch (_) {
      if (!ref.mounted || seq != _inboxLoadSeq) return;
      state = state.copyWith(
        hasInitialized: true,
        isLoading: false,
        errorMessage: 'Could not load messages. Pull down to retry.',
      );
    } finally {
      if (seq == _inboxLoadSeq) {
        _inFlightRefreshFilter = null;
      }
    }
  }

  List<ChatConversation> _mergeInboxConversations({
    required List<ChatConversation> existing,
    required List<ChatConversation> incoming,
  }) {
    if (existing.isEmpty) return incoming;
    final existingById = <String, ChatConversation>{
      for (final conv in existing) conv.id: conv,
    };
    return incoming.map((fresh) {
      final prev = existingById[fresh.id];
      if (prev == null) return fresh;
      final preserveRead = _markingReadChatIds.contains(fresh.id) ||
          _needsServerReadAck.contains(fresh.id);
      final mergedMessages = _mergePreviewIntoLoadedMessages(
        chatId: fresh.id,
        existing: prev.messages,
        preview: fresh.messages,
      );
      return fresh.copyWith(
        unreadCount: preserveRead ? 0 : fresh.unreadCount,
        messages: mergedMessages,
        nextMessagesCursor: prev.nextMessagesCursor ?? fresh.nextMessagesCursor,
      );
    }).toList(growable: false);
  }

  List<ChatMessage> _mergePreviewIntoLoadedMessages({
    required String chatId,
    required List<ChatMessage> existing,
    required List<ChatMessage> preview,
  }) {
    if (existing.isEmpty) return preview;
    if (preview.isEmpty) return existing;
    final hasRichHistory = existing.length > preview.length ||
        existing.any((m) => m.deliveryStatus == MessageDeliveryStatus.sending);
    if (!hasRichHistory) {
      final existingId = existing.first.id;
      final previewId = preview.first.id;
      if (existingId != previewId && _chatsWithLiveUpdates.contains(chatId)) {
        return existing;
      }
      return preview;
    }
    final seenIds = existing.map((m) => m.id).toSet();
    final extras = preview
        .where((m) => !m.isSystemNotice && !seenIds.contains(m.id))
        .toList(growable: false);
    if (extras.isEmpty) return existing;
    return <ChatMessage>[...extras, ...existing];
  }

  /// Clears unread count locally before navigation so the upcoming
  /// `GET /chats/{chatId}/messages?mark_read=true` acknowledges read in one call.
  void clearLocalUnread(String chatId) {
    final conv = state.conversationById(chatId);
    if (conv == null || conv.unreadCount <= 0) return;
    _needsServerReadAck.add(chatId);
    final updated = state.conversations.map((c) {
      if (c.id == chatId) return c.copyWith(unreadCount: 0);
      return c;
    }).toList(growable: false);
    state = state.copyWith(conversations: updated);
    ref
        .read(sessionProvider.notifier)
        .setUnreadConnectCount(state.totalUnreadCount);
  }

  /// Loads conversation messages (and metadata only when missing or forced),
  /// folding `mark_read=true` into the messages request to avoid extra calls.
  Future<String?> loadConversationDetail(
    String chatId, {
    bool markRead = false,
    bool forceMetadata = false,
  }) {
    final existing = state.conversationById(chatId);
    final shouldMarkRead = markRead &&
        (existing == null ||
            existing.unreadCount > 0 ||
            _needsServerReadAck.contains(chatId));
    final lastFetched = _lastChatFetchedAt[chatId];
    final socketConnected = ref.read(realtimeServiceProvider).isConnected;
    if (!forceMetadata &&
        socketConnected &&
        existing != null &&
        existing.messages.isNotEmpty &&
        lastFetched != null &&
        DateTime.now().difference(lastFetched) < _chatDetailFreshnessWindow) {
      if (shouldMarkRead) {
        unawaited(markConversationRead(chatId, force: true));
      }
      return Future<String?>.value(null);
    }

    final inFlight = _detailFutures[chatId];
    if (inFlight != null) {
      if (shouldMarkRead && !_detailInFlightWithMarkRead.contains(chatId)) {
        return inFlight.then((err) {
          if (err == null && _needsServerReadAck.contains(chatId)) {
            unawaited(markConversationRead(chatId, force: true));
          }
          return err;
        });
      }
      return inFlight;
    }

    final fetchMetadata = existing == null || forceMetadata;
    if (shouldMarkRead) {
      _detailInFlightWithMarkRead.add(chatId);
      ref.read(realtimeServiceProvider).notifyChatRead(chatId);
    }
    final future = _performLoadConversationDetail(
      chatId,
      markRead: shouldMarkRead,
      fetchMetadata: fetchMetadata,
    );
    _detailFutures[chatId] = future;
    future.whenComplete(() {
      if (identical(_detailFutures[chatId], future)) {
        _detailFutures.remove(chatId);
        _detailInFlightWithMarkRead.remove(chatId);
      }
    });
    return future;
  }

  Future<String?> _performLoadConversationDetail(
    String chatId, {
    required bool markRead,
    required bool fetchMetadata,
  }) async {
    final api = ref.read(apiClientProvider);
    final cache = ref.read(localCacheStoreProvider);

    final existingPreCheck = state.conversationById(chatId);
    final preFetchIds = existingPreCheck?.messages
            .map((m) => m.id)
            .toSet() ??
        const <String>{};
    final shouldHydrateFromCache = existingPreCheck == null ||
        (existingPreCheck.messages.length <= 1 &&
            _lastChatFetchedAt[chatId] == null &&
            !_chatsWithLiveUpdates.contains(chatId));
    if (shouldHydrateFromCache) {
      final cachedEntry = cache.readLruEntry<Map<String, dynamic>>(
        'chat_detail',
        chatId,
        parser: (data) => Map<String, dynamic>.from(data as Map),
      );
      if (cachedEntry != null) {
        final chatJson = cachedEntry.value['chat'] as Map<String, dynamic>?;
        final msgsJson =
            cachedEntry.value['messages'] as Map<String, dynamic>?;
        if (msgsJson != null && (chatJson != null || existingPreCheck != null)) {
          _applyConversationDetailPayloads(
            chatId: chatId,
            chatJson: chatJson,
            messagesJson: msgsJson,
            fromCache: true,
            preFetchIds: preFetchIds,
            markedRead: markRead,
          );
        }
      }
    }

    try {
      final msgsFuture = api.getJson(
        '/chats/$chatId/messages',
        queryParameters: <String, dynamic>{
          'limit': _messagesPageLimit,
          if (markRead) 'mark_read': true,
        },
      );

      Map<String, dynamic>? chatJson;
      Map<String, dynamic> messagesJson;
      if (fetchMetadata) {
        final results = await Future.wait<Map<String, dynamic>>(
          <Future<Map<String, dynamic>>>[
            api.getJson('/chats/$chatId'),
            msgsFuture,
          ],
        );
        chatJson = results[0];
        messagesJson = results[1];
      } else {
        messagesJson = await msgsFuture;
      }

      if (!ref.mounted) return null;
      _lastChatFetchedAt[chatId] = DateTime.now();
      if (markRead) {
        _needsServerReadAck.remove(chatId);
      }
      _chatsWithLiveUpdates.remove(chatId);

      final cachedChatPayload = chatJson ??
          cache
              .readLruEntry<Map<String, dynamic>>(
                'chat_detail',
                chatId,
                parser: (data) => Map<String, dynamic>.from(data as Map),
              )
              ?.value['chat'];
      unawaited(
        cache.writeLruEntry(
          'chat_detail',
          chatId,
          <String, dynamic>{
            'chat': ?cachedChatPayload,
            'messages': messagesJson,
          },
          maxEntries: 25,
        ),
      );

      _applyConversationDetailPayloads(
        chatId: chatId,
        chatJson: chatJson,
        messagesJson: messagesJson,
        fromCache: false,
        preFetchIds: preFetchIds,
        markedRead: markRead,
      );
      if (markRead) {
        ref
            .read(sessionProvider.notifier)
            .setUnreadConnectCount(state.totalUnreadCount);
      }
      return null;
    } on ApiException catch (error) {
      return error.message;
    } catch (_) {
      return 'Could not load conversation.';
    }
  }

  void _applyConversationDetailPayloads({
    required String chatId,
    required Map<String, dynamic>? chatJson,
    required Map<String, dynamic> messagesJson,
    required bool fromCache,
    required Set<String> preFetchIds,
    required bool markedRead,
  }) {
    final msgPage = PaginatedResult<ChatMessage>.fromJson(
      messagesJson,
      ChatMessage.fromJson,
    );
    final existingIdx = state.conversations.indexWhere((c) => c.id == chatId);
    final existing = existingIdx >= 0 ? state.conversations[existingIdx] : null;
    final detail = chatJson != null ? ChatConversation.fromJson(chatJson) : existing;
    if (detail == null) return;

    final serverMessages = _normalizeNewestFirst(
      msgPage.items.where((m) => !m.isSystemNotice).toList(growable: false),
      lastMessagePreview: detail.lastMessagePreview,
    );

    final preserveRead = markedRead ||
        _markingReadChatIds.contains(chatId) ||
        _needsServerReadAck.contains(chatId) ||
        existing?.unreadCount == 0;

    final mergedMessages = fromCache
        ? serverMessages
        : _mergeServerMessagesWithLiveState(
            existing: existing?.messages ?? const <ChatMessage>[],
            server: serverMessages,
            preFetchIds: preFetchIds,
          );

    final hydrated = detail.copyWith(
      peerId: detail.peerId ?? existing?.peerId,
      genderLabel:
          detail.hasGenderLabel ? detail.genderLabel : existing?.genderLabel,
      genderSymbol:
          detail.hasGenderLabel ? detail.genderSymbol : existing?.genderSymbol,
      isOnline: fromCache
          ? (existing?.isOnline ?? false)
          : (chatJson != null && detail.hasPresenceField
              ? detail.isOnline
              : (existing?.isOnline ?? false)),
      hasPresenceField: fromCache
          ? (existing?.hasPresenceField ?? false)
          : ((chatJson != null && detail.hasPresenceField) ||
              (existing?.hasPresenceField ?? false)),
      presenceLabel: fromCache
          ? existing?.presenceLabel
          : (chatJson != null && detail.hasPresenceField
              ? detail.presenceLabel
              : existing?.presenceLabel),
      messages: mergedMessages,
      nextMessagesCursor: msgPage.nextCursor,
      isReadReceiptShown: fromCache
          ? ((existing?.isReadReceiptShown ?? false) ||
              detail.isReadReceiptShown)
          : (chatJson != null
              ? detail.isReadReceiptShown
              : (existing?.isReadReceiptShown ?? false)),
      unreadCount: preserveRead ? 0 : detail.unreadCount,
    );

    final updatedList = List<ChatConversation>.from(state.conversations);
    if (existingIdx >= 0) {
      updatedList[existingIdx] = hydrated;
    } else {
      updatedList.insert(0, hydrated);
    }
    state = state.copyWith(conversations: updatedList, hasInitialized: true);
  }

  static const int _messagesPageLimit = 20;

  /// Ensures message lists are ordered newest-to-oldest (`index 0` = latest).
  List<ChatMessage> _normalizeNewestFirst(
    List<ChatMessage> items, {
    String? lastMessagePreview,
  }) {
    if (items.length < 2) return items;
    final withTimestamps = items.where((m) => m.createdAt != null).length;
    if (withTimestamps >= 2) {
      final sorted = List<ChatMessage>.from(items)
        ..sort((a, b) {
          final aTime = a.createdAt;
          final bTime = b.createdAt;
          if (aTime != null && bTime != null) {
            return bTime.compareTo(aTime);
          }
          if (aTime != null) return -1;
          if (bTime != null) return 1;
          return 0;
        });
      return sorted;
    }
    final preview = lastMessagePreview?.trim();
    if (preview != null && preview.isNotEmpty) {
      final firstMatches = items.first.text.trim() == preview;
      final lastMatches = items.last.text.trim() == preview;
      if (lastMatches && !firstMatches) {
        return items.reversed.toList(growable: false);
      }
    }
    return items;
  }

  List<ChatMessage> _mergeServerMessagesWithLiveState({
    required List<ChatMessage> existing,
    required List<ChatMessage> server,
    required Set<String> preFetchIds,
  }) {
    if (existing.isEmpty) return server;
    final serverIds = server.map((m) => m.id).toSet();

    // Preserve optimistic messages & live WS messages received during flight (newest first).
    final livePrefix = existing.where((m) {
      if (m.isSystemNotice || serverIds.contains(m.id)) return false;
      return m.deliveryStatus == MessageDeliveryStatus.sending ||
          !preFetchIds.contains(m.id);
    }).toList(growable: false);

    // Preserve older paginated messages already loaded after the last server message.
    final olderSuffix = <ChatMessage>[];
    if (server.isNotEmpty) {
      final lastServerIdx =
          existing.lastIndexWhere((m) => serverIds.contains(m.id));
      if (lastServerIdx >= 0 && lastServerIdx < existing.length - 1) {
        for (var i = lastServerIdx + 1; i < existing.length; i++) {
          final m = existing[i];
          if (!m.isSystemNotice &&
              m.deliveryStatus != MessageDeliveryStatus.sending &&
              !serverIds.contains(m.id)) {
            olderSuffix.add(m);
          }
        }
      }
    }

    if (livePrefix.isEmpty && olderSuffix.isEmpty) return server;
    return <ChatMessage>[...livePrefix, ...server, ...olderSuffix];
  }

  /// Loads older paginated messages via `GET /chats/{chatId}/messages?cursor=...&limit=20`.
  Future<void> loadMoreMessages(String chatId) async {
    final conv = state.conversationById(chatId);
    final cursor = conv?.nextMessagesCursor;
    if (conv == null || cursor == null || cursor.isEmpty) return;
    if (!_loadingMoreChatIds.add(chatId)) return;
    try {
      final json = await ref.read(apiClientProvider).getJson(
        '/chats/$chatId/messages',
        queryParameters: <String, dynamic>{
          'cursor': cursor,
          'limit': _messagesPageLimit,
        },
      );
      if (!ref.mounted) return;
      final page =
          PaginatedResult<ChatMessage>.fromJson(json, ChatMessage.fromJson);
      final normalizedOlder = _normalizeNewestFirst(
        page.items.where((m) => !m.isSystemNotice).toList(growable: false),
      );
      final updated = state.conversations.map((c) {
        if (c.id != chatId) return c;
        final existingIds = c.messages.map((m) => m.id).toSet();
        final dedupedOlder = normalizedOlder
            .where((m) => !existingIds.contains(m.id))
            .toList(growable: false);
        return c.copyWith(
          messages: <ChatMessage>[...c.messages, ...dedupedOlder],
          nextMessagesCursor: page.nextCursor,
        );
      }).toList(growable: false);
      state = state.copyWith(conversations: updated);
    } catch (_) {
    } finally {
      _loadingMoreChatIds.remove(chatId);
    }
  }

  void setFilter(MessagesFilter filter) {
    if (state.activeFilter == filter) return;
    _hasAttemptedLoad = true;
    state = state.copyWith(activeFilter: filter);
    unawaited(loadInbox(refresh: true));
  }

  /// Marks conversation read via `POST /chats/{chatId}/read` and WebSocket `chat.read`.
  Future<void> markConversationRead(
    String chatId, {
    bool force = false,
    String? lastReadMessageId,
  }) async {
    final conv = state.conversationById(chatId);
    if (conv == null ||
        (!force && conv.unreadCount <= 0 && !_needsServerReadAck.contains(chatId))) {
      return;
    }
    if (!_markingReadChatIds.add(chatId)) return;
    _needsServerReadAck.remove(chatId);
    final lastMsgId = lastReadMessageId ??
        (conv.messages.isNotEmpty ? conv.messages.first.id : null);

    if (conv.unreadCount > 0) {
      final updated = state.conversations.map((c) {
        if (c.id == chatId) return c.copyWith(unreadCount: 0);
        return c;
      }).toList(growable: false);
      state = state.copyWith(conversations: updated);
      ref
          .read(sessionProvider.notifier)
          .setUnreadConnectCount(state.totalUnreadCount);
    }

    ref
        .read(realtimeServiceProvider)
        .notifyChatRead(chatId, lastReadMessageId: lastMsgId);

    try {
      await ref.read(apiClientProvider).postJson(
        '/chats/$chatId/read',
        data: <String, dynamic>{
          'last_read_message_id': ?lastMsgId,
        },
      );
    } catch (_) {
    } finally {
      _markingReadChatIds.remove(chatId);
    }
  }

  /// Sends a text, reply, image, or voice message via `POST /chats/{chatId}/messages`.
  Future<String?> sendMessage(
    String chatId,
    String rawText, {
    String? replyToMessageId,
    String? fallbackReplyPreviewText,
    String? fallbackReplySenderLabel,
    String? mediaId,
    String? audioMediaId,
    String? fallbackAudioUrl,
    String? fallbackDurationLabel,
  }) async {
    final trimmed = rawText.trim();
    if (trimmed.isEmpty && mediaId == null && audioMediaId == null) {
      return null;
    }

    ref.read(realtimeServiceProvider).stopTyping(chatId);

    // Resolve local reply fallback from existing messages if not passed explicitly.
    String? resolvedReplyPreview = fallbackReplyPreviewText;
    String? resolvedReplySender = fallbackReplySenderLabel;
    if (replyToMessageId != null &&
        (resolvedReplyPreview == null || resolvedReplySender == null)) {
      final conv = state.conversationById(chatId);
      if (conv != null) {
        for (final msg in conv.messages) {
          if (msg.id == replyToMessageId) {
            resolvedReplyPreview ??= msg.text.trim().isNotEmpty
                ? msg.text
                : (msg.hasAudio
                    ? 'Voice note (${msg.audioDurationLabel ?? '0:05'})'
                    : (msg.mediaUrl != null ? 'Photo' : 'Message'));
            resolvedReplySender ??=
                msg.isOutbound ? 'yourself' : conv.handle;
            break;
          }
        }
      }
    }

    final tempId = 'local_${DateTime.now().microsecondsSinceEpoch}';
    final optimisticMessage = ChatMessage(
      id: tempId,
      senderLabel: 'You',
      isOutbound: true,
      text: trimmed.isEmpty
          ? (audioMediaId != null ? 'Voice note' : 'Photo')
          : trimmed,
      timestampLabel: 'Now',
      replyToMessageId: replyToMessageId,
      replyPreviewText: resolvedReplyPreview,
      replyToSenderLabel: resolvedReplySender,
      audioMediaId: audioMediaId,
      audioUrl: fallbackAudioUrl,
      audioDurationLabel: fallbackDurationLabel,
      deliveryStatus: MessageDeliveryStatus.sending,
    );

    final withOptimistic = <ChatConversation>[];
    ChatConversation? movedOptimistic;
    for (final conversation in state.conversations) {
      if (conversation.id != chatId) {
        withOptimistic.add(conversation);
        continue;
      }
      movedOptimistic = conversation.copyWith(
        unreadCount: 0,
        timeAgo: 'Just now',
        isReadReceiptShown: false,
        messages: <ChatMessage>[optimisticMessage, ...conversation.messages],
      );
    }
    if (movedOptimistic != null) {
      withOptimistic.insert(0, movedOptimistic);
      _chatsWithLiveUpdates.add(chatId);
    }
    state = state.copyWith(conversations: withOptimistic);

    try {
      final response = await ref.read(apiClientProvider).postJson(
        '/chats/$chatId/messages',
        data: <String, dynamic>{
          'text': trimmed,
          'reply_to_message_id': replyToMessageId,
          'media_id': mediaId,
          'audio_media_id': audioMediaId,
        },
      );
      if (!ref.mounted) return null;

      final msgJson = response['message'] as Map<String, dynamic>?;
      var created = ChatMessage.fromJson(msgJson ?? response).copyWith(
        deliveryStatus: MessageDeliveryStatus.sent,
      );
      final needsReplyId =
          (created.replyToMessageId == null ||
                  created.replyToMessageId!.isEmpty) &&
              replyToMessageId != null;
      final needsReplyPreview =
          (created.replyPreviewText == null ||
                  created.replyPreviewText!.isEmpty) &&
              resolvedReplyPreview != null &&
              resolvedReplyPreview.isNotEmpty;
      final needsReplySender =
          (created.replyToSenderLabel == null ||
                  created.replyToSenderLabel!.isEmpty) &&
              resolvedReplySender != null &&
              resolvedReplySender.isNotEmpty;
      final needsAudioUrl =
          (created.audioUrl == null || created.audioUrl!.isEmpty) &&
              fallbackAudioUrl != null &&
              fallbackAudioUrl.isNotEmpty;
      final needsAudioMediaId =
          (created.audioMediaId == null || created.audioMediaId!.isEmpty) &&
              audioMediaId != null &&
              audioMediaId.isNotEmpty;
      final needsDuration =
          (created.audioDurationLabel == null ||
                  created.audioDurationLabel!.isEmpty) &&
              fallbackDurationLabel != null &&
              fallbackDurationLabel.isNotEmpty;
      if (needsReplyId ||
          needsReplyPreview ||
          needsReplySender ||
          needsAudioUrl ||
          needsAudioMediaId ||
          needsDuration) {
        created = created.copyWith(
          replyToMessageId: needsReplyId ? replyToMessageId : null,
          replyPreviewText: needsReplyPreview ? resolvedReplyPreview : null,
          replyToSenderLabel: needsReplySender ? resolvedReplySender : null,
          audioUrl: needsAudioUrl ? fallbackAudioUrl : null,
          audioMediaId: needsAudioMediaId ? audioMediaId : null,
          audioDurationLabel: needsDuration ? fallbackDurationLabel : null,
        );
      }
      final updated = state.conversations.map((conversation) {
        if (conversation.id != chatId) return conversation;
        final withoutTemp = conversation.messages
            .where((m) => m.id != tempId)
            .toList(growable: false);
        if (withoutTemp.any((m) => m.id == created.id)) {
          return conversation.copyWith(messages: withoutTemp);
        }
        return conversation.copyWith(
          unreadCount: 0,
          timeAgo: 'Just now',
          isReadReceiptShown: false,
          messages: <ChatMessage>[created, ...withoutTemp],
        );
      }).toList(growable: false);

      state = state.copyWith(conversations: updated);
      return null;
    } on ApiException catch (error) {
      _removeOptimisticMessage(chatId, tempId);
      return error.message;
    } catch (_) {
      _removeOptimisticMessage(chatId, tempId);
      return 'Message failed to send. Try again.';
    }
  }

  void _removeOptimisticMessage(String chatId, String tempId) {
    if (!ref.mounted) return;
    final rolledBack = state.conversations.map((conversation) {
      if (conversation.id != chatId) return conversation;
      return conversation.copyWith(
        messages: conversation.messages
            .where((m) => m.id != tempId)
            .toList(growable: false),
      );
    }).toList(growable: false);
    state = state.copyWith(conversations: rolledBack);
  }

  /// Optimistic emoji reaction toggle via `PUT`/`DELETE /chats/{chatId}/messages/{messageId}/reaction`.
  Future<String?> toggleReaction({
    required String chatId,
    required String messageId,
    required String emoji,
  }) async {
    final reactionKey = '$chatId:$messageId';
    if (!_inFlightReactionKeys.add(reactionKey)) return null;

    final prevConversations = state.conversations;
    var removing = false;

    final updated = prevConversations.map((c) {
      if (c.id != chatId) return c;
      return c.copyWith(
        messages: c.messages.map((m) {
          if (m.id != messageId) return m;
          removing = m.myReaction == emoji;
          final nextMap = Map<String, int>.from(m.reactions);
          if (m.myReaction != null && m.myReaction!.isNotEmpty) {
            final prevCount = nextMap[m.myReaction!] ?? 1;
            if (prevCount <= 1) {
              nextMap.remove(m.myReaction!);
            } else {
              nextMap[m.myReaction!] = prevCount - 1;
            }
          }
          if (!removing) {
            nextMap[emoji] = (nextMap[emoji] ?? 0) + 1;
          }
          return m.copyWith(
            reactions: nextMap,
            myReaction: removing ? null : emoji,
            clearMyReaction: removing,
          );
        }).toList(growable: false),
      );
    }).toList(growable: false);

    state = state.copyWith(conversations: updated);

    try {
      final api = ref.read(apiClientProvider);
      if (removing) {
        await api.deleteJson('/chats/$chatId/messages/$messageId/reaction');
      } else {
        await api.putJson(
          '/chats/$chatId/messages/$messageId/reaction',
          data: <String, dynamic>{'emoji': emoji},
        );
      }
      return null;
    } on ApiException catch (error) {
      if (ref.mounted) {
        state = state.copyWith(conversations: prevConversations);
      }
      return error.message;
    } catch (_) {
      if (ref.mounted) {
        state = state.copyWith(conversations: prevConversations);
      }
      return 'Could not update reaction.';
    } finally {
      _inFlightReactionKeys.remove(reactionKey);
    }
  }

  /// Forwards a message via `POST /chats/{chatId}/messages/{messageId}/forward`.
  Future<String?> forwardMessage({
    required String chatId,
    required String messageId,
    required String targetChatId,
  }) async {
    final forwardKey = '$chatId:$messageId:$targetChatId';
    if (!_forwardingKeys.add(forwardKey)) return null;

    try {
      final response = await ref.read(apiClientProvider).postJson(
        '/chats/$chatId/messages/$messageId/forward',
        data: <String, dynamic>{'target_chat_id': targetChatId},
      );
      if (!ref.mounted) return null;
      final forwarded = ChatMessage.fromJson(response);
      final updated = state.conversations.map((c) {
        if (c.id != targetChatId) return c;
        return c.copyWith(
          timeAgo: 'Just now',
          messages: <ChatMessage>[forwarded, ...c.messages],
        );
      }).toList(growable: false);
      state = state.copyWith(conversations: updated);
      return null;
    } on ApiException catch (error) {
      return error.message;
    } catch (_) {
      return 'Could not forward message.';
    } finally {
      _forwardingKeys.remove(forwardKey);
    }
  }

  /// Requests/accepts double-blind reveal via `POST /chats/{chatId}/reveal`.
  Future<String?> requestMutualReveal(String chatId) async {
    if (!_revealingChatIds.add(chatId)) return null;
    try {
      final response = await ref.read(apiClientProvider).postJson(
        '/chats/$chatId/reveal',
        data: const <String, dynamic>{'accept': true},
      );
      if (!ref.mounted) return null;
      final statusStr = response['reveal_status'] as String?;
      final nextStatus = MutualRevealStatus.values.firstWhere(
        (s) => s.name == statusStr,
        orElse: () => MutualRevealStatus.selfRequested,
      );
      final revealedJson =
          response['revealed_identity'] as Map<String, dynamic>?;

      final updated = state.conversations.map((c) {
        if (c.id != chatId) return c;
        return c.copyWith(
          revealStatus: nextStatus,
          revealedIdentity: nextStatus == MutualRevealStatus.mutuallyRevealed &&
                  revealedJson != null
              ? RevealedIdentity.fromJson(revealedJson)
              : c.revealedIdentity,
        );
      }).toList(growable: false);
      state = state.copyWith(conversations: updated);
      return null;
    } on ApiException catch (error) {
      return error.message;
    } catch (_) {
      return 'Could not update reveal request.';
    } finally {
      _revealingChatIds.remove(chatId);
    }
  }

  /// Declines an incoming mutual reveal request via `POST /chats/{chatId}/reveal`.
  Future<String?> declineMutualReveal(String chatId) async {
    if (!_revealingChatIds.add(chatId)) return null;
    final prev = state.conversations;
    final optimistic = prev.map((c) {
      if (c.id != chatId) return c;
      return c.copyWith(
        revealStatus: MutualRevealStatus.anonymous,
        clearRevealedIdentity: true,
      );
    }).toList(growable: false);
    state = state.copyWith(conversations: optimistic);

    try {
      await ref.read(apiClientProvider).postJson(
        '/chats/$chatId/reveal',
        data: const <String, dynamic>{'accept': false},
      );
      return null;
    } on ApiException catch (error) {
      if (ref.mounted) {
        state = state.copyWith(conversations: prev);
      }
      return error.message;
    } catch (_) {
      if (ref.mounted) {
        state = state.copyWith(conversations: prev);
      }
      return 'Could not decline reveal request.';
    } finally {
      _revealingChatIds.remove(chatId);
    }
  }

  /// Optimistic mute toggle via `PATCH /chats/{chatId}/mute`.
  Future<String?> toggleMute(String chatId) async {
    if (!_mutingChatIds.add(chatId)) return null;
    final prev = state.conversations;
    bool? targetMuted;
    final updated = prev.map((c) {
      if (c.id != chatId) return c;
      targetMuted = !c.isMuted;
      return c.copyWith(isMuted: targetMuted);
    }).toList(growable: false);

    if (targetMuted == null) {
      _mutingChatIds.remove(chatId);
      return null;
    }
    state = state.copyWith(conversations: updated);

    try {
      await ref.read(apiClientProvider).patchJson(
        '/chats/$chatId/mute',
        data: <String, dynamic>{'is_muted': targetMuted},
      );
      return null;
    } on ApiException catch (error) {
      if (ref.mounted) {
        state = state.copyWith(conversations: prev);
      }
      return error.message;
    } catch (_) {
      if (ref.mounted) {
        state = state.copyWith(conversations: prev);
      }
      return 'Could not update mute preference.';
    } finally {
      _mutingChatIds.remove(chatId);
    }
  }

  /// Leaves & deletes conversation via `DELETE /chats/{chatId}`.
  Future<String?> leaveConversation(String chatId) async {
    if (!_leavingChatIds.add(chatId)) return null;
    final prev = state.conversations;
    final updated =
        prev.where((c) => c.id != chatId).toList(growable: false);
    _lastChatFetchedAt.remove(chatId);
    _needsServerReadAck.remove(chatId);
    _chatsWithLiveUpdates.remove(chatId);
    state = state.copyWith(conversations: updated);
    ref
        .read(sessionProvider.notifier)
        .setUnreadConnectCount(state.totalUnreadCount);

    try {
      await ref.read(apiClientProvider).deleteJson('/chats/$chatId');
      return null;
    } on ApiException catch (error) {
      if (ref.mounted) {
        state = state.copyWith(conversations: prev);
      }
      return error.message;
    } catch (_) {
      if (ref.mounted) {
        state = state.copyWith(conversations: prev);
      }
      return 'Could not leave conversation.';
    } finally {
      _leavingChatIds.remove(chatId);
    }
  }

  /// Reports peer or specific message via `POST /chats/{chatId}/report`.
  Future<String?> reportChatOrMessage(
    String chatId, {
    String? messageId,
    String reason = 'inappropriate',
  }) async {
    final reportKey = '$chatId:${messageId ?? ''}';
    if (!_reportingKeys.add(reportKey)) return null;
    try {
      await ref.read(apiClientProvider).postJson(
        '/chats/$chatId/report',
        data: <String, dynamic>{
          'message_id': messageId,
          'reason': reason,
        },
      );
      return null;
    } on ApiException catch (error) {
      return error.message;
    } catch (_) {
      return 'Could not submit report.';
    } finally {
      _reportingKeys.remove(reportKey);
    }
  }

  /// Upserts a newly created mutual-match conversation returned by `/connect` or WebSocket.
  void upsertMatchConversation(ChatConversation conversation) {
    final exists = state.conversations.any((c) => c.id == conversation.id);
    if (exists) return;
    state = state.copyWith(
      conversations: <ChatConversation>[conversation, ...state.conversations],
    );
  }
}

final messagesProvider =
    NotifierProvider<MessagesNotifier, MessagesState>(MessagesNotifier.new);
