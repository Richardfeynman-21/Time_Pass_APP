import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:trashly/core/demo/demo_backend_adapter.dart';
import 'package:trashly/core/demo/demo_realtime_service.dart';
import 'package:trashly/core/media/audio_playback_adapter.dart';
import 'package:trashly/core/network/api_client.dart';
import 'package:trashly/core/network/realtime_service.dart';
import 'package:trashly/core/storage/token_storage.dart';
import 'package:trashly/features/audio/presentation/providers/audio_provider.dart';
import 'package:trashly/features/auth/data/google_oauth_service.dart';
import 'package:trashly/features/auth/domain/models/auth_models.dart';
import 'package:trashly/features/auth/presentation/providers/auth_provider.dart';

/// In-memory token store seeded with valid tokens by default for offline tests.
class FakeTokenStorage extends MemoryTokenStorage {
  FakeTokenStorage({bool authenticated = true}) {
    if (authenticated) {
      unawaited(
        saveTokens(
          const AuthTokens(
            accessToken: 'test-access-token',
            refreshToken: 'test-refresh-token',
          ),
        ),
      );
    }
  }
}

/// Offline no-op [RealtimeService] with an event emitter for WebSocket tests.
class FakeRealtimeService extends DemoRealtimeService {
  FakeRealtimeService({required super.tokenStorage});
}

/// Stub microphone capture adapter that works offline without OS permissions.
class FakeAudioCaptureAdapter implements AudioCaptureAdapter {
  FakeAudioCaptureAdapter({this.grantPermission = true});

  final bool grantPermission;
  final StreamController<double> _ampController =
      StreamController<double>.broadcast();
  String? _activePath;

  @override
  Future<bool> ensurePermission() async => grantPermission;

  @override
  Future<void> start(String outputPath) async {
    _activePath = outputPath;
    final file = File(outputPath);
    if (!file.existsSync()) {
      file.writeAsBytesSync(List<int>.filled(256, 1));
    }
  }

  @override
  Future<String?> stop() async {
    return _activePath ?? '/tmp/test_whisper.m4a';
  }

  @override
  Stream<double> amplitudeStream() => _ampController.stream;

  void emitAmplitude(double value) {
    if (!_ampController.isClosed) {
      _ampController.add(value);
    }
  }

  @override
  Future<void> dispose() async {
    await _ampController.close();
  }
}

/// Stub audio playback adapter so tests can verify playback URLs, headers,
/// progress, and completion without invoking native `just_audio` channels.
class FakeAudioPlaybackAdapter implements AudioPlaybackAdapter {
  String? lastUrl;
  String? lastFilePath;
  Map<String, String>? lastHeaders;
  bool isPlaying = false;
  bool throwOnPlay = false;
  void Function(double progress)? _onProgress;
  void Function()? _onCompleted;
  void Function(String message)? _onError;

  @override
  Future<void> playUrl(
    String url, {
    Map<String, String>? headers,
    void Function(double progress)? onProgress,
    void Function()? onCompleted,
    void Function(String message)? onError,
  }) async {
    if (throwOnPlay) {
      throw StateError('Simulated playback failure');
    }
    lastUrl = url;
    lastHeaders = headers;
    isPlaying = true;
    _onProgress = onProgress;
    _onCompleted = onCompleted;
    _onError = onError;
  }

  @override
  Future<void> playFile(
    String filePath, {
    void Function(double progress)? onProgress,
    void Function()? onCompleted,
    void Function(String message)? onError,
  }) async {
    if (throwOnPlay) {
      throw StateError('Simulated playback failure');
    }
    lastFilePath = filePath;
    isPlaying = true;
    _onProgress = onProgress;
    _onCompleted = onCompleted;
    _onError = onError;
  }

  void emitProgress(double progress) => _onProgress?.call(progress);

  void emitCompleted() {
    isPlaying = false;
    _onCompleted?.call();
  }

  void emitError(String message) {
    isPlaying = false;
    _onError?.call(message);
  }

  @override
  Future<void> stop() async {
    isPlaying = false;
  }

  @override
  Future<void> dispose() async {
    isPlaying = false;
  }
}

/// Stub Google OAuth service for tests.
class FakeGoogleOAuthService implements GoogleOAuthService {
  FakeGoogleOAuthService({this.onboarded = true});

  final bool onboarded;

  @override
  Future<OAuthAuthResult> authenticate(AuthPortalMode mode) async {
    return OAuthAuthResult(
      isAuthenticated: true,
      onboarded: onboarded,
      tokens: const AuthTokens(
        accessToken: 'test-access-token',
        refreshToken: 'test-refresh-token',
      ),
      verifiedProfile: mode == AuthPortalMode.student
          ? const VerifiedCampusProfile(
              genderLabel: 'Female',
              domainLabel: "@student.nitw.ac.in · Class of '26",
              cohortBadge: 'Permanently locked',
              mode: AuthPortalMode.student,
              email: 'student26@student.nitw.ac.in',
              isNitwStudent: true,
            )
          : const VerifiedCampusProfile(
              genderLabel: 'Female',
              domainLabel: "Verified Alumni · Class of '22",
              cohortBadge: 'Permanently locked',
              mode: AuthPortalMode.alumni,
              email: 'alum22@alumni.nitw.ac.in',
              isNitwStudent: false,
            ),
    );
  }

  @override
  void cancel() {}
}

/// Stateful in-memory backend fixture implementing all Trashly REST contracts.
class FakeBackendAdapter extends DemoBackendAdapter {
  FakeBackendAdapter({
    super.authenticated = true,
    super.onboarded = true,
  });
}

/// Container holding all fake core dependencies for a single test run.
class TestBackendBundle {
  TestBackendBundle({
    bool authenticated = true,
    bool onboarded = true,
  })  : tokenStorage = FakeTokenStorage(authenticated: authenticated),
        adapter = FakeBackendAdapter(
          authenticated: authenticated,
          onboarded: onboarded,
        ) {
    final dio = Dio(BaseOptions(baseUrl: 'https://test.trashly.local/api/v1'));
    dio.httpClientAdapter = adapter;
    final rawDio = Dio();
    rawDio.httpClientAdapter = adapter;

    apiClient = ApiClient(
      tokenStorage: tokenStorage,
      baseUrl: 'https://test.trashly.local/api/v1',
      dioOverride: dio,
      rawDioOverride: rawDio,
    );
    realtimeService = FakeRealtimeService(tokenStorage: tokenStorage);
    audioCapture = FakeAudioCaptureAdapter();
    audioPlayback = FakeAudioPlaybackAdapter();
    oauthService = FakeGoogleOAuthService(onboarded: onboarded);
  }

  final FakeTokenStorage tokenStorage;
  final FakeBackendAdapter adapter;
  late final ApiClient apiClient;
  late final FakeRealtimeService realtimeService;
  late final FakeAudioCaptureAdapter audioCapture;
  late final FakeAudioPlaybackAdapter audioPlayback;
  late final FakeGoogleOAuthService oauthService;

  List<Override> get overrides => <Override>[
        tokenStorageProvider.overrideWithValue(tokenStorage),
        apiClientProvider.overrideWithValue(apiClient),
        realtimeServiceProvider.overrideWithValue(realtimeService),
        audioCaptureAdapterProvider.overrideWithValue(audioCapture),
        audioPlaybackAdapterFactoryProvider.overrideWithValue(() => audioPlayback),
        oauthServiceProvider.overrideWithValue(oauthService),
      ];
}
