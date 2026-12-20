import 'package:material_ui/material_ui.dart';

/// Category tabs for the Campus Confessions stream and card styling variants.
enum ConfessionCategory {
  all('All', Icons.auto_awesome),
  guessWho('Guess Who', Icons.theater_comedy),
  ngl('NGL', Icons.bolt),
  crush('Crush', Icons.favorite),
  shoutout('Shoutout', Icons.celebration),
  vent('Vent', Icons.bedtime),
  spotted('Spotted', Icons.location_on);

  const ConfessionCategory(this.label, this.icon);

  final String label;
  final IconData icon;

  static ConfessionCategory parse(String? raw) {
    final normalized = (raw ?? '').trim().toLowerCase().replaceAll('_', '-');
    return switch (normalized) {
      'ngl' => ConfessionCategory.ngl,
      'crush' => ConfessionCategory.crush,
      'shoutout' => ConfessionCategory.shoutout,
      'vent' => ConfessionCategory.vent,
      'spotted' => ConfessionCategory.spotted,
      _ => ConfessionCategory.guessWho,
    };
  }
}

/// A single anonymous guess dropped on a [ConfessionItem].
@immutable
class ConfessionGuess {
  const ConfessionGuess({
    required this.id,
    required this.alias,
    required this.guessText,
    required this.timeAgo,
  });

  final String id;
  final String alias;
  final String guessText;
  final String timeAgo;

  factory ConfessionGuess.fromJson(Map<String, dynamic> json) {
    return ConfessionGuess(
      id: json['id']?.toString() ?? '',
      alias: json['alias'] as String? ?? '#Alias',
      guessText: json['guess_text'] as String? ?? '',
      timeAgo: json['time_ago'] as String? ?? 'Just now',
    );
  }
}

/// An anonymous campus confession with guessing clues and dropped guesses.
@immutable
class ConfessionItem {
  const ConfessionItem({
    required this.id,
    required this.number,
    required this.authorHandle,
    this.authorAvatarEmoji,
    this.confessionTitle = '',
    required this.genderLabel,
    required this.timeAgo,
    required this.body,
    this.firstLetterClue = '',
    this.branchClue = '',
    this.customClues,
    this.postWithoutClues = false,
    required this.guessCount,
    required this.guesses,
    this.isFeatured = false,
    this.category = ConfessionCategory.guessWho,
    this.targetLabel,
    this.locationLabel,
  });

  final String id;
  final int number;
  final String authorHandle;
  final String? authorAvatarEmoji;
  final String confessionTitle;
  final String genderLabel;
  final String timeAgo;
  final String body;
  final String firstLetterClue;
  final String branchClue;
  final List<String>? customClues;
  final bool postWithoutClues;
  final int guessCount;
  final List<ConfessionGuess> guesses;
  final bool isFeatured;
  final ConfessionCategory category;
  final String? targetLabel;
  final String? locationLabel;

  bool get isAnonymousAuthor =>
      authorHandle.trim().isEmpty ||
      authorHandle.trim().toLowerCase() == '@anonymous';

  /// Heading shown on confession cards: uses [confessionTitle] instead of
  /// `@anonymous` when the author posted in anonymous mode.
  String get displayHeading {
    if (!isAnonymousAuthor) return authorHandle;
    final trimmedTitle = confessionTitle.trim();
    return trimmedTitle.isNotEmpty ? trimmedTitle : 'Confession';
  }

  factory ConfessionItem.fromJson(Map<String, dynamic> json) {
    final rawGuesses = json['guesses'] as List<dynamic>? ?? const <dynamic>[];
    final rawCustom = json['custom_clues'] as List<dynamic>?;
    final rawHandle = (json['author_handle'] as String? ?? '').trim();
    final formattedHandle = rawHandle.isEmpty
        ? '@anonymous'
        : (rawHandle.startsWith('@') ? rawHandle : '@$rawHandle');
    final rawEmoji = (json['author_avatar_emoji'] ??
            json['avatar_emoji'] ??
            json['author_emoji'])
        ?.toString()
        .trim();
    final rawTitle =
        (json['confession_title'] ?? json['title'])?.toString().trim() ?? '';
    final rawCategory =
        (json['category'] ?? json['type'] ?? json['kind']) as String?;
    final parsedCategory = (rawCategory != null && rawCategory.trim().isNotEmpty)
        ? ConfessionCategory.parse(rawCategory)
        : (rawTitle.toLowerCase() == 'ngl'
            ? ConfessionCategory.ngl
            : ConfessionCategory.guessWho);

    return ConfessionItem(
      id: json['id']?.toString() ?? '',
      number: (json['number'] as num?)?.toInt() ?? 0,
      authorHandle: formattedHandle,
      authorAvatarEmoji:
          (formattedHandle != '@anonymous' &&
                  rawEmoji != null &&
                  rawEmoji.isNotEmpty)
              ? rawEmoji
              : null,
      confessionTitle: rawTitle,
      genderLabel: json['gender_label'] as String? ?? 'Anonymous',
      timeAgo: json['time_ago'] as String? ?? 'Just now',
      body: json['body'] as String? ?? '',
      firstLetterClue: json['first_letter_clue'] as String? ?? '',
      branchClue: json['branch_clue'] as String? ?? '',
      customClues: rawCustom?.map((e) => e.toString()).toList(growable: false),
      postWithoutClues: json['post_without_clues'] as bool? ?? false,
      guessCount: (json['guess_count'] as num?)?.toInt() ?? 0,
      guesses: rawGuesses
          .whereType<Map<String, dynamic>>()
          .map(ConfessionGuess.fromJson)
          .toList(growable: false),
      isFeatured: json['is_featured'] as bool? ?? false,
      category: parsedCategory,
      targetLabel: json['target_label'] as String?,
      locationLabel: json['location_label'] as String?,
    );
  }

  ConfessionItem copyWith({
    String? id,
    int? number,
    String? authorHandle,
    String? authorAvatarEmoji,
    String? confessionTitle,
    String? genderLabel,
    String? timeAgo,
    String? body,
    String? firstLetterClue,
    String? branchClue,
    List<String>? customClues,
    bool? postWithoutClues,
    int? guessCount,
    List<ConfessionGuess>? guesses,
    bool? isFeatured,
    ConfessionCategory? category,
    String? targetLabel,
    String? locationLabel,
  }) {
    return ConfessionItem(
      id: id ?? this.id,
      number: number ?? this.number,
      authorHandle: authorHandle ?? this.authorHandle,
      authorAvatarEmoji: authorAvatarEmoji ?? this.authorAvatarEmoji,
      confessionTitle: confessionTitle ?? this.confessionTitle,
      genderLabel: genderLabel ?? this.genderLabel,
      timeAgo: timeAgo ?? this.timeAgo,
      body: body ?? this.body,
      firstLetterClue: firstLetterClue ?? this.firstLetterClue,
      branchClue: branchClue ?? this.branchClue,
      customClues: customClues ?? this.customClues,
      postWithoutClues: postWithoutClues ?? this.postWithoutClues,
      guessCount: guessCount ?? this.guessCount,
      guesses: guesses ?? this.guesses,
      isFeatured: isFeatured ?? this.isFeatured,
      category: category ?? this.category,
      targetLabel: targetLabel ?? this.targetLabel,
      locationLabel: locationLabel ?? this.locationLabel,
    );
  }
}

/// Immutable state for the Guess Who Confessions feed.
@immutable
class ConfessionsState {
  const ConfessionsState({
    required this.confessions,
    this.activeCategory = ConfessionCategory.all,
    this.expandedGuessCardId,
    this.nextCursor,
    this.isLoading = false,
    this.isLoadingMore = false,
    this.hasInitialized = false,
    this.errorMessage,
  });

  final List<ConfessionItem> confessions;
  final ConfessionCategory activeCategory;
  final String? expandedGuessCardId;
  final String? nextCursor;
  final bool isLoading;
  final bool isLoadingMore;
  final bool hasInitialized;
  final String? errorMessage;

  List<ConfessionItem> get filteredConfessions {
    if (activeCategory == ConfessionCategory.all) return confessions;
    return confessions
        .where((item) => item.category == activeCategory)
        .toList(growable: false);
  }

  bool get hasMore => nextCursor != null && nextCursor!.isNotEmpty;

  static const Object _unset = Object();

  ConfessionsState copyWith({
    List<ConfessionItem>? confessions,
    ConfessionCategory? activeCategory,
    String? expandedGuessCardId,
    bool clearExpandedGuessCardId = false,
    Object? nextCursor = _unset,
    bool? isLoading,
    bool? isLoadingMore,
    bool? hasInitialized,
    String? errorMessage,
    bool clearErrorMessage = false,
  }) {
    return ConfessionsState(
      confessions: confessions ?? this.confessions,
      activeCategory: activeCategory ?? this.activeCategory,
      expandedGuessCardId: clearExpandedGuessCardId
          ? null
          : (expandedGuessCardId ?? this.expandedGuessCardId),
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
