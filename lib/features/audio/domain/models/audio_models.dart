import 'package:flutter/foundation.dart';

/// Maximum allowed duration (in seconds) for a recorded whisper tape.
const int kMaxWhisperRecordingSeconds = 45;

/// Available voice modulation presets for scrambled recording.
enum VoiceModulationMask {
  deepShadow('Deep Shadow'),
  highHelium('High Helium'),
  neutralShift('Neutral Shift'),
  robotic('Robotic');

  const VoiceModulationMask(this.label);

  final String label;
}

/// Lifecycle state of the inline Whisper Tape recorder.
enum RecordingStatus {
  idle,
  recording,
  readyToPublish,
}

/// Formats playback seconds as `m:ss` (e.g. `0:24`).
String formatWhisperSeconds(int seconds) {
  final clamped = seconds < 0 ? 0 : seconds;
  final minutes = clamped ~/ 60;
  final remainingSeconds = (clamped % 60).toString().padLeft(2, '0');
  return '$minutes:$remainingSeconds';
}

/// Formats recorder seconds as `mm:ss` (e.g. `00:45`).
String formatRecorderTimer(int seconds) {
  final clamped = seconds < 0 ? 0 : seconds;
  final minutes = (clamped ~/ 60).toString().padLeft(2, '0');
  final remainingSeconds = (clamped % 60).toString().padLeft(2, '0');
  return '$minutes:$remainingSeconds';
}

/// Immutable recorder state for the Whisper audio composer.
@immutable
class AudioState {
  const AudioState({
    this.selectedMask = VoiceModulationMask.neutralShift,
    this.recordingStatus = RecordingStatus.idle,
    this.recordingElapsedSeconds = 0,
    this.localFilePath,
    this.waveformBars = const <double>[],
    this.isPreviewPlaying = false,
    this.previewProgress = 0.0,
    this.errorMessage,
  });

  final VoiceModulationMask selectedMask;
  final RecordingStatus recordingStatus;
  final int recordingElapsedSeconds;
  final String? localFilePath;
  final List<double> waveformBars;
  final bool isPreviewPlaying;
  final double previewProgress;
  final String? errorMessage;

  AudioState copyWith({
    VoiceModulationMask? selectedMask,
    RecordingStatus? recordingStatus,
    int? recordingElapsedSeconds,
    String? localFilePath,
    bool clearLocalFilePath = false,
    List<double>? waveformBars,
    bool? isPreviewPlaying,
    double? previewProgress,
    String? errorMessage,
    bool clearErrorMessage = false,
  }) {
    return AudioState(
      selectedMask: selectedMask ?? this.selectedMask,
      recordingStatus: recordingStatus ?? this.recordingStatus,
      recordingElapsedSeconds:
          recordingElapsedSeconds ?? this.recordingElapsedSeconds,
      localFilePath: clearLocalFilePath
          ? null
          : (localFilePath ?? this.localFilePath),
      waveformBars: waveformBars ?? this.waveformBars,
      isPreviewPlaying: isPreviewPlaying ?? this.isPreviewPlaying,
      previewProgress: previewProgress ?? this.previewProgress,
      errorMessage:
          clearErrorMessage ? null : (errorMessage ?? this.errorMessage),
    );
  }
}
