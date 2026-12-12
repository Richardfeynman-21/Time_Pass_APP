import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trashly/features/audio/domain/models/audio_models.dart';
import 'package:trashly/features/audio/presentation/providers/audio_provider.dart';

import '../../helpers/fake_api_client.dart';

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
  });
}
