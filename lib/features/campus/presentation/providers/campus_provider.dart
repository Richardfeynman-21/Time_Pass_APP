import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/cache/local_cache_store.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/network/api_exception.dart';
import '../../../../core/session/session_provider.dart';
import '../../domain/models/campus_models.dart';

/// State controller for Official Campus Hub tabs, event reminders,
/// Ask Alumni Q&As, and saved campus opportunities.
class CampusNotifier extends Notifier<CampusState> {
  static const String _savedEventsCacheKey = 'saved_campus_events_v1';

  bool _hasAttemptedLoad = false;
  bool _hasHydratedSavedEvents = false;
  final Set<String> _togglingEventIds = <String>{};
  final Set<String> _togglingOpportunityIds = <String>{};
  bool _isSubmittingQuestion = false;

  @override
  CampusState build() {
    ref.listen<SessionStatus>(
      sessionProvider.select((s) => s.status),
      (prev, next) {
        if (next == SessionStatus.unauthenticated &&
            prev != null &&
            prev != SessionStatus.unauthenticated) {
          ref.invalidateSelf();
        }
      },
    );
    final savedEvents = _readSavedEventsFromLocal();
    _hasHydratedSavedEvents = true;
    return CampusState(
      events: const <CampusEvent>[],
      savedEvents: savedEvents,
      questions: const <AlumniQuestion>[],
      opportunities: const <CampusOpportunity>[],
    );
  }

  Map<String, CampusEvent> _readSavedEventsFromLocal() {
    final cache = ref.read(localCacheStoreProvider);
    final entry = cache.readJson<List<CampusEvent>>(
      _savedEventsCacheKey,
      parser: (data) {
        if (data is! List<dynamic>) return const <CampusEvent>[];
        final items = <CampusEvent>[];
        for (final raw in data) {
          if (raw is Map) {
            try {
              final parsed =
                  CampusEvent.fromJson(Map<String, dynamic>.from(raw));
              if (parsed.id.isNotEmpty) {
                items.add(parsed);
              }
            } catch (_) {}
          }
        }
        return items;
      },
    );
    if (entry == null) return const <String, CampusEvent>{};
    return <String, CampusEvent>{
      for (final event in entry.value) event.id: event,
    };
  }

  Future<void> _persistSavedEvents(Map<String, CampusEvent> savedEvents) async {
    final cache = ref.read(localCacheStoreProvider);
    await cache.writeJson(
      _savedEventsCacheKey,
      savedEvents.values.map((e) => e.toJson()).toList(growable: false),
    );
  }

  /// Toggles saving the **complete** [CampusEvent] (id + all fields) locally
  /// on the user's device via [LocalCacheStore] with no backend call.
  Future<void> toggleSavedEvent(CampusEvent event) async {
    if (event.id.isEmpty) return;
    final nextSaved = Map<String, CampusEvent>.from(state.savedEvents);
    if (nextSaved.containsKey(event.id)) {
      nextSaved.remove(event.id);
    } else {
      nextSaved[event.id] = event;
    }
    state = state.copyWith(savedEvents: nextSaved);
    await _persistSavedEvents(nextSaved);
  }

  Future<void> ensureLoaded() async {
    if (_hasAttemptedLoad) return;
    _hasAttemptedLoad = true;
    _hydrateFromCache();
    await loadAll();
  }

  void _hydrateFromCache() {
    if (!_hasHydratedSavedEvents) {
      _hasHydratedSavedEvents = true;
      state = state.copyWith(savedEvents: _readSavedEventsFromLocal());
    }
    final cache = ref.read(localCacheStoreProvider);
    final eventsEntry = cache.readJson<Map<String, dynamic>>(
      'campus_events_v1',
      parser: (data) => Map<String, dynamic>.from(data as Map),
    );
    final oppEntry = cache.readJson<Map<String, dynamic>>(
      'campus_opportunities_v1',
      parser: (data) => Map<String, dynamic>.from(data as Map),
    );
    final questionsEntry = cache.readJson<Map<String, dynamic>>(
      'campus_questions_v1',
      parser: (data) => Map<String, dynamic>.from(data as Map),
    );
    if (eventsEntry == null && oppEntry == null && questionsEntry == null) {
      return;
    }
    _applyCampusPayloads(
      eventsJson: eventsEntry?.value,
      oppJson: oppEntry?.value,
      questionsJson: questionsEntry?.value,
      eventsError: null,
      markAttemptedOnNullEvents: false,
    );
  }

  /// Extracts list entries across `items`, domain keys (`events`, etc.), `results`, or nested `data`.
  List<Map<String, dynamic>> _extractListItems(
    Map<String, dynamic> json,
    List<String> keys,
  ) {
    dynamic raw;
    for (final key in keys) {
      if (json[key] is List<dynamic>) {
        raw = json[key];
        break;
      }
    }
    if (raw == null && json['data'] is List<dynamic>) {
      raw = json['data'];
    }
    if (raw == null && json['data'] is Map<String, dynamic>) {
      final nested = json['data'] as Map<String, dynamic>;
      for (final key in keys) {
        if (nested[key] is List<dynamic>) {
          raw = nested[key];
          break;
        }
      }
    }
    return (raw as List<dynamic>? ?? const <dynamic>[])
        .whereType<Map<String, dynamic>>()
        .toList(growable: false);
  }

  /// Loads events, opportunities, and alumni questions independently from `/campus/*`
  /// so a failure in one endpoint does not hide data from the others.
  Future<void> loadAll() async {
    if (state.isLoading) return;
    _hasAttemptedLoad = true;
    if (state.events.isEmpty &&
        state.opportunities.isEmpty &&
        state.questions.isEmpty) {
      _hydrateFromCache();
    }
    state = state.copyWith(isLoading: true, clearErrorMessage: true);
    final api = ref.read(apiClientProvider);
    final cache = ref.read(localCacheStoreProvider);

    Map<String, dynamic>? eventsJson;
    Map<String, dynamic>? oppJson;
    Map<String, dynamic>? questionsJson;
    String? eventsError;

    await Future.wait<void>(<Future<void>>[
      () async {
        try {
          eventsJson = await api.getJson(
            '/campus/events',
            queryParameters: const {'limit': 20},
          );
          unawaited(cache.writeJson('campus_events_v1', eventsJson));
        } on ApiException catch (error) {
          eventsError = error.message;
        } catch (_) {
          eventsError = 'Could not load campus events. Pull down to retry.';
        }
      }(),
      () async {
        try {
          oppJson = await api.getJson(
            '/campus/opportunities',
            queryParameters: const {'limit': 20},
          );
          unawaited(cache.writeJson('campus_opportunities_v1', oppJson));
        } catch (_) {}
      }(),
      () async {
        try {
          questionsJson = await api.getJson(
            '/campus/alumni/questions',
            queryParameters: const {'limit': 20},
          );
          unawaited(cache.writeJson('campus_questions_v1', questionsJson));
        } catch (_) {}
      }(),
    ]);

    if (!ref.mounted) return;

    _applyCampusPayloads(
      eventsJson: eventsJson,
      oppJson: oppJson,
      questionsJson: questionsJson,
      eventsError: eventsError,
      markAttemptedOnNullEvents: true,
    );
  }

  void _applyCampusPayloads({
    required Map<String, dynamic>? eventsJson,
    required Map<String, dynamic>? oppJson,
    required Map<String, dynamic>? questionsJson,
    required String? eventsError,
    required bool markAttemptedOnNullEvents,
  }) {
    final rawEventMaps = eventsJson != null
        ? _extractListItems(
            eventsJson,
            const <String>['items', 'events', 'results'],
          )
        : const <Map<String, dynamic>>[];

    final events = <CampusEvent>[];
    final perItemRemindedIds = <String>{};
    for (final raw in rawEventMaps) {
      try {
        final parsed = CampusEvent.fromJson(raw);
        if (parsed.id.isNotEmpty || parsed.title.isNotEmpty) {
          events.add(parsed);
          if (raw['is_reminded'] == true || raw['reminded'] == true) {
            perItemRemindedIds.add(parsed.id);
          }
        }
      } catch (_) {}
    }

    final remindedRaw = eventsJson?['reminded_event_ids'] ??
        (eventsJson?['data'] is Map<String, dynamic>
            ? (eventsJson!['data'] as Map<String, dynamic>)['reminded_event_ids']
            : null);
    final remindedIds = <String>{
      ...(remindedRaw as List<dynamic>? ?? const <dynamic>[])
          .map((e) => e.toString()),
      ...perItemRemindedIds,
    };

    final priorityIds = _extractPriorityEventIds(eventsJson);
    final rawNextCursor = eventsJson?['next_cursor'] ??
        (eventsJson?['data'] is Map<String, dynamic>
            ? (eventsJson!['data'] as Map<String, dynamic>)['next_cursor']
            : null);
    final eventsNextCursor = rawNextCursor?.toString();

    final opportunities = oppJson != null
        ? _extractListItems(
            oppJson,
            const <String>['items', 'opportunities', 'results'],
          ).map(CampusOpportunity.fromJson).toList(growable: false)
        : state.opportunities;
    final savedIds = oppJson != null
        ? (oppJson['saved_opportunity_ids'] as List<dynamic>? ??
                const <dynamic>[])
            .map((e) => e.toString())
            .toSet()
        : state.savedOpportunityIds;

    final questions = questionsJson != null
        ? _extractListItems(
            questionsJson,
            const <String>['items', 'questions', 'results'],
          ).map(AlumniQuestion.fromJson).toList(growable: false)
        : state.questions;

    if (markAttemptedOnNullEvents && eventsJson == null) {
      // Allow retrying on subsequent tab visits if events failed to load.
      _hasAttemptedLoad = false;
    }

    // Refresh locally saved event snapshots with latest server copies while
    // keeping saved events that are no longer in the backend response.
    var nextSavedEvents = state.savedEvents;
    if (eventsJson != null && state.savedEvents.isNotEmpty) {
      var changed = false;
      final updated = Map<String, CampusEvent>.from(state.savedEvents);
      for (final event in events) {
        if (updated.containsKey(event.id)) {
          updated[event.id] = event;
          changed = true;
        }
      }
      if (changed) {
        nextSavedEvents = updated;
        unawaited(_persistSavedEvents(updated));
      }
    }

    state = state.copyWith(
      events: eventsJson != null ? events : state.events,
      remindedEventIds: eventsJson != null ? remindedIds : state.remindedEventIds,
      savedEvents: nextSavedEvents,
      priorityEventIds: eventsJson != null ? priorityIds : state.priorityEventIds,
      eventsNextCursor:
          eventsJson != null ? eventsNextCursor : state.eventsNextCursor,
      opportunities: opportunities,
      savedOpportunityIds: savedIds,
      questions: questions,
      isLoading: false,
      hasInitialized: true,
      errorMessage: eventsError,
      clearErrorMessage: eventsError == null,
    );
  }

  List<String> _extractPriorityEventIds(Map<String, dynamic>? eventsJson) {
    if (eventsJson == null) return const <String>[];
    final raw = eventsJson['priority_event_ids'] ??
        (eventsJson['data'] is Map<String, dynamic>
            ? (eventsJson['data'] as Map<String, dynamic>)['priority_event_ids']
            : null);
    final seen = <String>{};
    final ids = <String>[];
    for (final entry in (raw as List<dynamic>? ?? const <dynamic>[])) {
      final id = entry?.toString().trim() ?? '';
      if (id.isNotEmpty && seen.add(id)) {
        ids.add(id);
      }
    }
    return ids;
  }

  /// Loads the next cursor page of campus events from `GET /campus/events`.
  Future<void> loadMoreEvents() async {
    final cursor = state.eventsNextCursor;
    if (state.isLoading ||
        state.isLoadingMoreEvents ||
        cursor == null ||
        cursor.isEmpty) {
      return;
    }
    state = state.copyWith(isLoadingMoreEvents: true);
    try {
      final response = await ref.read(apiClientProvider).getJson(
        '/campus/events',
        queryParameters: <String, dynamic>{
          'cursor': cursor,
          'limit': 20,
        },
      );
      if (!ref.mounted) return;
      final existingIds = state.events.map((e) => e.id).toSet();
      final moreRaw = _extractListItems(
        response,
        const <String>['items', 'events', 'results'],
      );
      final mergedEvents = <CampusEvent>[...state.events];
      final mergedReminders = Set<String>.from(state.remindedEventIds);
      for (final raw in moreRaw) {
        try {
          final parsed = CampusEvent.fromJson(raw);
          if ((parsed.id.isNotEmpty || parsed.title.isNotEmpty) &&
              existingIds.add(parsed.id)) {
            mergedEvents.add(parsed);
            if (raw['is_reminded'] == true || raw['reminded'] == true) {
              mergedReminders.add(parsed.id);
            }
          }
        } catch (_) {}
      }
      final moreReminders =
          (response['reminded_event_ids'] as List<dynamic>? ?? const <dynamic>[])
              .map((e) => e.toString());
      mergedReminders.addAll(moreReminders);

      final morePriority = _extractPriorityEventIds(response);
      final mergedPriority = <String>[...state.priorityEventIds];
      final prioritySet = mergedPriority.toSet();
      for (final id in morePriority) {
        if (prioritySet.add(id)) {
          mergedPriority.add(id);
        }
      }

      state = state.copyWith(
        events: mergedEvents,
        remindedEventIds: mergedReminders,
        priorityEventIds: mergedPriority,
        eventsNextCursor: response['next_cursor']?.toString(),
        isLoadingMoreEvents: false,
      );
    } catch (_) {
      if (!ref.mounted) return;
      state = state.copyWith(isLoadingMoreEvents: false);
    }
  }

  void selectTab(CampusHubTab tab) {
    if (state.activeTab == tab) return;
    state = state.copyWith(activeTab: tab);
  }

  void selectEventStatusFilter(CampusEventStatusFilter filter) {
    if (state.eventStatusFilter == filter) return;
    state = state.copyWith(eventStatusFilter: filter);
  }

  void selectOpportunityFilter(CampusOpportunityFilter filter) {
    if (state.opportunityFilter == filter) return;
    state = state.copyWith(opportunityFilter: filter);
  }

  void dismissPinnedNotice() {
    if (state.isNoticeDismissed) return;
    state = state.copyWith(isNoticeDismissed: true);
  }

  void addEventThreadReply({
    required String eventId,
    required String body,
  }) {
    final trimmed = body.trim();
    if (trimmed.isEmpty) return;
    final reply = CampusEventThreadMessage(
      id: 'local_${DateTime.now().microsecondsSinceEpoch}',
      handle: 'You',
      timeAgo: 'just now',
      body: trimmed,
    );
    final updatedEvents = state.events.map((event) {
      if (event.id != eventId) return event;
      return event.copyWith(
        threadMessages: <CampusEventThreadMessage>[
          ...event.threadMessages,
          reply,
        ],
        activeThreadCount: event.activeThreadCount + 1,
      );
    }).toList(growable: false);
    state = state.copyWith(events: updatedEvents);
  }

  /// Optimistic reminder toggle via `POST`/`DELETE /campus/events/{eventId}/reminder`.
  Future<String?> toggleEventReminder(String eventId) async {
    if (!_togglingEventIds.add(eventId)) return null;
    final prevReminders = state.remindedEventIds;
    final prevEvents = state.events;

    final wasReminded = prevReminders.contains(eventId);
    final nextReminders = Set<String>.from(prevReminders);
    if (wasReminded) {
      nextReminders.remove(eventId);
    } else {
      nextReminders.add(eventId);
    }

    final optimisticEvents = prevEvents.map((e) {
      if (e.id != eventId) return e;
      final nextCount =
          wasReminded ? (e.attendeeCount > 0 ? e.attendeeCount - 1 : 0) : e.attendeeCount + 1;
      return e.copyWith(attendeeCount: nextCount);
    }).toList(growable: false);

    state = state.copyWith(
      remindedEventIds: nextReminders,
      events: optimisticEvents,
    );

    try {
      final api = ref.read(apiClientProvider);
      final response = wasReminded
          ? await api.deleteJson('/campus/events/$eventId/reminder')
          : await api.postJson('/campus/events/$eventId/reminder');
      if (!ref.mounted) return null;

      final serverReminded = response['is_reminded'] as bool?;
      final serverCount = (response['attendee_count'] as num?)?.toInt();

      if (serverReminded != null || serverCount != null) {
        final reconciledReminders = Set<String>.from(state.remindedEventIds);
        if (serverReminded == true) {
          reconciledReminders.add(eventId);
        } else if (serverReminded == false) {
          reconciledReminders.remove(eventId);
        }
        final reconciledEvents = state.events.map((e) {
          if (e.id != eventId) return e;
          return e.copyWith(attendeeCount: serverCount ?? e.attendeeCount);
        }).toList(growable: false);
        state = state.copyWith(
          remindedEventIds: reconciledReminders,
          events: reconciledEvents,
        );
      }
      return null;
    } on ApiException catch (error) {
      if (!ref.mounted) return error.message;
      state = state.copyWith(
        remindedEventIds: prevReminders,
        events: prevEvents,
      );
      return error.message;
    } catch (_) {
      if (!ref.mounted) return 'Could not update reminder.';
      state = state.copyWith(
        remindedEventIds: prevReminders,
        events: prevEvents,
      );
      return 'Could not update reminder.';
    } finally {
      _togglingEventIds.remove(eventId);
    }
  }

  /// Submits an alumni question via `POST /campus/alumni/questions`.
  Future<bool> submitAlumniQuestion({
    required String topic,
    required String targetMentor,
    required String question,
  }) async {
    if (ref.read(sessionProvider).isGenderMissing) return false;
    if (_isSubmittingQuestion) return false;
    final trimmedQuestion = question.trim();
    if (trimmedQuestion.isEmpty) {
      return false;
    }

    final trimmedTopic = topic.trim();
    final trimmedMentor = targetMentor.trim();
    _isSubmittingQuestion = true;

    try {
      final response = await ref.read(apiClientProvider).postJson(
        '/campus/alumni/questions',
        data: <String, dynamic>{
          'topic': trimmedTopic.isEmpty ? 'General' : trimmedTopic,
          'target_mentor':
              trimmedMentor.isEmpty ? 'NITW Alumni Panel' : trimmedMentor,
          'question': trimmedQuestion,
        },
      );
      if (!ref.mounted) return true;
      final rawQ = response['question'];
      final created = AlumniQuestion.fromJson(
        rawQ is Map<String, dynamic> ? rawQ : response,
      );
      state = state.copyWith(
        questions: <AlumniQuestion>[created, ...state.questions],
      );
      return true;
    } catch (_) {
      return false;
    } finally {
      _isSubmittingQuestion = false;
    }
  }

  /// Optimistic save toggle via `POST`/`DELETE /campus/opportunities/{id}/save`.
  Future<String?> toggleSavedOpportunity(String opportunityId) async {
    if (!_togglingOpportunityIds.add(opportunityId)) return null;
    final prevSaved = state.savedOpportunityIds;
    final wasSaved = prevSaved.contains(opportunityId);
    final nextSaved = Set<String>.from(prevSaved);
    if (wasSaved) {
      nextSaved.remove(opportunityId);
    } else {
      nextSaved.add(opportunityId);
    }
    state = state.copyWith(savedOpportunityIds: nextSaved);

    try {
      final api = ref.read(apiClientProvider);
      if (wasSaved) {
        await api.deleteJson('/campus/opportunities/$opportunityId/save');
      } else {
        await api.postJson('/campus/opportunities/$opportunityId/save');
      }
      if (!ref.mounted) return null;
      return null;
    } on ApiException catch (error) {
      if (!ref.mounted) return error.message;
      state = state.copyWith(savedOpportunityIds: prevSaved);
      return error.message;
    } catch (_) {
      if (!ref.mounted) return 'Could not update saved opportunity.';
      state = state.copyWith(savedOpportunityIds: prevSaved);
      return 'Could not update saved opportunity.';
    } finally {
      _togglingOpportunityIds.remove(opportunityId);
    }
  }
}

/// Riverpod 3 provider for the Official Campus Hub screen state.
final campusProvider = NotifierProvider<CampusNotifier, CampusState>(
  CampusNotifier.new,
);

/// Controller tracking whether the user joined the Alumni Network wishlist.
class AlumniWishlistNotifier extends Notifier<bool> {
  bool _hasLoaded = false;

  @override
  bool build() {
    ref.listen<SessionStatus>(
      sessionProvider.select((s) => s.status),
      (prev, next) {
        if (next == SessionStatus.unauthenticated &&
            prev != null &&
            prev != SessionStatus.unauthenticated) {
          ref.invalidateSelf();
        }
      },
    );
    return false;
  }

  Future<void> ensureLoaded() async {
    if (_hasLoaded) return;
    _hasLoaded = true;
    final cached = ref.read(localCacheStoreProvider).readJson<bool>(
      'campus_wishlist_v1',
      parser: (data) => data == true,
    );
    if (cached != null) {
      state = cached.value;
    }
    try {
      final json =
          await ref.read(apiClientProvider).getJson('/campus/alumni/wishlist');
      if (!ref.mounted) return;
      final isOn = json['is_on_wishlist'] as bool? ?? false;
      state = isOn;
      unawaited(ref.read(localCacheStoreProvider).writeJson('campus_wishlist_v1', isOn));
    } catch (_) {}
  }

  Future<void> joinWishlist() async {
    if (state) return;
    state = true;
    try {
      final json =
          await ref.read(apiClientProvider).postJson('/campus/alumni/wishlist');
      if (!ref.mounted) return;
      final isOn = json['is_on_wishlist'] as bool? ?? true;
      state = isOn;
      unawaited(ref.read(localCacheStoreProvider).writeJson('campus_wishlist_v1', isOn));
    } catch (_) {
      if (!ref.mounted) return;
      state = false;
    }
  }
}

/// Riverpod 3 provider for persistent Alumni Network wishlist enrollment.
final alumniWishlistProvider = NotifierProvider<AlumniWishlistNotifier, bool>(
  AlumniWishlistNotifier.new,
);
