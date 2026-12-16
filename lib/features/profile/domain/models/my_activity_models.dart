/// Filter tabs for the My Activity (`My Posts & Confessions`) screen.
enum ActivityFilter {
  all('All'),
  posts('Posts'),
  confessions('Confessions');

  const ActivityFilter(this.label);

  final String label;

  /// Resolves a route query value (`all`, `posts`, `confessions`) to [ActivityFilter].
  static ActivityFilter fromQuery(String? raw) {
    final normalized = (raw ?? '').trim().toLowerCase();
    if (normalized == 'post' || normalized == 'posts') {
      return ActivityFilter.posts;
    }
    if (normalized == 'confession' || normalized == 'confessions') {
      return ActivityFilter.confessions;
    }
    return ActivityFilter.all;
  }
}

/// Kind discriminator for items shown on My Activity.
enum ActivityItemKind {
  post,
  confession,
}

/// A user-authored post or anonymous confession rendered on [MyActivityScreen].
class MyActivityItem {
  const MyActivityItem({
    required this.id,
    required this.kind,
    required this.categoryLabel,
    required this.timeAgo,
    required this.body,
    this.title = '',
    this.imageUrl,
    this.clues = const <String>[],
    this.score = 0,
    this.repliesCount = 0,
    this.guessesCount = 0,
    this.statusLabel = 'Active',
    this.targetThreadId,
    this.targetConfessionId,
  });

  final String id;
  final ActivityItemKind kind;
  final String categoryLabel;
  final String timeAgo;
  final String title;
  final String body;
  final String? imageUrl;
  final List<String> clues;
  final int score;
  final int repliesCount;
  final int guessesCount;
  final String statusLabel;
  final String? targetThreadId;
  final String? targetConfessionId;

  bool get isPost => kind == ActivityItemKind.post;
  bool get isConfession => kind == ActivityItemKind.confession;

  /// Parses an activity card payload returned by `GET /users/me/activity`.
  factory MyActivityItem.fromJson(Map<String, dynamic> json) {
    final rawKind = (json['kind'] as String? ?? 'post').toLowerCase();
    final kind = rawKind == 'confession' || rawKind == 'guess_who'
        ? ActivityItemKind.confession
        : ActivityItemKind.post;

    final rawClues = json['clues'] as List<dynamic>? ?? const <dynamic>[];
    final clues = rawClues
        .map((e) => e.toString().trim())
        .where((e) => e.isNotEmpty)
        .toList(growable: false);

    return MyActivityItem(
      id: (json['id'] ?? '').toString(),
      kind: kind,
      categoryLabel: (json['category_label'] as String? ??
              (kind == ActivityItemKind.confession
                  ? 'Confession · Guess Who'
                  : 'Post · Campus'))
          .trim(),
      timeAgo: (json['time_ago'] as String? ?? 'Recently').trim(),
      title: (json['title'] as String? ?? '').trim(),
      body: (json['body'] as String? ?? '').trim(),
      imageUrl: (json['image_url'] as String?)?.trim().isEmpty == true
          ? null
          : json['image_url'] as String?,
      clues: clues,
      score: (json['score'] as num?)?.toInt() ?? 0,
      repliesCount: (json['replies_count'] as num?)?.toInt() ?? 0,
      guessesCount: (json['guesses_count'] as num?)?.toInt() ?? 0,
      statusLabel: (json['status_label'] as String? ?? 'Active').trim(),
      targetThreadId: json['target_thread_id'] as String?,
      targetConfessionId: json['target_confession_id'] as String?,
    );
  }
}

/// Immutable state container for [MyActivityNotifier].
class MyActivityState {
  const MyActivityState({
    this.items = const <MyActivityItem>[],
    this.activeFilter = ActivityFilter.all,
    this.isLoading = false,
    this.deletingIds = const <String>{},
    this.errorMessage,
  });

  final List<MyActivityItem> items;
  final ActivityFilter activeFilter;
  final bool isLoading;
  final Set<String> deletingIds;
  final String? errorMessage;

  int get totalCount => items.length;
  int get postsCount => items.where((item) => item.isPost).length;
  int get confessionsCount => items.where((item) => item.isConfession).length;

  /// Items visible under [activeFilter].
  List<MyActivityItem> get visibleItems {
    switch (activeFilter) {
      case ActivityFilter.all:
        return items;
      case ActivityFilter.posts:
        return items.where((item) => item.isPost).toList(growable: false);
      case ActivityFilter.confessions:
        return items
            .where((item) => item.isConfession)
            .toList(growable: false);
    }
  }

  /// Returns a copy with updated fields.
  MyActivityState copyWith({
    List<MyActivityItem>? items,
    ActivityFilter? activeFilter,
    bool? isLoading,
    Set<String>? deletingIds,
    String? errorMessage,
    bool clearErrorMessage = false,
  }) {
    return MyActivityState(
      items: items ?? this.items,
      activeFilter: activeFilter ?? this.activeFilter,
      isLoading: isLoading ?? this.isLoading,
      deletingIds: deletingIds ?? this.deletingIds,
      errorMessage:
          clearErrorMessage ? null : (errorMessage ?? this.errorMessage),
    );
  }
}
