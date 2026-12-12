import 'package:material_ui/material_ui.dart';

/// Filter options for the active conversations inbox.
enum MessagesFilter {
  all,
  mutualReveals,
  expiring,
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

/// Spark preview item returned by `GET /connect/sparks`.
@immutable
class SparkItem {
  const SparkItem({
    required this.profileId,
    required this.handle,
    required this.initials,
    required this.emoji,
    required this.ringColors,
    this.conversationId,
  });

  final String profileId;
  final String handle;
  final String initials;
  final String emoji;
  final List<Color> ringColors;
  final String? conversationId;

  factory SparkItem.fromJson(Map<String, dynamic> json) {
    final rawColors =
        json['ring_colors'] as List<dynamic>? ?? const <dynamic>[];
    final parsedColors = rawColors
        .map((c) => _parseHexColor(c.toString()))
        .whereType<Color>()
        .toList(growable: false);
    final rawHandle = json['handle'] as String? ?? '';
    return SparkItem(
      profileId: json['profile_id']?.toString() ?? '',
      handle: rawHandle.startsWith('@') ? rawHandle : '@$rawHandle',
      initials: json['initials'] as String? ?? '?',
      emoji: json['emoji'] as String? ?? '✨',
      ringColors: parsedColors.length >= 2
          ? parsedColors
          : const <Color>[Color(0xFF2563EB), Color(0xFF60A5FA)],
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

/// Immutable message entity inside an anonymous 1-on-1 conversation.
@immutable
class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.senderLabel,
    required this.isOutbound,
    required this.text,
    required this.timestampLabel,
    this.isSystemNotice = false,
    this.replyToMessageId,
    this.replyPreviewText,
    this.mediaUrl,
    this.audioUrl,
    this.audioDurationLabel,
    this.reactions = const <String, int>{},
    this.myReaction,
  });

  final String id;
  final String senderLabel;
  final bool isOutbound;
  final String text;
  final String timestampLabel;
  final bool isSystemNotice;
  final String? replyToMessageId;
  final String? replyPreviewText;
  final String? mediaUrl;
  final String? audioUrl;
  final String? audioDurationLabel;
  final Map<String, int> reactions;
  final String? myReaction;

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

    return ChatMessage(
      id: json['id']?.toString() ?? '',
      senderLabel: json['sender_label'] as String? ?? '',
      isOutbound: json['is_outbound'] as bool? ?? false,
      text: json['text'] as String? ?? '',
      timestampLabel: json['timestamp_label'] as String? ?? 'Now',
      isSystemNotice: json['is_system_notice'] as bool? ?? false,
      replyToMessageId: json['reply_to_message_id']?.toString(),
      replyPreviewText: json['reply_preview_text'] as String?,
      mediaUrl: json['media_url'] as String?,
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
    bool? isSystemNotice,
    String? replyToMessageId,
    String? replyPreviewText,
    String? mediaUrl,
    String? audioUrl,
    String? audioDurationLabel,
    Map<String, int>? reactions,
    String? myReaction,
    bool clearMyReaction = false,
  }) {
    return ChatMessage(
      id: id ?? this.id,
      senderLabel: senderLabel ?? this.senderLabel,
      isOutbound: isOutbound ?? this.isOutbound,
      text: text ?? this.text,
      timestampLabel: timestampLabel ?? this.timestampLabel,
      isSystemNotice: isSystemNotice ?? this.isSystemNotice,
      replyToMessageId: replyToMessageId ?? this.replyToMessageId,
      replyPreviewText: replyPreviewText ?? this.replyPreviewText,
      mediaUrl: mediaUrl ?? this.mediaUrl,
      audioUrl: audioUrl ?? this.audioUrl,
      audioDurationLabel: audioDurationLabel ?? this.audioDurationLabel,
      reactions: reactions ?? this.reactions,
      myReaction: clearMyReaction ? null : (myReaction ?? this.myReaction),
    );
  }
}

/// Immutable 1-on-1 conversation model with strict double-blind PII gating.
@immutable
class ChatConversation {
  const ChatConversation({
    required this.id,
    required this.handle,
    required this.initials,
    this.emoji,
    this.imageUrl,
    required this.isVerified,
    required this.isEncrypted,
    required this.isExpiring,
    required this.timeAgo,
    required this.countdownLabel,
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
  final String handle;
  final String initials;
  final String? emoji;
  final String? imageUrl;
  final bool isVerified;
  final bool isEncrypted;
  final bool isExpiring;
  final String timeAgo;
  final String countdownLabel;
  final int unreadCount;
  final bool isReadReceiptShown;
  final bool isMuted;
  final MutualRevealStatus revealStatus;

  /// Populated ONLY by the server when `revealStatus == MutualRevealStatus.mutuallyRevealed`.
  final RevealedIdentity? revealedIdentity;
  final List<ChatMessage> messages;
  final String? nextMessagesCursor;
  final String? lastMessagePreview;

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
    if (messages.isNotEmpty) return messages.last;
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

    final lastMsgJson = json['last_message'] as Map<String, dynamic>?;
    final parsedMessages = rawMessages
        .whereType<Map<String, dynamic>>()
        .map(ChatMessage.fromJson)
        .toList(growable: false);

    return ChatConversation(
      id: json['id']?.toString() ?? '',
      handle: formattedHandle,
      initials: json['initials'] as String? ?? '?',
      emoji: json['emoji'] as String?,
      imageUrl: json['image_url'] as String?,
      isVerified: json['is_verified'] as bool? ?? true,
      isEncrypted: json['is_encrypted'] as bool? ?? true,
      isExpiring: json['is_expiring'] as bool? ?? false,
      timeAgo: json['time_ago'] as String? ?? 'Just now',
      countdownLabel: json['countdown_label'] as String? ?? '',
      unreadCount: (json['unread_count'] as num?)?.toInt() ?? 0,
      isReadReceiptShown: json['is_read_receipt_shown'] as bool? ?? false,
      isMuted: json['is_muted'] as bool? ?? false,
      revealStatus: revealStatus,
      revealedIdentity: revealStatus == MutualRevealStatus.mutuallyRevealed &&
              revealedJson != null
          ? RevealedIdentity.fromJson(revealedJson)
          : null,
      messages: parsedMessages.isNotEmpty
          ? parsedMessages
          : (lastMsgJson != null
              ? <ChatMessage>[ChatMessage.fromJson(lastMsgJson)]
              : const <ChatMessage>[]),
      nextMessagesCursor: json['next_messages_cursor'] as String?,
      lastMessagePreview: json['last_message_preview'] as String?,
    );
  }

  static const Object _unset = Object();

  ChatConversation copyWith({
    String? id,
    String? handle,
    String? initials,
    String? emoji,
    String? imageUrl,
    bool? isVerified,
    bool? isEncrypted,
    bool? isExpiring,
    String? timeAgo,
    String? countdownLabel,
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
      handle: handle ?? this.handle,
      initials: initials ?? this.initials,
      emoji: emoji ?? this.emoji,
      imageUrl: imageUrl ?? this.imageUrl,
      isVerified: isVerified ?? this.isVerified,
      isEncrypted: isEncrypted ?? this.isEncrypted,
      isExpiring: isExpiring ?? this.isExpiring,
      timeAgo: timeAgo ?? this.timeAgo,
      countdownLabel: countdownLabel ?? this.countdownLabel,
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
