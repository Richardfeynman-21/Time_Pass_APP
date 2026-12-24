import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:trashly/core/cache/local_cache_store.dart';
import 'package:trashly/core/media/audio_playback_adapter.dart';
import 'package:trashly/core/network/api_client.dart';
import 'package:trashly/core/network/realtime_service.dart';
import 'package:trashly/core/storage/token_storage.dart';
import 'package:trashly/features/audio/presentation/providers/audio_provider.dart';
import 'package:trashly/features/auth/presentation/providers/auth_provider.dart';
import 'package:trashly/features/campus/domain/models/campus_models.dart';
import 'package:trashly/features/campus/presentation/providers/campus_provider.dart';

import '../../helpers/fake_api_client.dart';

class _RecordingAdapter implements HttpClientAdapter {
  _RecordingAdapter(this._inner);

  final HttpClientAdapter _inner;
  final List<String> requests = <String>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) {
    requests.add('${options.method} ${options.uri.path}');
    return _inner.fetch(options, requestStream, cancelFuture);
  }

  @override
  void close({bool force = false}) => _inner.close(force: force);
}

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

    test('extractCampusEventLinks handles 0, 1, multiple links, schemes, parens, generic prefixes, and deduplication',
        () {
      expect(
        extractCampusEventLinks(const <String?>[
          null,
          '',
          '   ',
          'Walk in directly at the main auditorium at 5 PM.',
          'Email test@example.com or call tel:+919999999999 or javascript:alert(1) or mailto:a@b.com',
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
        'Apply at (https://unstop.com/hack-2026). Rules: https://drive.google.com/file/d/xyz/view!\nJoin www.devfolio.co/my-hack and mirror https://unstop.com/hack-2026/\nDocs: http://en.wikipedia.org/wiki/Foo_(bar)\nClick here: https://meet.google.com/abc-defg-hij',
      ]);
      expect(multiple.length, 5);
      expect(multiple[0].url, 'https://unstop.com/hack-2026');
      expect(multiple[0].label, 'Apply');
      expect(multiple[1].url, 'https://drive.google.com/file/d/xyz/view');
      expect(multiple[1].label, 'Rules');
      expect(multiple[2].url, 'https://www.devfolio.co/my-hack');
      expect(multiple[2].label, 'Devfolio');
      expect(multiple[3].url, 'http://en.wikipedia.org/wiki/Foo_(bar)');
      expect(multiple[3].label, 'Docs');
      expect(multiple[4].url, 'https://meet.google.com/abc-defg-hij');
      expect(multiple[4].label, 'Google Meet');

      // Cross-field deduplication across releaseNote, subtitle, and pinnedNotice.
      const crossFieldEvent = CampusEvent(
        id: 'ev_dedupe',
        organizer: 'Club',
        categoryTag: 'Event',
        dateLabel: 'Mon',
        title: 'Dedupe Test',
        venueTimeLine: 'Hall · 5 PM',
        attendeeCount: 1,
        attendeeVerb: 'going',
        releaseNote: 'Form: https://forms.gle/same/',
        subtitle: 'Mirror: https://forms.gle/same',
        pinnedNotice: 'Extra: https://unstop.com/extra',
      );
      expect(
        crossFieldEvent.descriptionLinks.map((l) => l.url).toList(),
        <String>['https://forms.gle/same/', 'https://unstop.com/extra'],
      );
    });

    test('toggleSavedEvent persists full CampusEvent JSON locally with zero backend calls',
        () async {
      final memoryCache = PrefsLocalCacheStore(MemoryKeyValueBackend());
      final backend = TestBackendBundle();
      final recorder = _RecordingAdapter(backend.adapter);
      final dio = Dio(BaseOptions(baseUrl: 'https://test.trashly.local/api/v1'))
        ..httpClientAdapter = recorder;
      final recordingClient = ApiClient(
        tokenStorage: backend.tokenStorage,
        baseUrl: 'https://test.trashly.local/api/v1',
        dioOverride: dio,
      );

      final baseOverrides = <Override>[
        tokenStorageProvider.overrideWithValue(backend.tokenStorage),
        apiClientProvider.overrideWithValue(recordingClient),
        realtimeServiceProvider.overrideWithValue(backend.realtimeService),
        audioCaptureAdapterProvider.overrideWithValue(backend.audioCapture),
        audioPlaybackAdapterFactoryProvider
            .overrideWithValue(() => backend.audioPlayback),
        oauthServiceProvider.overrideWithValue(backend.oauthService),
        localCacheStoreProvider.overrideWithValue(memoryCache),
      ];

      final container1 = ProviderContainer(overrides: baseOverrides);
      await container1.read(campusProvider.notifier).loadAll();
      final event = container1.read(campusProvider).events.first;
      recorder.requests.clear();

      // Empty event id is ignored without persisting or calling backend.
      await container1.read(campusProvider.notifier).toggleSavedEvent(
            event.copyWith(id: ''),
          );
      expect(container1.read(campusProvider).savedEvents, isEmpty);
      expect(recorder.requests, isEmpty);

      await container1.read(campusProvider.notifier).toggleSavedEvent(event);
      expect(container1.read(campusProvider).isEventSaved(event.id), isTrue);
      expect(recorder.requests, isEmpty);
      container1.dispose();

      // Re-create container reading only from local storage (no loadAll call).
      final container2 = ProviderContainer(overrides: baseOverrides);
      addTearDown(container2.dispose);
      final restored = container2.read(campusProvider).savedEvents[event.id];
      expect(restored, isNotNull);
      expect(restored!.id, event.id);
      expect(restored.organizer, event.organizer);
      expect(restored.isOfficial, event.isOfficial);
      expect(restored.isVerifiedOrganizer, event.isVerifiedOrganizer);
      expect(restored.lifecycle, event.lifecycle);
      expect(restored.isUpdated, event.isUpdated);
      expect(restored.isWaitlist, event.isWaitlist);
      expect(restored.title, event.title);
      expect(restored.venueTimeLine, event.venueTimeLine);
      expect(restored.releaseNote, event.releaseNote);
      expect(restored.pinnedNotice, event.pinnedNotice);
      expect(restored.coverImageUrl, event.coverImageUrl);
      expect(restored.attendeeCount, event.attendeeCount);
      expect(restored.attendeeVerb, event.attendeeVerb);
      expect(restored.updates.length, event.updates.length);
      if (event.updates.isNotEmpty) {
        expect(restored.updates.first.tag, event.updates.first.tag);
        expect(restored.updates.first.message, event.updates.first.message);
        expect(restored.updates.first.timestamp, event.updates.first.timestamp);
      }
      expect(restored.schedule.length, event.schedule.length);
      if (event.schedule.isNotEmpty) {
        expect(restored.schedule.first.title, event.schedule.first.title);
        expect(restored.schedule.first.speaker, event.schedule.first.speaker);
      }
      expect(restored.threadMessages.length, event.threadMessages.length);
      if (event.threadMessages.isNotEmpty) {
        expect(
          restored.threadMessages.first.body,
          event.threadMessages.first.body,
        );
        expect(
          restored.threadMessages.first.replies.length,
          event.threadMessages.first.replies.length,
        );
        if (event.threadMessages.first.replies.isNotEmpty) {
          expect(
            restored.threadMessages.first.replies.first.body,
            event.threadMessages.first.replies.first.body,
          );
        }
      }
      expect(recorder.requests, isEmpty);

      // Toggling again removes it from local storage with zero backend calls.
      await container2.read(campusProvider.notifier).toggleSavedEvent(restored);
      expect(container2.read(campusProvider).isEventSaved(event.id), isFalse);
      expect(recorder.requests, isEmpty);
    });

    test('loadAll refreshes existing saved events from server and retains removed ones',
        () async {
      final memoryCache = PrefsLocalCacheStore(MemoryKeyValueBackend());
      final initialSaved = <Map<String, dynamic>>[
        const CampusEvent(
          id: 'ev_kept',
          organizer: 'Robotics Club',
          categoryTag: 'Workshop',
          dateLabel: 'Mon, 10 Nov',
          title: 'Old Title',
          venueTimeLine: 'Hall A · 5:00 PM',
          attendeeCount: 10,
          attendeeVerb: 'going',
        ).toJson(),
        const CampusEvent(
          id: 'ev_removed',
          organizer: 'Music Club',
          categoryTag: 'Concert',
          dateLabel: 'Tue, 11 Nov',
          title: 'Removed From Backend',
          venueTimeLine: 'Audi · 7:00 PM',
          attendeeCount: 55,
          attendeeVerb: 'going',
        ).toJson(),
      ];
      await memoryCache.writeJson('saved_campus_events_v1', initialSaved);

      final adapter = _PartialFailureEventsAdapter(<String, dynamic>{
        'items': <Map<String, dynamic>>[
          <String, dynamic>{
            'id': 'ev_kept',
            'organizer': 'Robotics Club',
            'category_tag': 'Workshop',
            'date_label': 'Mon, 10 Nov',
            'title': 'Updated Title From Server',
            'venue_time_line': 'Hall B · 6:00 PM',
            'attendee_count': 42,
            'attendee_verb': 'going',
          },
        ],
      });
      final dio = Dio(BaseOptions(baseUrl: 'https://test.trashly.local/api/v1'))
        ..httpClientAdapter = adapter;
      final client = ApiClient(
        tokenStorage: FakeTokenStorage(),
        baseUrl: 'https://test.trashly.local/api/v1',
        dioOverride: dio,
      );

      final container = ProviderContainer(
        overrides: [
          apiClientProvider.overrideWithValue(client),
          localCacheStoreProvider.overrideWithValue(memoryCache),
        ],
      );
      addTearDown(container.dispose);

      await container.read(campusProvider.notifier).loadAll();
      final saved = container.read(campusProvider).savedEvents;
      expect(saved.keys, containsAll(<String>['ev_kept', 'ev_removed']));
      expect(saved['ev_kept']!.title, 'Updated Title From Server');
      expect(saved['ev_kept']!.attendeeCount, 42);
      expect(saved['ev_removed']!.title, 'Removed From Backend');

      // Persisted cache reflects the refreshed title while keeping ev_removed.
      final persisted = memoryCache.readJson<List<dynamic>>(
        'saved_campus_events_v1',
        parser: (d) => d as List<dynamic>,
      )!;
      final persistedById = <String, Map<String, dynamic>>{
        for (final raw in persisted.value.whereType<Map>())
          raw['id'].toString(): Map<String, dynamic>.from(raw),
      };
      expect(persistedById['ev_kept']!['title'], 'Updated Title From Server');
      expect(persistedById['ev_removed']!['title'], 'Removed From Backend');
    });

    test('corrupted saved_campus_events_v1 cache is ignored safely', () async {
      final memoryCache = PrefsLocalCacheStore(MemoryKeyValueBackend());
      await memoryCache.writeJson(
        'saved_campus_events_v1',
        <String, dynamic>{'unexpected': 'map'},
      );
      final backend = TestBackendBundle();
      final container = ProviderContainer(
        overrides: [
          ...backend.overrides,
          localCacheStoreProvider.overrideWithValue(memoryCache),
        ],
      );
      addTearDown(container.dispose);
      expect(container.read(campusProvider).savedEvents, isEmpty);
    });

    test('CampusOpportunity.fromJson parses apply_url, selection_process, important_dates, and deduplicates portalLinks',
        () {
      final opp = CampusOpportunity.fromJson(const <String, dynamic>{
        'id': 'opp_json_1',
        'organization': 'Placement Cell',
        'role_title': 'ML Intern',
        'type_badge': 'Internship',
        'deadline': 'Closes in 3 days',
        'stipend_or_perk': '₹50,000 / month',
        'eligibility': 'CSE · 8.0+',
        'apply_url': 'https://portal.example.edu/apply/',
        'description':
            'Apply via https://portal.example.edu/apply and read https://docs.example.edu/guide.',
        'selection_process': <String>['OA', '  ', 'Interview'],
        'important_dates': <Map<String, dynamic>>[
          <String, dynamic>{
            'label': 'Deadline',
            'date_label': '26 Jan',
            'time_label': '11:59 PM',
          },
          <String, dynamic>{
            'label': '',
            'date_label': 'Invalid',
          },
        ],
      });

      expect(opp.applyUrl, 'https://portal.example.edu/apply/');
      expect(opp.selectionProcess, <String>['OA', 'Interview']);
      expect(opp.importantDates.length, 1);
      expect(opp.importantDates.first.label, 'Deadline');
      expect(opp.importantDates.first.dateLabel, '26 Jan');
      expect(opp.importantDates.first.timeLabel, '11:59 PM');
      expect(
        opp.portalLinks.map((l) => l.url).toList(),
        <String>[
          'https://portal.example.edu/apply/',
          'https://docs.example.edu/guide',
        ],
      );
    });

    test('filteredEvents sorts upcoming first, then live, then completed while preserving group order and priorityEvents order',
        () {
      CampusEvent makeEvent(String id, CampusEventLifecycle lifecycle) {
        return CampusEvent(
          id: id,
          organizer: 'Student Council',
          categoryTag: 'Campus',
          lifecycle: lifecycle,
          dateLabel: 'Mon, 10 Nov',
          title: 'Event $id',
          venueTimeLine: 'Auditorium · 6:00 PM',
          attendeeCount: 10,
          attendeeVerb: 'going',
        );
      }

      final state = CampusState(
        events: <CampusEvent>[
          makeEvent('completed_1', CampusEventLifecycle.completed),
          makeEvent('live_1', CampusEventLifecycle.live),
          makeEvent('upcoming_1', CampusEventLifecycle.upcoming),
          makeEvent('completed_2', CampusEventLifecycle.completed),
          makeEvent('upcoming_2', CampusEventLifecycle.upcoming),
          makeEvent('live_2', CampusEventLifecycle.live),
        ],
        priorityEventIds: const <String>[
          'completed_1',
          'live_1',
          'upcoming_2',
        ],
        questions: const <AlumniQuestion>[],
        opportunities: const <CampusOpportunity>[],
      );

      expect(
        state.filteredEvents.map((e) => e.id).toList(),
        <String>[
          'upcoming_1',
          'upcoming_2',
          'live_1',
          'live_2',
          'completed_1',
          'completed_2',
        ],
      );

      // Status filters still return only matching events in stable order.
      expect(
        state
            .copyWith(eventStatusFilter: CampusEventStatusFilter.live)
            .filteredEvents
            .map((e) => e.id)
            .toList(),
        <String>['live_1', 'live_2'],
      );
      expect(
        state
            .copyWith(eventStatusFilter: CampusEventStatusFilter.upcoming)
            .filteredEvents
            .map((e) => e.id)
            .toList(),
        <String>['upcoming_1', 'upcoming_2'],
      );
      expect(
        state
            .copyWith(eventStatusFilter: CampusEventStatusFilter.completed)
            .filteredEvents
            .map((e) => e.id)
            .toList(),
        <String>['completed_1', 'completed_2'],
      );

      // Backend priority_event_ids contract remains untouched.
      expect(
        state.priorityEvents.map((e) => e.id).toList(),
        <String>['completed_1', 'live_1', 'upcoming_2'],
      );
    });
  });
}
