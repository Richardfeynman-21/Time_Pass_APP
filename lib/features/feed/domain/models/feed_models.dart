import 'package:material_ui/material_ui.dart';

/// Filter tabs displayed on the campus feed stream.
enum FeedFilter {
  all('All'),
  confessions('Confessions'),
  polls('Polls'),
  whisper('Whisper');

  const FeedFilter(this.label);

  final String label;
}

/// Visual card layout variants supported in the campus feed stream.
enum FeedPostKind {
  standard,
  guessWho,
  whisperAudio,
}

/// User vote state for a feed post.
enum VoteDirection {
  none,
  up,
  down,
}

/// Resolves display title + body so posts where the composer or backend
/// duplicated the lead line (or truncated it into `title`) render once cleanly.
({String title, String body}) resolvePostDisplayContent(
  String rawTitle,
  String rawBody,
) {
  final title = rawTitle.trim();
  final body = rawBody.trim();
  if (title.isEmpty || body.isEmpty) {
    return (title: title, body: body);
  }
  if (title == body) {
    return (title: title, body: '');
  }
  if (title.endsWith('…')) {
    final prefix = title.substring(0, title.length - 1).trimRight();
    if (prefix.isNotEmpty && body.startsWith(prefix)) {
      return (title: '', body: body);
    }
  }
  final newlineIdx = body.indexOf('\n');
  if (newlineIdx > 0) {
    final firstLine = body.substring(0, newlineIdx).trim();
    if (firstLine == title) {
      final remainder = body.substring(newlineIdx + 1).trimLeft();
      return (title: title, body: remainder);
    }
  }
  return (title: title, body: body);
}

/// Single option inside a structured [PollSummary].
@immutable
class PollOption {
  const PollOption({
    required this.id,
    required this.text,
    required this.votes,
  });

  final String id;
  final String text;
  final int votes;

  factory PollOption.fromJson(Map<String, dynamic> json) {
    return PollOption(
      id: json['id'] as String? ?? '',
      text: json['text'] as String? ?? '',
      votes: (json['votes'] as num?)?.toInt() ?? 0,
    );
  }

  PollOption copyWith({String? id, String? text, int? votes}) {
    return PollOption(
      id: id ?? this.id,
      text: text ?? this.text,
      votes: votes ?? this.votes,
    );
  }
}

/// Structured poll attached to a [FeedPost] or thread.
@immutable
class PollSummary {
  const PollSummary({
    required this.id,
    this.question,
    required this.options,
    this.allowMultiple = false,
    this.userVotedOptionId,
    this.userVotedOptionIds = const <String>[],
  });

  final String id;
  final String? question;
  final List<PollOption> options;
  final bool allowMultiple;
  final String? userVotedOptionId;
  final List<String> userVotedOptionIds;

  static const Object _unset = Object();

  int get totalVotes => options.fold<int>(0, (sum, o) => sum + o.votes);

  /// Normalized list of selected option IDs across single- and multi-select API fields.
  List<String> get selectedOptionIds {
    if (userVotedOptionIds.isNotEmpty) return userVotedOptionIds;
    if (userVotedOptionId != null && userVotedOptionId!.isNotEmpty) {
      return <String>[userVotedOptionId!];
    }
    return const <String>[];
  }

  bool get hasVoted => selectedOptionIds.isNotEmpty;

  bool isOptionSelected(String optionId) =>
      selectedOptionIds.contains(optionId);

  /// Computes the optimistic next [PollSummary] and resulting `option_ids`
  /// when the user taps [optionId].
  ///
  /// - When [allowMultiple] is `true`, toggles [optionId] in/out of the selection.
  /// - When [allowMultiple] is `false`, selects [optionId] or clears the vote
  ///   when tapping the already-selected option.
  ({PollSummary nextPoll, List<String> nextOptionIds}) toggleOption(
    String optionId,
  ) {
    final prevIds = selectedOptionIds.toSet();
    final nextIds = Set<String>.from(prevIds);

    if (allowMultiple) {
      if (!nextIds.add(optionId)) {
        nextIds.remove(optionId);
      }
    } else {
      if (prevIds.contains(optionId)) {
        nextIds.clear();
      } else {
        nextIds
          ..clear()
          ..add(optionId);
      }
    }

    final nextList = options
        .map((o) => o.id)
        .where(nextIds.contains)
        .toList(growable: false);
    final nextOptions = options.map((opt) {
      final wasSelected = prevIds.contains(opt.id);
      final isSelected = nextIds.contains(opt.id);
      if (isSelected && !wasSelected) {
        return opt.copyWith(votes: opt.votes + 1);
      }
      if (!isSelected && wasSelected && opt.votes > 0) {
        return opt.copyWith(votes: opt.votes - 1);
      }
      return opt;
    }).toList(growable: false);

    return (
      nextPoll: copyWith(
        options: nextOptions,
        userVotedOptionId: nextList.isNotEmpty ? nextList.first : null,
        userVotedOptionIds: nextList,
      ),
      nextOptionIds: nextList,
    );
  }

  /// Request payload for `POST /posts/{postId}/poll/vote`.
  Map<String, dynamic> votePayloadFor(List<String> nextOptionIds) {
    if (allowMultiple || nextOptionIds.isEmpty) {
      return <String, dynamic>{'option_ids': nextOptionIds};
    }
    return <String, dynamic>{'option_id': nextOptionIds.first};
  }

  factory PollSummary.fromJson(Map<String, dynamic> json) {
    final rawOptions = json['options'] as List<dynamic>? ?? const <dynamic>[];
    final singleVoted = json['user_voted_option_id'] as String? ??
        json['userVotedOptionId'] as String?;
    final rawMulti =
        json['user_voted_option_ids'] ?? json['userVotedOptionIds'];
    final parsedMulti = <String>[];
    final seen = <String>{};
    if (rawMulti is List<dynamic>) {
      for (final entry in rawMulti) {
        final id = entry?.toString().trim() ?? '';
        if (id.isNotEmpty && seen.add(id)) {
          parsedMulti.add(id);
        }
      }
    }
    final normalizedIds = parsedMulti.isNotEmpty
        ? parsedMulti
        : (singleVoted != null && singleVoted.isNotEmpty
            ? <String>[singleVoted]
            : const <String>[]);
    final normalizedSingle = (singleVoted != null && singleVoted.isNotEmpty)
        ? singleVoted
        : (normalizedIds.isNotEmpty ? normalizedIds.first : null);

    return PollSummary(
      id: json['id'] as String? ?? '',
      question: json['question'] as String?,
      options: rawOptions
          .whereType<Map<String, dynamic>>()
          .map(PollOption.fromJson)
          .toList(growable: false),
      allowMultiple: json['allow_multiple'] as bool? ??
          json['allowMultiple'] as bool? ??
          false,
      userVotedOptionId: normalizedSingle,
      userVotedOptionIds: normalizedIds,
    );
  }

  PollSummary copyWith({
    String? id,
    String? question,
    List<PollOption>? options,
    bool? allowMultiple,
    Object? userVotedOptionId = _unset,
    List<String>? userVotedOptionIds,
  }) {
    final resolvedSingle = identical(userVotedOptionId, _unset)
        ? this.userVotedOptionId
        : userVotedOptionId as String?;
    return PollSummary(
      id: id ?? this.id,
      question: question ?? this.question,
      options: options ?? this.options,
      allowMultiple: allowMultiple ?? this.allowMultiple,
      userVotedOptionId: resolvedSingle,
      userVotedOptionIds: userVotedOptionIds ?? this.userVotedOptionIds,
    );
  }
}

/// Immutable domain model representing a single campus feed post.
@immutable
class FeedPost {
  const FeedPost({
    required this.id,
    required this.kind,
    required this.authorHandle,
    required this.timeAgo,
    required this.title,
    required this.body,
    required this.score,
    this.authorBadge,
    this.authorAvatarEmoji,
    this.authorAvatarUrl,
    this.genderLabel,
    this.userVote = VoteDirection.none,
    this.commentCount = 0,
    this.isBookmarked = false,
    this.imageUrl,
    this.imageUrls = const <String>[],
    this.audience,
    this.isAnon = false,
    this.clues = const <String>[],
    this.guessesRemaining = 0,
    this.targetConfessionId,
    this.audioMediaId,
    this.audioUrl,
    this.voiceMask,
    this.audioDurationLabel,
    this.waveformBars = const <double>[],
    this.tags = const <String>[],
    this.rawKind,
    this.poll,
  });

  final String id;
  final FeedPostKind kind;
  final String authorHandle;
  final String? authorBadge;
  final String? authorAvatarEmoji;
  final String? authorAvatarUrl;
  final String? genderLabel;
  final String timeAgo;
  final String title;
  final String body;
  final int score;
  final VoteDirection userVote;
  final int commentCount;
  final bool isBookmarked;
  final String? imageUrl;
  final List<String> imageUrls;
  final String? audience;
  final bool isAnon;
  final List<String> clues;
  final int guessesRemaining;
  final String? targetConfessionId;
  final String? audioMediaId;
  final String? audioUrl;
  final String? voiceMask;
  final String? audioDurationLabel;
  final List<double> waveformBars;
  final List<String> tags;
  final String? rawKind;
  final PollSummary? poll;

  /// Resolves the author's avatar emoji, falling back to the current user's
  /// profile emoji for their own non-anonymous posts when omitted by the API.
  String? resolvedAuthorEmoji({
    required String currentUserHandle,
    required String currentUserAvatarEmoji,
  }) {
    if (isAnon || authorHandle == '@anonymous') return null;
    final explicit = authorAvatarEmoji?.trim();
    if (explicit != null && explicit.isNotEmpty) return explicit;
    final userHandle = currentUserHandle.trim();
    final userEmoji = currentUserAvatarEmoji.trim();
    if (userHandle.isNotEmpty &&
        userEmoji.isNotEmpty &&
        authorHandle.toLowerCase() == userHandle.toLowerCase()) {
      return userEmoji;
    }
    return null;
  }

  FeedFilter get category {
    if (kind == FeedPostKind.guessWho) return FeedFilter.confessions;
    if (kind == FeedPostKind.whisperAudio) return FeedFilter.whisper;
    if (poll != null ||
        rawKind == 'polls' ||
        rawKind == 'poll' ||
        tags.any(
          (t) => t.toLowerCase() == '#polls' || t.toLowerCase() == '#poll',
        )) {
      return FeedFilter.polls;
    }
    return FeedFilter.all;
  }

  factory FeedPost.fromJson(Map<String, dynamic> json) {
    final rawImages = (json['image_urls'] as List<dynamic>? ?? const <dynamic>[])
        .map((e) => e.toString())
        .where((e) => e.isNotEmpty)
        .toList(growable: false);
    final singleImage = json['image_url'] as String? ??
        (rawImages.isNotEmpty ? rawImages.first : null);
    final rawBars =
        (json['waveform_bars'] as List<dynamic>? ?? const <dynamic>[])
            .whereType<num>()
            .map((e) => e.toDouble())
            .toList(growable: false);
    final rawClues = (json['clues'] as List<dynamic>? ?? const <dynamic>[])
        .map((e) => e.toString())
        .toList(growable: false);
    final rawTags = (json['tags'] as List<dynamic>? ?? const <dynamic>[])
        .map((e) => e.toString())
        .toList(growable: false);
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

    final pollJson = json['poll'] as Map<String, dynamic>?;

    return FeedPost(
      id: json['id']?.toString() ?? '',
      kind: _parseKind(json['kind'] as String?),
      authorHandle: formattedHandle,
      authorBadge: json['author_badge'] as String?,
      authorAvatarEmoji:
          (rawAvatarEmoji != null && rawAvatarEmoji.isNotEmpty)
              ? rawAvatarEmoji
              : null,
      authorAvatarUrl:
          (rawAvatarUrl != null && rawAvatarUrl.isNotEmpty)
              ? rawAvatarUrl
              : null,
      genderLabel: json['gender_label'] as String?,
      timeAgo: json['time_ago'] as String? ?? 'Just now',
      title: json['title'] as String? ?? '',
      body: json['body'] as String? ?? '',
      score: (json['score'] as num?)?.toInt() ?? 0,
      userVote: _parseVote(json['user_vote'] as String?),
      commentCount: (json['comment_count'] as num?)?.toInt() ??
          (json['total_responses'] as num?)?.toInt() ??
          0,
      isBookmarked: json['is_bookmarked'] as bool? ?? false,
      imageUrl: singleImage,
      imageUrls: rawImages.isNotEmpty
          ? rawImages
          : (singleImage != null && singleImage.isNotEmpty
              ? <String>[singleImage]
              : const <String>[]),
      audience: json['audience'] as String?,
      isAnon: json['is_anon'] as bool? ?? false,
      clues: rawClues,
      guessesRemaining: (json['guesses_remaining'] as num?)?.toInt() ??
          (json['guess_count'] as num?)?.toInt() ??
          0,
      targetConfessionId: json['target_confession_id']?.toString(),
      audioMediaId: json['audio_media_id'] as String?,
      audioUrl: json['audio_url'] as String?,
      voiceMask: json['voice_mask'] as String?,
      audioDurationLabel: json['audio_duration_label'] as String?,
      waveformBars: rawBars,
      tags: rawTags,
      rawKind: json['kind'] as String?,
      poll: pollJson != null ? PollSummary.fromJson(pollJson) : null,
    );
  }

  static FeedPostKind _parseKind(String? raw) {
    return switch (raw) {
      'guessWho' || 'guess_who' => FeedPostKind.guessWho,
      'whisperAudio' || 'whisper_audio' => FeedPostKind.whisperAudio,
      _ => FeedPostKind.standard,
    };
  }

  static VoteDirection _parseVote(String? raw) {
    return switch (raw) {
      'up' => VoteDirection.up,
      'down' => VoteDirection.down,
      _ => VoteDirection.none,
    };
  }

  FeedPost copyWith({
    String? id,
    FeedPostKind? kind,
    String? authorHandle,
    String? authorBadge,
    String? authorAvatarEmoji,
    String? authorAvatarUrl,
    String? genderLabel,
    String? timeAgo,
    String? title,
    String? body,
    int? score,
    VoteDirection? userVote,
    int? commentCount,
    bool? isBookmarked,
    String? imageUrl,
    List<String>? imageUrls,
    String? audience,
    bool? isAnon,
    List<String>? clues,
    int? guessesRemaining,
    String? targetConfessionId,
    String? audioMediaId,
    String? audioUrl,
    String? voiceMask,
    String? audioDurationLabel,
    List<double>? waveformBars,
    List<String>? tags,
    String? rawKind,
    PollSummary? poll,
  }) {
    return FeedPost(
      id: id ?? this.id,
      kind: kind ?? this.kind,
      authorHandle: authorHandle ?? this.authorHandle,
      authorBadge: authorBadge ?? this.authorBadge,
      authorAvatarEmoji: authorAvatarEmoji ?? this.authorAvatarEmoji,
      authorAvatarUrl: authorAvatarUrl ?? this.authorAvatarUrl,
      genderLabel: genderLabel ?? this.genderLabel,
      timeAgo: timeAgo ?? this.timeAgo,
      title: title ?? this.title,
      body: body ?? this.body,
      score: score ?? this.score,
      userVote: userVote ?? this.userVote,
      commentCount: commentCount ?? this.commentCount,
      isBookmarked: isBookmarked ?? this.isBookmarked,
      imageUrl: imageUrl ?? this.imageUrl,
      imageUrls: imageUrls ?? this.imageUrls,
      audience: audience ?? this.audience,
      isAnon: isAnon ?? this.isAnon,
      clues: clues ?? this.clues,
      guessesRemaining: guessesRemaining ?? this.guessesRemaining,
      targetConfessionId: targetConfessionId ?? this.targetConfessionId,
      audioMediaId: audioMediaId ?? this.audioMediaId,
      audioUrl: audioUrl ?? this.audioUrl,
      voiceMask: voiceMask ?? this.voiceMask,
      audioDurationLabel: audioDurationLabel ?? this.audioDurationLabel,
      waveformBars: waveformBars ?? this.waveformBars,
      tags: tags ?? this.tags,
      rawKind: rawKind ?? this.rawKind,
      poll: poll ?? this.poll,
    );
  }
}

/// Ranked trending topic displayed in the feed search discovery view.
@immutable
class TrendingTopic {
  const TrendingTopic({
    required this.rank,
    required this.hashtag,
    required this.summary,
    required this.isHot,
    required this.postCount,
  });

  final String rank;
  final String hashtag;
  final String summary;
  final bool isHot;
  final int postCount;

  factory TrendingTopic.fromJson(Map<String, dynamic> json) {
    return TrendingTopic(
      rank: json['rank']?.toString() ?? '01',
      hashtag: json['hashtag'] as String? ?? '',
      summary: json['summary'] as String? ?? '',
      isHot: json['is_hot'] as bool? ?? false,
      postCount: (json['post_count'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Visual snapshot item in the search screen's horizontal whisper carousel.
@immutable
class VisualWhisperItem {
  const VisualWhisperItem({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.targetThreadId,
    this.imageUrl,
  });

  final String id;
  final String title;
  final String subtitle;
  final String? imageUrl;
  final String targetThreadId;

  factory VisualWhisperItem.fromJson(Map<String, dynamic> json) {
    return VisualWhisperItem(
      id: json['id']?.toString() ?? '',
      title: json['title'] as String? ?? '',
      subtitle: json['subtitle'] as String? ?? '',
      imageUrl: json['image_url'] as String?,
      targetThreadId: json['target_thread_id']?.toString() ?? '',
    );
  }
}

/// Curated campus channel shortcut displayed on the search discovery screen.
@immutable
class CampusChannel {
  const CampusChannel({
    required this.id,
    required this.emoji,
    required this.title,
    required this.subtitle,
    this.targetFilter,
    this.targetRoute,
  });

  final String id;
  final String emoji;
  final String title;
  final String subtitle;
  final FeedFilter? targetFilter;
  final String? targetRoute;

  factory CampusChannel.fromJson(Map<String, dynamic> json) {
    final filterName = json['target_filter'] as String?;
    return CampusChannel(
      id: json['id']?.toString() ?? '',
      emoji: json['emoji'] as String? ?? '⚡',
      title: json['title'] as String? ?? '',
      subtitle: json['subtitle'] as String? ?? '',
      targetFilter: filterName == null
          ? null
          : FeedFilter.values.firstWhere(
              (f) => f.name == filterName,
              orElse: () => FeedFilter.all,
            ),
      targetRoute: json['target_route'] as String?,
    );
  }
}

/// Immutable state for the campus feed stream.
@immutable
class FeedState {
  const FeedState({
    required this.activeFilter,
    required this.posts,
    required this.trendingHeadline,
    this.activeWhisperPostId,
    this.activeWhisperProgress = 0.0,
    this.nextCursor,
    this.isLoading = false,
    this.isLoadingMore = false,
    this.hasInitialized = false,
    this.errorMessage,
  });

  final FeedFilter activeFilter;
  final List<FeedPost> posts;
  final String? activeWhisperPostId;
  final double activeWhisperProgress;
  final String trendingHeadline;
  final String? nextCursor;
  final bool isLoading;
  final bool isLoadingMore;
  final bool hasInitialized;
  final String? errorMessage;

  bool get hasMore => nextCursor != null && nextCursor!.isNotEmpty;

  static const Object _unset = Object();

  FeedState copyWith({
    FeedFilter? activeFilter,
    List<FeedPost>? posts,
    Object? activeWhisperPostId = _unset,
    double? activeWhisperProgress,
    String? trendingHeadline,
    Object? nextCursor = _unset,
    bool? isLoading,
    bool? isLoadingMore,
    bool? hasInitialized,
    String? errorMessage,
    bool clearErrorMessage = false,
  }) {
    return FeedState(
      activeFilter: activeFilter ?? this.activeFilter,
      posts: posts ?? this.posts,
      activeWhisperPostId: identical(activeWhisperPostId, _unset)
          ? this.activeWhisperPostId
          : activeWhisperPostId as String?,
      activeWhisperProgress:
          activeWhisperProgress ?? this.activeWhisperProgress,
      trendingHeadline: trendingHeadline ?? this.trendingHeadline,
      nextCursor: identical(nextCursor, _unset)
          ? this.nextCursor
          : nextCursor as String?,
      isLoading: isLoading ?? this.isLoading,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      hasInitialized: hasInitialized ?? this.hasInitialized,
      errorMessage:
          clearErrorMessage ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

/// Immutable state for feed search, recent chips, trending topics, and channels.
@immutable
class FeedSearchState {
  const FeedSearchState({
    required this.query,
    required this.recentSearches,
    required this.trendingTopics,
    required this.visualWhispers,
    required this.channels,
    required this.allTags,
    this.results = const <FeedPost>[],
    this.nextCursor,
    this.isLoading = false,
    this.isLoadingMore = false,
    this.isLoadingDiscovery = false,
    this.errorMessage,
  });

  final String query;
  final List<String> recentSearches;
  final List<TrendingTopic> trendingTopics;
  final List<VisualWhisperItem> visualWhispers;
  final List<CampusChannel> channels;
  final List<String> allTags;
  final List<FeedPost> results;
  final String? nextCursor;
  final bool isLoading;
  final bool isLoadingMore;
  final bool isLoadingDiscovery;
  final String? errorMessage;

  bool get hasMore => nextCursor != null && nextCursor!.isNotEmpty;

  static const Object _unset = Object();

  FeedSearchState copyWith({
    String? query,
    List<String>? recentSearches,
    List<TrendingTopic>? trendingTopics,
    List<VisualWhisperItem>? visualWhispers,
    List<CampusChannel>? channels,
    List<String>? allTags,
    List<FeedPost>? results,
    Object? nextCursor = _unset,
    bool? isLoading,
    bool? isLoadingMore,
    bool? isLoadingDiscovery,
    String? errorMessage,
    bool clearErrorMessage = false,
  }) {
    return FeedSearchState(
      query: query ?? this.query,
      recentSearches: recentSearches ?? this.recentSearches,
      trendingTopics: trendingTopics ?? this.trendingTopics,
      visualWhispers: visualWhispers ?? this.visualWhispers,
      channels: channels ?? this.channels,
      allTags: allTags ?? this.allTags,
      results: results ?? this.results,
      nextCursor: identical(nextCursor, _unset)
          ? this.nextCursor
          : nextCursor as String?,
      isLoading: isLoading ?? this.isLoading,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      isLoadingDiscovery: isLoadingDiscovery ?? this.isLoadingDiscovery,
      errorMessage:
          clearErrorMessage ? null : (errorMessage ?? this.errorMessage),
    );
  }
}
