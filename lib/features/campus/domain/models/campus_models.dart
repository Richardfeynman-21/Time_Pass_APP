import 'package:material_ui/material_ui.dart';

/// Top-level segmented tabs inside the Official Campus Hub.
enum CampusHubTab {
  events('Events'),
  askAlumni('Ask Alumni'),
  opportunities('Opportunities');

  const CampusHubTab(this.label);

  final String label;
}

/// Lifecycle status filter chips for the Official Hub Events tab.
enum CampusEventStatusFilter {
  all('All'),
  live('Live'),
  upcoming('Upcoming'),
  completed('Completed');

  const CampusEventStatusFilter(this.label);

  final String label;
}

/// Lifecycle status of a single [CampusEvent].
enum CampusEventLifecycle {
  live,
  upcoming,
  completed;

  static CampusEventLifecycle parse({
    String? rawStatus,
    String? statusLabel,
  }) {
    final combined = '${rawStatus ?? ''} ${statusLabel ?? ''}'.toLowerCase();
    if (combined.contains('completed') ||
        combined.contains('ended') ||
        combined.contains('past') ||
        combined.contains('closed')) {
      return CampusEventLifecycle.completed;
    }
    if (combined.contains('live now') ||
        combined.contains('happening') ||
        RegExp(r'\blive\b').hasMatch(combined) &&
            !combined.contains('live soon')) {
      return CampusEventLifecycle.live;
    }
    return CampusEventLifecycle.upcoming;
  }
}

/// Type filter chips for the Official Hub Opportunities tab.
enum CampusOpportunityFilter {
  all('All'),
  research('Research'),
  internship('Internship'),
  grant('Grant');

  const CampusOpportunityFilter(this.label);

  final String label;
}

/// An entry in an event's official updates timeline.
@immutable
class CampusEventUpdate {
  const CampusEventUpdate({
    required this.tag,
    required this.message,
    required this.timestamp,
    this.oldValue,
    this.newValue,
    this.fieldLabel,
  });

  /// e.g. `Updated`, `Rescheduled`, `New`.
  final String tag;
  final String message;
  final String timestamp;
  final String? fieldLabel;
  final String? oldValue;
  final String? newValue;

  factory CampusEventUpdate.fromJson(Map<String, dynamic> json) {
    return CampusEventUpdate(
      tag: json['tag']?.toString().trim() ?? 'Updated',
      message: json['message']?.toString().trim() ?? '',
      timestamp: json['timestamp']?.toString().trim() ?? '',
      fieldLabel: json['field_label']?.toString().trim(),
      oldValue: json['old_value']?.toString().trim(),
      newValue: json['new_value']?.toString().trim(),
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'tag': tag,
        'message': message,
        'timestamp': timestamp,
        if (fieldLabel != null) 'field_label': fieldLabel,
        if (oldValue != null) 'old_value': oldValue,
        if (newValue != null) 'new_value': newValue,
      };
}

/// A schedule slot displayed on the Event Detail timeline.
@immutable
class CampusEventScheduleItem {
  const CampusEventScheduleItem({
    required this.time,
    required this.title,
    required this.speaker,
  });

  final String time;
  final String title;
  final String speaker;

  factory CampusEventScheduleItem.fromJson(Map<String, dynamic> json) {
    return CampusEventScheduleItem(
      time: json['time']?.toString().trim() ?? '',
      title: json['title']?.toString().trim() ?? '',
      speaker: json['speaker']?.toString().trim() ?? '',
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'time': time,
        'title': title,
        'speaker': speaker,
      };
}

/// An anonymous thread chat message attached to an event.
@immutable
class CampusEventThreadMessage {
  const CampusEventThreadMessage({
    required this.id,
    required this.handle,
    required this.timeAgo,
    required this.body,
    this.replies = const <CampusEventThreadMessage>[],
  });

  final String id;
  final String handle;
  final String timeAgo;
  final String body;
  final List<CampusEventThreadMessage> replies;

  factory CampusEventThreadMessage.fromJson(Map<String, dynamic> json) {
    final rawReplies = json['replies'] as List<dynamic>? ?? const <dynamic>[];
    return CampusEventThreadMessage(
      id: json['id']?.toString() ?? '',
      handle: json['handle']?.toString().trim() ?? 'Anonymous',
      timeAgo: json['time_ago']?.toString().trim() ?? 'just now',
      body: json['body']?.toString().trim() ?? '',
      replies: rawReplies
          .whereType<Map<String, dynamic>>()
          .map(CampusEventThreadMessage.fromJson)
          .toList(growable: false),
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'handle': handle,
        'time_ago': timeAgo,
        'body': body,
        'replies': replies.map((r) => r.toJson()).toList(growable: false),
      };
}

/// Extracted external URL found inside a [CampusEvent]'s description text.
@immutable
class CampusEventLink {
  const CampusEventLink({
    required this.label,
    required this.url,
  });

  final String label;
  final String url;

  /// Clean display string with scheme and trailing slash removed.
  String get displayUrl {
    var cleaned = url.replaceFirst(RegExp(r'^https?://', caseSensitive: false), '');
    cleaned = cleaned.replaceFirst(RegExp(r'^www\.', caseSensitive: false), '');
    if (cleaned.endsWith('/')) {
      cleaned = cleaned.substring(0, cleaned.length - 1);
    }
    return cleaned;
  }
}

final RegExp _eventUrlRegex = RegExp(
  r'(?:https?://|www\.)[^\s<>"]+',
  caseSensitive: false,
);

String _trimTrailingUrlPunctuation(String raw) {
  var value = raw;
  while (value.isNotEmpty) {
    final last = value[value.length - 1];
    if ('.,;:!?\'">'.contains(last)) {
      value = value.substring(0, value.length - 1);
      continue;
    }
    if (last == ')' &&
        '('.allMatches(value).length < ')'.allMatches(value).length) {
      value = value.substring(0, value.length - 1);
      continue;
    }
    if (last == ']' &&
        '['.allMatches(value).length < ']'.allMatches(value).length) {
      value = value.substring(0, value.length - 1);
      continue;
    }
    if (last == '}' &&
        '{'.allMatches(value).length < '}'.allMatches(value).length) {
      value = value.substring(0, value.length - 1);
      continue;
    }
    break;
  }
  return value;
}

String _normalizeEventUrl(String raw) {
  final trimmed = _trimTrailingUrlPunctuation(raw.trim());
  if (trimmed.isEmpty) return '';
  if (trimmed.toLowerCase().startsWith('www.')) {
    return 'https://$trimmed';
  }
  return trimmed;
}

String _dedupeKeyForUrl(String url) {
  final uri = Uri.tryParse(url);
  if (uri == null) return url.toLowerCase();
  var path = uri.path;
  if (path.endsWith('/')) path = path.substring(0, path.length - 1);
  final query = uri.hasQuery ? '?${uri.query}' : '';
  return '${uri.scheme.toLowerCase()}://${uri.host.toLowerCase()}$path$query';
}

String _fallbackLabelForUri(Uri uri) {
  final host = uri.host.toLowerCase().replaceFirst(RegExp(r'^www\.'), '');
  final path = uri.path.toLowerCase();
  if (host == 'forms.gle' ||
      (host == 'docs.google.com' && path.contains('/forms'))) {
    return 'Registration Form';
  }
  if (host.contains('unstop.com')) return 'Unstop';
  if (host.contains('devfolio.co')) return 'Devfolio';
  if (host.contains('discord.gg') || host.contains('discord.com')) {
    return 'Discord';
  }
  if (host.contains('chat.whatsapp.com') || host.contains('wa.me')) {
    return 'WhatsApp';
  }
  if (host.contains('drive.google.com')) return 'Google Drive';
  if (host.contains('docs.google.com')) return 'Google Docs';
  if (host.contains('meet.google.com')) return 'Google Meet';
  if (host.contains('zoom.us')) return 'Zoom Meeting';
  if (host.contains('youtube.com') || host.contains('youtu.be')) {
    return 'YouTube';
  }
  if (host.contains('instagram.com')) return 'Instagram';
  if (host.contains('github.com')) return 'GitHub';
  if (host.contains('linkedin.com')) return 'LinkedIn';
  if (host.contains('lu.ma')) return 'Luma';
  return host.isEmpty ? 'Event Link' : host;
}

String _labelForEventLink(String sourceText, int matchStart, Uri uri) {
  final lineStart = sourceText.lastIndexOf('\n', matchStart);
  final prefix = sourceText.substring(lineStart + 1, matchStart);
  // Take only the trailing clause after sentence boundaries.
  final clauseParts = prefix.split(RegExp(r'[.!?;]\s+'));
  var candidate = clauseParts.isNotEmpty ? clauseParts.last : prefix;
  // Strip trailing punctuation/connectors right before the URL.
  candidate = candidate
      .trim()
      .replaceAll(RegExp(r'[\s:\-–—|•(\[]+$'), '')
      .replaceAll(RegExp(r'\s+(?:at|via|on)$', caseSensitive: false), '')
      .replaceAll(RegExp(r'^[•\-\*>\s]+'), '')
      .trim();
  const genericPrefixes = <String>{
    'join',
    'visit',
    'check',
    'see',
    'open',
    'click',
    'click here',
    'here',
    'link',
    'go to',
    'use',
  };
  if (candidate.length >= 2 &&
      candidate.length <= 42 &&
      !genericPrefixes.contains(candidate.toLowerCase()) &&
      RegExp(r'[A-Za-z]').hasMatch(candidate)) {
    return candidate;
  }
  return _fallbackLabelForUri(uri);
}

/// Raw URL span found inside description text alongside its normalized URL.
@immutable
class CampusEventUrlSpan {
  const CampusEventUrlSpan({
    required this.start,
    required this.end,
    required this.url,
  });

  final int start;
  final int end;
  final String url;
}

/// Finds all valid `http`/`https`/`www.` URL spans inside [text], excluding
/// trailing prose punctuation so inline link rendering and extraction match.
List<CampusEventUrlSpan> findCampusEventUrlSpans(String text) {
  if (text.isEmpty) return const <CampusEventUrlSpan>[];
  final spans = <CampusEventUrlSpan>[];
  for (final match in _eventUrlRegex.allMatches(text)) {
    final raw = match.group(0);
    if (raw == null) continue;
    final trimmed = _trimTrailingUrlPunctuation(raw);
    if (trimmed.isEmpty) continue;
    final normalized = _normalizeEventUrl(trimmed);
    final uri = Uri.tryParse(normalized);
    if (uri == null ||
        (uri.scheme != 'http' && uri.scheme != 'https') ||
        uri.host.isEmpty) {
      continue;
    }
    spans.add(
      CampusEventUrlSpan(
        start: match.start,
        end: match.start + trimmed.length,
        url: normalized,
      ),
    );
  }
  return spans;
}

/// Extracts and deduplicates all valid `http`/`https` links from a sequence of
/// event description snippets.
List<CampusEventLink> extractCampusEventLinks(Iterable<String?> texts) {
  final seen = <String>{};
  final results = <CampusEventLink>[];

  for (final rawText in texts) {
    final text = rawText?.trim();
    if (text == null || text.isEmpty) continue;
    for (final span in findCampusEventUrlSpans(text)) {
      final uri = Uri.parse(span.url);
      final key = _dedupeKeyForUrl(span.url);
      if (!seen.add(key)) continue;
      results.add(
        CampusEventLink(
          label: _labelForEventLink(text, span.start, uri),
          url: span.url,
        ),
      );
    }
  }

  return results;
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
    this.isOfficial = true,
    this.statusLabel,
    this.lifecycle = CampusEventLifecycle.upcoming,
    this.isUpdated = false,
    this.isWaitlist = false,
    this.countdownLabel,
    this.subtitle,
    this.releaseNote,
    this.releaseNoteAge,
    this.pinnedNotice,
    this.venueNote,
    this.walkNote,
    this.coverImageUrl,
    this.headshotUrl,
    this.updates = const <CampusEventUpdate>[],
    this.schedule = const <CampusEventScheduleItem>[],
    this.threadMessages = const <CampusEventThreadMessage>[],
    this.activeThreadCount = 0,
  });

  final String id;
  final String organizer;
  final bool isVerifiedOrganizer;
  final bool isOfficial;
  final String categoryTag;
  final String? statusLabel;
  final CampusEventLifecycle lifecycle;
  final bool isUpdated;
  final bool isWaitlist;
  final String? countdownLabel;
  final String dateLabel;
  final String title;
  final String venueTimeLine;
  final String? subtitle;
  final String? releaseNote;
  final String? releaseNoteAge;
  final String? pinnedNotice;
  final String? venueNote;
  final String? walkNote;
  final int attendeeCount;
  final String attendeeVerb;
  final String? coverImageUrl;
  final String? headshotUrl;
  final List<CampusEventUpdate> updates;
  final List<CampusEventScheduleItem> schedule;
  final List<CampusEventThreadMessage> threadMessages;
  final int activeThreadCount;

  /// Extracted venue segment from [venueTimeLine].
  String get venueName {
    final parts = venueTimeLine.split('·');
    return parts.first.trim().isEmpty ? 'NITW Campus' : parts.first.trim();
  }

  /// Extracted time segment from [venueTimeLine], if present.
  String? get timeLabel {
    final parts = venueTimeLine.split('·');
    if (parts.length < 2) return null;
    final value = parts.sublist(1).join('·').trim();
    return value.isEmpty ? null : value;
  }

  /// Best available poster/thumbnail URL.
  String? get displayImageUrl => coverImageUrl ?? headshotUrl;

  /// All valid `http`/`https` links extracted from the event description fields
  /// (`releaseNote`, `subtitle`, `pinnedNotice`), deduplicated in order.
  List<CampusEventLink> get descriptionLinks => extractCampusEventLinks(
        <String?>[releaseNote, subtitle, pinnedNotice],
      );

  /// Organizer badge label matching the HTML design language.
  String get organizerBadgeLabel {
    if (isOfficial) {
      return organizer.toLowerCase().contains('nitw')
          ? organizer
          : 'Official - NITW';
    }
    return isVerifiedOrganizer ? 'Club - Verified' : organizer;
  }

  bool matchesFilter(CampusEventStatusFilter filter) {
    return switch (filter) {
      CampusEventStatusFilter.all => true,
      CampusEventStatusFilter.live => lifecycle == CampusEventLifecycle.live,
      CampusEventStatusFilter.upcoming =>
        lifecycle == CampusEventLifecycle.upcoming,
      CampusEventStatusFilter.completed =>
        lifecycle == CampusEventLifecycle.completed,
    };
  }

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

    final statusLabel = readOptStr(
      const <String>['status_label', 'statusLabel', 'status'],
    );
    final rawLifecycle = readOptStr(
      const <String>['event_status', 'lifecycle', 'state'],
    );
    final organizer = readStr(
      const <String>[
        'organizer',
        'organizer_name',
        'club_name',
        'host',
        'department',
      ],
      'Campus Administration',
    );
    final isOfficialDefault = !organizer.toLowerCase().contains('club');

    final updatesRaw = json['updates'] as List<dynamic>? ?? const <dynamic>[];
    final updates = updatesRaw
        .whereType<Map<String, dynamic>>()
        .map(CampusEventUpdate.fromJson)
        .toList(growable: false);

    final scheduleRaw = json['schedule'] as List<dynamic>? ?? const <dynamic>[];
    final schedule = scheduleRaw
        .whereType<Map<String, dynamic>>()
        .map(CampusEventScheduleItem.fromJson)
        .toList(growable: false);

    final threadsRaw =
        json['thread_messages'] as List<dynamic>? ?? const <dynamic>[];
    final threadMessages = threadsRaw
        .whereType<Map<String, dynamic>>()
        .map(CampusEventThreadMessage.fromJson)
        .toList(growable: false);

    return CampusEvent(
      id: readStr(const <String>['id', 'event_id']),
      organizer: organizer,
      isVerifiedOrganizer: readBool(
        const <String>[
          'is_verified_organizer',
          'isVerifiedOrganizer',
          'is_verified',
        ],
        true,
      ),
      isOfficial: readBool(
        const <String>['is_official', 'isOfficial'],
        isOfficialDefault,
      ),
      categoryTag: readStr(
        const <String>['category_tag', 'categoryTag', 'category', 'tag'],
        'Campus Event',
      ),
      statusLabel: statusLabel,
      lifecycle: CampusEventLifecycle.parse(
        rawStatus: rawLifecycle,
        statusLabel: statusLabel,
      ),
      isUpdated: readBool(
        const <String>['is_updated', 'isUpdated'],
        updates.any((u) => u.tag.toLowerCase() == 'updated'),
      ),
      isWaitlist: readBool(
        const <String>['is_waitlist', 'isWaitlist', 'is_full'],
        (statusLabel ?? '').toLowerCase().contains('waitlist') ||
            (statusLabel ?? '').toLowerCase().contains('full'),
      ),
      countdownLabel: readOptStr(
        const <String>['countdown_label', 'countdownLabel', 'starts_in'],
      ),
      dateLabel: readStr(
        const <String>['date_label', 'dateLabel', 'event_date', 'date'],
      ),
      title: readStr(const <String>['title', 'name']),
      venueTimeLine: venueTimeLine,
      subtitle: readOptStr(
        const <String>['subtitle', 'description', 'summary'],
      ),
      releaseNote: readOptStr(
        const <String>['release_note', 'releaseNote'],
      ),
      releaseNoteAge: readOptStr(
        const <String>['release_note_age', 'releaseNoteAge'],
      ),
      pinnedNotice: readOptStr(
        const <String>['pinned_notice', 'pinnedNotice'],
      ),
      venueNote: readOptStr(const <String>['venue_note', 'venueNote']),
      walkNote: readOptStr(const <String>['walk_note', 'walkNote']),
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
      updates: updates,
      schedule: schedule,
      threadMessages: threadMessages,
      activeThreadCount: readInt(
        const <String>['active_thread_count', 'activeThreadCount'],
      ),
    );
  }

  CampusEvent copyWith({
    String? id,
    String? organizer,
    bool? isVerifiedOrganizer,
    bool? isOfficial,
    String? categoryTag,
    String? statusLabel,
    CampusEventLifecycle? lifecycle,
    bool? isUpdated,
    bool? isWaitlist,
    String? countdownLabel,
    String? dateLabel,
    String? title,
    String? venueTimeLine,
    String? subtitle,
    String? releaseNote,
    String? releaseNoteAge,
    String? pinnedNotice,
    String? venueNote,
    String? walkNote,
    int? attendeeCount,
    String? attendeeVerb,
    String? coverImageUrl,
    String? headshotUrl,
    List<CampusEventUpdate>? updates,
    List<CampusEventScheduleItem>? schedule,
    List<CampusEventThreadMessage>? threadMessages,
    int? activeThreadCount,
  }) {
    return CampusEvent(
      id: id ?? this.id,
      organizer: organizer ?? this.organizer,
      isVerifiedOrganizer: isVerifiedOrganizer ?? this.isVerifiedOrganizer,
      isOfficial: isOfficial ?? this.isOfficial,
      categoryTag: categoryTag ?? this.categoryTag,
      statusLabel: statusLabel ?? this.statusLabel,
      lifecycle: lifecycle ?? this.lifecycle,
      isUpdated: isUpdated ?? this.isUpdated,
      isWaitlist: isWaitlist ?? this.isWaitlist,
      countdownLabel: countdownLabel ?? this.countdownLabel,
      dateLabel: dateLabel ?? this.dateLabel,
      title: title ?? this.title,
      venueTimeLine: venueTimeLine ?? this.venueTimeLine,
      subtitle: subtitle ?? this.subtitle,
      releaseNote: releaseNote ?? this.releaseNote,
      releaseNoteAge: releaseNoteAge ?? this.releaseNoteAge,
      pinnedNotice: pinnedNotice ?? this.pinnedNotice,
      venueNote: venueNote ?? this.venueNote,
      walkNote: walkNote ?? this.walkNote,
      attendeeCount: attendeeCount ?? this.attendeeCount,
      attendeeVerb: attendeeVerb ?? this.attendeeVerb,
      coverImageUrl: coverImageUrl ?? this.coverImageUrl,
      headshotUrl: headshotUrl ?? this.headshotUrl,
      updates: updates ?? this.updates,
      schedule: schedule ?? this.schedule,
      threadMessages: threadMessages ?? this.threadMessages,
      activeThreadCount: activeThreadCount ?? this.activeThreadCount,
    );
  }

  /// Serializes the full event payload for persistent on-device storage.
  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'organizer': organizer,
        'is_verified_organizer': isVerifiedOrganizer,
        'is_official': isOfficial,
        'category_tag': categoryTag,
        if (statusLabel != null) 'status_label': statusLabel,
        'event_status': lifecycle.name,
        'is_updated': isUpdated,
        'is_waitlist': isWaitlist,
        if (countdownLabel != null) 'countdown_label': countdownLabel,
        'date_label': dateLabel,
        'title': title,
        'venue_time_line': venueTimeLine,
        if (subtitle != null) 'subtitle': subtitle,
        if (releaseNote != null) 'release_note': releaseNote,
        if (releaseNoteAge != null) 'release_note_age': releaseNoteAge,
        if (pinnedNotice != null) 'pinned_notice': pinnedNotice,
        if (venueNote != null) 'venue_note': venueNote,
        if (walkNote != null) 'walk_note': walkNote,
        'attendee_count': attendeeCount,
        'attendee_verb': attendeeVerb,
        if (coverImageUrl != null) 'cover_image_url': coverImageUrl,
        if (headshotUrl != null) 'headshot_url': headshotUrl,
        'updates': updates.map((u) => u.toJson()).toList(growable: false),
        'schedule': schedule.map((s) => s.toJson()).toList(growable: false),
        'thread_messages':
            threadMessages.map((m) => m.toJson()).toList(growable: false),
        'active_thread_count': activeThreadCount,
      };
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

/// A labeled milestone date displayed in an opportunity's Important Dates grid.
@immutable
class CampusOpportunityDate {
  const CampusOpportunityDate({
    required this.label,
    required this.dateLabel,
    this.timeLabel,
  });

  final String label;
  final String dateLabel;
  final String? timeLabel;

  factory CampusOpportunityDate.fromJson(Map<String, dynamic> json) {
    return CampusOpportunityDate(
      label: json['label']?.toString().trim() ?? '',
      dateLabel:
          (json['date_label'] ?? json['dateLabel'] ?? json['date'])?.toString().trim() ?? '',
      timeLabel:
          (json['time_label'] ?? json['timeLabel'] ?? json['time'])?.toString().trim(),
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
    this.stipendPrefix,
    this.stipendAmount,
    this.stipendUnit,
    this.durationLocation,
    this.eligibilityTags = const <String>[],
    this.closingCountdown,
    this.closingProgress,
    this.daysRemaining,
    this.description,
    this.applyUrl,
    this.selectionProcess = const <String>[],
    this.importantDates = const <CampusOpportunityDate>[],
  });

  final String id;
  final String organization;
  final String roleTitle;
  final String typeBadge;
  final String deadline;
  final String stipendOrPerk;
  final String eligibility;
  final bool isVerified;
  final String? stipendPrefix;
  final String? stipendAmount;
  final String? stipendUnit;
  final String? durationLocation;
  final List<String> eligibilityTags;
  final String? closingCountdown;
  final double? closingProgress;
  final int? daysRemaining;
  final String? description;
  final String? applyUrl;
  final List<String> selectionProcess;
  final List<CampusOpportunityDate> importantDates;

  /// All valid `http`/`https` application/portal links extracted from
  /// [applyUrl] and [description], deduplicated in order.
  List<CampusEventLink> get portalLinks {
    final sources = <String?>[
      if (applyUrl != null && applyUrl!.trim().isNotEmpty) applyUrl,
      description,
    ];
    return extractCampusEventLinks(sources);
  }

  /// Whether this opportunity should appear in the Closing Soon strip.
  bool get isClosingSoon {
    if (daysRemaining != null) return daysRemaining! <= 3;
    if (closingCountdown != null && closingCountdown!.isNotEmpty) return true;
    final lower = deadline.toLowerCase();
    final match = RegExp(r'(\d+)\s*(d|day|days|h|hr|hrs|hour|hours)').firstMatch(lower);
    if (match != null) {
      final value = int.tryParse(match.group(1) ?? '');
      final unit = match.group(2) ?? '';
      if (value != null) {
        if (unit.startsWith('h')) return true;
        return value <= 3;
      }
    }
    return false;
  }

  /// Urgency tone derived from [daysRemaining] or [deadline] text.
  bool get isUrgentRed {
    if (daysRemaining != null) return daysRemaining! <= 2;
    final lower = deadline.toLowerCase();
    if (lower.contains('today') || lower.contains('tomorrow')) return true;
    final match = RegExp(r'(\d+)\s*(d|day|days|h|hr|hrs)').firstMatch(lower);
    if (match != null) {
      final value = int.tryParse(match.group(1) ?? '');
      final unit = match.group(2) ?? '';
      if (value != null) return unit.startsWith('h') || value <= 2;
    }
    return false;
  }

  bool get isUrgentAmber {
    if (isUrgentRed) return false;
    if (daysRemaining != null) return daysRemaining! <= 7;
    final lower = deadline.toLowerCase();
    final match = RegExp(r'(\d+)\s*(d|day|days)').firstMatch(lower);
    if (match != null) {
      final value = int.tryParse(match.group(1) ?? '');
      if (value != null) return value <= 7;
    }
    return false;
  }

  /// Splits [stipendOrPerk] into `(prefix, heroAmount, unit, extraNote)`.
  (String?, String, String?, String?) get parsedStipend {
    if (stipendAmount != null && stipendAmount!.isNotEmpty) {
      return (stipendPrefix, stipendAmount!, stipendUnit, durationLocation);
    }
    final amountMatch =
        RegExp(r'(Up to\s+)?([₹$€£][\d,]+)\s*(?:/\s*(mo|month|yr|year)|per\s+team)?(?:\s*\+\s*(.+))?',
                caseSensitive: false)
            .firstMatch(stipendOrPerk.trim());
    if (amountMatch != null) {
      final prefix = amountMatch.group(1)?.trim();
      final amount = amountMatch.group(2) ?? stipendOrPerk;
      final rawUnit = amountMatch.group(3)?.toLowerCase();
      final unit = switch (rawUnit) {
        'mo' || 'month' => '/ month',
        'yr' || 'year' => '/ year',
        _ => stipendOrPerk.toLowerCase().contains('per team') ? 'per team' : null,
      };
      final perk = amountMatch.group(4)?.trim();
      final extra = durationLocation ??
          (perk != null && perk.isNotEmpty ? 'Includes $perk' : null);
      return (prefix, amount, unit, extra);
    }
    return (null, stipendOrPerk, null, durationLocation);
  }

  /// Returns clean eligibility pill tags, falling back to splitting [eligibility].
  List<String> get resolvedEligibilityTags {
    if (eligibilityTags.isNotEmpty) return eligibilityTags;
    final raw = eligibility.trim();
    if (raw.isEmpty) return const <String>[];
    final split = raw
        .split(RegExp(r'\s*[·|]\s*'))
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList(growable: false);
    return split;
  }

  bool matchesFilter(CampusOpportunityFilter filter) {
    if (filter == CampusOpportunityFilter.all) return true;
    return typeBadge.trim().toLowerCase() == filter.name.toLowerCase();
  }

  factory CampusOpportunity.fromJson(Map<String, dynamic> json) {
    final rawTags = json['eligibility_tags'] as List<dynamic>? ?? const <dynamic>[];
    final rawSelection =
        (json['selection_process'] ?? json['selectionProcess']) as List<dynamic>? ??
            const <dynamic>[];
    final rawDates =
        (json['important_dates'] ?? json['importantDates']) as List<dynamic>? ??
            const <dynamic>[];
    final parsedDays = json['days_remaining'];
    final parsedProgress = json['closing_progress'];
    final rawApplyUrl = (json['apply_url'] ??
            json['applyUrl'] ??
            json['portal_url'] ??
            json['portalUrl'] ??
            json['link'] ??
            json['url'])
        ?.toString()
        .trim();

    return CampusOpportunity(
      id: json['id']?.toString() ?? '',
      organization: json['organization'] as String? ?? '',
      roleTitle: json['role_title'] as String? ?? '',
      typeBadge: json['type_badge'] as String? ?? '',
      deadline: json['deadline'] as String? ?? '',
      stipendOrPerk: json['stipend_or_perk'] as String? ?? '',
      eligibility: json['eligibility'] as String? ?? '',
      isVerified: json['is_verified'] as bool? ?? true,
      stipendPrefix: json['stipend_prefix'] as String?,
      stipendAmount: json['stipend_amount'] as String?,
      stipendUnit: json['stipend_unit'] as String?,
      durationLocation: json['duration_location'] as String?,
      eligibilityTags:
          rawTags.map((e) => e.toString().trim()).where((e) => e.isNotEmpty).toList(growable: false),
      closingCountdown: json['closing_countdown'] as String?,
      closingProgress: parsedProgress is num ? parsedProgress.toDouble() : null,
      daysRemaining: parsedDays is num ? parsedDays.toInt() : null,
      description: json['description'] as String?,
      applyUrl:
          (rawApplyUrl != null && rawApplyUrl.isNotEmpty) ? rawApplyUrl : null,
      selectionProcess: rawSelection
          .map((e) => e.toString().trim())
          .where((e) => e.isNotEmpty)
          .toList(growable: false),
      importantDates: rawDates
          .whereType<Map<String, dynamic>>()
          .map(CampusOpportunityDate.fromJson)
          .where((d) => d.label.isNotEmpty && d.dateLabel.isNotEmpty)
          .toList(growable: false),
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
    String? stipendPrefix,
    String? stipendAmount,
    String? stipendUnit,
    String? durationLocation,
    List<String>? eligibilityTags,
    String? closingCountdown,
    double? closingProgress,
    int? daysRemaining,
    String? description,
    String? applyUrl,
    List<String>? selectionProcess,
    List<CampusOpportunityDate>? importantDates,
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
      stipendPrefix: stipendPrefix ?? this.stipendPrefix,
      stipendAmount: stipendAmount ?? this.stipendAmount,
      stipendUnit: stipendUnit ?? this.stipendUnit,
      durationLocation: durationLocation ?? this.durationLocation,
      eligibilityTags: eligibilityTags ?? this.eligibilityTags,
      closingCountdown: closingCountdown ?? this.closingCountdown,
      closingProgress: closingProgress ?? this.closingProgress,
      daysRemaining: daysRemaining ?? this.daysRemaining,
      description: description ?? this.description,
      applyUrl: applyUrl ?? this.applyUrl,
      selectionProcess: selectionProcess ?? this.selectionProcess,
      importantDates: importantDates ?? this.importantDates,
    );
  }
}

/// Immutable state for the Official Campus Hub feature.
@immutable
class CampusState {
  const CampusState({
    this.activeTab = CampusHubTab.events,
    this.eventStatusFilter = CampusEventStatusFilter.all,
    this.opportunityFilter = CampusOpportunityFilter.all,
    required this.events,
    this.remindedEventIds = const <String>{},
    this.savedEvents = const <String, CampusEvent>{},
    this.priorityEventIds = const <String>[],
    this.eventsNextCursor,
    this.isLoadingMoreEvents = false,
    required this.questions,
    required this.opportunities,
    this.savedOpportunityIds = const <String>{},
    this.isNoticeDismissed = false,
    this.isLoading = false,
    this.hasInitialized = false,
    this.errorMessage,
  });

  final CampusHubTab activeTab;
  final CampusEventStatusFilter eventStatusFilter;
  final CampusOpportunityFilter opportunityFilter;
  final List<CampusEvent> events;
  final Set<String> remindedEventIds;

  /// Complete saved event snapshots persisted locally on the device
  /// (`eventId -> CampusEvent`) without requiring a separate backend table.
  final Map<String, CampusEvent> savedEvents;
  final List<String> priorityEventIds;
  final String? eventsNextCursor;
  final bool isLoadingMoreEvents;
  final List<AlumniQuestion> questions;
  final List<CampusOpportunity> opportunities;
  final Set<String> savedOpportunityIds;
  final bool isNoticeDismissed;
  final bool isLoading;
  final bool hasInitialized;
  final String? errorMessage;

  static const Object _unset = Object();

  bool get hasMoreEvents =>
      eventsNextCursor != null && eventsNextCursor!.isNotEmpty;

  bool isEventReminded(String eventId) => remindedEventIds.contains(eventId);

  bool isEventSaved(String eventId) => savedEvents.containsKey(eventId);

  List<CampusEvent> get savedEventsList =>
      savedEvents.values.toList(growable: false);

  bool isEventPriority(String eventId) => priorityEventIds.contains(eventId);

  bool isOpportunitySaved(String opportunityId) =>
      savedOpportunityIds.contains(opportunityId);

  List<CampusEvent> get filteredEvents => events
      .where((e) => e.matchesFilter(eventStatusFilter))
      .toList(growable: false);

  /// Priority events ordered strictly by backend `priority_event_ids`.
  List<CampusEvent> get priorityEvents {
    if (priorityEventIds.isEmpty || events.isEmpty) {
      return const <CampusEvent>[];
    }
    final byId = <String, CampusEvent>{
      for (final event in events) event.id: event,
    };
    final result = <CampusEvent>[];
    final seen = <String>{};
    for (final id in priorityEventIds) {
      if (!seen.add(id)) continue;
      final event = byId[id];
      if (event != null) {
        result.add(event);
      }
    }
    return result;
  }

  List<CampusEvent> get liveEvents => events
      .where((e) => e.lifecycle == CampusEventLifecycle.live)
      .toList(growable: false);

  List<CampusOpportunity> get filteredOpportunities => opportunities
      .where((o) => o.matchesFilter(opportunityFilter))
      .toList(growable: false);

  CampusState copyWith({
    CampusHubTab? activeTab,
    CampusEventStatusFilter? eventStatusFilter,
    CampusOpportunityFilter? opportunityFilter,
    List<CampusEvent>? events,
    Set<String>? remindedEventIds,
    Map<String, CampusEvent>? savedEvents,
    List<String>? priorityEventIds,
    Object? eventsNextCursor = _unset,
    bool? isLoadingMoreEvents,
    List<AlumniQuestion>? questions,
    List<CampusOpportunity>? opportunities,
    Set<String>? savedOpportunityIds,
    bool? isNoticeDismissed,
    bool? isLoading,
    bool? hasInitialized,
    String? errorMessage,
    bool clearErrorMessage = false,
  }) {
    return CampusState(
      activeTab: activeTab ?? this.activeTab,
      eventStatusFilter: eventStatusFilter ?? this.eventStatusFilter,
      opportunityFilter: opportunityFilter ?? this.opportunityFilter,
      events: events ?? this.events,
      remindedEventIds: remindedEventIds ?? this.remindedEventIds,
      savedEvents: savedEvents ?? this.savedEvents,
      priorityEventIds: priorityEventIds ?? this.priorityEventIds,
      eventsNextCursor: identical(eventsNextCursor, _unset)
          ? this.eventsNextCursor
          : eventsNextCursor as String?,
      isLoadingMoreEvents: isLoadingMoreEvents ?? this.isLoadingMoreEvents,
      questions: questions ?? this.questions,
      opportunities: opportunities ?? this.opportunities,
      savedOpportunityIds: savedOpportunityIds ?? this.savedOpportunityIds,
      isNoticeDismissed: isNoticeDismissed ?? this.isNoticeDismissed,
      isLoading: isLoading ?? this.isLoading,
      hasInitialized: hasInitialized ?? this.hasInitialized,
      errorMessage:
          clearErrorMessage ? null : (errorMessage ?? this.errorMessage),
    );
  }
}
