import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/api_client.dart';
import '../../../../core/network/api_exception.dart';
import '../../../../core/network/paginated_result.dart';
import '../../domain/models/campus_models.dart';

/// State controller for Official Campus Hub tabs, event reminders,
/// Ask Alumni Q&As, and saved campus opportunities.
class CampusNotifier extends Notifier<CampusState> {
  bool _hasAttemptedLoad = false;

  @override
  CampusState build() {
    return const CampusState(
      events: <CampusEvent>[],
      questions: <AlumniQuestion>[],
      opportunities: <CampusOpportunity>[],
    );
  }

  Future<void> ensureLoaded() async {
    if (_hasAttemptedLoad) return;
    _hasAttemptedLoad = true;
    await loadAll();
  }

  /// Loads events, opportunities, and alumni questions from `/campus/*`.
  Future<void> loadAll() async {
    state = state.copyWith(isLoading: true, clearErrorMessage: true);
    final api = ref.read(apiClientProvider);

    try {
      final results =
          await Future.wait<Map<String, dynamic>>(<Future<Map<String, dynamic>>>[
        api.getJson('/campus/events', queryParameters: const {'limit': 20}),
        api.getJson(
          '/campus/opportunities',
          queryParameters: const {'limit': 20},
        ),
        api.getJson(
          '/campus/alumni/questions',
          queryParameters: const {'limit': 20},
        ),
      ]);

      final eventsJson = results[0];
      final oppJson = results[1];
      final questionsJson = results[2];
      if (!ref.mounted) return;

      final eventsPage =
          PaginatedResult<CampusEvent>.fromJson(eventsJson, CampusEvent.fromJson);
      final remindedIds =
          (eventsJson['reminded_event_ids'] as List<dynamic>? ?? const <dynamic>[])
              .map((e) => e.toString())
              .toSet();

      final oppPage = PaginatedResult<CampusOpportunity>.fromJson(
        oppJson,
        CampusOpportunity.fromJson,
      );
      final savedIds = (oppJson['saved_opportunity_ids'] as List<dynamic>? ??
              const <dynamic>[])
          .map((e) => e.toString())
          .toSet();

      final questionsPage = PaginatedResult<AlumniQuestion>.fromJson(
        questionsJson,
        AlumniQuestion.fromJson,
      );

      state = state.copyWith(
        events: eventsPage.items,
        remindedEventIds: remindedIds,
        opportunities: oppPage.items,
        savedOpportunityIds: savedIds,
        questions: questionsPage.items,
        isLoading: false,
        clearErrorMessage: true,
      );
    } on ApiException catch (error) {
      state = state.copyWith(isLoading: false, errorMessage: error.message);
    } catch (_) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Could not load Official Campus Hub. Pull down to retry.',
      );
    }
  }

  void selectTab(CampusHubTab tab) {
    if (state.activeTab == tab) return;
    state = state.copyWith(activeTab: tab);
  }

  /// Optimistic reminder toggle via `POST`/`DELETE /campus/events/{eventId}/reminder`.
  Future<String?> toggleEventReminder(String eventId) async {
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
      state = state.copyWith(
        remindedEventIds: prevReminders,
        events: prevEvents,
      );
      return error.message;
    } catch (_) {
      state = state.copyWith(
        remindedEventIds: prevReminders,
        events: prevEvents,
      );
      return 'Could not update reminder.';
    }
  }

  /// Submits an alumni question via `POST /campus/alumni/questions`.
  Future<bool> submitAlumniQuestion({
    required String topic,
    required String targetMentor,
    required String question,
  }) async {
    final trimmedQuestion = question.trim();
    if (trimmedQuestion.isEmpty) {
      return false;
    }

    final trimmedTopic = topic.trim();
    final trimmedMentor = targetMentor.trim();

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
    }
  }

  /// Optimistic save toggle via `POST`/`DELETE /campus/opportunities/{id}/save`.
  Future<String?> toggleSavedOpportunity(String opportunityId) async {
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
      return null;
    } on ApiException catch (error) {
      state = state.copyWith(savedOpportunityIds: prevSaved);
      return error.message;
    } catch (_) {
      state = state.copyWith(savedOpportunityIds: prevSaved);
      return 'Could not update saved opportunity.';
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
  bool build() => false;

  Future<void> ensureLoaded() async {
    if (_hasLoaded) return;
    _hasLoaded = true;
    try {
      final json =
          await ref.read(apiClientProvider).getJson('/campus/alumni/wishlist');
      state = json['is_on_wishlist'] as bool? ?? false;
    } catch (_) {}
  }

  Future<void> joinWishlist() async {
    if (state) return;
    state = true;
    try {
      final json =
          await ref.read(apiClientProvider).postJson('/campus/alumni/wishlist');
      state = json['is_on_wishlist'] as bool? ?? true;
    } catch (_) {
      state = false;
    }
  }
}

/// Riverpod 3 provider for persistent Alumni Network wishlist enrollment.
final alumniWishlistProvider = NotifierProvider<AlumniWishlistNotifier, bool>(
  AlumniWishlistNotifier.new,
);
