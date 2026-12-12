import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:trashly/core/network/api_client.dart';
import 'package:trashly/core/network/api_exception.dart';
import 'package:trashly/core/session/session_provider.dart';
import 'package:trashly/core/storage/token_storage.dart';
import 'package:trashly/features/feed/presentation/providers/feed_provider.dart';

import '../../helpers/fake_api_client.dart';

class _SingleFlightAdapter implements HttpClientAdapter {
  _SingleFlightAdapter({this.refreshSucceeds = true});

  final bool refreshSucceeds;
  int refreshCalls = 0;

  ResponseBody _json(int status, Map<String, dynamic> data) =>
      ResponseBody.fromString(
        jsonEncode(data),
        status,
        headers: const <String, List<String>>{
          Headers.contentTypeHeader: <String>[Headers.jsonContentType],
        },
      );

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final path = options.uri.path;
    if (path.endsWith('/auth/refresh')) {
      refreshCalls += 1;
      await Future<void>.delayed(const Duration(milliseconds: 20));
      if (!refreshSucceeds) {
        return _json(401, const <String, dynamic>{
          'error': <String, dynamic>{
            'code': 'UNAUTHORIZED',
            'message': 'Refresh expired.',
          },
        });
      }
      return _json(200, const <String, dynamic>{
        'access_token': 'fresh-access-2',
        'refresh_token': 'fresh-refresh-2',
      });
    }

    if (path.endsWith('/blocked')) {
      return _json(422, const <String, dynamic>{
        'error': <String, dynamic>{
          'code': 'DOXX_BLOCKED',
          'message': 'Phone numbers cannot be posted.',
          'field': 'body',
        },
      });
    }

    final authHeader = options.headers['Authorization'] as String?;
    if (authHeader == 'Bearer fresh-access-2') {
      return _json(200, <String, dynamic>{'ok': true, 'path': path});
    }

    return _json(401, const <String, dynamic>{
      'error': <String, dynamic>{
        'code': 'UNAUTHORIZED',
        'message': 'Token expired',
      },
    });
  }

  @override
  void close({bool force = false}) {}
}

class _FailingPollVoteAdapter extends FakeBackendAdapter {
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    if (options.uri.path.endsWith('/poll/vote')) {
      return ResponseBody.fromString(
        jsonEncode(const <String, dynamic>{
          'error': <String, dynamic>{
            'code': 'VALIDATION_ERROR',
            'message': 'Poll is already closed.',
          },
        }),
        400,
        headers: const <String, List<String>>{
          Headers.contentTypeHeader: <String>[Headers.jsonContentType],
        },
      );
    }
    return super.fetch(options, requestStream, cancelFuture);
  }
}

void main() {
  group('ApiClient & SessionNotifier', () {
    test('single-flight 401 refresh deduplicates concurrent refresh calls',
        () async {
      final storage = MemoryTokenStorage();
      await storage.saveTokens(
        const AuthTokens(
          accessToken: 'expired-access',
          refreshToken: 'valid-refresh',
        ),
      );
      final adapter = _SingleFlightAdapter(refreshSucceeds: true);
      final dio = Dio(BaseOptions(baseUrl: 'https://test.local/api/v1'))
        ..httpClientAdapter = adapter;
      final rawDio = Dio()..httpClientAdapter = adapter;

      final client = ApiClient(
        tokenStorage: storage,
        baseUrl: 'https://test.local/api/v1',
        dioOverride: dio,
        rawDioOverride: rawDio,
      );

      final results = await Future.wait<Map<String, dynamic>>(<Future<Map<String, dynamic>>>[
        client.getJson('/feed'),
        client.getJson('/users/me'),
      ]);

      expect(adapter.refreshCalls, 1);
      expect(results[0]['ok'], isTrue);
      expect(results[1]['ok'], isTrue);
      expect(await storage.readAccessToken(), 'fresh-access-2');
      expect(await storage.readRefreshToken(), 'fresh-refresh-2');
    });

    test('failed refresh clears tokens and fires onSessionExpired', () async {
      final storage = MemoryTokenStorage();
      await storage.saveTokens(
        const AuthTokens(
          accessToken: 'expired-access',
          refreshToken: 'expired-refresh',
        ),
      );
      var expiredCount = 0;
      final adapter = _SingleFlightAdapter(refreshSucceeds: false);
      final dio = Dio(BaseOptions(baseUrl: 'https://test.local/api/v1'))
        ..httpClientAdapter = adapter;
      final rawDio = Dio()..httpClientAdapter = adapter;

      final client = ApiClient(
        tokenStorage: storage,
        baseUrl: 'https://test.local/api/v1',
        onSessionExpired: () => expiredCount += 1,
        dioOverride: dio,
        rawDioOverride: rawDio,
      );

      await expectLater(client.getJson('/feed'), throwsA(isA<ApiException>()));
      expect(expiredCount, 1);
      expect(await storage.readTokens(), isNull);
    });

    test('parses backend error envelope into typed ApiException', () async {
      final storage = FakeTokenStorage();
      final adapter = _SingleFlightAdapter();
      final dio = Dio(BaseOptions(baseUrl: 'https://test.local/api/v1'))
        ..httpClientAdapter = adapter;
      final client = ApiClient(
        tokenStorage: storage,
        baseUrl: 'https://test.local/api/v1',
        dioOverride: dio,
      );

      try {
        await client.postJson('/blocked');
        fail('Expected ApiException');
      } on ApiException catch (err) {
        expect(err.code, 'DOXX_BLOCKED');
        expect(err.isDoxxBlocked, isTrue);
        expect(err.field, 'body');
        expect(err.message, 'Phone numbers cannot be posted.');
      }
    });

    test('SessionNotifier bootstrap & logout manage tokens and realtime socket',
        () async {
      final backend = TestBackendBundle(authenticated: true, onboarded: true);
      final container = ProviderContainer(overrides: backend.overrides);
      addTearDown(container.dispose);

      await container.read(sessionProvider.notifier).bootstrap();
      final authed = container.read(sessionProvider);
      expect(authed.status, SessionStatus.authenticated);
      expect(authed.user.handle, 'campus_owl_26');
      expect(authed.unreadConnectCount, 1);
      expect(backend.realtimeService.connected, isTrue);

      await container.read(sessionProvider.notifier).logout();
      final loggedOut = container.read(sessionProvider);
      expect(loggedOut.status, SessionStatus.unauthenticated);
      expect(await backend.tokenStorage.readTokens(), isNull);
      expect(backend.realtimeService.connected, isFalse);
    });

    test('FeedNotifier.votePoll rolls back optimistic votes on API failure',
        () async {
      final tokenStorage = FakeTokenStorage();
      final adapter = _FailingPollVoteAdapter();
      final dio = Dio(BaseOptions(baseUrl: 'https://test.trashly.local/api/v1'))
        ..httpClientAdapter = adapter;
      final client = ApiClient(
        tokenStorage: tokenStorage,
        baseUrl: 'https://test.trashly.local/api/v1',
        dioOverride: dio,
      );
      final backend = TestBackendBundle();
      final overrides = <Override>[
        ...backend.overrides.where((o) => !o.toString().contains('ApiClient')),
        apiClientProvider.overrideWithValue(client),
      ];

      final container = ProviderContainer(overrides: overrides);
      addTearDown(container.dispose);

      await container.read(feedProvider.notifier).loadFeed();
      final pollBefore = container.read(feedProvider).posts.first.poll!;
      expect(pollBefore.userVotedOptionId, isNull);
      expect(pollBefore.totalVotes, 40);

      final err =
          await container.read(feedProvider.notifier).votePoll('1', 'o1');
      expect(err, 'Poll is already closed.');

      final pollAfter = container.read(feedProvider).posts.first.poll!;
      expect(pollAfter.userVotedOptionId, isNull);
      expect(pollAfter.totalVotes, 40);
    });
  });
}
