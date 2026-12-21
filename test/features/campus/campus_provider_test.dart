import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trashly/core/cache/local_cache_store.dart';
import 'package:trashly/core/network/api_client.dart';
import 'package:trashly/features/campus/domain/models/campus_models.dart';
import 'package:trashly/features/campus/presentation/providers/campus_provider.dart';

import '../../helpers/fake_api_client.dart';

class _PartialFailureEventsAdapter implements HttpClientAdapter {
  _PartialFailureEventsAdapter(this.eventsPayload, {this.failEvents = false});

  final dynamic eventsPayload;
  final bool failEvents;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final path = options.uri.path;
    if (path.endsWith('/campus/events')) {
      if (failEvents) {
        return ResponseBody.fromString(
          jsonEncode(const <String, dynamic>{
            'error': <String, dynamic>{
              'code': 'SERVER_ERROR',
              'message': 'Events service unavailable',
            },
          }),
          500,
          headers: const <String, List<String>>{
            Headers.contentTypeHeader: <String>[Headers.jsonContentType],
          },
        );
      }
      return ResponseBody.fromString(
        jsonEncode(eventsPayload),
        200,
        headers: const <String, List<String>>{
          Headers.contentTypeHeader: <String>[Headers.jsonContentType],
        },
      );
    }
    return ResponseBody.fromString(
      jsonEncode(const <String, dynamic>{
        'error': <String, dynamic>{
          'code': 'NOT_FOUND',
          'message': 'Endpoint failed',
        },
      }),
      500,
      headers: const <String, List<String>>{
        Headers.contentTypeHeader: <String>[Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  group('CampusNotifier', () {
    Future<ProviderContainer> createLoadedContainer() async {
      final backend = TestBackendBundle();
      final container = ProviderContainer(overrides: backend.overrides);
      addTearDown(container.dispose);
      await container.read(campusProvider.notifier).loadAll();
      return container;
    }

    test('loads Events tab active and seeded campus items from backend',
        () async {
      final container = await createLoadedContainer();

      final state = container.read(campusProvider);
      expect(state.activeTab, CampusHubTab.events);
      expect(state.events, isNotEmpty);
      expect(state.questions, isNotEmpty);
      expect(state.opportunities, isNotEmpty);
      expect(state.remindedEventIds, isEmpty);
      expect(state.savedOpportunityIds, isEmpty);
    });

    test('selectTab switches activeTab across Events, Ask Alumni, and Opportunities',
        () async {
      final container = await createLoadedContainer();
      final notifier = container.read(campusProvider.notifier);

      notifier.selectTab(CampusHubTab.askAlumni);
      expect(container.read(campusProvider).activeTab, CampusHubTab.askAlumni);

      notifier.selectTab(CampusHubTab.opportunities);
      expect(
        container.read(campusProvider).activeTab,
        CampusHubTab.opportunities,
      );

      notifier.selectTab(CampusHubTab.events);
      expect(container.read(campusProvider).activeTab, CampusHubTab.events);
    });

    test('toggleEventReminder persists remindedEventIds across tab switches',
        () async {
      final container = await createLoadedContainer();
      final notifier = container.read(campusProvider.notifier);
      final firstEventId = container.read(campusProvider).events.first.id;

      await notifier.toggleEventReminder(firstEventId);
      expect(
        container.read(campusProvider).isEventReminded(firstEventId),
        isTrue,
      );

      notifier.selectTab(CampusHubTab.askAlumni);
      notifier.selectTab(CampusHubTab.opportunities);
      notifier.selectTab(CampusHubTab.events);

      expect(
        container.read(campusProvider).isEventReminded(firstEventId),
        isTrue,
      );

      await notifier.toggleEventReminder(firstEventId);
      expect(
        container.read(campusProvider).isEventReminded(firstEventId),
        isFalse,
      );
    });

    test('submitAlumniQuestion rejects blank input and prepends valid questions',
        () async {
      final container = await createLoadedContainer();
      final notifier = container.read(campusProvider.notifier);
      final initialCount = container.read(campusProvider).questions.length;

      final rejected = await notifier.submitAlumniQuestion(
        topic: 'Placements',
        targetMentor: '2022 CSE',
        question: '   ',
      );
      expect(rejected, isFalse);
      expect(container.read(campusProvider).questions.length, initialCount);

      final accepted = await notifier.submitAlumniQuestion(
        topic: '',
        targetMentor: '',
        question: 'How early should we reach out for summer research referrals?',
      );
      expect(accepted, isTrue);

      final questions = container.read(campusProvider).questions;
      expect(questions.length, initialCount + 1);
      expect(
        questions.first.question,
        'How early should we reach out for summer research referrals?',
      );
      expect(questions.first.topic, 'General');
      expect(questions.first.targetMentor, 'NITW Alumni Panel');
      expect(questions.first.timeAgo, 'Just now');
    });

    test('toggleSavedOpportunity persists savedOpportunityIds across tab switches',
        () async {
      final container = await createLoadedContainer();
      final notifier = container.read(campusProvider.notifier);
      final firstOppId = container.read(campusProvider).opportunities.first.id;

      await notifier.toggleSavedOpportunity(firstOppId);
      expect(
        container.read(campusProvider).isOpportunitySaved(firstOppId),
        isTrue,
      );

      notifier.selectTab(CampusHubTab.events);
      notifier.selectTab(CampusHubTab.opportunities);

      expect(
        container.read(campusProvider).isOpportunitySaved(firstOppId),
        isTrue,
      );

      await notifier.toggleSavedOpportunity(firstOppId);
      expect(
        container.read(campusProvider).isOpportunitySaved(firstOppId),
        isFalse,
      );
    });

    test('event reminders toggle independently per event and update state cleanly',
        () async {
      final container = await createLoadedContainer();
      final notifier = container.read(campusProvider.notifier);
      final events = container.read(campusProvider).events;
      expect(events.length, greaterThanOrEqualTo(2));

      final firstId = events[0].id;
      final secondId = events[1].id;

      await notifier.toggleEventReminder(firstId);
      expect(container.read(campusProvider).isEventReminded(firstId), isTrue);
      expect(container.read(campusProvider).isEventReminded(secondId), isFalse);

      await notifier.toggleEventReminder(secondId);
      expect(container.read(campusProvider).isEventReminded(firstId), isTrue);
      expect(container.read(campusProvider).isEventReminded(secondId), isTrue);

      await notifier.toggleEventReminder(firstId);
      expect(container.read(campusProvider).isEventReminded(firstId), isFalse);
      expect(container.read(campusProvider).isEventReminded(secondId), isTrue);
    });

    test('disposing container while reminder or save request is in flight does not throw',
        () async {
      final backend = TestBackendBundle();
      final container = ProviderContainer(overrides: backend.overrides);
      await container.read(campusProvider.notifier).loadAll();

      final notifier = container.read(campusProvider.notifier);
      final eventId = container.read(campusProvider).events.first.id;
      final oppId = container.read(campusProvider).opportunities.first.id;

      final reminderFuture = notifier.toggleEventReminder(eventId);
      final saveFuture = notifier.toggleSavedOpportunity(oppId);
      container.dispose();

      await expectLater(reminderFuture, completes);
      await expectLater(saveFuture, completes);
    });

    test(
        'loads campus events even if opportunities/alumni fail and supports alternate DB payload shapes',
        () async {
      final storage = FakeTokenStorage();
      final adapter = _PartialFailureEventsAdapter(<String, dynamic>{
        'events': <Map<String, dynamic>>[
          <String, dynamic>{
            'event_id': 99,
            'name': 'SpringSpree Mainstage',
            'club_name': 'SAC NITW',
            'category': 'Cultural',
            'event_date': 'Fri, 20 Nov',
            'location': 'Main Auditorium',
            'time': '7:00 PM',
            'description': 'Opening night concert.',
            'rsvp_count': '450',
            'cover_image_url': '',
            'is_reminded': true,
          },
        ],
      });
      final dio = Dio(BaseOptions(baseUrl: 'https://test.local/api/v1'))
        ..httpClientAdapter = adapter;
      final client = ApiClient(
        tokenStorage: storage,
        baseUrl: 'https://test.local/api/v1',
        dioOverride: dio,
      );
      final container = ProviderContainer(
        overrides: [apiClientProvider.overrideWithValue(client)],
      );
      addTearDown(container.dispose);

      await container.read(campusProvider.notifier).loadAll();
      final state = container.read(campusProvider);

      expect(state.errorMessage, isNull);
      expect(state.events.length, 1);
      expect(state.events.first.id, '99');
      expect(state.events.first.title, 'SpringSpree Mainstage');
      expect(state.events.first.organizer, 'SAC NITW');
      expect(state.events.first.venueTimeLine, 'Main Auditorium · 7:00 PM');
      expect(state.events.first.attendeeCount, 450);
      expect(state.events.first.coverImageUrl, isNull);
      expect(state.isEventReminded('99'), isTrue);
    });

    test('surfaces errorMessage when /campus/events fails instead of masking it',
        () async {
      final storage = FakeTokenStorage();
      final adapter = _PartialFailureEventsAdapter(null, failEvents: true);
      final dio = Dio(BaseOptions(baseUrl: 'https://test.local/api/v1'))
        ..httpClientAdapter = adapter;
      final client = ApiClient(
        tokenStorage: storage,
        baseUrl: 'https://test.local/api/v1',
        dioOverride: dio,
      );
      final container = ProviderContainer(
        overrides: [apiClientProvider.overrideWithValue(client)],
      );
      addTearDown(container.dispose);

      await container.read(campusProvider.notifier).ensureLoaded();
      final state = container.read(campusProvider);

      expect(state.events, isEmpty);
      expect(state.errorMessage, 'Events service unavailable');
    });

    test('extractCampusEventLinks handles 0, 1, and multiple links with deduplication and labels',
        () {
      expect(
        extractCampusEventLinks(const <String?>[
          'Walk in directly at the main auditorium at 5 PM.',
        ]),
        isEmpty,
      );

      final single = extractCampusEventLinks(const <String?>[
        'Register here: https://forms.gle/abc123.',
      ]);
      expect(single.length, 1);
      expect(single.first.url, 'https://forms.gle/abc123');
      expect(single.first.label, 'Register here');

      final multiple = extractCampusEventLinks(const <String?>[
        'Apply at (https://unstop.com/hack-2026). Rules: https://drive.google.com/file/d/xyz/view!\nJoin www.devfolio.co/my-hack and mirror https://unstop.com/hack-2026/',
      ]);
      expect(multiple.length, 3);
      expect(multiple[0].url, 'https://unstop.com/hack-2026');
      expect(multiple[0].label, 'Apply');
      expect(multiple[1].url, 'https://drive.google.com/file/d/xyz/view');
      expect(multiple[1].label, 'Rules');
      expect(multiple[2].url, 'https://www.devfolio.co/my-hack');
      expect(multiple[2].label, 'Devfolio');
    });

    test('toggleSavedEvent persists full CampusEvent JSON locally without backend calls',
        () async {
      final memoryCache = PrefsLocalCacheStore(MemoryKeyValueBackend());
      final backend = TestBackendBundle();
      final container1 = ProviderContainer(
        overrides: [
          ...backend.overrides,
          localCacheStoreProvider.overrideWithValue(memoryCache),
        ],
      );
      await container1.read(campusProvider.notifier).loadAll();
      final event = container1.read(campusProvider).events.first;

      await container1.read(campusProvider.notifier).toggleSavedEvent(event);
      expect(container1.read(campusProvider).isEventSaved(event.id), isTrue);
      container1.dispose();

      // Re-create container reading only from local storage (no loadAll call).
      final container2 = ProviderContainer(
        overrides: [
          ...backend.overrides,
          localCacheStoreProvider.overrideWithValue(memoryCache),
        ],
      );
      addTearDown(container2.dispose);
      final restored = container2.read(campusProvider).savedEvents[event.id];
      expect(restored, isNotNull);
      expect(restored!.id, event.id);
      expect(restored.title, event.title);
      expect(restored.venueTimeLine, event.venueTimeLine);
      expect(restored.updates.length, event.updates.length);
      expect(restored.schedule.length, event.schedule.length);
      expect(restored.threadMessages.length, event.threadMessages.length);

      // Toggling again removes it from local storage.
      await container2.read(campusProvider.notifier).toggleSavedEvent(restored);
      expect(container2.read(campusProvider).isEventSaved(event.id), isFalse);
    });
  });
}
