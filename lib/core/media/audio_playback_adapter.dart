import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';

import 'media_upload_service.dart';

/// Abstraction over audio playback so screens/providers can stream remote URLs
/// or local draft files cleanly and be stubbed in widget/unit tests.
abstract class AudioPlaybackAdapter {
  Future<void> playUrl(
    String url, {
    Map<String, String>? headers,
    void Function(double progress)? onProgress,
    void Function()? onCompleted,
    void Function(String message)? onError,
  });

  Future<void> playFile(
    String filePath, {
    void Function(double progress)? onProgress,
    void Function()? onCompleted,
    void Function(String message)? onError,
  });

  Future<void> stop();

  Future<void> dispose();
}

/// Callback that downloads a remote audio URL into local cache storage and
/// returns the cached file path, or `null` if caching fails.
typedef AudioCacheDownloader = Future<String?> Function(
  String url, {
  Map<String, String>? headers,
});

/// Production [AudioPlaybackAdapter] backed by `just_audio`.
class JustAudioPlaybackAdapter implements AudioPlaybackAdapter {
  JustAudioPlaybackAdapter({
    this._cacheDownloader,
    AudioPlayer Function()? playerFactory,
  }) : _playerFactory =
            playerFactory ?? (() => AudioPlayer(useProxyForRequestHeaders: false));

  final AudioCacheDownloader? _cacheDownloader;
  final AudioPlayer Function() _playerFactory;

  AudioPlayer? _player;
  StreamSubscription<PlayerState>? _stateSub;
  StreamSubscription<Duration>? _posSub;
  StreamSubscription<PlaybackEvent>? _eventSub;
  bool _disposed = false;
  int _playSeq = 0;

  @override
  Future<void> playUrl(
    String url, {
    Map<String, String>? headers,
    void Function(double progress)? onProgress,
    void Function()? onCompleted,
    void Function(String message)? onError,
  }) {
    return _play(
      load: (player) async {
        final parsed = Uri.tryParse(url);
        if (parsed != null && parsed.scheme == 'file') {
          final filePath = parsed.toFilePath();
          final file = File(filePath);
          if (file.existsSync() && file.lengthSync() > 0) {
            return player.setFilePath(filePath);
          }
        }
        // Prefer downloading & caching authenticated/same-origin URLs first
        // so ExoPlayer plays a verified local `.m4a` file without local proxy
        // restrictions, cross-origin redirect header leaks, or range failures.
        if (headers != null && headers.isNotEmpty && _cacheDownloader != null) {
          final cachedPath = await _cacheDownloader(url, headers: headers);
          if (cachedPath != null) {
            return player.setFilePath(cachedPath);
          }
        }

        try {
          return await player.setUrl(url, headers: headers);
        } catch (primaryError) {
          if (_cacheDownloader != null) {
            final cachedPath = await _cacheDownloader(url, headers: headers);
            if (cachedPath != null) {
              return player.setFilePath(cachedPath);
            }
          }
          Error.throwWithStackTrace(primaryError, StackTrace.current);
        }
      },
      onProgress: onProgress,
      onCompleted: onCompleted,
      onError: onError,
    );
  }

  @override
  Future<void> playFile(
    String filePath, {
    void Function(double progress)? onProgress,
    void Function()? onCompleted,
    void Function(String message)? onError,
  }) {
    return _play(
      load: (player) {
        final file = File(filePath);
        if (!file.existsSync() || file.lengthSync() <= 0) {
          throw StateError('Recorded audio file is missing or empty.');
        }
        return player.setFilePath(filePath);
      },
      onProgress: onProgress,
      onCompleted: onCompleted,
      onError: onError,
    );
  }

  Future<void> _play({
    required Future<Duration?> Function(AudioPlayer player) load,
    void Function(double progress)? onProgress,
    void Function()? onCompleted,
    void Function(String message)? onError,
  }) async {
    if (_disposed) return;
    final seq = ++_playSeq;
    final player = _player ??= _playerFactory();

    await _cancelSubscriptions();
    try {
      await player.stop();
    } catch (_) {}

    if (_disposed || seq != _playSeq) return;

    await load(player);
    if (_disposed || seq != _playSeq) return;
    try {
      await player.setSpeed(1.0);
    } catch (_) {}

    // Subscribe AFTER `load(player)` resolves so BehaviorSubject does not replay
    // a previous track's `ProcessingState.completed` event onto the new clip.
    _stateSub = player.playerStateStream.listen((playerState) {
      if (_disposed || seq != _playSeq) return;
      if (playerState.processingState == ProcessingState.completed) {
        onCompleted?.call();
      }
    });

    _posSub = player.positionStream.listen((position) {
      if (_disposed || seq != _playSeq) return;
      final total = player.duration;
      if (total != null && total.inMilliseconds > 0) {
        final progress =
            (position.inMilliseconds / total.inMilliseconds).clamp(0.0, 1.0);
        onProgress?.call(progress);
      }
    });

    _eventSub = player.playbackEventStream.listen(
      (_) {},
      onError: (Object error, StackTrace _) {
        if (_disposed || seq != _playSeq) return;
        debugPrint('Audio playback stream error: $error');
        onError?.call('Unable to play this audio clip.');
      },
    );

    // `just_audio`'s `play()` resolves only once playback finishes or pauses,
    // so launch it unawaited and catch async failures cleanly.
    unawaited(
      player.play().catchError((Object error, StackTrace _) {
        if (_disposed || seq != _playSeq) return;
        debugPrint('Audio playback error: $error');
        onError?.call('Unable to play this audio clip.');
      }),
    );
  }

  Future<void> _cancelSubscriptions() async {
    await _stateSub?.cancel();
    _stateSub = null;
    await _posSub?.cancel();
    _posSub = null;
    await _eventSub?.cancel();
    _eventSub = null;
  }

  @override
  Future<void> stop() async {
    _playSeq++;
    await _cancelSubscriptions();
    try {
      await _player?.stop();
    } catch (_) {}
  }

  @override
  Future<void> dispose() async {
    _disposed = true;
    _playSeq++;
    await _cancelSubscriptions();
    try {
      await _player?.dispose();
    } catch (_) {}
    _player = null;
  }
}

/// Factory provider so each audio consumer owns and disposes its player cleanly
/// and tests can inject stub players without hitting platform channels.
final audioPlaybackAdapterFactoryProvider =
    Provider<AudioPlaybackAdapter Function()>((ref) {
  final mediaService = ref.watch(mediaUploadServiceProvider);
  return () => JustAudioPlaybackAdapter(
        cacheDownloader: mediaService.downloadAudioToCache,
      );
});
