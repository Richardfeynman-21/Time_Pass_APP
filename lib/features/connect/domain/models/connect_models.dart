import 'package:material_ui/material_ui.dart';

import '../../../messages/domain/models/messages_models.dart';

/// Audience filter options for the Campus Connect discovery deck.
enum ConnectAudienceFilter {
  verifiedStudents(
    label: 'Verified Students',
    description: 'All verified NITW campus profiles',
  ),
  nightOwls(
    label: 'Night Owls',
    description: 'Late-night library terraces & food runs',
  ),
  movieAndMusic(
    label: 'Movie & Music',
    description: 'Cinema buffs, ambient sets & Tiny Desk fans',
  ),
  stemAndOutdoors(
    label: 'STEM & Outdoors',
    description: 'Architecture studios, cycling & stargazing',
  );

  const ConnectAudienceFilter({
    required this.label,
    required this.description,
  });

  final String label;
  final String description;
}

/// Accent tone for a prompt row on a Campus Connect profile card.
enum ConnectPromptTone {
  blue,
  orange,
}

/// Single editorial Q&A prompt displayed inside a profile card.
@immutable
class ConnectPrompt {
  const ConnectPrompt({
    required this.label,
    required this.answer,
    required this.icon,
    this.tone = ConnectPromptTone.blue,
  });

  final String label;
  final String answer;
  final IconData icon;
  final ConnectPromptTone tone;

  factory ConnectPrompt.fromJson(Map<String, dynamic> json) {
    final toneStr = json['tone'] as String?;
    return ConnectPrompt(
      label: json['label'] as String? ?? '',
      answer: json['answer'] as String? ?? '',
      icon: _iconForKey(json['icon'] as String?),
      tone: toneStr == 'orange'
          ? ConnectPromptTone.orange
          : ConnectPromptTone.blue,
    );
  }

  static IconData _iconForKey(String? key) {
    return switch (key) {
      'movie' => Icons.movie_outlined,
      'explore' => Icons.explore_outlined,
      'cafe' || 'coffee' => Icons.local_cafe_outlined,
      'music' => Icons.music_note_outlined,
      'night' => Icons.nights_stay_outlined,
      'extension' || 'chess' => Icons.extension_outlined,
      _ => Icons.auto_awesome_outlined,
    };
  }
}

/// Anonymous verified student profile in the Campus Connect deck.
@immutable
class ConnectProfile {
  const ConnectProfile({
    required this.id,
    required this.emoji,
    required this.handle,
    required this.genderSymbol,
    required this.genderLabel,
    required this.verificationLabel,
    required this.prompts,
    required this.vibeTags,
    required this.audienceTags,
    this.isOnline = false,
  });

  final String id;
  final String emoji;
  final String handle;
  final String genderSymbol;
  final String genderLabel;
  final String verificationLabel;
  final List<ConnectPrompt> prompts;
  final List<String> vibeTags;
  final Set<ConnectAudienceFilter> audienceTags;
  final bool isOnline;

  factory ConnectProfile.fromJson(Map<String, dynamic> json) {
    final rawPrompts = json['prompts'] as List<dynamic>? ?? const <dynamic>[];
    final rawVibes = json['vibe_tags'] as List<dynamic>? ?? const <dynamic>[];
    final rawAudiences =
        json['audience_tags'] as List<dynamic>? ?? const <dynamic>[];
    final rawHandle = json['handle'] as String? ?? '';
    final formattedHandle = rawHandle.isEmpty
        ? '@campus'
        : (rawHandle.startsWith('@') ? rawHandle : '@$rawHandle');
    final genderLabel =
        (json['gender_label'] ?? json['gender']) as String? ?? 'Student';
    final genderSymbol = json['gender_symbol'] as String? ??
        (genderLabel.toLowerCase() == 'female'
            ? '♀'
            : (genderLabel.toLowerCase() == 'male' ? '♂' : '⚧'));
    final isOnline = (json['is_online'] as bool?) ??
        (json['online'] as bool?) ??
        (json['is_active'] as bool?) ??
        (json['active_now'] as bool?) ??
        false;

    return ConnectProfile(
      id: json['id']?.toString() ?? '',
      emoji: json['emoji'] as String? ?? '☕',
      handle: formattedHandle,
      genderSymbol: genderSymbol,
      genderLabel: genderLabel,
      verificationLabel:
          json['verification_label'] as String? ?? 'Verified Student',
      prompts: rawPrompts
          .whereType<Map<String, dynamic>>()
          .map(ConnectPrompt.fromJson)
          .toList(growable: false),
      vibeTags: rawVibes.map((e) => e.toString()).toList(growable: false),
      audienceTags: rawAudiences
          .map((e) => ConnectAudienceFilter.values.firstWhere(
                (f) => f.name == e.toString(),
                orElse: () => ConnectAudienceFilter.verifiedStudents,
              ))
          .toSet(),
      isOnline: isOnline,
    );
  }
}

/// Incoming Connect request from another student who liked the current user.
@immutable
class ConnectRequestItem {
  const ConnectRequestItem({
    required this.id,
    required this.profile,
    this.requestedAtLabel = 'Just now',
  });

  final String id;
  final ConnectProfile profile;
  final String requestedAtLabel;

  factory ConnectRequestItem.fromJson(Map<String, dynamic> json) {
    final profileJson = json['profile'] as Map<String, dynamic>? ?? json;
    return ConnectRequestItem(
      id: (json['id'] ?? json['request_id'] ?? profileJson['id'])?.toString() ??
          '',
      profile: ConnectProfile.fromJson(profileJson),
      requestedAtLabel: json['requested_at_label'] as String? ??
          json['time_ago'] as String? ??
          'Just now',
    );
  }
}

/// Result returned when liking the active profile in the deck.
@immutable
class ConnectLikeResult {
  const ConnectLikeResult({
    required this.profile,
    required this.isMutualMatch,
    this.conversation,
  });

  final ConnectProfile? profile;
  final bool isMutualMatch;
  final ChatConversation? conversation;
}

/// Immutable state for the Campus Connect discovery deck.
@immutable
class ConnectState {
  const ConnectState({
    this.selectedFilter = ConnectAudienceFilter.verifiedStudents,
    this.profiles = const <ConnectProfile>[],
    this.requests = const <ConnectRequestItem>[],
    this.passedIds = const <String>{},
    this.likedIds = const <String>{},
    this.hiddenIds = const <String>{},
    this.reportedIds = const <String>{},
    this.lastMatchedHandle,
    this.matchesTonight = 0,
    this.activeUsersNow = 0,
    this.isLoading = false,
    this.isRequestsLoading = false,
    this.errorMessage,
  });

  final ConnectAudienceFilter selectedFilter;
  final List<ConnectProfile> profiles;
  final List<ConnectRequestItem> requests;
  final Set<String> passedIds;
  final Set<String> likedIds;
  final Set<String> hiddenIds;
  final Set<String> reportedIds;
  final String? lastMatchedHandle;
  final int matchesTonight;
  final int activeUsersNow;
  final bool isLoading;
  final bool isRequestsLoading;
  final String? errorMessage;

  /// Profiles remaining for the active [selectedFilter], excluding acted cards.
  List<ConnectProfile> get visibleDeck {
    return profiles.where((profile) {
      if (passedIds.contains(profile.id) ||
          likedIds.contains(profile.id) ||
          hiddenIds.contains(profile.id) ||
          reportedIds.contains(profile.id)) {
        return false;
      }
      if (selectedFilter == ConnectAudienceFilter.verifiedStudents) {
        return true;
      }
      if (profile.audienceTags.isEmpty) {
        return true;
      }
      return profile.audienceTags.contains(selectedFilter);
    }).toList(growable: false);
  }

  /// Current top profile card, or `null` when the deck is exhausted.
  ConnectProfile? get activeProfile {
    final deck = visibleDeck;
    return deck.isEmpty ? null : deck.first;
  }

  /// Number of unacted profiles left in [visibleDeck].
  int get remainingCount => visibleDeck.length;

  /// Number of pending incoming Connect requests.
  int get requestsCount => requests.length;

  ConnectState copyWith({
    ConnectAudienceFilter? selectedFilter,
    List<ConnectProfile>? profiles,
    List<ConnectRequestItem>? requests,
    Set<String>? passedIds,
    Set<String>? likedIds,
    Set<String>? hiddenIds,
    Set<String>? reportedIds,
    String? lastMatchedHandle,
    bool clearLastMatchedHandle = false,
    int? matchesTonight,
    int? activeUsersNow,
    bool? isLoading,
    bool? isRequestsLoading,
    String? errorMessage,
    bool clearErrorMessage = false,
  }) {
    return ConnectState(
      selectedFilter: selectedFilter ?? this.selectedFilter,
      profiles: profiles ?? this.profiles,
      requests: requests ?? this.requests,
      passedIds: passedIds ?? this.passedIds,
      likedIds: likedIds ?? this.likedIds,
      hiddenIds: hiddenIds ?? this.hiddenIds,
      reportedIds: reportedIds ?? this.reportedIds,
      lastMatchedHandle: clearLastMatchedHandle
          ? null
          : (lastMatchedHandle ?? this.lastMatchedHandle),
      matchesTonight: matchesTonight ?? this.matchesTonight,
      activeUsersNow: activeUsersNow ?? this.activeUsersNow,
      isLoading: isLoading ?? this.isLoading,
      isRequestsLoading: isRequestsLoading ?? this.isRequestsLoading,
      errorMessage:
          clearErrorMessage ? null : (errorMessage ?? this.errorMessage),
    );
  }
}
