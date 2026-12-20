import 'package:material_ui/material_ui.dart';

/// Filter options for the active conversations inbox.
enum MessagesFilter {
  all,
  mutualReveals,
}

/// Double-blind mutual identity reveal state for a 1-on-1 conversation.
enum MutualRevealStatus {
  anonymous,
  peerRequested,
  selfRequested,
  mutuallyRevealed,
}

/// Verified campus identity revealed ONLY when `revealStatus == mutuallyRevealed`.
@immutable
class RevealedIdentity {
  const RevealedIdentity({
    required this.realName,
    required this.branch,
  });

  final String realName;
  final String branch;

  factory RevealedIdentity.fromJson(Map<String, dynamic> json) {
    return RevealedIdentity(
      realName: json['real_name'] as String? ?? '',
      branch: json['branch'] as String? ?? '',
    );
  }
}

String _resolveGenderSymbol(String? explicitSymbol, String? genderLabel) {
  final trimmedSymbol = explicitSymbol?.trim() ?? '';
  if (trimmedSymbol.isNotEmpty) return trimmedSymbol;
  final lower = (genderLabel ?? '').trim().toLowerCase();
  if (lower == 'female' || lower == 'woman' || lower == 'f') return '♀';
  if (lower == 'male' || lower == 'man' || lower == 'm') return '♂';
  if (lower.isNotEmpty) return '⚧';
  return '';
}

String? _readGenderLabel(Map<String, dynamic> json) {
  final peer = json['peer'] as Map<String, dynamic>? ??
      json['user'] as Map<String, dynamic>? ??
      json['other_user'] as Map<String, dynamic>? ??
      json['participant'] as Map<String, dynamic>?;
  final raw = (json['gender_label'] ??
          json['gender'] ??
          json['peer_gender_label'] ??
          json['peer_gender'] ??
          peer?['gender_label'] ??
          peer?['gender'])
      as String?;
  final trimmed = raw?.trim() ?? '';
  if (trimmed.isEmpty ||
      trimmed.toLowerCase() == 'not shared by google' ||
      trimmed.toLowerCase() == 'anonymous') {
    return null;
  }
  return trimmed;
}

({bool hasField, bool isOnline, String? presenceLabel}) _readPresence(
  Map<String, dynamic> json,
) {
  final peer = json['peer'] as Map<String, dynamic>? ??
      json['user'] as Map<String, dynamic>? ??
      json['other_user'] as Map<String, dynamic>? ??
      json['participant'] as Map<String, dynamic>?;
  final presenceMap = json['presence'] is Map<String, dynamic>
      ? json['presence'] as Map<String, dynamic>
      : (peer?['presence'] is Map<String, dynamic>
          ? peer!['presence'] as Map<String, dynamic>
          : null);

  bool? boolVal;
  var hasField = false;
  for (final source in <Map<String, dynamic>?>[json, presenceMap, peer]) {
    if (source == null) continue;
    for (final key in const <String>[
      'is_online',
      'online',
      'is_active',
      'active_now',
      'peer_is_online',
    ]) {
      if (source.containsKey(key) && source[key] is bool) {
        hasField = true;
        boolVal = source[key] as bool;
        break;
      }
    }
    if (boolVal != null) break;
    final statusRaw = (source['presence_status'] ??
            (source['presence'] is String ? source['presence'] : null) ??
            source['status'])
        as String?;
    if (statusRaw != null && statusRaw.trim().isNotEmpty) {
      hasField = true;
      final normalized = statusRaw.trim().toLowerCase();
      boolVal = normalized == 'online' || normalized == 'active';
      break;
    }
  }

  final rawLabel = (json['presence_label'] ??
          json['last_active_label'] ??
          json['activity_label'] ??
          presenceMap?['label'] ??
          peer?['presence_label'] ??
          peer?['last_active_label'])
      as String?;
  final trimmedLabel = rawLabel?.trim() ?? '';

  return (
    hasField: hasField,
    isOnline: boolVal ?? false,
    presenceLabel: trimmedLabel.isEmpty ? null : trimmedLabel,
  );
}

/// Spark preview item returned by `GET /connect/sparks`.
@immutable
class SparkItem {
  const SparkItem({
    required this.profileId,
    required this.handle,
    required this.initials,
    required this.emoji,
    required this.ringColors,
    this.genderLabel,
    this.genderSymbol = '',
    this.isOnline = false,
    this.conversationId,
  });

  final String profileId;
  final String handle;
  final String initials;
  final String emoji;
  final List<Color> ringColors;
  final String? genderLabel;
  final String genderSymbol;
  final bool isOnline;
  final String? conversationId;

  bool get hasGenderLabel => genderLabel != null && genderLabel!.isNotEmpty;

  factory SparkItem.fromJson(Map<String, dynamic> json) {
    final rawColors =
        json['ring_colors'] as List<dynamic>? ?? const <dynamic>[];
    final parsedColors = rawColors
        .map((c) => _parseHexColor(c.toString()))
        .whereType<Color>()
        .toList(growable: false);
    final rawHandle = json['handle'] as String? ?? '';
    final genderLabel = _readGenderLabel(json);
    final genderSymbol = _resolveGenderSymbol(
      json['gender_symbol'] as String?,
      genderLabel,
    );
    final presence = _readPresence(json);
    return SparkItem(
      profileId: json['profile_id']?.toString() ?? '',
      handle: rawHandle.startsWith('@') ? rawHandle : '@$rawHandle',
      initials: json['initials'] as String? ?? '?',
      emoji: json['emoji'] as String? ?? '✨',
      ringColors: parsedColors.length >= 2
          ? parsedColors
          : const <Color>[Color(0xFF2563EB), Color(0xFF60A5FA)],
      genderLabel: genderLabel,
      genderSymbol: genderSymbol,
      isOnline: presence.isOnline,
      conversationId: json['conversation_id']?.toString(),
    );
  }

  static Color? _parseHexColor(String raw) {
    final hex = raw.trim().replaceFirst('#', '');
    if (hex.length == 6) {
      final val = int.tryParse('FF$hex', radix: 16);
      return val != null ? Color(val) : null;
    }
    if (hex.length == 8) {
      final val = int.tryParse(hex, radix: 16);
      return val != null ? Color(val) : null;
    }
    return null;
  }
}

/// Outbound message delivery lifecycle used to render Instagram-style sending indicators.
enum MessageDeliveryStatus {
  sending,
  sent,
  failed,
}

/// Immutable message entity inside an anonymous 1-on-1 conversation.
@immutable
class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.senderLabel,
    required this.isOutbound,
    required this.text,
    required this.timestampLabel,
    this.createdAt,
    this.isSystemNotice = false,
    this.replyToMessageId,
    this.replyPreviewText,
    this.replyToSenderLabel,
    this.mediaUrl,
    this.audioMediaId,
    this.audioUrl,
    this.audioDurationLabel,
    this.reactions = const <String, int>{},
    this.myReaction,
    this.deliveryStatus = MessageDeliveryStatus.sent,
  });

  final String id;
  final String senderLabel;
  final bool isOutbound;
  final String text;
  final String timestampLabel;
  final DateTime? createdAt;
  final bool isSystemNotice;
  final String? replyToMessageId;
  final String? replyPreviewText;
  final String? replyToSenderLabel;
  final String? mediaUrl;
  final String? audioMediaId;
  final String? audioUrl;
  final String? audioDurationLabel;
  final Map<String, int> reactions;
  final String? myReaction;
  final MessageDeliveryStatus deliveryStatus;

  bool get isSending => deliveryStatus == MessageDeliveryStatus.sending;
  bool get isFailed => deliveryStatus == MessageDeliveryStatus.failed;

  bool get hasAudio =>
      (audioUrl != null && audioUrl!.trim().isNotEmpty) ||
      (audioMediaId != null && audioMediaId!.trim().isNotEmpty);

  String? get primaryReactionEmoji {
    if (myReaction != null && myReaction!.isNotEmpty) return myReaction;
    if (reactions.isEmpty) return null;
    return reactions.keys.first;
  }

  factory ChatMessage.fromJson(Map<String, dynamic> json) {
    final rawReactions = json['reactions'] as Map<String, dynamic>?;
    final parsedReactions = <String, int>{};
    if (rawReactions != null) {
      for (final entry in rawReactions.entries) {
        final count = (entry.value as num?)?.toInt() ?? 0;
        if (count > 0) parsedReactions[entry.key] = count;
      }
    }

    final replyToObj = json['reply_to'] as Map<String, dynamic>?;
    final rawReplySender = (json['reply_to_sender_label'] ??
            json['reply_sender_label'] ??
            replyToObj?['sender_label'])
        as String?;
    final rawReplyPreview = (json['reply_preview_text'] ??
            replyToObj?['text'])
        as String?;

    final rawType =
        (json['type'] ?? json['message_type'] ?? json['kind'])
            ?.toString()
            .trim()
            .toLowerCase();
    final rawSenderLabel = json['sender_label'] as String? ?? '';
    final isSystemNotice = (json['is_system_notice'] as bool? ?? false) ||
        rawType == 'system' ||
        rawType == 'system_notice' ||
        rawType == 'reveal' ||
        rawType == 'reveal_request' ||
        rawType == 'reveal_accepted' ||
        rawType == 'mutual_reveal' ||
        rawSenderLabel.trim().toLowerCase() == 'system';

    final rawCreatedAt =
        (json['created_at'] ?? json['sent_at'] ?? json['timestamp'])
            ?.toString();
    final createdAt =
        rawCreatedAt != null && rawCreatedAt.trim().isNotEmpty
            ? DateTime.tryParse(rawCreatedAt.trim())
            : null;

    return ChatMessage(
      id: json['id']?.toString() ?? '',
      senderLabel: rawSenderLabel,
      isOutbound: json['is_outbound'] as bool? ?? false,
      text: json['text'] as String? ?? '',
      timestampLabel: json['timestamp_label'] as String? ?? 'Now',
      createdAt: createdAt,
      isSystemNotice: isSystemNotice,
      replyToMessageId:
          (json['reply_to_message_id'] ?? replyToObj?['id'])?.toString(),
      replyPreviewText: rawReplyPreview,
      replyToSenderLabel:
          rawReplySender != null && rawReplySender.trim().isNotEmpty
              ? rawReplySender.trim()
              : null,
      mediaUrl: json['media_url'] as String?,
      audioMediaId: (json['audio_media_id'] ?? json['media_id']) as String?,
      audioUrl: json['audio_url'] as String?,
      audioDurationLabel: json['audio_duration_label'] as String?,
      reactions: parsedReactions,
      myReaction: json['my_reaction'] as String?,
    );
  }

  ChatMessage copyWith({
    String? id,
    String? senderLabel,
    bool? isOutbound,
    String? text,
    String? timestampLabel,
    DateTime? createdAt,
    bool? isSystemNotice,
    String? replyToMessageId,
    String? replyPreviewText,
    String? replyToSenderLabel,
    String? mediaUrl,
    String? audioMediaId,
    String? audioUrl,
    String? audioDurationLabel,
    Map<String, int>? reactions,
    String? myReaction,
    bool clearMyReaction = false,
    MessageDeliveryStatus? deliveryStatus,
  }) {
    return ChatMessage(
      id: id ?? this.id,
      senderLabel: senderLabel ?? this.senderLabel,
      isOutbound: isOutbound ?? this.isOutbound,
      text: text ?? this.text,
      timestampLabel: timestampLabel ?? this.timestampLabel,
      createdAt: createdAt ?? this.createdAt,
      isSystemNotice: isSystemNotice ?? this.isSystemNotice,
      replyToMessageId: replyToMessageId ?? this.replyToMessageId,
      replyPreviewText: replyPreviewText ?? this.replyPreviewText,
      replyToSenderLabel: replyToSenderLabel ?? this.replyToSenderLabel,
      mediaUrl: mediaUrl ?? this.mediaUrl,
      audioMediaId: audioMediaId ?? this.audioMediaId,
      audioUrl: audioUrl ?? this.audioUrl,
      audioDurationLabel: audioDurationLabel ?? this.audioDurationLabel,
      reactions: reactions ?? this.reactions,
      myReaction: clearMyReaction ? null : (myReaction ?? this.myReaction),
      deliveryStatus: deliveryStatus ?? this.deliveryStatus,
    );
  }
}

/// Immutable 1-on-1 conversation model with strict double-blind PII gating.
@immutable
class ChatConversation {
  const ChatConversation({
    required this.id,
    this.peerId,
    required this.handle,
    required this.initials,
    this.emoji,
    this.imageUrl,
    this.genderLabel,
    this.genderSymbol = '',
    this.isOnline = false,
    this.hasPresenceField = false,
    this.presenceLabel,
    required this.isVerified,
    required this.isEncrypted,
    required this.timeAgo,
    required this.unreadCount,
    required this.isReadReceiptShown,
    required this.isMuted,
    required this.revealStatus,
    this.revealedIdentity,
    required this.messages,
    this.nextMessagesCursor,
    this.lastMessagePreview,
  });

  final String id;
  final String? peerId;
  final String handle;
  final String initials;
  final String? emoji;
  final String? imageUrl;
  final String? genderLabel;
  final String genderSymbol;

  /// True ONLY when the backend explicitly reports the peer is currently active/online.
  final bool isOnline;
  final bool hasPresenceField;
  final String? presenceLabel;
  final bool isVerified;
  final bool isEncrypted;
  final String timeAgo;
  final int unreadCount;
  final bool isReadReceiptShown;
  final bool isMuted;
  final MutualRevealStatus revealStatus;

  /// Populated ONLY by the server when `revealStatus == MutualRevealStatus.mutuallyRevealed`.
  final RevealedIdentity? revealedIdentity;
  final List<ChatMessage> messages;
  final String? nextMessagesCursor;
  final String? lastMessagePreview;

  bool get hasGenderLabel =>
      genderLabel != null && genderLabel!.trim().isNotEmpty;

  String get formattedGender =>
      hasGenderLabel ? '$genderSymbol ${genderLabel!.trim()}'.trim() : '';

  /// Only exposes real campus identity once BOTH users have mutually revealed.
  String? get visibleRealIdentity {
    if (revealStatus != MutualRevealStatus.mutuallyRevealed) {
      return null;
    }
    final identity = revealedIdentity;
    if (identity == null) return null;
    final name = identity.realName.trim();
    final branch = identity.branch.trim();
    if (name.isEmpty) return null;
    if (branch.isEmpty) return name;
    return '$name ($branch)';
  }

  ChatMessage? get lastMessage {
    for (var i = 0; i < messages.length; i++) {
      if (!messages[i].isSystemNotice) return messages[i];
    }
    if (lastMessagePreview != null && lastMessagePreview!.isNotEmpty) {
      return ChatMessage(
        id: '${id}_preview',
        senderLabel: handle,
        isOutbound: false,
        text: lastMessagePreview!,
        timestampLabel: timeAgo,
      );
    }
    return null;
  }

  factory ChatConversation.fromJson(Map<String, dynamic> json) {
    final rawStatus = json['reveal_status'] as String?;
    final revealStatus = MutualRevealStatus.values.firstWhere(
      (s) => s.name == rawStatus,
      orElse: () => MutualRevealStatus.anonymous,
    );
    final revealedJson = json['revealed_identity'] as Map<String, dynamic>?;
    final rawMessages =
        json['messages'] as List<dynamic>? ?? const <dynamic>[];
    final rawHandle = json['handle'] as String? ?? '';
    final formattedHandle = rawHandle.isEmpty
        ? '@anonymous'
        : (rawHandle.startsWith('@') ? rawHandle : '@$rawHandle');

    final peer = json['peer'] as Map<String, dynamic>? ??
        json['user'] as Map<String, dynamic>? ??
        json['other_user'] as Map<String, dynamic>? ??
        json['participant'] as Map<String, dynamic>?;
    final peerId =
        (json['peer_id'] ?? json['user_id'] ?? peer?['id'])?.toString();
    final genderLabel = _readGenderLabel(json);
    final genderSymbol = _resolveGenderSymbol(
      (json['gender_symbol'] ?? peer?['gender_symbol']) as String?,
      genderLabel,
    );
    final presence = _readPresence(json);

    final lastMsgJson = json['last_message'] as Map<String, dynamic>?;
    final lastMsgParsed =
        lastMsgJson != null ? ChatMessage.fromJson(lastMsgJson) : null;
    final parsedMessages = rawMessages
        .whereType<Map<String, dynamic>>()
        .map(ChatMessage.fromJson)
        .where((m) => !m.isSystemNotice)
        .toList(growable: false);

    return ChatConversation(
      id: json['id']?.toString() ?? '',
      peerId: (peerId == null || peerId.isEmpty) ? null : peerId,
      handle: formattedHandle,
      initials: json['initials'] as String? ?? '?',
      emoji: json['emoji'] as String?,
      imageUrl: json['image_url'] as String?,
      genderLabel: genderLabel,
      genderSymbol: genderSymbol,
      isOnline: presence.isOnline,
      hasPresenceField: presence.hasField,
      presenceLabel: presence.presenceLabel,
      isVerified: json['is_verified'] as bool? ?? true,
      isEncrypted: json['is_encrypted'] as bool? ?? true,
      timeAgo: json['time_ago'] as String? ?? 'Just now',
      unreadCount: (json['unread_count'] as num?)?.toInt() ?? 0,
      isReadReceiptShown: (json['is_read_receipt_shown'] ??
              json['is_read_by_peer'] ??
              json['read_receipt'] ??
              json['seen'] ??
              json['is_seen'])
          as bool? ??
          false,
      isMuted: json['is_muted'] as bool? ?? false,
      revealStatus: revealStatus,
      revealedIdentity: revealStatus == MutualRevealStatus.mutuallyRevealed &&
              revealedJson != null
          ? RevealedIdentity.fromJson(revealedJson)
          : null,
      messages: parsedMessages.isNotEmpty
          ? parsedMessages
          : (lastMsgParsed != null && !lastMsgParsed.isSystemNotice
              ? <ChatMessage>[lastMsgParsed]
              : const <ChatMessage>[]),
      nextMessagesCursor: json['next_messages_cursor'] as String?,
      lastMessagePreview: json['last_message_preview'] as String?,
    );
  }

  static const Object _unset = Object();

  ChatConversation copyWith({
    String? id,
    Object? peerId = _unset,
    String? handle,
    String? initials,
    String? emoji,
    String? imageUrl,
    Object? genderLabel = _unset,
    String? genderSymbol,
    bool? isOnline,
    bool? hasPresenceField,
    Object? presenceLabel = _unset,
    bool? isVerified,
    bool? isEncrypted,
    String? timeAgo,
    int? unreadCount,
    bool? isReadReceiptShown,
    bool? isMuted,
    MutualRevealStatus? revealStatus,
    RevealedIdentity? revealedIdentity,
    bool clearRevealedIdentity = false,
    List<ChatMessage>? messages,
    Object? nextMessagesCursor = _unset,
    String? lastMessagePreview,
  }) {
    return ChatConversation(
      id: id ?? this.id,
      peerId: identical(peerId, _unset) ? this.peerId : peerId as String?,
      handle: handle ?? this.handle,
      initials: initials ?? this.initials,
      emoji: emoji ?? this.emoji,
      imageUrl: imageUrl ?? this.imageUrl,
      genderLabel: identical(genderLabel, _unset)
          ? this.genderLabel
          : genderLabel as String?,
      genderSymbol: genderSymbol ?? this.genderSymbol,
      isOnline: isOnline ?? this.isOnline,
      hasPresenceField: hasPresenceField ?? this.hasPresenceField,
      presenceLabel: identical(presenceLabel, _unset)
          ? this.presenceLabel
          : presenceLabel as String?,
      isVerified: isVerified ?? this.isVerified,
      isEncrypted: isEncrypted ?? this.isEncrypted,
      timeAgo: timeAgo ?? this.timeAgo,
      unreadCount: unreadCount ?? this.unreadCount,
      isReadReceiptShown: isReadReceiptShown ?? this.isReadReceiptShown,
      isMuted: isMuted ?? this.isMuted,
      revealStatus: revealStatus ?? this.revealStatus,
      revealedIdentity: clearRevealedIdentity
          ? null
          : (revealedIdentity ?? this.revealedIdentity),
      messages: messages ?? this.messages,
      nextMessagesCursor: identical(nextMessagesCursor, _unset)
          ? this.nextMessagesCursor
          : nextMessagesCursor as String?,
      lastMessagePreview: lastMessagePreview ?? this.lastMessagePreview,
    );
  }
}
