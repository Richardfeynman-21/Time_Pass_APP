import 'dart:async';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trashly/core/demo/demo_backend_adapter.dart';
import 'package:trashly/core/network/api_client.dart';
import 'package:trashly/core/notifications/push_notification_service.dart';
import 'package:trashly/core/session/session_provider.dart';
import 'package:trashly/core/theme/app_theme.dart';
import 'package:trashly/features/auth/presentation/providers/auth_provider.dart';
import 'package:trashly/features/campus/presentation/providers/campus_provider.dart';
import 'package:trashly/features/confessions/presentation/providers/confession_provider.dart';
import 'package:trashly/features/connect/presentation/providers/connect_provider.dart';
import 'package:trashly/features/feed/domain/models/feed_models.dart';
import 'package:trashly/features/feed/presentation/providers/feed_provider.dart';
import 'package:trashly/features/messages/presentation/providers/messages_provider.dart';
import 'package:trashly/features/messages/presentation/widgets/mutual_reveal_sheet.dart';
import 'package:trashly/features/profile/presentation/providers/profile_provider.dart';
import 'package:trashly/features/thread/presentation/providers/thread_provider.dart';

import 'helpers/fake_api_client.dart';

class _DelayedRecordingAdapter implements HttpClientAdapter {
  _DelayedRecordingAdapter(
    this._inner, {
    this.delay = const Duration(milliseconds: 25),
    this.gatePath,
    this.gate,
  });

  final DemoBackendAdapter _inner;
  final Duration delay;
  final String? gatePath;
  final Completer<void>? gate;
  final List<String> requests = <String>[];

  int count(String methodAndPath) =>
      requests.where((entry) => entry == methodAndPath).length;

  int countMatching(String method, bool Function(String path) predicate) =>
      requests.where((entry) {
        final spaceIdx = entry.indexOf(' ');
        if (spaceIdx <= 0) return false;
        return entry.substring(0, spaceIdx) == method &&
            predicate(entry.substring(spaceIdx + 1));
      }).length;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add('${options.method.toUpperCase()} ${options.path}');
    if (gate != null && options.path == gatePath && !gate!.isCompleted) {
      await gate!.future;
    } else if (delay > Duration.zero) {
      await Future<void>.delayed(delay);
    }
    return _inner.fetch(options, requestStream, cancelFuture);
  }

  @override
  void close({bool force = false}) => _inner.close(force: force);
}

({
  TestBackendBundle backend,
  _DelayedRecordingAdapter recorder,
  ProviderContainer container,
}) _createHarness({
  bool authenticated = true,
  bool onboarded = true,
  Duration delay = const Duration(milliseconds: 25),
  String? gatePath,
  Completer<void>? gate,
}) {
  final backend = TestBackendBundle(
    authenticated: authenticated,
    onboarded: onboarded,
  );
  final recorder = _DelayedRecordingAdapter(
    backend.adapter,
    delay: delay,
    gatePath: gatePath,
    gate: gate,
  );
  final dio = Dio(BaseOptions(baseUrl: 'https://test.trashly.local/api/v1'))
    ..httpClientAdapter = recorder;
  final rawDio = Dio()..httpClientAdapter = recorder;
  final apiClient = ApiClient(
    tokenStorage: backend.tokenStorage,
    baseUrl: 'https://test.trashly.local/api/v1',
    dioOverride: dio,
    rawDioOverride: rawDio,
  );
  final overrides = <Override>[
    ...backend.overrides.where((o) => !o.toString().contains('ApiClient')),
    apiClientProvider.overrideWithValue(apiClient),
  ];
  final container = ProviderContainer(overrides: overrides);
  return (backend: backend, recorder: recorder, container: container);
}

void main() {
  group('Single-flight & duplicate request prevention', () {
    test('SessionNotifier deduplicates concurrent bootstrap and logout calls',
        () async {
      final h = _createHarness();
      addTearDown(h.container.dispose);

      final session = h.container.read(sessionProvider.notifier);
      await Future.wait<void>(<Future<void>>[
        session.bootstrap(),
        session.bootstrap(),
        session.bootstrap(),
      ]);
      expect(h.recorder.count('GET /auth/me'), 1);

      await Future.wait<void>(<Future<void>>[
        session.logout(),
        session.logout(),
        session.logout(),
      ]);
      expect(h.recorder.count('POST /auth/logout'), 1);
    });

    test('PushNotificationService deduplicates concurrent registerPushToken',
        () async {
      final h = _createHarness();
      addTearDown(h.container.dispose);

      final service = h.container.read(pushNotificationServiceProvider);
      service.setAuthenticated(true);

      final results = await Future.wait<bool>(<Future<bool>>[
        service.registerPushToken(
          'fcm-tok-concurrent',
          platformOverride: 'android',
        ),
        service.registerPushToken(
          'fcm-tok-concurrent',
          platformOverride: 'android',
        ),
        service.registerPushToken(
          'fcm-tok-concurrent',
          platformOverride: 'android',
        ),
      ]);
      expect(results, everyElement(isTrue));
      expect(h.recorder.count('POST /users/me/devices'), 1);
    });

    test(
        'AuthNotifier preserves quickPickHandles across session updates and deduplicates handle requests',
        () async {
      final h = _createHarness(authenticated: false, onboarded: false);
      addTearDown(h.container.dispose);

      final auth = h.container.read(authProvider.notifier);
      await Future.wait<void>(<Future<void>>[
        auth.loadHandleSuggestions(),
        auth.loadHandleSuggestions(),
        auth.loadHandleSuggestions(),
      ]);
      expect(h.recorder.count('GET /users/handles/suggestions'), 1);

      final loadedHandles = h.container.read(authProvider).quickPickHandles;
      expect(loadedHandles, isNotEmpty);

      // Session state update should not rebuild AuthNotifier or wipe handles.
      h.container.read(sessionProvider.notifier).setUnreadConnectCount(3);
      expect(
        h.container.read(authProvider).quickPickHandles,
        loadedHandles,
      );

      h.recorder.requests.clear();
      await Future.wait<void>(<Future<void>>[
        auth.regenerateHandle(),
        auth.regenerateHandle(),
      ]);
      expect(h.recorder.count('GET /users/handles/suggestions'), 1);

      await Future.wait<String?>(<Future<String?>>[
        auth.submitAlumniVerification(
          graduationYear: '2022',
          rollNumber: '19CS1001',
        ),
        auth.submitAlumniVerification(
          graduationYear: '2022',
          rollNumber: '19CS1001',
        ),
      ]);
      expect(h.recorder.count('POST /auth/alumni/verify'), 1);
    });

    test('FeedNotifier & FeedSearchNotifier deduplicate concurrent calls',
        () async {
      final h = _createHarness();
      addTearDown(h.container.dispose);

      final feed = h.container.read(feedProvider.notifier);
      await feed.loadFeed();
      final pollPost = h.container.read(feedProvider).posts.firstWhere(
            (p) => p.poll != null,
          );
      final optionId = pollPost.poll!.options.first.id;

      await Future.wait<String?>(<Future<String?>>[
        feed.votePoll(pollPost.id, optionId),
        feed.votePoll(pollPost.id, optionId),
      ]);
      expect(
        h.recorder.count('POST /posts/${pollPost.id}/poll/vote'),
        1,
      );

      await Future.wait<String?>(<Future<String?>>[
        feed.createPost(
          kind: FeedPostKind.standard,
          title: 'First post',
          body: 'Unique body content here.',
        ),
        feed.createPost(
          kind: FeedPostKind.standard,
          title: 'First post',
          body: 'Unique body content here.',
        ),
      ]);
      expect(h.recorder.count('POST /posts'), 1);

      final search = h.container.read(feedSearchProvider.notifier);
      await Future.wait<void>(<Future<void>>[
        search.ensureDiscoveryLoaded(),
        search.ensureDiscoveryLoaded(),
        search.ensureDiscoveryLoaded(),
      ]);
      expect(h.recorder.count('GET /search/discovery'), 1);
      expect(h.recorder.count('GET /users/me/recent-searches'), 1);

      await Future.wait<void>(<Future<void>>[
        search.selectRecentOrTrending('#SpringSpree26'),
        search.selectRecentOrTrending('#SpringSpree26'),
      ]);
      expect(h.recorder.count('POST /users/me/recent-searches'), 1);
    });

    test('ThreadDirectoryNotifier deduplicates concurrent mutations', () async {
      final h = _createHarness();
      addTearDown(h.container.dispose);

      final threads = h.container.read(threadDirectoryProvider.notifier);
      await threads.loadThread('1');
      final thread = h.container.read(threadDirectoryProvider).threadForId('1')!;
      final optionId = thread.poll!.options.first.id;

      await Future.wait<String?>(<Future<String?>>[
        threads.votePoll('1', optionId),
        threads.votePoll('1', optionId),
      ]);
      expect(h.recorder.count('POST /posts/1/poll/vote'), 1);

      await Future.wait<String?>(<Future<String?>>[
        threads.reportThread('1'),
        threads.reportThread('1'),
      ]);
      expect(h.recorder.count('POST /posts/1/report'), 1);
    });

    test('ConfessionsNotifier deduplicates publish and guess submissions',
        () async {
      final h = _createHarness();
      addTearDown(h.container.dispose);

      final confessions = h.container.read(confessionsProvider.notifier);
      await confessions.loadConfessions();
      final targetId =
          h.container.read(confessionsProvider).confessions.first.id;

      await Future.wait<String?>(<Future<String?>>[
        confessions.publishConfession(
          body: 'Late night coffee club at C-block',
          postWithoutClues: true,
        ),
        confessions.publishConfession(
          body: 'Late night coffee club at C-block',
          postWithoutClues: true,
        ),
      ]);
      expect(h.recorder.count('POST /confessions'), 1);

      await Future.wait<String?>(<Future<String?>>[
        confessions.submitGuess(
          confessionId: targetId,
          rawGuess: '@coffee_at_2am',
        ),
        confessions.submitGuess(
          confessionId: targetId,
          rawGuess: '@coffee_at_2am',
        ),
      ]);
      expect(h.recorder.count('POST /confessions/$targetId/guesses'), 1);
    });

    test('ConnectNotifier deduplicates loadRequests, pass, and resetDeck',
        () async {
      final h = _createHarness();
      addTearDown(h.container.dispose);

      final connect = h.container.read(connectProvider.notifier);
      await connect.loadDeck();
      final activeId = h.container.read(connectProvider).activeProfile!.id;

      h.recorder.requests.clear();

      await Future.wait<void>(<Future<void>>[
        connect.loadRequests(),
        connect.loadRequests(),
      ]);
      expect(h.recorder.count('GET /connect/requests'), 1);

      await Future.wait<Object?>(<Future<Object?>>[
        connect.passActiveProfile(),
        connect.passActiveProfile(),
      ]);
      expect(h.recorder.count('POST /connect/profiles/$activeId/pass'), 1);

      await Future.wait<void>(<Future<void>>[
        connect.resetDeck(),
        connect.resetDeck(),
      ]);
      expect(h.recorder.count('POST /connect/deck/reset'), 1);
    });

    test('CampusNotifier deduplicates loadAll, reminder, and alumni questions',
        () async {
      final h = _createHarness();
      addTearDown(h.container.dispose);

      final campus = h.container.read(campusProvider.notifier);
      await Future.wait<void>(<Future<void>>[
        campus.loadAll(),
        campus.loadAll(),
      ]);
      expect(h.recorder.count('GET /campus/events'), 1);

      final eventId = h.container.read(campusProvider).events.first.id;
      await Future.wait<String?>(<Future<String?>>[
        campus.toggleEventReminder(eventId),
        campus.toggleEventReminder(eventId),
      ]);
      expect(
        h.recorder.countMatching(
          'POST',
          (path) => path == '/campus/events/$eventId/reminder',
        ),
        1,
      );

      await Future.wait<bool>(<Future<bool>>[
        campus.submitAlumniQuestion(
          topic: 'Placements',
          targetMentor: 'NITW Alumni Panel',
          question: 'How to prepare for system design interviews?',
        ),
        campus.submitAlumniQuestion(
          topic: 'Placements',
          targetMentor: 'NITW Alumni Panel',
          question: 'How to prepare for system design interviews?',
        ),
      ]);
      expect(h.recorder.count('POST /campus/alumni/questions'), 1);
    });

    test(
        'MessagesNotifier deduplicates markConversationRead, reveal, and leave',
        () async {
      final h = _createHarness();
      addTearDown(h.container.dispose);

      final messages = h.container.read(messagesProvider.notifier);
      await messages.loadInbox();
      expect(
        h.container.read(messagesProvider).conversationById('1')!.unreadCount,
        1,
      );

      // Opening chat concurrently or already-read does not emit duplicate POSTs.
      await Future.wait<void>(<Future<void>>[
        messages.markConversationRead('1'),
        messages.markConversationRead('1'),
      ]);
      expect(h.recorder.count('POST /chats/1/read'), 1);

      await messages.markConversationRead('1');
      expect(h.recorder.count('POST /chats/1/read'), 1);

      await Future.wait<String?>(<Future<String?>>[
        messages.requestMutualReveal('1'),
        messages.requestMutualReveal('1'),
      ]);
      expect(h.recorder.count('POST /chats/1/reveal'), 1);

      await Future.wait<String?>(<Future<String?>>[
        messages.leaveConversation('3'),
        messages.leaveConversation('3'),
      ]);
      expect(h.recorder.count('DELETE /chats/3'), 1);
    });

    test(
        'ProfileNotifier deduplicates refreshProfile, updateHandle, feedback, deleteAccount',
        () async {
      final h = _createHarness();
      addTearDown(h.container.dispose);

      final profile = h.container.read(profileProvider.notifier);
      await Future.wait<String?>(<Future<String?>>[
        profile.refreshProfile(),
        profile.refreshProfile(),
        profile.refreshProfile(),
      ]);
      expect(h.recorder.count('GET /users/me'), 1);

      await Future.wait<String?>(<Future<String?>>[
        profile.updateHandle('new_handle_26'),
        profile.updateHandle('new_handle_26'),
      ]);
      expect(h.recorder.count('PATCH /users/me/handle'), 1);

      await Future.wait<String?>(<Future<String?>>[
        profile.submitFeedback('Great app!'),
        profile.submitFeedback('Great app!'),
      ]);
      expect(h.recorder.count('POST /support/feedback'), 1);

      await Future.wait<String?>(<Future<String?>>[
        profile.deleteAccount(),
        profile.deleteAccount(),
      ]);
      expect(h.recorder.count('DELETE /users/me'), 1);
    });

    testWidgets(
        'MutualRevealSheet double-tap triggers only a single reveal request',
        (tester) async {
      final revealGate = Completer<void>();
      final backend = TestBackendBundle();
      final recorder = _DelayedRecordingAdapter(
        backend.adapter,
        delay: Duration.zero,
        gatePath: '/chats/1/reveal',
        gate: revealGate,
      );
      final dio = Dio(BaseOptions(baseUrl: 'https://test.trashly.local/api/v1'))
        ..httpClientAdapter = recorder;
      final rawDio = Dio()..httpClientAdapter = recorder;
      final apiClient = ApiClient(
        tokenStorage: backend.tokenStorage,
        baseUrl: 'https://test.trashly.local/api/v1',
        dioOverride: dio,
        rawDioOverride: rawDio,
      );
      final overrides = <Override>[
        ...backend.overrides.where((o) => !o.toString().contains('ApiClient')),
        apiClientProvider.overrideWithValue(apiClient),
      ];

      late ProviderContainer container;
      await tester.pumpWidget(
        ProviderScope(
          overrides: overrides,
          child: MaterialApp(
            theme: TrashlyTheme.light,
            home: Builder(
              builder: (context) {
                container = ProviderScope.containerOf(context);
                return const Scaffold(body: MutualRevealSheet(chatId: '1'));
              },
            ),
          ),
        ),
      );
      await tester.runAsync(
        () => container.read(messagesProvider.notifier).loadInbox(),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      final button = find.text('Request Mutual Reveal');
      await tester.tap(button);
      await tester.pump();
      await tester.tap(button, warnIfMissed: false);
      await tester.pump();

      revealGate.complete();
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      });
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(recorder.count('POST /chats/1/reveal'), 1);
      expect(tester.takeException(), isNull);
    });
  });
}
