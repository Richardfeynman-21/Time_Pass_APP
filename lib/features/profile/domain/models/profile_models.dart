import 'package:flutter/foundation.dart';

/// Profile visibility modes from Stitch `Privacy & Anonymity`.
enum ProfileVisibilityMode {
  campusOnly(
    'Campus verified only',
    'Only verified NITW students can see your deck',
  ),
  studentsAndAlumni(
    'Students & Alumni',
    'Visible across campus and alumni network',
  ),
  matchesOnly(
    'Matches only',
    'Pause discovery in Campus Connect',
  );

  const ProfileVisibilityMode(this.title, this.subtitle);

  final String title;
  final String subtitle;
}

/// Relationship preference options from Stitch `About Me`.
enum RelationshipPreference {
  datingAndFriends('Open to dating & friends'),
  datingOnly('Dating only'),
  friendsOnly('Campus friends only');

  const RelationshipPreference(this.label);

  final String label;
}

/// Curated Match Deck preset from Stitch `Change Deck`.
@immutable
class MatchDeckPreset {
  const MatchDeckPreset({
    required this.id,
    required this.emoji,
    required this.title,
    required this.badgeLabel,
    required this.promptLabel,
    required this.promptAnswer,
    required this.chips,
  });

  final String id;
  final String emoji;
  final String title;
  final String badgeLabel;
  final String promptLabel;
  final String promptAnswer;
  final List<String> chips;

  factory MatchDeckPreset.fromJson(Map<String, dynamic> json) {
    final rawChips = json['chips'] as List<dynamic>? ?? const <dynamic>[];
    return MatchDeckPreset(
      id: json['id'] as String? ?? '',
      emoji: json['emoji'] as String? ?? '☕',
      title: json['title'] as String? ?? '',
      badgeLabel: json['badge_label'] as String? ?? '',
      promptLabel: json['prompt_label'] as String? ?? '',
      promptAnswer: json['prompt_answer'] as String? ?? '',
      chips: rawChips.map((e) => e.toString()).toList(growable: false),
    );
  }

  const MatchDeckPreset.empty()
      : id = '',
        emoji = '☕',
        title = '',
        badgeLabel = 'Custom Deck',
        promptLabel = '',
        promptAnswer = '',
        chips = const <String>[];
}

/// Server-driven deck presets and selectable tag pools loaded from `GET /connect/deck-presets`.
@immutable
class DeckPresetsBundle {
  const DeckPresetsBundle({
    this.presets = const <MatchDeckPreset>[],
    this.promptOptions = const <String>[],
    this.vibePool = const <String>[],
    this.interestPool = const <String>[],
    this.isLoading = false,
    this.errorMessage,
  });

  final List<MatchDeckPreset> presets;
  final List<String> promptOptions;
  final List<String> vibePool;
  final List<String> interestPool;
  final bool isLoading;
  final String? errorMessage;

  factory DeckPresetsBundle.fromJson(Map<String, dynamic> json) {
    final rawPresets = json['presets'] as List<dynamic>? ?? const <dynamic>[];
    final rawPrompts =
        json['prompt_options'] as List<dynamic>? ?? const <dynamic>[];
    final rawVibes = json['vibe_pool'] as List<dynamic>? ?? const <dynamic>[];
    final rawInterests =
        json['interest_pool'] as List<dynamic>? ?? const <dynamic>[];

    return DeckPresetsBundle(
      presets: rawPresets
          .whereType<Map<String, dynamic>>()
          .map(MatchDeckPreset.fromJson)
          .toList(growable: false),
      promptOptions:
          rawPrompts.map((e) => e.toString()).toList(growable: false),
      vibePool: rawVibes.map((e) => e.toString()).toList(growable: false),
      interestPool:
          rawInterests.map((e) => e.toString()).toList(growable: false),
    );
  }

  DeckPresetsBundle copyWith({
    List<MatchDeckPreset>? presets,
    List<String>? promptOptions,
    List<String>? vibePool,
    List<String>? interestPool,
    bool? isLoading,
    String? errorMessage,
    bool clearErrorMessage = false,
  }) {
    return DeckPresetsBundle(
      presets: presets ?? this.presets,
      promptOptions: promptOptions ?? this.promptOptions,
      vibePool: vibePool ?? this.vibePool,
      interestPool: interestPool ?? this.interestPool,
      isLoading: isLoading ?? this.isLoading,
      errorMessage:
          clearErrorMessage ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

/// User profile, match deck customization, privacy, and preferences state.
@immutable
class UserProfileState {
  const UserProfileState({
    required this.handle,
    required this.lockedEmail,
    required this.campusTag,
    required this.bio,
    required this.avatarEmoji,
    required this.matchesCount,
    required this.postsCount,
    required this.confessionsCount,
    required this.activeDeckId,
    required this.leadPromptLabel,
    required this.leadPromptAnswer,
    required this.vibeChips,
    required this.showDeckInConnect,
    required this.gender,
    required this.interests,
    required this.relationshipPreference,
    required this.visibilityMode,
    required this.mutualRevealEnabled,
    required this.hideBranchAndYear,
    required this.anonymousConfessionMode,
    required this.notifMatches,
    required this.notifMessages,
    required this.notifConfessions,
  });

  const UserProfileState.empty()
      : handle = '',
        lockedEmail = '',
        campusTag = '',
        bio = '',
        avatarEmoji = '☕',
        matchesCount = 0,
        postsCount = 0,
        confessionsCount = 0,
        activeDeckId = '',
        leadPromptLabel = '',
        leadPromptAnswer = '',
        vibeChips = const <String>[],
        showDeckInConnect = true,
        gender = '',
        interests = const <String>[],
        relationshipPreference = RelationshipPreference.datingAndFriends,
        visibilityMode = ProfileVisibilityMode.campusOnly,
        mutualRevealEnabled = true,
        hideBranchAndYear = false,
        anonymousConfessionMode = true,
        notifMatches = true,
        notifMessages = true,
        notifConfessions = true;

  factory UserProfileState.fromJson(Map<String, dynamic> json) {
    final deck = json['deck'] as Map<String, dynamic>? ?? const <String, dynamic>{};
    final about =
        json['about_me'] as Map<String, dynamic>? ?? const <String, dynamic>{};
    final privacy =
        json['privacy'] as Map<String, dynamic>? ?? const <String, dynamic>{};
    final notifs =
        json['notifications'] as Map<String, dynamic>? ?? const <String, dynamic>{};

    final rawVibeChips = (deck['vibe_chips'] ?? json['vibe_chips']) as List<dynamic>? ??
        const <dynamic>[];
    final rawInterests = (about['interests'] ?? json['interests']) as List<dynamic>? ??
        const <dynamic>[];

    return UserProfileState(
      handle: (json['handle'] as String? ?? '').replaceFirst(RegExp(r'^@+'), ''),
      lockedEmail: json['locked_email'] as String? ?? json['email'] as String? ?? '',
      campusTag: json['campus_tag'] as String? ?? '',
      bio: json['bio'] as String? ?? '',
      avatarEmoji: json['avatar_emoji'] as String? ?? '☕',
      matchesCount: (json['matches_count'] as num?)?.toInt() ?? 0,
      postsCount: (json['posts_count'] as num?)?.toInt() ?? 0,
      confessionsCount: (json['confessions_count'] as num?)?.toInt() ?? 0,
      activeDeckId:
          (deck['active_deck_id'] ?? json['active_deck_id']) as String? ?? '',
      leadPromptLabel:
          (deck['lead_prompt_label'] ?? json['lead_prompt_label']) as String? ?? '',
      leadPromptAnswer:
          (deck['lead_prompt_answer'] ?? json['lead_prompt_answer']) as String? ?? '',
      vibeChips: rawVibeChips.map((e) => e.toString()).toList(growable: false),
      showDeckInConnect:
          (deck['show_deck_in_connect'] ?? json['show_deck_in_connect']) as bool? ??
              true,
      gender: (about['gender'] ?? json['gender']) as String? ?? '',
      interests: rawInterests.map((e) => e.toString()).toList(growable: false),
      relationshipPreference: _parseRelationshipPref(
        (about['relationship_preference'] ?? json['relationship_preference'])
            as String?,
      ),
      visibilityMode: _parseVisibilityMode(
        (privacy['visibility_mode'] ?? json['visibility_mode']) as String?,
      ),
      mutualRevealEnabled:
          (privacy['mutual_reveal_enabled'] ?? json['mutual_reveal_enabled'])
                  as bool? ??
              true,
      hideBranchAndYear:
          (privacy['hide_branch_and_year'] ?? json['hide_branch_and_year'])
                  as bool? ??
              false,
      anonymousConfessionMode: (privacy['anonymous_confession_mode'] ??
              json['anonymous_confession_mode']) as bool? ??
          true,
      notifMatches:
          (notifs['notif_matches'] ?? json['notif_matches']) as bool? ?? true,
      notifMessages:
          (notifs['notif_messages'] ?? json['notif_messages']) as bool? ?? true,
      notifConfessions:
          (notifs['notif_confessions'] ?? json['notif_confessions']) as bool? ??
              true,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'handle': handle,
        'locked_email': lockedEmail,
        'campus_tag': campusTag,
        'bio': bio,
        'avatar_emoji': avatarEmoji,
        'matches_count': matchesCount,
        'posts_count': postsCount,
        'confessions_count': confessionsCount,
        'deck': <String, dynamic>{
          'active_deck_id': activeDeckId,
          'lead_prompt_label': leadPromptLabel,
          'lead_prompt_answer': leadPromptAnswer,
          'vibe_chips': vibeChips,
          'show_deck_in_connect': showDeckInConnect,
        },
        'about_me': <String, dynamic>{
          'gender': gender,
          'interests': interests,
          'relationship_preference': relationshipPreference.name,
        },
        'privacy': <String, dynamic>{
          'visibility_mode': visibilityMode.name,
          'mutual_reveal_enabled': mutualRevealEnabled,
          'hide_branch_and_year': hideBranchAndYear,
          'anonymous_confession_mode': anonymousConfessionMode,
        },
        'notifications': <String, dynamic>{
          'notif_matches': notifMatches,
          'notif_messages': notifMessages,
          'notif_confessions': notifConfessions,
        },
      };

  static RelationshipPreference _parseRelationshipPref(String? raw) {
    return RelationshipPreference.values.firstWhere(
      (e) => e.name == raw,
      orElse: () => RelationshipPreference.datingAndFriends,
    );
  }

  static ProfileVisibilityMode _parseVisibilityMode(String? raw) {
    return ProfileVisibilityMode.values.firstWhere(
      (e) => e.name == raw,
      orElse: () => ProfileVisibilityMode.campusOnly,
    );
  }

  final String handle;
  final String lockedEmail;
  final String campusTag;
  final String bio;
  final String avatarEmoji;
  final int matchesCount;
  final int postsCount;
  final int confessionsCount;
  final String activeDeckId;
  final String leadPromptLabel;
  final String leadPromptAnswer;
  final List<String> vibeChips;
  final bool showDeckInConnect;
  final String gender;
  final List<String> interests;
  final RelationshipPreference relationshipPreference;
  final ProfileVisibilityMode visibilityMode;
  final bool mutualRevealEnabled;
  final bool hideBranchAndYear;
  final bool anonymousConfessionMode;
  final bool notifMatches;
  final bool notifMessages;
  final bool notifConfessions;

  String get formattedHandle => handle.isEmpty
      ? ''
      : (handle.startsWith('@') ? handle : '@$handle');

  UserProfileState copyWith({
    String? handle,
    String? lockedEmail,
    String? campusTag,
    String? bio,
    String? avatarEmoji,
    int? matchesCount,
    int? postsCount,
    int? confessionsCount,
    String? activeDeckId,
    String? leadPromptLabel,
    String? leadPromptAnswer,
    List<String>? vibeChips,
    bool? showDeckInConnect,
    String? gender,
    List<String>? interests,
    RelationshipPreference? relationshipPreference,
    ProfileVisibilityMode? visibilityMode,
    bool? mutualRevealEnabled,
    bool? hideBranchAndYear,
    bool? anonymousConfessionMode,
    bool? notifMatches,
    bool? notifMessages,
    bool? notifConfessions,
  }) {
    return UserProfileState(
      handle: handle ?? this.handle,
      lockedEmail: lockedEmail ?? this.lockedEmail,
      campusTag: campusTag ?? this.campusTag,
      bio: bio ?? this.bio,
      avatarEmoji: avatarEmoji ?? this.avatarEmoji,
      matchesCount: matchesCount ?? this.matchesCount,
      postsCount: postsCount ?? this.postsCount,
      confessionsCount: confessionsCount ?? this.confessionsCount,
      activeDeckId: activeDeckId ?? this.activeDeckId,
      leadPromptLabel: leadPromptLabel ?? this.leadPromptLabel,
      leadPromptAnswer: leadPromptAnswer ?? this.leadPromptAnswer,
      vibeChips: vibeChips ?? this.vibeChips,
      showDeckInConnect: showDeckInConnect ?? this.showDeckInConnect,
      gender: gender ?? this.gender,
      interests: interests ?? this.interests,
      relationshipPreference:
          relationshipPreference ?? this.relationshipPreference,
      visibilityMode: visibilityMode ?? this.visibilityMode,
      mutualRevealEnabled: mutualRevealEnabled ?? this.mutualRevealEnabled,
      hideBranchAndYear: hideBranchAndYear ?? this.hideBranchAndYear,
      anonymousConfessionMode:
          anonymousConfessionMode ?? this.anonymousConfessionMode,
      notifMatches: notifMatches ?? this.notifMatches,
      notifMessages: notifMessages ?? this.notifMessages,
      notifConfessions: notifConfessions ?? this.notifConfessions,
    );
  }
}
