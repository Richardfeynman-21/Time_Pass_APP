import 'package:material_ui/material_ui.dart';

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
    required this.genderLabel,
    required this.timeAgo,
    required this.body,
    this.hostelClue = '',
    this.firstLetterClue = '',
    this.branchClue = '',
    this.customClues,
    this.postWithoutClues = false,
    required this.guessCount,
    required this.guesses,
    this.isFeatured = false,
  });

  final String id;
  final int number;
  final String authorHandle;
  final String genderLabel;
  final String timeAgo;
  final String body;
  final String hostelClue;
  final String firstLetterClue;
  final String branchClue;
  final List<String>? customClues;
  final bool postWithoutClues;
  final int guessCount;
  final List<ConfessionGuess> guesses;
  final bool isFeatured;

  factory ConfessionItem.fromJson(Map<String, dynamic> json) {
    final rawGuesses = json['guesses'] as List<dynamic>? ?? const <dynamic>[];
    final rawCustom = json['custom_clues'] as List<dynamic>?;
    final rawHandle = json['author_handle'] as String? ?? '';
    final formattedHandle = rawHandle.isEmpty
        ? '@anonymous'
        : (rawHandle.startsWith('@') ? rawHandle : '@$rawHandle');

    return ConfessionItem(
      id: json['id']?.toString() ?? '',
      number: (json['number'] as num?)?.toInt() ?? 0,
      authorHandle: formattedHandle,
      genderLabel: json['gender_label'] as String? ?? 'Anonymous',
      timeAgo: json['time_ago'] as String? ?? 'Just now',
      body: json['body'] as String? ?? '',
      hostelClue: json['hostel_clue'] as String? ?? '',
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
    );
  }

  ConfessionItem copyWith({
    String? id,
    int? number,
    String? authorHandle,
    String? genderLabel,
    String? timeAgo,
    String? body,
    String? hostelClue,
    String? firstLetterClue,
    String? branchClue,
    List<String>? customClues,
    bool? postWithoutClues,
    int? guessCount,
    List<ConfessionGuess>? guesses,
    bool? isFeatured,
  }) {
    return ConfessionItem(
      id: id ?? this.id,
      number: number ?? this.number,
      authorHandle: authorHandle ?? this.authorHandle,
      genderLabel: genderLabel ?? this.genderLabel,
      timeAgo: timeAgo ?? this.timeAgo,
      body: body ?? this.body,
      hostelClue: hostelClue ?? this.hostelClue,
      firstLetterClue: firstLetterClue ?? this.firstLetterClue,
      branchClue: branchClue ?? this.branchClue,
      customClues: customClues ?? this.customClues,
      postWithoutClues: postWithoutClues ?? this.postWithoutClues,
      guessCount: guessCount ?? this.guessCount,
      guesses: guesses ?? this.guesses,
      isFeatured: isFeatured ?? this.isFeatured,
    );
  }
}

/// Immutable state for the Guess Who Confessions feed.
@immutable
class ConfessionsState {
  const ConfessionsState({
    required this.confessions,
    this.expandedGuessCardId,
    this.nextCursor,
    this.isLoading = false,
    this.isLoadingMore = false,
    this.errorMessage,
  });

  final List<ConfessionItem> confessions;
  final String? expandedGuessCardId;
  final String? nextCursor;
  final bool isLoading;
  final bool isLoadingMore;
  final String? errorMessage;

  bool get hasMore => nextCursor != null && nextCursor!.isNotEmpty;

  static const Object _unset = Object();

  ConfessionsState copyWith({
    List<ConfessionItem>? confessions,
    String? expandedGuessCardId,
    bool clearExpandedGuessCardId = false,
    Object? nextCursor = _unset,
    bool? isLoading,
    bool? isLoadingMore,
    String? errorMessage,
    bool clearErrorMessage = false,
  }) {
    return ConfessionsState(
      confessions: confessions ?? this.confessions,
      expandedGuessCardId: clearExpandedGuessCardId
          ? null
          : (expandedGuessCardId ?? this.expandedGuessCardId),
      nextCursor: identical(nextCursor, _unset)
          ? this.nextCursor
          : nextCursor as String?,
      isLoading: isLoading ?? this.isLoading,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      errorMessage:
          clearErrorMessage ? null : (errorMessage ?? this.errorMessage),
    );
  }
}
