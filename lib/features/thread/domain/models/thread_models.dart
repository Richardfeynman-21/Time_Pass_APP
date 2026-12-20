import 'package:material_ui/material_ui.dart';

import '../../../feed/domain/models/feed_models.dart';

/// Vote state for a campus thread post.
enum ThreadVoteDirection { none, up, down }

/// Sort order for responses in a thread detail view.
enum CommentSortOrder {
  best('Best'),
  topRated('Top Rated'),
  newest('Newest');

  const CommentSortOrder(this.label);

  final String label;

  String get apiValue => switch (this) {
        CommentSortOrder.best => 'best',
        CommentSortOrder.topRated => 'top_rated',
        CommentSortOrder.newest => 'newest',
      };
}

/// Immutable comment node supporting nested replies.
@immutable
class ThreadComment {
  const ThreadComment({
    required this.id,
    required this.authorHandle,
    this.isOp = false,
    this.genderLabel,
    this.authorMeta,
    this.authorAvatarEmoji,
    this.authorAvatarUrl,
    this.badgeLabel,
    required this.body,
    required this.score,
    this.isUpvoted = false,
    required this.timeAgo,
    this.ageMinutes = 0,
    this.replies = const <ThreadComment>[],
  });

  final String id;
  final String authorHandle;
  final bool isOp;
  final String? genderLabel;
  final String? authorMeta;
  final String? authorAvatarEmoji;
  final String? authorAvatarUrl;
  final String? badgeLabel;
  final String body;
  final int score;
  final bool isUpvoted;
  final String timeAgo;
  final int ageMinutes;
  final List<ThreadComment> replies;

  factory ThreadComment.fromJson(Map<String, dynamic> json) {
    final rawReplies = json['replies'] as List<dynamic>? ?? const <dynamic>[];
    final rawHandle = json['author_handle'] as String? ?? '';
    final formattedHandle = rawHandle.isEmpty
        ? '@anonymous'
        : (rawHandle.startsWith('@') ? rawHandle : '@$rawHandle');
    final rawAvatarEmoji = (json['author_avatar_emoji'] ??
            json['avatar_emoji'] ??
            json['author_emoji'])
        ?.toString()
        .trim();
    final rawAvatarUrl = (json['author_avatar_url'] ??
            json['avatar_url'] ??
            json['author_image_url'])
        ?.toString()
        .trim();
    return ThreadComment(
      id: json['id']?.toString() ?? '',
      authorHandle: formattedHandle,
      isOp: json['is_op'] as bool? ?? false,
      genderLabel: (json['gender_label'] ?? json['gender']) as String?,
      authorMeta: json['author_meta'] as String?,
      authorAvatarEmoji:
          (rawAvatarEmoji != null && rawAvatarEmoji.isNotEmpty)
              ? rawAvatarEmoji
              : null,
      authorAvatarUrl:
          (rawAvatarUrl != null && rawAvatarUrl.isNotEmpty)
              ? rawAvatarUrl
              : null,
      badgeLabel: json['badge_label'] as String?,
      body: json['body'] as String? ?? '',
      score: (json['score'] as num?)?.toInt() ?? 0,
      isUpvoted: json['is_upvoted'] as bool? ?? false,
      timeAgo: json['time_ago'] as String? ?? 'Just now',
      ageMinutes: (json['age_minutes'] as num?)?.toInt() ?? 0,
      replies: rawReplies
          .whereType<Map<String, dynamic>>()
          .map(ThreadComment.fromJson)
          .toList(growable: false),
    );
  }

  ThreadComment copyWith({
    String? id,
    String? authorHandle,
    bool? isOp,
    String? genderLabel,
    String? authorMeta,
    String? authorAvatarEmoji,
    String? authorAvatarUrl,
    String? badgeLabel,
    String? body,
    int? score,
    bool? isUpvoted,
    String? timeAgo,
    int? ageMinutes,
    List<ThreadComment>? replies,
  }) {
    return ThreadComment(
      id: id ?? this.id,
      authorHandle: authorHandle ?? this.authorHandle,
      isOp: isOp ?? this.isOp,
      genderLabel: genderLabel ?? this.genderLabel,
      authorMeta: authorMeta ?? this.authorMeta,
      authorAvatarEmoji: authorAvatarEmoji ?? this.authorAvatarEmoji,
      authorAvatarUrl: authorAvatarUrl ?? this.authorAvatarUrl,
      badgeLabel: badgeLabel ?? this.badgeLabel,
      body: body ?? this.body,
      score: score ?? this.score,
      isUpvoted: isUpvoted ?? this.isUpvoted,
      timeAgo: timeAgo ?? this.timeAgo,
      ageMinutes: ageMinutes ?? this.ageMinutes,
      replies: replies ?? this.replies,
    );
  }
}

/// Immutable thread post and response stream model.
@immutable
class ThreadDetail {
  const ThreadDetail({
    required this.id,
    this.kind = FeedPostKind.standard,
    required this.authorHandle,
    required this.authorMeta,
    this.genderLabel,
    this.authorBadge,
    this.authorAvatarEmoji,
    this.authorAvatarUrl,
    this.zoneLabel,
    required this.title,
    required this.body,
    this.imageUrl,
    this.imageUrls = const <String>[],
    this.imageCaption,
    this.tags = const <String>[],
    required this.score,
    this.userVote = ThreadVoteDirection.none,
    required this.totalResponses,
    this.isBookmarked = false,
    this.isMuted = false,
    this.isHidden = false,
    this.isReported = false,
    this.poll,
    this.audioMediaId,
    this.audioUrl,
    this.voiceMask,
    this.audioDurationLabel,
    this.waveformBars = const <double>[],
    this.clues = const <String>[],
    this.guessesRemaining = 0,
    this.targetConfessionId,
    this.comments = const <ThreadComment>[],
  });

  final String id;
  final FeedPostKind kind;
  final String authorHandle;
  final String authorMeta;
  final String? genderLabel;
  final String? authorBadge;
  final String? authorAvatarEmoji;
  final String? authorAvatarUrl;
  final String? zoneLabel;
  final String title;
  final String body;
  final String? imageUrl;
  final List<String> imageUrls;
  final String? imageCaption;
  final List<String> tags;
  final int score;
  final ThreadVoteDirection userVote;
  final int totalResponses;
  final bool isBookmarked;
  final bool isMuted;
  final bool isHidden;
  final bool isReported;
  final PollSummary? poll;
  final String? audioMediaId;
  final String? audioUrl;
  final String? voiceMask;
  final String? audioDurationLabel;
  final List<double> waveformBars;
  final List<String> clues;
  final int guessesRemaining;
  final String? targetConfessionId;
  final List<ThreadComment> comments;

  bool get hasAudio =>
      kind == FeedPostKind.whisperAudio ||
      (audioUrl != null && audioUrl!.trim().isNotEmpty) ||
      (audioMediaId != null && audioMediaId!.trim().isNotEmpty) ||
      waveformBars.isNotEmpty ||
      (audioDurationLabel != null && audioDurationLabel!.trim().isNotEmpty);

  static FeedPostKind _parseKind(String? raw) {
    return switch (raw) {
      'guessWho' || 'guess_who' => FeedPostKind.guessWho,
      'whisperAudio' || 'whisper_audio' => FeedPostKind.whisperAudio,
      _ => FeedPostKind.standard,
    };
  }

  factory ThreadDetail.fromJson(Map<String, dynamic> json) {
    final rawImages = (json['image_urls'] as List<dynamic>? ?? const <dynamic>[])
        .map((e) => e.toString())
        .where((e) => e.isNotEmpty)
        .toList(growable: false);
    final singleImage = json['image_url'] as String? ??
        (rawImages.isNotEmpty ? rawImages.first : null);
    final rawTags = (json['tags'] as List<dynamic>? ?? const <dynamic>[])
        .map((e) => e.toString())
        .toList(growable: false);
    final rawComments =
        json['comments'] as List<dynamic>? ?? const <dynamic>[];
    final rawBars =
        (json['waveform_bars'] as List<dynamic>? ?? const <dynamic>[])
            .whereType<num>()
            .map((e) => e.toDouble())
            .toList(growable: false);
    final rawClues = (json['clues'] as List<dynamic>? ?? const <dynamic>[])
        .map((e) => e.toString())
        .toList(growable: false);
    final rawHandle = json['author_handle'] as String? ?? '';
    final formattedHandle = rawHandle.isEmpty
        ? '@anonymous'
        : (rawHandle.startsWith('@') ? rawHandle : '@$rawHandle');
    final pollJson = json['poll'] as Map<String, dynamic>?;

    final rawAvatarEmoji = (json['author_avatar_emoji'] ??
            json['avatar_emoji'] ??
            json['author_emoji'])
        ?.toString()
        .trim();
    final rawAvatarUrl = (json['author_avatar_url'] ??
            json['avatar_url'] ??
            json['author_image_url'])
        ?.toString()
        .trim();

    return ThreadDetail(
      id: json['id']?.toString() ?? '',
      kind: _parseKind(json['kind'] as String?),
      authorHandle: formattedHandle,
      authorMeta: json['author_meta'] as String? ??
          (json['time_ago'] as String? ?? ''),
      genderLabel: (json['gender_label'] ?? json['gender']) as String?,
      authorBadge: json['author_badge'] as String?,
      authorAvatarEmoji:
          (rawAvatarEmoji != null && rawAvatarEmoji.isNotEmpty)
              ? rawAvatarEmoji
              : null,
      authorAvatarUrl:
          (rawAvatarUrl != null && rawAvatarUrl.isNotEmpty)
              ? rawAvatarUrl
              : null,
      zoneLabel: json['zone_label'] as String?,
      title: json['title'] as String? ?? '',
      body: json['body'] as String? ?? '',
      imageUrl: singleImage,
      imageUrls: rawImages.isNotEmpty
          ? rawImages
          : (singleImage != null && singleImage.isNotEmpty
              ? <String>[singleImage]
              : const <String>[]),
      imageCaption: json['image_caption'] as String?,
      tags: rawTags,
      score: (json['score'] as num?)?.toInt() ?? 0,
      userVote: switch (json['user_vote'] as String?) {
        'up' => ThreadVoteDirection.up,
        'down' => ThreadVoteDirection.down,
        _ => ThreadVoteDirection.none,
      },
      totalResponses: (json['total_responses'] as num?)?.toInt() ??
          (json['comment_count'] as num?)?.toInt() ??
          0,
      isBookmarked: json['is_bookmarked'] as bool? ?? false,
      isMuted: json['is_muted'] as bool? ?? false,
      isHidden: json['is_hidden'] as bool? ?? false,
      isReported: json['is_reported'] as bool? ?? false,
      poll: pollJson != null ? PollSummary.fromJson(pollJson) : null,
      audioMediaId: json['audio_media_id'] as String?,
      audioUrl: json['audio_url'] as String?,
      voiceMask: json['voice_mask'] as String?,
      audioDurationLabel: json['audio_duration_label'] as String?,
      waveformBars: rawBars,
      clues: rawClues,
      guessesRemaining: (json['guesses_remaining'] as num?)?.toInt() ??
          (json['guess_count'] as num?)?.toInt() ??
          0,
      targetConfessionId: json['target_confession_id']?.toString(),
      comments: rawComments
          .whereType<Map<String, dynamic>>()
          .map(ThreadComment.fromJson)
          .toList(growable: false),
    );
  }

  ThreadDetail copyWith({
    String? id,
    FeedPostKind? kind,
    String? authorHandle,
    String? authorMeta,
    String? genderLabel,
    String? authorBadge,
    String? authorAvatarEmoji,
    String? authorAvatarUrl,
    String? zoneLabel,
    String? title,
    String? body,
    String? imageUrl,
    List<String>? imageUrls,
    String? imageCaption,
    List<String>? tags,
    int? score,
    ThreadVoteDirection? userVote,
    int? totalResponses,
    bool? isBookmarked,
    bool? isMuted,
    bool? isHidden,
    bool? isReported,
    PollSummary? poll,
    String? audioMediaId,
    String? audioUrl,
    String? voiceMask,
    String? audioDurationLabel,
    List<double>? waveformBars,
    List<String>? clues,
    int? guessesRemaining,
    String? targetConfessionId,
    List<ThreadComment>? comments,
  }) {
    return ThreadDetail(
      id: id ?? this.id,
      kind: kind ?? this.kind,
      authorHandle: authorHandle ?? this.authorHandle,
      authorMeta: authorMeta ?? this.authorMeta,
      genderLabel: genderLabel ?? this.genderLabel,
      authorBadge: authorBadge ?? this.authorBadge,
      authorAvatarEmoji: authorAvatarEmoji ?? this.authorAvatarEmoji,
      authorAvatarUrl: authorAvatarUrl ?? this.authorAvatarUrl,
      zoneLabel: zoneLabel ?? this.zoneLabel,
      title: title ?? this.title,
      body: body ?? this.body,
      imageUrl: imageUrl ?? this.imageUrl,
      imageUrls: imageUrls ?? this.imageUrls,
      imageCaption: imageCaption ?? this.imageCaption,
      tags: tags ?? this.tags,
      score: score ?? this.score,
      userVote: userVote ?? this.userVote,
      totalResponses: totalResponses ?? this.totalResponses,
      isBookmarked: isBookmarked ?? this.isBookmarked,
      isMuted: isMuted ?? this.isMuted,
      isHidden: isHidden ?? this.isHidden,
      isReported: isReported ?? this.isReported,
      poll: poll ?? this.poll,
      audioMediaId: audioMediaId ?? this.audioMediaId,
      audioUrl: audioUrl ?? this.audioUrl,
      voiceMask: voiceMask ?? this.voiceMask,
      audioDurationLabel: audioDurationLabel ?? this.audioDurationLabel,
      waveformBars: waveformBars ?? this.waveformBars,
      clues: clues ?? this.clues,
      guessesRemaining: guessesRemaining ?? this.guessesRemaining,
      targetConfessionId: targetConfessionId ?? this.targetConfessionId,
      comments: comments ?? this.comments,
    );
  }
}

/// Directory state holding threads keyed by id and active reply/sort controls.
@immutable
class ThreadDirectoryState {
  const ThreadDirectoryState({
    required this.threadsById,
    this.sortOrder = CommentSortOrder.best,
    this.replyingToHandle,
    this.replyingToCommentId,
    this.currentUserHandle = '',
    this.loadingThreadIds = const <String>{},
    this.errorsByThreadId = const <String, String>{},
  });

  final Map<String, ThreadDetail> threadsById;
  final CommentSortOrder sortOrder;
  final String? replyingToHandle;
  final String? replyingToCommentId;
  final String currentUserHandle;
  final Set<String> loadingThreadIds;
  final Map<String, String> errorsByThreadId;

  ThreadDetail? threadForId(String id) => threadsById[id];

  bool isLoading(String id) => loadingThreadIds.contains(id);

  String? errorFor(String id) => errorsByThreadId[id];

  /// Returns a sorted copy of top-level comments for [id] based on [sortOrder].
  List<ThreadComment> sortedCommentsFor(String id) {
    final thread = threadsById[id];
    if (thread == null) return const <ThreadComment>[];
    final comments = List<ThreadComment>.from(thread.comments);
    switch (sortOrder) {
      case CommentSortOrder.best:
        comments.sort((a, b) {
          final aWeight = a.score + (a.replies.length * 4);
          final bWeight = b.score + (b.replies.length * 4);
          final byWeight = bWeight.compareTo(aWeight);
          if (byWeight != 0) return byWeight;
          return a.ageMinutes.compareTo(b.ageMinutes);
        });
      case CommentSortOrder.topRated:
        comments.sort((a, b) {
          final byScore = b.score.compareTo(a.score);
          if (byScore != 0) return byScore;
          return a.ageMinutes.compareTo(b.ageMinutes);
        });
      case CommentSortOrder.newest:
        comments.sort((a, b) => a.ageMinutes.compareTo(b.ageMinutes));
    }
    return comments;
  }

  ThreadDirectoryState copyWith({
    Map<String, ThreadDetail>? threadsById,
    CommentSortOrder? sortOrder,
    String? replyingToHandle,
    bool clearReplyingToHandle = false,
    String? replyingToCommentId,
    bool clearReplyingToCommentId = false,
    String? currentUserHandle,
    Set<String>? loadingThreadIds,
    Map<String, String>? errorsByThreadId,
  }) {
    return ThreadDirectoryState(
      threadsById: threadsById ?? this.threadsById,
      sortOrder: sortOrder ?? this.sortOrder,
      replyingToHandle: clearReplyingToHandle
          ? null
          : (replyingToHandle ?? this.replyingToHandle),
      replyingToCommentId: clearReplyingToCommentId
          ? null
          : (replyingToCommentId ?? this.replyingToCommentId),
      currentUserHandle: currentUserHandle ?? this.currentUserHandle,
      loadingThreadIds: loadingThreadIds ?? this.loadingThreadIds,
      errorsByThreadId: errorsByThreadId ?? this.errorsByThreadId,
    );
  }
}
