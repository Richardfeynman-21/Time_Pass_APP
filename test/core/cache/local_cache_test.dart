import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:trashly/core/cache/disk_image_cache.dart';
import 'package:trashly/core/cache/local_cache_store.dart';
import 'package:trashly/core/media/media_upload_service.dart';
import 'package:trashly/core/network/api_client.dart';
import 'package:trashly/core/session/session_provider.dart';
import 'package:trashly/features/confessions/presentation/providers/confession_provider.dart';
import 'package:trashly/features/connect/presentation/providers/connect_provider.dart';
import 'package:trashly/features/feed/domain/models/feed_models.dart';
import 'package:trashly/features/feed/presentation/providers/feed_provider.dart';
import 'package:trashly/features/messages/presentation/providers/messages_provider.dart';
import 'package:trashly/features/profile/presentation/providers/my_activity_provider.dart';
import 'package:trashly/features/profile/presentation/providers/profile_provider.dart';
import 'package:trashly/features/thread/presentation/providers/thread_provider.dart';

import '../../helpers/fake_api_client.dart';

class _RecordingHttpAdapter implements HttpClientAdapter {
  _RecordingHttpAdapter(this._inner);

  final HttpClientAdapter _inner;
  final List<String> calls = <String>[];

  int countPath(String path) =>
      calls.where((entry) => entry == path).length;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) {
    calls.add('${options.method.toUpperCase()} ${options.uri.path}');
    return _inner.fetch(options, requestStream, cancelFuture);
  }

  @override
  void close({bool force = false}) => _inner.close(force: force);
}

class _DelayedHttpAdapter implements HttpClientAdapter {
  _DelayedHttpAdapter(this._inner, {required this.gatePath, required this.gate});

  final HttpClientAdapter _inner;
  final String gatePath;
  final Completer<void> gate;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    if (options.path == gatePath && !gate.isCompleted) {
      await gate.future;
    }
    return _inner.fetch(options, requestStream, cancelFuture);
  }

  @override
  void close({bool force = false}) => _inner.close(force: force);
}

void main() {
  group('PrefsLocalCacheStore', () {
    test('enforces TTL, user-scope isolation, and clearUserCaches', () async {
      var nowMs = 1000;
      final backend = MemoryKeyValueBackend();
      final store = PrefsLocalCacheStore(backend, nowMsProvider: () => nowMs);

      store.setUserScope('alice@student.nitw.ac.in');
      await store.writeJson('feed_page1_all', <String, dynamic>{'v': 1});
      await store.writeJson(
        'deck_presets',
        <String, dynamic>{'global': true},
        userScoped: false,
      );

      final fresh = store.readJson<Map<String, dynamic>>(
        'feed_page1_all',
        maxAge: const Duration(seconds: 10),
        parser: (d) => Map<String, dynamic>.from(d as Map),
      );
      expect(fresh, isNotNull);
      expect(fresh!.isExpired, isFalse);
      expect(fresh.value['v'], 1);

      // Advance clock past TTL -> marked expired but still returned for SWR.
      nowMs += 20000;
      final stale = store.readJson<Map<String, dynamic>>(
        'feed_page1_all',
        maxAge: const Duration(seconds: 10),
        parser: (d) => Map<String, dynamic>.from(d as Map),
      );
      expect(stale, isNotNull);
      expect(stale!.isExpired, isTrue);

      // Switch user -> isolated from Alice's data, still sees global data.
      store.setUserScope('bob@student.nitw.ac.in');
      expect(
        store.readJson<Map<String, dynamic>>(
          'feed_page1_all',
          parser: (d) => Map<String, dynamic>.from(d as Map),
        ),
        isNull,
      );
      expect(
        store.readJson<Map<String, dynamic>>(
          'deck_presets',
          userScoped: false,
          parser: (d) => Map<String, dynamic>.from(d as Map),
        ),
        isNotNull,
      );

      // Clear Alice's caches while preserving global cache.
      store.setUserScope('alice@student.nitw.ac.in');
      await store.clearUserCaches();
      expect(
        store.readJson<Map<String, dynamic>>(
          'feed_page1_all',
          parser: (d) => Map<String, dynamic>.from(d as Map),
        ),
        isNull,
      );
      expect(
        store.readJson<Map<String, dynamic>>(
          'deck_presets',
          userScoped: false,
          parser: (d) => Map<String, dynamic>.from(d as Map),
        ),
        isNotNull,
      );
    });

    test('evicts least-recently-used entries beyond maxEntries', () async {
      final store = PrefsLocalCacheStore(MemoryKeyValueBackend());
      store.setUserScope('alice');

      await store.writeLruEntry('threads', 't1', {'id': 't1'}, maxEntries: 2);
      await store.writeLruEntry('threads', 't2', {'id': 't2'}, maxEntries: 2);

      // Touch t1 so t2 becomes the LRU item.
      final t1 = store.readLruEntry<Map<String, dynamic>>(
        'threads',
        't1',
        parser: (d) => Map<String, dynamic>.from(d as Map),
      );
      expect(t1?.value['id'], 't1');

      await store.writeLruEntry('threads', 't3', {'id': 't3'}, maxEntries: 2);

      expect(
        store.readLruEntry<Map<String, dynamic>>(
          'threads',
          't1',
          parser: (d) => Map<String, dynamic>.from(d as Map),
        ),
        isNotNull,
      );
      expect(
        store.readLruEntry<Map<String, dynamic>>(
          'threads',
          't2',
          parser: (d) => Map<String, dynamic>.from(d as Map),
        ),
        isNull,
      );
      expect(
        store.readLruEntry<Map<String, dynamic>>(
          'threads',
          't3',
          parser: (d) => Map<String, dynamic>.from(d as Map),
        ),
        isNotNull,
      );
    });
  });

  group('DiskImageCache', () {
    test('strips volatile S3/R2 signature params and evicts LRU bytes', () async {
      final tempDir = await Directory.systemTemp.createTemp('trashly_img_test_');
      addTearDown(() async {
        if (tempDir.existsSync()) await tempDir.delete(recursive: true);
      });

      final cache = DiskImageCache(
        directoryProvider: () async => tempDir,
        maxBytes: 1500,
        maxEntries: 5,
        enableDiskPersistence: true,
      );

      final k1 = cache.cacheKeyForUrl(
        'https://cdn.trashly.me/a.jpg?X-Amz-Signature=abc&X-Amz-Date=2026',
      );
      final k2 = cache.cacheKeyForUrl(
        'https://cdn.trashly.me/a.jpg?X-Amz-Signature=xyz&X-Amz-Date=2027',
      );
      final kVariant = cache.cacheKeyForUrl(
        'https://cdn.trashly.me/a.jpg?w=720&X-Amz-Signature=xyz',
      );
      expect(k1, equals(k2));
      expect(k1, isNot(equals(kVariant)));

      await cache.putBytes('https://cdn.trashly.me/1.jpg', Uint8List(700));
      await cache.putBytes('https://cdn.trashly.me/2.jpg', Uint8List(700));
      expect(cache.totalBytes, 1400);
      expect(cache.entryCount, 2);

      // Touch 1.jpg so 2.jpg is evicted when 3.jpg (700 B) arrives (total > 1500).
      final hit1 = await cache.getCachedBytes('https://cdn.trashly.me/1.jpg');
      expect(hit1?.length, 700);

      await cache.putBytes('https://cdn.trashly.me/3.jpg', Uint8List(700));
      expect(cache.totalBytes, lessThanOrEqualTo(1500));
      expect(await cache.getCachedBytes('https://cdn.trashly.me/2.jpg'), isNull);
      expect(await cache.getCachedBytes('https://cdn.trashly.me/1.jpg'), isNotNull);
      expect(await cache.getCachedBytes('https://cdn.trashly.me/3.jpg'), isNotNull);

      await cache.clear();
      expect(cache.totalBytes, 0);
      expect(cache.entryCount, 0);
    });
  });

  group('Provider SWR Caching & Logout Clearing', () {
    test('Feed & Thread hydrate from disk cache immediately and wipe on logout',
        () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final prefs = await SharedPreferences.getInstance();

      // Run 1: Populate cache from backend, then dispose container (simulates app kill).
      final backend1 = TestBackendBundle(authenticated: true, onboarded: true);
      final container1 = ProviderContainer(
        overrides: <Override>[
          sharedPreferencesProvider.overrideWithValue(prefs),
          ...backend1.overrides,
        ],
      );
      await container1.read(sessionProvider.notifier).bootstrap();
      await container1.read(feedProvider.notifier).loadFeed();
      final firstPostId = container1.read(feedProvider).posts.first.id;
      await container1.read(threadDirectoryProvider.notifier).loadThread(firstPostId);
      await container1.read(messagesProvider.notifier).loadInbox();
      expect(container1.read(feedProvider).posts, isNotEmpty);
      expect(
        container1.read(threadDirectoryProvider).threadForId(firstPostId)?.comments,
        isNotEmpty,
      );
      container1.dispose();

      // Wait briefly for unawaited cache writes to flush to SharedPreferences.
      await Future<void>.delayed(const Duration(milliseconds: 20));

      // Run 2: Cold restart with gated network -> cached session, feed, and thread
      // must hydrate immediately before network responds.
      final gate = Completer<void>();
      final backend2 = TestBackendBundle(authenticated: true, onboarded: true);
      final gatedAdapter = _DelayedHttpAdapter(
        backend2.adapter,
        gatePath: '/feed',
        gate: gate,
      );
      final dio = Dio(BaseOptions(baseUrl: 'https://test.trashly.local/api/v1'))
        ..httpClientAdapter = gatedAdapter;
      final apiClient = ApiClient(
        tokenStorage: backend2.tokenStorage,
        baseUrl: 'https://test.trashly.local/api/v1',
        dioOverride: dio,
      );

      final container2 = ProviderContainer(
        overrides: <Override>[
          sharedPreferencesProvider.overrideWithValue(prefs),
          ...backend2.overrides.where((o) => !o.toString().contains('ApiClient')),
          apiClientProvider.overrideWithValue(apiClient),
        ],
      );
      addTearDown(container2.dispose);

      // Hydrates session immediately from cached snapshot.
      await container2.read(sessionProvider.notifier).bootstrap();
      expect(container2.read(sessionProvider).status, SessionStatus.authenticated);
      expect(container2.read(sessionProvider).user.handle, 'campus_owl_26');

      // Start loading feed while /feed network call is still blocked -> hydrated immediately!
      final feedLoadFuture = container2.read(feedProvider.notifier).ensureLoaded();
      expect(container2.read(feedProvider).posts, isNotEmpty);
      expect(container2.read(feedProvider).hasInitialized, isTrue);

      gate.complete();
      await feedLoadFuture;

      // Logout clears both disk caches and in-memory provider state.
      await container2.read(sessionProvider.notifier).logout();
      expect(container2.read(sessionProvider).status, SessionStatus.unauthenticated);
      expect(container2.read(feedProvider).posts, isEmpty);
      expect(container2.read(messagesProvider).conversations, isEmpty);
      expect(container2.read(threadDirectoryProvider).threadsById, isEmpty);
      expect(
        container2.read(localCacheStoreProvider).readJson<Map<String, dynamic>>(
          'feed_page1_${FeedFilter.all.name}',
          parser: (d) => Map<String, dynamic>.from(d as Map),
        ),
        isNull,
      );
    });
  });

  group('MediaUploadService audio cache clear', () {
    test('clearAudioCache removes cached whisper audio directory', () async {
      final tempDir = await Directory.systemTemp.createTemp('trashly_audio_test_');
      addTearDown(() async {
        if (tempDir.existsSync()) await tempDir.delete(recursive: true);
      });
      final clip = File('${tempDir.path}/wh_sample.m4a');
      await clip.writeAsBytes(List<int>.filled(128, 7));

      final backend = TestBackendBundle();
      final service = MediaUploadService(
        apiClient: backend.apiClient,
        audioCacheDirectoryProvider: () async => tempDir,
      );
      expect(clip.existsSync(), isTrue);
      await service.clearAudioCache();
      expect(tempDir.existsSync(), isFalse);
    });

    test('resolvePlayableAudioSource serves cached mediaId locally without GET /media/audio',
        () async {
      final tempDir = await Directory.systemTemp.createTemp('trashly_mediaid_test_');
      addTearDown(() async {
        if (tempDir.existsSync()) await tempDir.delete(recursive: true);
      });
      final clip = File('${tempDir.path}/wh_id_aud_99.m4a');
      await clip.writeAsBytes(List<int>.filled(64, 3));

      final backend = TestBackendBundle();
      final recorder = _RecordingHttpAdapter(backend.adapter);
      final dio = Dio(BaseOptions(baseUrl: 'https://test.trashly.local/api/v1'))
        ..httpClientAdapter = recorder;
      final apiClient = ApiClient(
        tokenStorage: backend.tokenStorage,
        baseUrl: 'https://test.trashly.local/api/v1',
        dioOverride: dio,
      );
      final service = MediaUploadService(
        apiClient: apiClient,
        audioCacheDirectoryProvider: () async => tempDir,
      );

      final source = await service.resolvePlayableAudioSource(
        audioUrl: null,
        mediaId: 'aud_99',
      );
      expect(source, isNotNull);
      expect(source!.url, Uri.file(clip.path).toString());
      expect(recorder.countPath('GET /api/v1/media/audio/aud_99'), 0);
    });
  });

  group('Backend call minimization & freshness cooldowns', () {
    test('skips redundant feed, thread, confession, profile, activity, and connect fetches',
        () async {
      final backend = TestBackendBundle(authenticated: true, onboarded: true);
      final recorder = _RecordingHttpAdapter(backend.adapter);
      final dio = Dio(BaseOptions(baseUrl: 'https://test.trashly.local/api/v1'))
        ..httpClientAdapter = recorder;
      final apiClient = ApiClient(
        tokenStorage: backend.tokenStorage,
        baseUrl: 'https://test.trashly.local/api/v1',
        dioOverride: dio,
      );
      final container = ProviderContainer(
        overrides: <Override>[
          ...backend.overrides.where((o) => !o.toString().contains('ApiClient')),
          apiClientProvider.overrideWithValue(apiClient),
        ],
      );
      addTearDown(container.dispose);

      // 1. Feed filter toggling reuses fresh in-memory cache without re-fetching.
      final feed = container.read(feedProvider.notifier);
      await feed.loadFeed();
      feed.setFilter(FeedFilter.confessions);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      feed.setFilter(FeedFilter.all);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(recorder.countPath('GET /api/v1/feed'), 2); // Only all + confessions.

      // 2. Re-opening the same thread within cooldown skips GET /threads/1.
      final threads = container.read(threadDirectoryProvider.notifier);
      await threads.loadThread('1');
      await threads.loadThread('1');
      expect(recorder.countPath('GET /api/v1/threads/1'), 1);

      // 3. Re-opening the same confession within cooldown skips detail + guesses.
      final confessions = container.read(confessionsProvider.notifier);
      await confessions.loadConfessions();
      final confId = container.read(confessionsProvider).confessions.first.id;
      await confessions.loadConfessionDetail(confId);
      await confessions.loadConfessionDetail(confId);
      expect(recorder.countPath('GET /api/v1/confessions/$confId'), 1);
      expect(recorder.countPath('GET /api/v1/confessions/$confId/guesses'), 1);

      // 4. Profile & MyActivity skip redundant fetches within cooldown, and
      // createPost invalidates MyActivity cache.
      await container.read(sessionProvider.notifier).bootstrap();
      await container.read(profileProvider.notifier).refreshProfile();
      expect(recorder.countPath('GET /api/v1/users/me'), 0);

      final activity = container.read(myActivityProvider.notifier);
      await activity.loadActivity();
      await activity.loadActivity();
      expect(recorder.countPath('GET /api/v1/users/me/activity'), 1);

      await feed.createPost(
        title: 'Fresh update',
        body: 'Invalidates activity cache cleanly.',
        kind: FeedPostKind.standard,
      );
      await activity.loadActivity();
      expect(recorder.countPath('GET /api/v1/users/me/activity'), 2);

      // 5. ConnectRequestsScreen skips duplicate /connect/requests right after loadDeck.
      final connect = container.read(connectProvider.notifier);
      await connect.loadDeck();
      await connect.ensureRequestsLoaded();
      expect(recorder.countPath('GET /api/v1/connect/requests'), 1);

      // 6. FeedSearchNotifier caches search queries within 60s.
      final search = container.read(feedSearchProvider.notifier);
      search.setQuery('Interstellar');
      await Future<void>.delayed(const Duration(milliseconds: 350));
      expect(recorder.countPath('GET /api/v1/feed/search'), 1);
      expect(container.read(searchResultsProvider), isNotEmpty);

      search.setQuery('');
      search.setQuery('interstellar');
      await Future<void>.delayed(const Duration(milliseconds: 350));
      expect(recorder.countPath('GET /api/v1/feed/search'), 1);
      expect(container.read(searchResultsProvider), isNotEmpty);
    });

    test('FeedNotifier.ensureLoaded skips cold-start GET /feed when disk cache is fresh',
        () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final prefs = await SharedPreferences.getInstance();

      // Run 1 populates disk feed cache.
      final backend1 = TestBackendBundle(authenticated: true, onboarded: true);
      final container1 = ProviderContainer(
        overrides: <Override>[
          sharedPreferencesProvider.overrideWithValue(prefs),
          ...backend1.overrides,
        ],
      );
      await container1.read(sessionProvider.notifier).bootstrap();
      await container1.read(feedProvider.notifier).loadFeed();
      container1.dispose();
      await Future<void>.delayed(const Duration(milliseconds: 20));

      // Run 2 starts cold and sees fresh cache (< 45s) -> 0 GET /feed calls.
      final backend2 = TestBackendBundle(authenticated: true, onboarded: true);
      final recorder2 = _RecordingHttpAdapter(backend2.adapter);
      final dio2 = Dio(BaseOptions(baseUrl: 'https://test.trashly.local/api/v1'))
        ..httpClientAdapter = recorder2;
      final apiClient2 = ApiClient(
        tokenStorage: backend2.tokenStorage,
        baseUrl: 'https://test.trashly.local/api/v1',
        dioOverride: dio2,
      );
      final container2 = ProviderContainer(
        overrides: <Override>[
          sharedPreferencesProvider.overrideWithValue(prefs),
          ...backend2.overrides.where((o) => !o.toString().contains('ApiClient')),
          apiClientProvider.overrideWithValue(apiClient2),
        ],
      );
      addTearDown(container2.dispose);

      await container2.read(sessionProvider.notifier).bootstrap();
      await container2.read(feedProvider.notifier).ensureLoaded();
      expect(container2.read(feedProvider).posts, isNotEmpty);
      expect(recorder2.countPath('GET /api/v1/feed'), 0);
    });
  });
}
