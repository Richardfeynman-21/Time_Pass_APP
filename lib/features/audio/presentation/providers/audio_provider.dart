import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:record/record.dart';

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
    final status = await Permission.microphone.request();
    if (!status.isGranted) {
      return false;
    }
    return _recorder.hasPermission();
  }

  @override
  Future<void> start(String outputPath) async {
    await _recorder.start(
      const RecordConfig(
        encoder: AudioEncoder.aacLc,
        bitRate: 64000,
        sampleRate: 44100,
        numChannels: 1,
      ),
      path: outputPath,
    );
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

/// Resolvable temp-directory helper so widget tests can avoid platform channels.
final audioTempDirectoryProvider = Provider<Future<Directory> Function()>(
  (ref) => getTemporaryDirectory,
);

/// Riverpod 3 controller for the 45s scrambled voice recorder in the composer.
class AudioNotifier extends Notifier<AudioState> {
  Timer? _recordingTimer;
  StreamSubscription<double>? _amplitudeSub;
  bool _isTransitioning = false;

  @override
  AudioState build() {
    ref.onDispose(() {
      _cancelRecordingTimer();
      unawaited(_amplitudeSub?.cancel());
    });
    return const AudioState();
  }

  void _cancelRecordingTimer() {
    _recordingTimer?.cancel();
    _recordingTimer = null;
  }

  void selectMask(VoiceModulationMask mask) {
    if (state.recordingStatus == RecordingStatus.recording) return;
    if (state.selectedMask == mask) return;
    state = state.copyWith(selectedMask: mask, clearErrorMessage: true);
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
    await _amplitudeSub?.cancel();
    _amplitudeSub = null;

    final adapter = ref.read(audioCaptureAdapterProvider);
    try {
      final hasPerm = await adapter.ensurePermission();
      if (!hasPerm) {
        state = state.copyWith(
          errorMessage: 'Microphone permission is required to record whispers.',
        );
        return;
      }

      final tempDir = await ref.read(audioTempDirectoryProvider)();
      final outputPath =
          '${tempDir.path}/whisper_${DateTime.now().millisecondsSinceEpoch}.m4a';

      await adapter.start(outputPath);

      state = state.copyWith(
        recordingStatus: RecordingStatus.recording,
        recordingElapsedSeconds: 0,
        localFilePath: outputPath,
        waveformBars: const <double>[],
        clearErrorMessage: true,
      );

      _amplitudeSub = adapter.amplitudeStream().listen((level) {
        if (state.recordingStatus != RecordingStatus.recording) return;
        final nextBars = <double>[...state.waveformBars, level];
        if (nextBars.length > 36) {
          nextBars.removeAt(0);
        }
        state = state.copyWith(waveformBars: nextBars);
      });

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
      state = state.copyWith(
        recordingStatus: RecordingStatus.idle,
        recordingElapsedSeconds: 0,
        clearLocalFilePath: true,
      );
      return;
    }

    final file = File(resolvedPath);
    if (file.existsSync()) {
      final sizeBytes = file.lengthSync();
      if (sizeBytes > 1024 * 1024) {
        try {
          file.deleteSync();
        } catch (_) {}
        state = state.copyWith(
          recordingStatus: RecordingStatus.idle,
          recordingElapsedSeconds: 0,
          clearLocalFilePath: true,
          waveformBars: const <double>[],
          errorMessage: 'Recording exceeded the 1 MB size limit.',
        );
        return;
      }
    }

    final bars = state.waveformBars.isNotEmpty
        ? state.waveformBars
        : List<double>.filled(16, 0.45);

    state = state.copyWith(
      recordingStatus: RecordingStatus.readyToPublish,
      localFilePath: resolvedPath,
      waveformBars: bars,
      clearErrorMessage: true,
    );
  }

  void resetRecording() {
    _cancelRecordingTimer();
    unawaited(_amplitudeSub?.cancel());
    _amplitudeSub = null;

    final existingPath = state.localFilePath;
    if (existingPath != null && existingPath.isNotEmpty) {
      final file = File(existingPath);
      try {
        if (file.existsSync()) {
          file.deleteSync();
        }
      } catch (_) {}
    }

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
      clearErrorMessage: true,
    );
  }
}

final audioProvider = NotifierProvider<AudioNotifier, AudioState>(
  AudioNotifier.new,
);
