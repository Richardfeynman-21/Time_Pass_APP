import 'package:material_ui/material_ui.dart';

/// Top-level segmented tabs inside the Official Campus Hub.
enum CampusHubTab {
  events('Events'),
  askAlumni('Ask Alumni'),
  opportunities('Opportunities');

  const CampusHubTab(this.label);

  final String label;
}

/// Official campus event or announcement card item.
@immutable
class CampusEvent {
  const CampusEvent({
    required this.id,
    required this.organizer,
    required this.categoryTag,
    required this.dateLabel,
    required this.title,
    required this.venueTimeLine,
    required this.attendeeCount,
    required this.attendeeVerb,
    this.isVerifiedOrganizer = true,
    this.statusLabel,
    this.subtitle,
    this.coverImageUrl,
    this.headshotUrl,
  });

  final String id;
  final String organizer;
  final bool isVerifiedOrganizer;
  final String categoryTag;
  final String? statusLabel;
  final String dateLabel;
  final String title;
  final String venueTimeLine;
  final String? subtitle;
  final int attendeeCount;
  final String attendeeVerb;
  final String? coverImageUrl;
  final String? headshotUrl;

  factory CampusEvent.fromJson(Map<String, dynamic> json) {
    String readStr(List<String> keys, [String fallback = '']) {
      for (final key in keys) {
        final raw = json[key];
        if (raw == null) continue;
        if (raw is Map) {
          final nested = (raw['name'] ?? raw['title'] ?? raw['label'])
              ?.toString()
              .trim();
          if (nested != null && nested.isNotEmpty) return nested;
        }
        final text = raw.toString().trim();
        if (text.isNotEmpty) return text;
      }
      return fallback;
    }

    String? readOptStr(List<String> keys) {
      final text = readStr(keys);
      return text.isEmpty ? null : text;
    }

    int readInt(List<String> keys) {
      for (final key in keys) {
        final raw = json[key];
        if (raw is num) return raw.toInt();
        if (raw is String) {
          final parsed = int.tryParse(raw.trim());
          if (parsed != null) return parsed;
        }
      }
      return 0;
    }

    bool readBool(List<String> keys, bool fallback) {
      for (final key in keys) {
        final raw = json[key];
        if (raw is bool) return raw;
        if (raw is String) {
          if (raw.toLowerCase() == 'true') return true;
          if (raw.toLowerCase() == 'false') return false;
        }
      }
      return fallback;
    }

    final venue = readStr(const <String>[
      'venue_time_line',
      'venueTimeLine',
      'venue_time',
      'location',
      'venue',
    ]);
    final timeStr = readStr(const <String>['time_label', 'time', 'starts_at']);
    final venueTimeLine = (venue.isNotEmpty &&
            timeStr.isNotEmpty &&
            !venue.contains(timeStr))
        ? '$venue · $timeStr'
        : (venue.isNotEmpty ? venue : timeStr);

    return CampusEvent(
      id: readStr(const <String>['id', 'event_id']),
      organizer: readStr(
        const <String>[
          'organizer',
          'organizer_name',
          'club_name',
          'host',
          'department',
        ],
        'Campus Administration',
      ),
      isVerifiedOrganizer: readBool(
        const <String>['is_verified_organizer', 'isVerifiedOrganizer', 'is_verified'],
        true,
      ),
      categoryTag: readStr(
        const <String>['category_tag', 'categoryTag', 'category', 'tag'],
        'Campus Event',
      ),
      statusLabel: readOptStr(
        const <String>['status_label', 'statusLabel', 'status'],
      ),
      dateLabel: readStr(
        const <String>['date_label', 'dateLabel', 'event_date', 'date'],
      ),
      title: readStr(const <String>['title', 'name']),
      venueTimeLine: venueTimeLine,
      subtitle: readOptStr(
        const <String>['subtitle', 'description', 'summary'],
      ),
      attendeeCount: readInt(
        const <String>[
          'attendee_count',
          'attendeeCount',
          'rsvp_count',
          'interested_count',
        ],
      ),
      attendeeVerb: readStr(
        const <String>['attendee_verb', 'attendeeVerb'],
        'going',
      ),
      coverImageUrl: readOptStr(
        const <String>[
          'cover_image_url',
          'coverImageUrl',
          'image_url',
          'banner_url',
        ],
      ),
      headshotUrl: readOptStr(
        const <String>['headshot_url', 'headshotUrl', 'speaker_image_url'],
      ),
    );
  }

  CampusEvent copyWith({
    String? id,
    String? organizer,
    bool? isVerifiedOrganizer,
    String? categoryTag,
    String? statusLabel,
    String? dateLabel,
    String? title,
    String? venueTimeLine,
    String? subtitle,
    int? attendeeCount,
    String? attendeeVerb,
    String? coverImageUrl,
    String? headshotUrl,
  }) {
    return CampusEvent(
      id: id ?? this.id,
      organizer: organizer ?? this.organizer,
      isVerifiedOrganizer: isVerifiedOrganizer ?? this.isVerifiedOrganizer,
      categoryTag: categoryTag ?? this.categoryTag,
      statusLabel: statusLabel ?? this.statusLabel,
      dateLabel: dateLabel ?? this.dateLabel,
      title: title ?? this.title,
      venueTimeLine: venueTimeLine ?? this.venueTimeLine,
      subtitle: subtitle ?? this.subtitle,
      attendeeCount: attendeeCount ?? this.attendeeCount,
      attendeeVerb: attendeeVerb ?? this.attendeeVerb,
      coverImageUrl: coverImageUrl ?? this.coverImageUrl,
      headshotUrl: headshotUrl ?? this.headshotUrl,
    );
  }
}

/// Student-submitted question directed to verified NITW alumni mentors.
@immutable
class AlumniQuestion {
  const AlumniQuestion({
    required this.id,
    required this.askerHandle,
    required this.targetMentor,
    required this.topic,
    required this.question,
    required this.answersCount,
    required this.timeAgo,
    this.answerPreview,
  });

  final String id;
  final String askerHandle;
  final String targetMentor;
  final String topic;
  final String question;
  final String? answerPreview;
  final int answersCount;
  final String timeAgo;

  factory AlumniQuestion.fromJson(Map<String, dynamic> json) {
    final rawHandle = json['asker_handle'] as String? ?? '';
    final formatted = rawHandle.isEmpty
        ? '@student'
        : (rawHandle.startsWith('@') ? rawHandle : '@$rawHandle');
    return AlumniQuestion(
      id: json['id']?.toString() ?? '',
      askerHandle: formatted,
      targetMentor: json['target_mentor'] as String? ?? 'NITW Alumni Panel',
      topic: json['topic'] as String? ?? 'General',
      question: json['question'] as String? ?? '',
      answerPreview: json['answer_preview'] as String?,
      answersCount: (json['answers_count'] as num?)?.toInt() ?? 0,
      timeAgo: json['time_ago'] as String? ?? 'Just now',
    );
  }

  AlumniQuestion copyWith({
    String? id,
    String? askerHandle,
    String? targetMentor,
    String? topic,
    String? question,
    String? answerPreview,
    int? answersCount,
    String? timeAgo,
  }) {
    return AlumniQuestion(
      id: id ?? this.id,
      askerHandle: askerHandle ?? this.askerHandle,
      targetMentor: targetMentor ?? this.targetMentor,
      topic: topic ?? this.topic,
      question: question ?? this.question,
      answerPreview: answerPreview ?? this.answerPreview,
      answersCount: answersCount ?? this.answersCount,
      timeAgo: timeAgo ?? this.timeAgo,
    );
  }
}

/// Verified campus internship, research fellowship, or project opportunity.
@immutable
class CampusOpportunity {
  const CampusOpportunity({
    required this.id,
    required this.organization,
    required this.roleTitle,
    required this.typeBadge,
    required this.deadline,
    required this.stipendOrPerk,
    required this.eligibility,
    this.isVerified = true,
  });

  final String id;
  final String organization;
  final String roleTitle;
  final String typeBadge;
  final String deadline;
  final String stipendOrPerk;
  final String eligibility;
  final bool isVerified;

  factory CampusOpportunity.fromJson(Map<String, dynamic> json) {
    return CampusOpportunity(
      id: json['id']?.toString() ?? '',
      organization: json['organization'] as String? ?? '',
      roleTitle: json['role_title'] as String? ?? '',
      typeBadge: json['type_badge'] as String? ?? '',
      deadline: json['deadline'] as String? ?? '',
      stipendOrPerk: json['stipend_or_perk'] as String? ?? '',
      eligibility: json['eligibility'] as String? ?? '',
      isVerified: json['is_verified'] as bool? ?? true,
    );
  }

  CampusOpportunity copyWith({
    String? id,
    String? organization,
    String? roleTitle,
    String? typeBadge,
    String? deadline,
    String? stipendOrPerk,
    String? eligibility,
    bool? isVerified,
  }) {
    return CampusOpportunity(
      id: id ?? this.id,
      organization: organization ?? this.organization,
      roleTitle: roleTitle ?? this.roleTitle,
      typeBadge: typeBadge ?? this.typeBadge,
      deadline: deadline ?? this.deadline,
      stipendOrPerk: stipendOrPerk ?? this.stipendOrPerk,
      eligibility: eligibility ?? this.eligibility,
      isVerified: isVerified ?? this.isVerified,
    );
  }
}

/// Immutable state for the Official Campus Hub feature.
@immutable
class CampusState {
  const CampusState({
    this.activeTab = CampusHubTab.events,
    required this.events,
    this.remindedEventIds = const <String>{},
    required this.questions,
    required this.opportunities,
    this.savedOpportunityIds = const <String>{},
    this.isLoading = false,
    this.hasInitialized = false,
    this.errorMessage,
  });

  final CampusHubTab activeTab;
  final List<CampusEvent> events;
  final Set<String> remindedEventIds;
  final List<AlumniQuestion> questions;
  final List<CampusOpportunity> opportunities;
  final Set<String> savedOpportunityIds;
  final bool isLoading;
  final bool hasInitialized;
  final String? errorMessage;

  bool isEventReminded(String eventId) => remindedEventIds.contains(eventId);

  bool isOpportunitySaved(String opportunityId) =>
      savedOpportunityIds.contains(opportunityId);

  CampusState copyWith({
    CampusHubTab? activeTab,
    List<CampusEvent>? events,
    Set<String>? remindedEventIds,
    List<AlumniQuestion>? questions,
    List<CampusOpportunity>? opportunities,
    Set<String>? savedOpportunityIds,
    bool? isLoading,
    bool? hasInitialized,
    String? errorMessage,
    bool clearErrorMessage = false,
  }) {
    return CampusState(
      activeTab: activeTab ?? this.activeTab,
      events: events ?? this.events,
      remindedEventIds: remindedEventIds ?? this.remindedEventIds,
      questions: questions ?? this.questions,
      opportunities: opportunities ?? this.opportunities,
      savedOpportunityIds: savedOpportunityIds ?? this.savedOpportunityIds,
      isLoading: isLoading ?? this.isLoading,
      hasInitialized: hasInitialized ?? this.hasInitialized,
      errorMessage:
          clearErrorMessage ? null : (errorMessage ?? this.errorMessage),
    );
  }
}
