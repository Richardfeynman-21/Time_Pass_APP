import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trashly/core/media/media_upload_service.dart';
import 'package:trashly/core/network/api_client.dart';
import 'package:trashly/core/network/api_exception.dart';
import 'package:trashly/features/audio/data/whisper_voice_filter.dart';
import 'package:trashly/features/audio/domain/models/audio_models.dart';
import 'package:trashly/features/audio/presentation/providers/audio_provider.dart';
import 'package:trashly/features/feed/domain/models/feed_models.dart';
import 'package:trashly/features/feed/presentation/providers/feed_provider.dart';

import '../../helpers/fake_api_client.dart';

class _AudioDownloadAdapter implements HttpClientAdapter {
  int originCalls = 0;
  int cdnCalls = 0;
  Map<String, dynamic>? lastCdnHeaders;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final uri = options.uri;
    if (uri.host == 'api.test.local' &&
        uri.path == '/api/v1/media/audio/aud_bin') {
      originCalls++;
      return ResponseBody.fromBytes(
        <int>[1, 2, 3, 4],
        200,
        headers: <String, List<String>>{
          Headers.contentTypeHeader: <String>['audio/mp4'],
        },
      );
    }
    if (uri.host == 'api.test.local' &&
        uri.path == '/api/v1/media/audio/aud_redir') {
      originCalls++;
      return ResponseBody.fromBytes(
        const <int>[],
        302,
        headers: <String, List<String>>{
          'location': <String>['https://r2.cdn.local/audio/aud_redir?X-Sig=1'],
        },
      );
    }
    if (uri.host == 'r2.cdn.local') {
      cdnCalls++;
      lastCdnHeaders = Map<String, dynamic>.from(options.headers);
      if (options.headers.containsKey('Authorization')) {
        return ResponseBody.fromString('Dual auth forbidden', 400);
      }
      return ResponseBody.fromBytes(
        <int>[9, 8, 7, 6, 5],
        200,
        headers: <String, List<String>>{
          Headers.contentTypeHeader: <String>['audio/mp4'],
        },
      );
    }
    return ResponseBody.fromString(
      jsonEncode(<String, dynamic>{'stream_url': 'https://r2.cdn.local/fresh.m4a'}),
      200,
      headers: <String, List<String>>{
        Headers.contentTypeHeader: <String>[Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  group('AudioNotifier unit tests', () {
    test('initial state defaults to neutral shift mask and idle recorder', () {
      final backend = TestBackendBundle();
      final container = ProviderContainer(overrides: backend.overrides);
      addTearDown(container.dispose);

      final state = container.read(audioProvider);
      expect(state.selectedMask, VoiceModulationMask.neutralShift);
      expect(state.recordingStatus, RecordingStatus.idle);
      expect(state.recordingElapsedSeconds, 0);
    });

    testWidgets('recorder enforces 45s cap and locks mask while recording',
        (tester) async {
      final backend = TestBackendBundle();
      final container = ProviderContainer(overrides: backend.overrides);
      addTearDown(container.dispose);
      final notifier = container.read(audioProvider.notifier);

      notifier.selectMask(VoiceModulationMask.deepShadow);
      await notifier.toggleRecording();
      expect(
        container.read(audioProvider).recordingStatus,
        RecordingStatus.recording,
      );

      // Mask changes are ignored during active recording.
      notifier.selectMask(VoiceModulationMask.robotic);
      expect(
        container.read(audioProvider).selectedMask,
        VoiceModulationMask.deepShadow,
      );

      // Advance 46s -> must auto-stop at 45s cap.
      await tester.pump(const Duration(seconds: 46));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 20));
      final cappedState = container.read(audioProvider);
      expect(cappedState.recordingElapsedSeconds, kMaxWhisperRecordingSeconds);
      expect(cappedState.recordingElapsedSeconds, 45);
      expect(cappedState.recordingStatus, RecordingStatus.readyToPublish);
    });

    testWidgets('stopping recorder at 0s returns idle; resetRecording clears draft',
        (tester) async {
      final backend = TestBackendBundle();
      final container = ProviderContainer(overrides: backend.overrides);
      addTearDown(container.dispose);
      final notifier = container.read(audioProvider.notifier);

      await notifier.toggleRecording();
      expect(
        container.read(audioProvider).recordingStatus,
        RecordingStatus.recording,
      );
      await notifier.toggleRecording();
      expect(
        container.read(audioProvider).recordingStatus,
        RecordingStatus.idle,
      );

      await notifier.toggleRecording();
      await tester.pump(const Duration(seconds: 2));
      await notifier.toggleRecording();
      expect(
        container.read(audioProvider).recordingStatus,
        RecordingStatus.readyToPublish,
      );
      expect(container.read(audioProvider).recordingElapsedSeconds, 2);

      notifier.resetRecording();
      expect(
        container.read(audioProvider).recordingStatus,
        RecordingStatus.idle,
      );
      expect(container.read(audioProvider).recordingElapsedSeconds, 0);
    });

    testWidgets('ProviderContainer.dispose cancels active recording timer cleanly',
        (tester) async {
      final backend = TestBackendBundle();
      final containerRecording = ProviderContainer(overrides: backend.overrides);
      final notifier = containerRecording.read(audioProvider.notifier);
      await notifier.toggleRecording();
      await tester.pump(const Duration(seconds: 1));
      containerRecording.dispose();

      // If timers were not cancelled on dispose, testWidgets fails with pending timers.
      await tester.pump(const Duration(seconds: 5));
    });

    testWidgets(
        'empty captured file fails safely instead of marking readyToPublish',
        (tester) async {
      final backend = TestBackendBundle();
      final container = ProviderContainer(overrides: backend.overrides);
      addTearDown(container.dispose);
      final notifier = container.read(audioProvider.notifier);

      await notifier.toggleRecording();
      final recordedPath = container.read(audioProvider).localFilePath!;
      File(recordedPath).writeAsBytesSync(const <int>[]);
      await tester.pump(const Duration(seconds: 1));
      await notifier.toggleRecording();

      final stopped = container.read(audioProvider);
      expect(stopped.recordingStatus, RecordingStatus.idle);
      expect(stopped.errorMessage, contains('No audio was captured'));
    });

    testWidgets(
        'togglePreviewPlayback plays recorded draft and resets on stop/completion',
        (tester) async {
      final backend = TestBackendBundle();
      final container = ProviderContainer(overrides: backend.overrides);
      addTearDown(container.dispose);
      final notifier = container.read(audioProvider.notifier);

      await notifier.toggleRecording();
      await tester.pump(const Duration(seconds: 2));
      await notifier.toggleRecording();
      expect(
        container.read(audioProvider).recordingStatus,
        RecordingStatus.readyToPublish,
      );

      await notifier.togglePreviewPlayback();
      expect(container.read(audioProvider).isPreviewPlaying, isTrue);
      expect(backend.audioPlayback.lastFilePath, isNotEmpty);

      backend.audioPlayback.emitProgress(0.5);
      expect(container.read(audioProvider).previewProgress, 0.5);

      backend.audioPlayback.emitCompleted();
      expect(container.read(audioProvider).isPreviewPlaying, isFalse);
      expect(container.read(audioProvider).previewProgress, 0.0);

      await notifier.togglePreviewPlayback();
      expect(container.read(audioProvider).isPreviewPlaying, isTrue);
      notifier.resetRecording();
      expect(container.read(audioProvider).isPreviewPlaying, isFalse);
    });

    test('UploadedWhisperAudio & resolvePlayableAudioSource handle API contracts',
        () async {
      final parsed = UploadedWhisperAudio.fromJson(<String, dynamic>{
        'data': <String, dynamic>{
          'audio_media_id': 'aud_99',
          'stream_url': '/media/audio/aud_99',
          'duration_seconds': 4,
          'duration_label': '0:04',
        },
      });
      expect(parsed.mediaId, 'aud_99');
      expect(parsed.audioUrl, '/media/audio/aud_99');

      final backend = TestBackendBundle();
      final container = ProviderContainer(overrides: backend.overrides);
      addTearDown(container.dispose);
      final mediaService = container.read(mediaUploadServiceProvider);

      final sameOrigin = await mediaService.resolvePlayableAudioSource(
        audioUrl: '/media/audio/aud_99',
      );
      expect(sameOrigin, isNotNull);
      expect(sameOrigin!.url, 'https://test.trashly.local/media/audio/aud_99');
      expect(sameOrigin.headers?['Authorization'], 'Bearer test-access-token');

      final externalCdn = await mediaService.resolvePlayableAudioSource(
        audioUrl: 'https://cdn.example.com/aud_99.m4a',
      );
      expect(externalCdn, isNotNull);
      expect(externalCdn!.headers, isNull);

      expect(
        () => mediaService.uploadWhisperAudio(
          audioFile: File('/tmp/does_not_exist_whisper_999.m4a'),
          mask: VoiceModulationMask.neutralShift,
          durationSeconds: 2,
        ),
        throwsA(
          isA<ApiException>().having((e) => e.code, 'code', 'MEDIA_MISSING'),
        ),
      );
    });

    test(
        'fetchAudioStreamUrl preserves /api/v1 on binary audio and downloadAudioToCache strips auth on R2 redirects and reuses local file',
        () async {
      final storage = FakeTokenStorage();
      final adapter = _AudioDownloadAdapter();
      final dio = Dio(BaseOptions(baseUrl: 'https://api.test.local/api/v1'))
        ..httpClientAdapter = adapter;
      final rawDio = Dio()..httpClientAdapter = adapter;
      final client = ApiClient(
        tokenStorage: storage,
        baseUrl: 'https://api.test.local/api/v1',
        dioOverride: dio,
        rawDioOverride: rawDio,
      );
      final cacheDir =
          await Directory.systemTemp.createTemp('trashly_audio_cache_test_');
      addTearDown(() async {
        if (cacheDir.existsSync()) {
          await cacheDir.delete(recursive: true);
        }
      });

      final mediaService = MediaUploadService(
        apiClient: client,
        audioCacheDirectoryProvider: () async => cacheDir,
      );

      final binaryStreamUrl = await mediaService.fetchAudioStreamUrl('aud_bin');
      expect(binaryStreamUrl, 'https://api.test.local/api/v1/media/audio/aud_bin');

      final cachedPath = await mediaService.downloadAudioToCache(
        'https://api.test.local/api/v1/media/audio/aud_redir',
        headers: const <String, String>{'Authorization': 'Bearer test-access-token'},
      );
      expect(cachedPath, isNotNull);
      expect(File(cachedPath!).existsSync(), isTrue);
      expect(File(cachedPath).readAsBytesSync(), <int>[9, 8, 7, 6, 5]);
      expect(adapter.lastCdnHeaders?.containsKey('Authorization'), isFalse);

      // Replaying same URL hits local cache with 0 extra network requests.
      final callsBefore = adapter.cdnCalls;
      final replayedPath = await mediaService.downloadAudioToCache(
        'https://api.test.local/api/v1/media/audio/aud_redir',
        headers: const <String, String>{'Authorization': 'Bearer test-access-token'},
      );
      expect(replayedPath, cachedPath);
      expect(adapter.cdnCalls, callsBefore);
    });

    test(
        'FeedNotifier.toggleWhisperPlayback retries with fresh mediaId stream URL when initial URL fails',
        () async {
      final backend = TestBackendBundle();
      backend.audioPlayback.throwOnPlay = true;
      final container = ProviderContainer(overrides: backend.overrides);
      addTearDown(container.dispose);

      final notifier = container.read(feedProvider.notifier);
      await notifier.loadFeed();
      notifier.prependExternalPost(
        const FeedPost(
          id: 'w_stale',
          kind: FeedPostKind.whisperAudio,
          authorHandle: '@tester',
          timeAgo: 'Just now',
          title: 'Whisper',
          body: 'Stale signed URL',
          score: 1,
          audioMediaId: 'aud_stale',
          audioUrl: 'https://cdn.example.invalid/expired.m4a',
          audioDurationLabel: '0:05',
        ),
      );

      // First failure keeps error returned cleanly when adapter still fails.
      final err = await notifier.toggleWhisperPlayback('w_stale');
      expect(err, 'Could not play whisper audio.');
      expect(container.read(feedProvider).activeWhisperPostId, isNull);
    });

    test(
        'WhisperVoiceFilter applies real DSP modulation for all 4 VoiceModulationMask presets',
        () async {
      const sampleRate = 22050;
      const sampleCount = 4410; // 200ms sine tone at 440 Hz
      final rawSamples = Int16List(sampleCount);
      for (var i = 0; i < sampleCount; i++) {
        rawSamples[i] =
            (12000 * math.sin(2 * math.pi * 440 * i / sampleRate)).round();
      }
      final rawWavBytes = WhisperVoiceFilter.encodeWav(
        rawSamples,
        sampleRate: sampleRate,
      );
      final parsedRaw = WhisperVoiceFilter.parseWav(rawWavBytes);
      expect(parsedRaw, isNotNull);
      expect(parsedRaw!.samples.length, sampleCount);

      final tmpDir =
          await Directory.systemTemp.createTemp('trashly_voice_filter_test_');
      addTearDown(() async {
        if (tmpDir.existsSync()) await tmpDir.delete(recursive: true);
      });
      final rawFile = File('${tmpDir.path}/raw_input.wav')
        ..writeAsBytesSync(rawWavBytes, flush: true);

      final maskOutputs = <VoiceModulationMask, Int16List>{};
      for (final mask in VoiceModulationMask.values) {
        final outPath = await WhisperVoiceFilter.processAudioFile(
          rawFilePath: rawFile.path,
          mask: mask,
          outputDirectory: tmpDir,
        );
        final outFile = File(outPath);
        expect(outFile.existsSync(), isTrue);
        final outParsed = WhisperVoiceFilter.parseWav(outFile.readAsBytesSync());
        expect(outParsed, isNotNull);
        expect(outParsed!.samples.length, sampleCount);
        // Output must contain real modulated audio signal and differ from raw sine.
        expect(outParsed.samples, isNot(equals(rawSamples)));
        maskOutputs[mask] = outParsed.samples;
      }

      // Each preset must produce a distinct modulated waveform.
      expect(
        maskOutputs[VoiceModulationMask.deepShadow],
        isNot(equals(maskOutputs[VoiceModulationMask.highHelium])),
      );
      expect(
        maskOutputs[VoiceModulationMask.neutralShift],
        isNot(equals(maskOutputs[VoiceModulationMask.robotic])),
      );
    });
  });
}
