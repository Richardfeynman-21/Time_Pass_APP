import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trashly/core/theme/app_radius.dart';
import 'package:trashly/core/theme/app_theme.dart';
import 'package:trashly/features/audio/domain/models/audio_models.dart';
import 'package:trashly/features/audio/presentation/providers/audio_provider.dart';
import 'package:trashly/features/audio/presentation/widgets/whisper_recorder_card.dart';
import 'package:trashly/features/feed/domain/models/feed_models.dart';
import 'package:trashly/features/feed/presentation/providers/feed_provider.dart';
import 'package:trashly/features/feed/presentation/screens/campus_feed_screen.dart';
import 'package:trashly/features/feed/presentation/screens/new_post_screen.dart';

import '../../helpers/fake_api_client.dart';

void main() {
  group('NewPostScreen audio recorder and rounded text box', () {
    testWidgets('body text box uses rounded OutlineInputBorder corners',
        (tester) async {
      final backend = TestBackendBundle();
      await tester.pumpWidget(
        ProviderScope(
          overrides: backend.overrides,
          child: MaterialApp(
            theme: TrashlyTheme.light,
            home: const NewPostScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final textField = tester.widget<TextField>(find.byType(TextField).first);
      final decoration = textField.decoration!;
      expect(decoration.filled, isTrue);
      expect(decoration.border, isA<OutlineInputBorder>());
      expect(
        (decoration.border! as OutlineInputBorder).borderRadius,
        AppRadius.inputAll,
      );
      expect(
        (decoration.enabledBorder! as OutlineInputBorder).borderRadius,
        AppRadius.inputAll,
      );
      expect(
        (decoration.focusedBorder! as OutlineInputBorder).borderRadius,
        AppRadius.inputAll,
      );
    });

    testWidgets(
        'toggles audio recorder, records whisper, and posts to feedProvider',
        (tester) async {
      late ProviderContainer container;
      final backend = TestBackendBundle();
      await tester.pumpWidget(
        ProviderScope(
          overrides: backend.overrides,
          child: Consumer(
            builder: (context, ref, child) {
              container = ProviderScope.containerOf(context);
              return MaterialApp(
                theme: TrashlyTheme.light,
                home: const CampusFeedScreen(),
              );
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Open NewPostScreen directly in audio mode from the feed compose bar.
      await tester.tap(find.bySemanticsLabel('Record audio'));
      await tester.pumpAndSettle();

      expect(find.byType(NewPostScreen), findsOneWidget);
      expect(find.byType(WhisperRecorderCard), findsOneWidget);

      // Select Deep Shadow voice mask and record for 2s.
      await tester.ensureVisible(find.text('Deep Shadow'));
      await tester.tap(find.text('Deep Shadow'));
      await tester.pumpAndSettle();

      final startRecord = find.bySemanticsLabel('Start recording');
      await tester.ensureVisible(startRecord);
      await tester.tap(startRecord);
      await tester.pump(const Duration(seconds: 2));

      expect(find.textContaining('00:02'), findsOneWidget);

      await tester.tap(find.bySemanticsLabel('Stop recording'));
      await tester.pumpAndSettle();

      expect(find.textContaining('Ready to post'), findsOneWidget);
      expect(find.text('0:02'), findsOneWidget);

      // Optional caption in rounded text box + Post.
      await tester.ensureVisible(find.byType(TextField).first);
      await tester.enterText(
        find.byType(TextField).first,
        'Late night lab whisper',
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Post'));
      await tester.pumpAndSettle();

      // NewPostScreen popped and FeedProvider received a whisperAudio post.
      expect(find.byType(NewPostScreen), findsNothing);
      final latestPost = container.read(feedProvider).posts.first;
      expect(latestPost.kind, FeedPostKind.whisperAudio);
      expect(latestPost.title, 'Late night lab whisper');
      expect(latestPost.audioDurationLabel, '0:02');
      expect(latestPost.waveformBars, isNotEmpty);
      expect(latestPost.tags, contains('#DeepShadow'));

      // Recorder state was reset cleanly after posting.
      final audioState = container.read(audioProvider);
      expect(audioState.recordingStatus, RecordingStatus.idle);
      expect(audioState.recordingElapsedSeconds, 0);
    });

    testWidgets('discarding or closing audio recorder resets audio state',
        (tester) async {
      late ProviderContainer container;
      final backend = TestBackendBundle();
      await tester.pumpWidget(
        ProviderScope(
          overrides: backend.overrides,
          child: Consumer(
            builder: (context, ref, child) {
              container = ProviderScope.containerOf(context);
              return MaterialApp(
                theme: TrashlyTheme.dark,
                home: const NewPostScreen(),
              );
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(WhisperRecorderCard), findsNothing);

      await tester.tap(find.bySemanticsLabel('Record audio'));
      await tester.pumpAndSettle();
      expect(find.byType(WhisperRecorderCard), findsOneWidget);

      await tester.ensureVisible(find.bySemanticsLabel('Start recording'));
      await tester.tap(find.bySemanticsLabel('Start recording'));
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(find.bySemanticsLabel('Stop recording'));
      await tester.pumpAndSettle();

      expect(
        container.read(audioProvider).recordingStatus,
        RecordingStatus.readyToPublish,
      );

      await tester.ensureVisible(find.text('Discard Audio'));
      await tester.tap(find.text('Discard Audio'));
      await tester.pumpAndSettle();

      expect(
        container.read(audioProvider).recordingStatus,
        RecordingStatus.idle,
      );
      expect(container.read(audioProvider).recordingElapsedSeconds, 0);

      await tester.ensureVisible(find.bySemanticsLabel('Remove audio recorder'));
      await tester.tap(find.bySemanticsLabel('Remove audio recorder'));
      await tester.pumpAndSettle();

      expect(find.byType(WhisperRecorderCard), findsNothing);
    });

    testWidgets('omits audience filter pill in post header', (tester) async {
      final backend = TestBackendBundle();
      await tester.pumpWidget(
        ProviderScope(
          overrides: backend.overrides,
          child: MaterialApp(
            theme: TrashlyTheme.light,
            home: const NewPostScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.bySemanticsLabel(RegExp(r'^Audience:')), findsNothing);
      expect(find.text('Campus'), findsNothing);
      expect(find.text('Friends'), findsNothing);
      expect(find.text('1.8K Hostel'), findsNothing);
    });

    testWidgets('places Anon toggle in the top header beside Post button',
        (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final backend = TestBackendBundle();
      await tester.pumpWidget(
        ProviderScope(
          overrides: backend.overrides,
          child: MaterialApp(
            theme: TrashlyTheme.light,
            home: const NewPostScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final anonRect = tester.getRect(find.text('Anon'));
      final postRect = tester.getRect(find.text('Post'));
      expect((anonRect.center.dy - postRect.center.dy).abs(), lessThan(4.0));
      expect(anonRect.right, lessThan(postRect.left));

      await tester.tap(find.text('Anon'));
      await tester.pumpAndSettle();
      expect(find.text('Anonymous Student'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
