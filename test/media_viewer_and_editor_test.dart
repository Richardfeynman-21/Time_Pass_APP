import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trashly/core/media/media_upload_service.dart';
import 'package:trashly/core/theme/app_theme.dart';
import 'package:trashly/core/widgets/trashly_media_editor.dart';
import 'package:trashly/core/widgets/trashly_media_viewer.dart';
import 'package:trashly/features/feed/domain/models/feed_models.dart';
import 'package:trashly/features/feed/presentation/widgets/feed_post_card.dart';
import 'package:trashly/features/thread/domain/models/thread_models.dart';
import 'package:trashly/features/thread/presentation/widgets/thread_op_card.dart';

import 'helpers/fake_api_client.dart';

// Valid 1x1 opaque red PNG bytes for deterministic offline tests.
final List<int> _kTestRedPngBytes = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAIAAACQd1PeAAAADElEQVR42mP4z8AAAAMBAQD3A0FDAAAAAElFTkSuQmCC',
);

Future<File> _writeTestPng(Directory dir, {String name = 'sample.png'}) async {
  final file = File('${dir.path}/$name');
  file.writeAsBytesSync(_kTestRedPngBytes, flush: true);
  return file;
}

void main() {
  group('TrashlyMediaViewer & TrashlyMediaEditor', () {
    testWidgets(
        'X-style TrashlyMediaViewer renders gallery counter and interactive actions',
        (tester) async {
      var liked = 0;
      var bookmarked = 0;
      final dir = Directory.systemTemp.createTempSync('trashly_viewer_test_');
      addTearDown(() {
        if (dir.existsSync()) dir.deleteSync(recursive: true);
      });
      final png = File('${dir.path}/sample.png')
        ..writeAsBytesSync(_kTestRedPngBytes, flush: true);

      await tester.pumpWidget(
        MaterialApp(
          theme: TrashlyTheme.dark,
          home: TrashlyMediaViewer(
            items: <MediaViewerItem>[
              MediaViewerItem.file(png),
              MediaViewerItem.file(png),
            ],
            postContext: MediaViewerPostContext(
              authorHandle: '@velvet_chai',
              authorMeta: "CSE '26 · 10m ago",
              bodyText: 'Sunset from campus roof',
              score: 12,
              commentCount: 3,
              onLike: () => liked++,
              onBookmark: () => bookmarked++,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('@velvet_chai'), findsOneWidget);
      expect(find.text('1 / 2'), findsOneWidget);
      expect(find.text('Sunset from campus roof'), findsOneWidget);
      expect(find.text('12'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.favorite_border));
      await tester.pump();
      expect(liked, 1);
      expect(find.text('13'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.bookmark_border));
      await tester.pump();
      expect(bookmarked, 1);
      expect(tester.takeException(), isNull);
    });

    test('MediaImageFilter matrices and MediaUploadService.prepareEditedImageBytes work cleanly',
        () async {
      final dir = Directory.systemTemp.createTempSync('trashly_editor_svc_');
      addTearDown(() {
        if (dir.existsSync()) dir.deleteSync(recursive: true);
      });
      const channel = MethodChannel('plugins.flutter.io/path_provider');
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async => dir.path);
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null);
      });

      final backend = TestBackendBundle();
      final mediaService = MediaUploadService(apiClient: backend.apiClient);
      final prepared = await mediaService.prepareEditedImageBytes(
        Uint8List.fromList(_kTestRedPngBytes),
        displayName: 'campus_edited.jpg',
      );
      expect(prepared.file.existsSync(), isTrue);
      expect(prepared.sizeBytes, greaterThan(0));
      expect(prepared.contentType, 'image/jpeg');
      expect(prepared.displayName, 'campus_edited.jpg');

      for (final filter in MediaImageFilter.values) {
        if (filter == MediaImageFilter.original) {
          expect(filter.colorFilter, isNull);
        } else {
          expect(filter.matrix, hasLength(20));
          expect(filter.colorFilter, isNotNull);
        }
      }
    });

    testWidgets(
        'TrashlyMediaEditorScreen renders crop, rotate, flip, and filter tools without overflow',
        (tester) async {
      final dir = Directory.systemTemp.createTempSync('trashly_editor_ui_');
      addTearDown(() {
        if (dir.existsSync()) dir.deleteSync(recursive: true);
      });
      final png = await _writeTestPng(dir);
      final backend = TestBackendBundle();
      final mediaService = MediaUploadService(apiClient: backend.apiClient);
      final initial = PreparedMediaFile(
        file: png,
        contentType: 'image/png',
        sizeBytes: png.lengthSync(),
        displayName: 'sample.png',
      );

      PreparedMediaFile? poppedMedia;
      await tester.pumpWidget(
        MaterialApp(
          theme: TrashlyTheme.dark,
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () async {
                    poppedMedia = await showTrashlyMediaEditor(
                      context,
                      initialMedia: initial,
                      mediaService: mediaService,
                    );
                  },
                  child: const Text('Open Editor'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Editor'));
      await tester.pumpAndSettle();

      expect(find.text('Edit media'), findsOneWidget);
      await tester.tap(find.text('Rotate'));
      await tester.tap(find.text('Flip'));
      await tester.tap(find.text('1:1'));
      await tester.tap(find.text('B&W'));
      await tester.pumpAndSettle();

      // Reset returns to unedited state cleanly so Save pops original immediately.
      await tester.tap(find.text('Reset'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();

      expect(poppedMedia, isNotNull);
      expect(poppedMedia!.file.path, initial.file.path);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'FeedPostCard renders multi-image X collage and opens TrashlyMediaViewer on tap',
        (tester) async {
      const post = FeedPost(
        id: 'p_multi',
        kind: FeedPostKind.standard,
        authorHandle: '@velvet_chai',
        authorBadge: "CSE '26",
        timeAgo: '5m ago',
        title: 'Campus sky',
        body: 'Three angles from the terrace',
        score: 42,
        commentCount: 7,
        imageUrl: 'https://example.invalid/1.jpg',
        imageUrls: <String>[
          'https://example.invalid/1.jpg',
          'https://example.invalid/2.jpg',
          'https://example.invalid/3.jpg',
        ],
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: TrashlyTheme.light,
          home: Scaffold(
            body: FeedPostCard(
              post: post,
              onTap: () {},
              onUpvote: () {},
              onDownvote: () {},
              onToggleBookmark: () {},
              onShare: () {},
              onMoreOptions: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Multi-image collage renders 3 Image.network widgets inside FeedPostCard.
      expect(find.byType(Image), findsNWidgets(3));

      // Tapping the second image tile opens TrashlyMediaViewer at 2 / 3.
      await tester.tap(find.byType(Image).at(1));
      await tester.pumpAndSettle();

      expect(find.byType(TrashlyMediaViewer), findsOneWidget);
      expect(find.text('2 / 3'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(TrashlyMediaViewer),
          matching: find.text('Three angles from the terrace'),
        ),
        findsOneWidget,
      );

      await tester.tap(find.byTooltip('Close media viewer'));
      await tester.pumpAndSettle();
      expect(find.byType(TrashlyMediaViewer), findsNothing);
    });

    testWidgets(
        'FeedPostCard and ThreadOpCard never duplicate identical or lead-line post descriptions',
        (tester) async {
      // Case 1: Single-line post where composer put same text in title & body
      const dupPost = FeedPost(
        id: 'p_dup',
        kind: FeedPostKind.standard,
        authorHandle: '@velvet_chai',
        timeAgo: 'Just now',
        title: 'Midnight maggi at 1.8K canteen!',
        body: 'Midnight maggi at 1.8K canteen!',
        score: 1,
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: TrashlyTheme.light,
          home: Scaffold(
            body: FeedPostCard(
              post: dupPost,
              onTap: () {},
              onUpvote: () {},
              onDownvote: () {},
              onToggleBookmark: () {},
              onShare: () {},
              onMoreOptions: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Midnight maggi at 1.8K canteen!'), findsOneWidget);

      // Case 2: Multi-line post where title is first line of body
      final multiResolved = resolvePostDisplayContent(
        'Midnight Samosa Drop',
        'Midnight Samosa Drop\nFresh batch at canteen!',
      );
      expect(multiResolved.title, 'Midnight Samosa Drop');
      expect(multiResolved.body, 'Fresh batch at canteen!');

      // Case 3: ThreadOpCard with duplicated title & body renders once
      const dupThread = ThreadDetail(
        id: 'p_dup',
        authorHandle: '@velvet_chai',
        authorMeta: 'Just now',
        title: 'Same lead paragraph in thread',
        body: 'Same lead paragraph in thread',
        score: 1,
        totalResponses: 0,
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: TrashlyTheme.light,
          home: Scaffold(
            body: SingleChildScrollView(
              child: ThreadOpCard(
                thread: dupThread,
                onUpvote: () {},
                onDownvote: () {},
                onShare: () {},
                onBookmark: () {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Same lead paragraph in thread'), findsOneWidget);
    });
  });
}
