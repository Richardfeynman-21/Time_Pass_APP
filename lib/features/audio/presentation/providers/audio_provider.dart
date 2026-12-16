import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:record/record.dart';

import '../../../../core/media/audio_playback_adapter.dart';
import '../../data/whisper_voice_filter.dart';
import '../../domain/models/audio_models.dart';

/// Abstraction over microphone recording so tests can stub audio capture.
abstract class AudioCaptureAdapter {
  Future<bool> ensurePermission();

  Future<void> start(String outputPath);

  Future<String?> stop();

  Stream<double> amplitudeStream();

  Future<void> dispose();
}

/// Production [AudioCaptureAdapter] backed by `record` (AAC/Opus mono 64kbps).
class RecordAudioCaptureAdapter implements AudioCaptureAdapter {
  RecordAudioCaptureAdapter({AudioRecorder? recorder})
      : _recorder = recorder ?? AudioRecorder();

  final AudioRecorder _recorder;

  @override
  Future<bool> ensurePermission() async {
    var status = await Permission.microphone.status;
    if (!status.isGranted && !status.isLimited) {
      status = await Permission.microphone.request();
    }
    if (status.isPermanentlyDenied || status.isRestricted) {
      return false;
    }
    if (status.isGranted || status.isLimited) {
      return true;
    }
    return _recorder.hasPermission(request: false);
  }

  @override
  Future<void> start(String outputPath) async {
    final outFile = File(outputPath);
    if (!outFile.parent.existsSync()) {
      await outFile.parent.create(recursive: true);
    }

    const wavConfig = RecordConfig(
      encoder: AudioEncoder.wav,
      sampleRate: 44100,
      numChannels: 1,
      androidConfig: AndroidRecordConfig(
        manageBluetooth: false,
        audioSource: AndroidAudioSource.mic,
      ),
    );

    try {
      await _recorder.start(wavConfig, path: outputPath);
    } catch (_) {
      try {
        await _recorder.cancel();
      } catch (_) {}
      // Retry using platform AAC MediaRecorder if raw WAV capture is rejected.
      await _recorder.start(
        const RecordConfig(
          encoder: AudioEncoder.aacLc,
          bitRate: 64000,
          sampleRate: 44100,
          numChannels: 1,
          androidConfig: AndroidRecordConfig(
            useLegacy: true,
            manageBluetooth: false,
            audioSource: AndroidAudioSource.mic,
          ),
        ),
        path: outputPath,
      );
    }
  }

  @override
  Future<String?> stop() => _recorder.stop();

  @override
  Stream<double> amplitudeStream() {
    return _recorder
        .onAmplitudeChanged(const Duration(milliseconds: 180))
        .map((amp) {
      // Normalize dBFS (-60..0) to 0.15..1.0 bar height.
      final clampedDb = amp.current.clamp(-60.0, 0.0);
      return (0.15 + ((clampedDb + 60.0) / 60.0) * 0.85).clamp(0.15, 1.0);
    });
  }

  @override
  Future<void> dispose() => _recorder.dispose();
}

final audioCaptureAdapterProvider = Provider<AudioCaptureAdapter>((ref) {
  final adapter = RecordAudioCaptureAdapter();
  ref.onDispose(() => unawaited(adapter.dispose()));
  return adapter;
});

/// Resolvable durable app-private storage helper for draft whisper audio
/// (falling back to temp directory under tests or when app support is unavailable).
final audioTempDirectoryProvider = Provider<Future<Directory> Function()>(
  (ref) => () async {
    final isFlutterTest =
        !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');
    if (isFlutterTest) {
      return getTemporaryDirectory();
    }
    try {
      final support = await getApplicationSupportDirectory();
      return Directory('${support.path}/whisper_drafts');
    } catch (_) {
      final temp = await getTemporaryDirectory();
      return Directory('${temp.path}/whisper_drafts');
    }
  },
);

/// Riverpod 3 controller for the 45s scrambled voice recorder in the composer.
class AudioNotifier extends Notifier<AudioState> {
  Timer? _recordingTimer;
  StreamSubscription<double>? _amplitudeSub;
  AudioPlaybackAdapter? _previewPlayer;
  bool _isTransitioning = false;
  String? _rawMasterPath;
  int _filterSeq = 0;

  @override
  AudioState build() {
    ref.onDispose(() {
      _cancelRecordingTimer();
      unawaited(_amplitudeSub?.cancel());
      unawaited(_previewPlayer?.dispose());
      _previewPlayer = null;
    });
    return const AudioState();
  }

  void _cancelRecordingTimer() {
    _recordingTimer?.cancel();
    _recordingTimer = null;
  }

  Future<void> _stopPreviewPlayback() async {
    if (!state.isPreviewPlaying && state.previewProgress == 0.0) return;
    await _previewPlayer?.stop();
    if (ref.mounted) {
      state = state.copyWith(
        isPreviewPlaying: false,
        previewProgress: 0.0,
      );
    }
  }

  /// Toggles local playback of the recorded whisper draft before uploading.
  Future<void> togglePreviewPlayback() async {
    final path = state.localFilePath;
    if (state.recordingStatus != RecordingStatus.readyToPublish ||
        path == null ||
        path.isEmpty) {
      return;
    }

    if (state.isPreviewPlaying) {
      await _stopPreviewPlayback();
      return;
    }

    final file = File(path);
    if (!file.existsSync() || file.lengthSync() <= 0) {
      state = state.copyWith(
        isPreviewPlaying: false,
        previewProgress: 0.0,
        errorMessage: 'Recorded audio file is unavailable for playback.',
      );
      return;
    }

    _previewPlayer ??= ref.read(audioPlaybackAdapterFactoryProvider)();
    state = state.copyWith(
      isPreviewPlaying: true,
      previewProgress: 0.0,
      clearErrorMessage: true,
    );

    try {
      await _previewPlayer!.playFile(
        path,
        onProgress: (progress) {
          if (!ref.mounted || !state.isPreviewPlaying) return;
          state = state.copyWith(previewProgress: progress);
        },
        onCompleted: () {
          if (!ref.mounted) return;
          state = state.copyWith(
            isPreviewPlaying: false,
            previewProgress: 0.0,
          );
        },
        onError: (message) {
          if (!ref.mounted) return;
          state = state.copyWith(
            isPreviewPlaying: false,
            previewProgress: 0.0,
            errorMessage: message,
          );
        },
      );
    } catch (_) {
      if (!ref.mounted) return;
      state = state.copyWith(
        isPreviewPlaying: false,
        previewProgress: 0.0,
        errorMessage: 'Could not play recorded whisper.',
      );
    }
  }

  void selectMask(VoiceModulationMask mask) {
    if (state.recordingStatus == RecordingStatus.recording) return;
    if (state.selectedMask == mask) return;
    state = state.copyWith(selectedMask: mask, clearErrorMessage: true);
    if (state.recordingStatus == RecordingStatus.readyToPublish &&
        _rawMasterPath != null) {
      unawaited(_reapplyMaskOnDraft(mask));
    }
  }

  Future<void> _reapplyMaskOnDraft(VoiceModulationMask mask) async {
    final masterPath = _rawMasterPath;
    if (masterPath == null || !File(masterPath).existsSync()) return;
    final seq = ++_filterSeq;
    await _stopPreviewPlayback();
    final tempDir = await ref.read(audioTempDirectoryProvider)();
    final nextPath = await WhisperVoiceFilter.processAudioFile(
      rawFilePath: masterPath,
      mask: mask,
      outputDirectory: tempDir,
    );
    if (!ref.mounted || seq != _filterSeq) {
      if (nextPath != masterPath) {
        try {
          File(nextPath).deleteSync();
        } catch (_) {}
      }
      return;
    }

    final prevPath = state.localFilePath;
    if (prevPath != null && prevPath != masterPath && prevPath != nextPath) {
      try {
        File(prevPath).deleteSync();
      } catch (_) {}
    }
    state = state.copyWith(localFilePath: nextPath, clearErrorMessage: true);
  }

  Future<void> toggleRecording() async {
    if (_isTransitioning) return;
    _isTransitioning = true;
    try {
      if (state.recordingStatus == RecordingStatus.recording) {
        await _stopRecording();
        return;
      }
      await _startRecording();
    } finally {
      _isTransitioning = false;
    }
  }

  Future<void> _startRecording() async {
    _cancelRecordingTimer();
    await _stopPreviewPlayback();
    await _amplitudeSub?.cancel();
    _amplitudeSub = null;

    final adapter = ref.read(audioCaptureAdapterProvider);
    try {
      final hasPerm = await adapter.ensurePermission();
      if (!hasPerm) {
        String message = 'Microphone permission is required to record whispers.';
        try {
          if (await Permission.microphone.isPermanentlyDenied) {
            message =
                'Microphone access is permanently denied. Enable Microphone permission in device Settings.';
          }
        } catch (_) {}
        state = state.copyWith(errorMessage: message);
        return;
      }

      final tempDir = await ref.read(audioTempDirectoryProvider)();
      if (!tempDir.existsSync()) {
        await tempDir.create(recursive: true);
      }
      final outputPath =
          '${tempDir.path}/whisper_raw_${DateTime.now().millisecondsSinceEpoch}.wav';

      _cleanupPath(_rawMasterPath);
      _rawMasterPath = outputPath;
      await adapter.start(outputPath);

      state = state.copyWith(
        recordingStatus: RecordingStatus.recording,
        recordingElapsedSeconds: 0,
        localFilePath: outputPath,
        waveformBars: const <double>[],
        isPreviewPlaying: false,
        previewProgress: 0.0,
        clearErrorMessage: true,
      );

      _amplitudeSub = adapter.amplitudeStream().listen(
        (level) {
          if (!ref.mounted ||
              state.recordingStatus != RecordingStatus.recording) {
            return;
          }
          final nextBars = <double>[...state.waveformBars, level];
          if (nextBars.length > 36) {
            nextBars.removeAt(0);
          }
          state = state.copyWith(waveformBars: nextBars);
        },
        onError: (_) {},
      );

      _recordingTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (state.recordingStatus != RecordingStatus.recording) {
          _cancelRecordingTimer();
          return;
        }
        final next = state.recordingElapsedSeconds + 1;
        if (next >= kMaxWhisperRecordingSeconds) {
          state = state.copyWith(
            recordingElapsedSeconds: kMaxWhisperRecordingSeconds,
          );
          unawaited(_stopRecording());
        } else {
          state = state.copyWith(recordingElapsedSeconds: next);
        }
      });
    } catch (error) {
      state = state.copyWith(
        recordingStatus: RecordingStatus.idle,
        errorMessage: 'Could not start microphone recording: $error',
      );
    }
  }

  Future<void> _stopRecording() async {
    _cancelRecordingTimer();
    final sub = _amplitudeSub;
    _amplitudeSub = null;
    if (sub != null) {
      unawaited(sub.cancel());
    }

    final adapter = ref.read(audioCaptureAdapterProvider);
    String? recordedPath;
    try {
      recordedPath = await adapter.stop();
    } catch (_) {
      recordedPath = state.localFilePath;
    }

    final resolvedPath = recordedPath ?? state.localFilePath;
    final elapsed = state.recordingElapsedSeconds;
    if (elapsed <= 0 || resolvedPath == null || resolvedPath.isEmpty) {
      _cleanupPath(resolvedPath);
      _cleanupPath(_rawMasterPath);
      _rawMasterPath = null;
      state = state.copyWith(
        recordingStatus: RecordingStatus.idle,
        recordingElapsedSeconds: 0,
        clearLocalFilePath: true,
      );
      return;
    }

    final file = File(resolvedPath);
    if (!file.existsSync() || file.lengthSync() <= 0) {
      _cleanupPath(_rawMasterPath);
      _rawMasterPath = null;
      state = state.copyWith(
        recordingStatus: RecordingStatus.idle,
        recordingElapsedSeconds: 0,
        clearLocalFilePath: true,
        waveformBars: const <double>[],
        isPreviewPlaying: false,
        previewProgress: 0.0,
        errorMessage: 'No audio was captured. Check microphone access and try again.',
      );
      return;
    }

    _rawMasterPath = resolvedPath;
    var finalPath = resolvedPath;
    if (WhisperVoiceFilter.isWavFile(resolvedPath)) {
      final tempDir = await ref.read(audioTempDirectoryProvider)();
      final seq = ++_filterSeq;
      final modulatedPath = await WhisperVoiceFilter.processAudioFile(
        rawFilePath: resolvedPath,
        mask: state.selectedMask,
        outputDirectory: tempDir,
      );
      if (!ref.mounted || seq != _filterSeq) return;
      finalPath = modulatedPath;
    }

    final outFile = File(finalPath);
    final sizeBytes = outFile.existsSync() ? outFile.lengthSync() : 0;
    if (sizeBytes <= 0 || sizeBytes > 1024 * 1024) {
      _cleanupPath(finalPath);
      _cleanupPath(_rawMasterPath);
      _rawMasterPath = null;
      state = state.copyWith(
        recordingStatus: RecordingStatus.idle,
        recordingElapsedSeconds: 0,
        clearLocalFilePath: true,
        waveformBars: const <double>[],
        isPreviewPlaying: false,
        previewProgress: 0.0,
        errorMessage: sizeBytes > 1024 * 1024
            ? 'Recording exceeded the 1 MB size limit.'
            : 'No audio was captured. Check microphone access and try again.',
      );
      return;
    }

    final bars = state.waveformBars.isNotEmpty
        ? state.waveformBars
        : List<double>.filled(16, 0.45);

    state = state.copyWith(
      recordingStatus: RecordingStatus.readyToPublish,
      localFilePath: finalPath,
      waveformBars: bars,
      clearErrorMessage: true,
    );
  }

  void _cleanupPath(String? path) {
    if (path == null || path.isEmpty) return;
    try {
      final file = File(path);
      if (file.existsSync()) {
        file.deleteSync();
      }
    } catch (_) {}
  }

  void resetRecording() {
    _filterSeq++;
    _cancelRecordingTimer();
    unawaited(_amplitudeSub?.cancel());
    _amplitudeSub = null;
    unawaited(_previewPlayer?.stop());

    _cleanupPath(state.localFilePath);
    if (_rawMasterPath != state.localFilePath) {
      _cleanupPath(_rawMasterPath);
    }
    _rawMasterPath = null;

    if (state.recordingStatus == RecordingStatus.recording) {
      unawaited(
        ref.read(audioCaptureAdapterProvider).stop().catchError((_) => null),
      );
    }

    state = state.copyWith(
      recordingStatus: RecordingStatus.idle,
      recordingElapsedSeconds: 0,
      clearLocalFilePath: true,
      waveformBars: const <double>[],
      isPreviewPlaying: false,
      previewProgress: 0.0,
      clearErrorMessage: true,
    );
  }
}

final audioProvider = NotifierProvider<AudioNotifier, AudioState>(
  AudioNotifier.new,
);
