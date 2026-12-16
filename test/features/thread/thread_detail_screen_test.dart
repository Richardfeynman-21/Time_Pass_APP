import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trashly/core/router/app_routes.dart';
import 'package:trashly/core/theme/app_spacing.dart';
import 'package:trashly/core/theme/app_theme.dart';
import 'package:trashly/features/thread/domain/models/thread_models.dart';
import 'package:trashly/features/thread/presentation/screens/thread_detail_screen.dart';

import '../../helpers/fake_api_client.dart';

Future<void> _pumpThreadScreen(
  WidgetTester tester, {
  String threadId = '1',
  Size viewport = const Size(360, 640),
  ThemeMode themeMode = ThemeMode.light,
  TextScaler textScaler = TextScaler.noScaling,
  EdgeInsets viewInsets = EdgeInsets.zero,
  EdgeInsets viewPadding = EdgeInsets.zero,
  void Function(TestBackendBundle)? configureBackend,
}) async {
  tester.view.physicalSize = viewport;
  tester.view.devicePixelRatio = 1.0;
  tester.view.viewPadding = FakeViewPadding(
    top: viewPadding.top,
    bottom: viewPadding.bottom,
    left: viewPadding.left,
    right: viewPadding.right,
  );
  tester.view.padding = FakeViewPadding(
    top: viewPadding.top,
    bottom: viewPadding.bottom,
    left: viewPadding.left,
    right: viewPadding.right,
  );
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
    tester.view.resetViewPadding();
    tester.view.resetPadding();
  });

  final backend = TestBackendBundle();
  configureBackend?.call(backend);
  await tester.pumpWidget(
    ProviderScope(
      overrides: backend.overrides,
      child: MaterialApp(
        theme: TrashlyTheme.light,
        darkTheme: TrashlyTheme.dark,
        themeMode: themeMode,
        builder: (context, child) {
          final data = MediaQuery.of(context);
          return MediaQuery(
            data: data.copyWith(
              textScaler: textScaler,
              viewInsets: viewInsets,
            ),
            child: child!,
          );
        },
        home: ThreadDetailScreen(threadId: threadId),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('ThreadDetailScreen layout, theme & accessibility', () {
    testWidgets(
        'renders cleanly without overflow or exceptions across 320x568, 360x640, 412x915, and 600x960 in Light and Dark themes',
        (tester) async {
      const viewports = <Size>[
        Size(320, 568),
        Size(360, 640),
        Size(412, 915),
        Size(600, 960),
      ];

      for (final viewport in viewports) {
        for (final mode in <ThemeMode>[ThemeMode.light, ThemeMode.dark]) {
          await _pumpThreadScreen(
            tester,
            viewport: viewport,
            themeMode: mode,
          );

          expect(find.text('Thread View'), findsOneWidget);
          expect(find.text('@velvet_chai'), findsWidgets);
          expect(
            find.text('Interstellar IMAX re-release meetup at Warangal?'),
            findsOneWidget,
          );
          expect(find.text('#Movies'), findsOneWidget);
          expect(find.text('#SpringSpree26'), findsOneWidget);
          expect(find.text('Responses'), findsOneWidget);
          expect(find.text('3'), findsWidgets);
          expect(find.textContaining('Reply as'), findsOneWidget);
          expect(tester.takeException(), isNull);
        }
      }
    });

    testWidgets(
        'adapts cleanly under TextScaler.linear(1.3) and 1.5x plus 300dp keyboard viewInsets',
        (tester) async {
      await _pumpThreadScreen(
        tester,
        viewport: const Size(320, 568),
        textScaler: const TextScaler.linear(1.3),
      );
      expect(tester.takeException(), isNull);

      await _pumpThreadScreen(
        tester,
        viewport: const Size(320, 568),
        textScaler: const TextScaler.linear(1.5),
      );
      expect(tester.takeException(), isNull);

      await _pumpThreadScreen(
        tester,
        viewport: const Size(360, 640),
        textScaler: const TextScaler.linear(1.5),
        viewInsets: const EdgeInsets.only(bottom: 300),
      );
      expect(tester.takeException(), isNull);
      expect(find.byTooltip('Send reply'), findsOneWidget);

      final sendRect = tester.getRect(find.byTooltip('Send reply'));
      expect(sendRect.bottom, lessThanOrEqualTo(640 - 300 + 0.5));
    });

    testWidgets('respects SafeArea system insets at top and bottom',
        (tester) async {
      await _pumpThreadScreen(
        tester,
        viewport: const Size(360, 640),
        viewPadding: const EdgeInsets.only(top: 24, bottom: 24),
      );

      expect(find.byType(SafeArea), findsWidgets);

      final backRect = tester.getRect(find.byTooltip('Back'));
      expect(backRect.top, greaterThanOrEqualTo(24.0 - 0.5));

      final sendRect = tester.getRect(find.byTooltip('Send reply'));
      expect(sendRect.bottom, lessThanOrEqualTo(640.0 - 24.0 + 0.5));
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'contains zero banned strings, zero BoxShadow, zero elevation > 0, and zero ios_share',
        (tester) async {
      await _pumpThreadScreen(tester, viewport: const Size(360, 640));

      const bannedSubstrings = <String>[
        'TimePass',
        'Time pass',
        'timepass',
        '9:41',
        'High Chutney Volume Forecast',
        'Next freshly poured batch expected at 8:00 AM',
        'Cryptographic thread integrity verified',
        'IIT-M',
      ];
      for (final banned in bannedSubstrings) {
        expect(find.textContaining(banned), findsNothing);
      }
      expect(find.text('TP'), findsNothing);
      expect(find.byIcon(Icons.ios_share), findsNothing);
      expect(find.byIcon(Icons.share), findsOneWidget);

      for (final element in find.byType(Container).evaluate()) {
        final widget = element.widget as Container;
        final decoration = widget.decoration;
        if (decoration is BoxDecoration) {
          expect(decoration.boxShadow, anyOf(isNull, isEmpty));
        }
      }
      for (final element in find.byType(DecoratedBox).evaluate()) {
        final widget = element.widget as DecoratedBox;
        final decoration = widget.decoration;
        if (decoration is BoxDecoration) {
          expect(decoration.boxShadow, anyOf(isNull, isEmpty));
        }
      }
      for (final element in find.byType(Material).evaluate()) {
        final widget = element.widget as Material;
        expect(widget.elevation, lessThanOrEqualTo(0));
      }
    });

    testWidgets('all primary interactive touch targets are >= 48x48dp',
        (tester) async {
      await _pumpThreadScreen(tester, viewport: const Size(360, 640));

      final finders = <Finder>[
        find.byTooltip('Back'),
        find.byTooltip('Thread options'),
        find.byTooltip('Upvote thread'),
        find.byTooltip('Downvote thread'),
        find.byTooltip('Share thread'),
        find.byTooltip('Bookmark thread'),
        find.byTooltip('Send reply'),
        find.byKey(const ValueKey<String>('thread_sort_button')),
        find.byKey(const ValueKey<String>('comment_upvote_c1')),
        find.byKey(const ValueKey<String>('comment_reply_c1')),
      ];

      for (final finder in finders) {
        await tester.scrollUntilVisible(
          finder,
          200,
          scrollable: find.byType(Scrollable).first,
        );
        expect(finder, findsOneWidget);
        final size = tester.getSize(finder);
        expect(
          size.width,
          greaterThanOrEqualTo(AppSpacing.minTouchTarget),
          reason: '$finder width ${size.width} < 48dp',
        );
        expect(
          size.height,
          greaterThanOrEqualTo(AppSpacing.minTouchTarget),
          reason: '$finder height ${size.height} < 48dp',
        );
      }
    });

    testWidgets('Image.network errorBuilder renders planar fallback cleanly',
        (tester) async {
      await _pumpThreadScreen(
        tester,
        threadId: '1',
        viewport: const Size(360, 640),
        configureBackend: (bundle) {
          bundle.adapter.threadsById['1']!['image_url'] =
              'https://invalid.local/test.png';
        },
      );
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.byType(Image), findsWidgets);
      expect(find.byIcon(Icons.image_outlined), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('ThreadDetailScreen interactions & routing', () {
    testWidgets('supports vote, bookmark, and share SnackBar', (tester) async {
      await _pumpThreadScreen(tester, viewport: const Size(360, 640));

      expect(find.text('142'), findsOneWidget);
      await tester.ensureVisible(find.byTooltip('Upvote thread'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Upvote thread'));
      await tester.pump();
      expect(find.text('143'), findsOneWidget);

      await tester.ensureVisible(find.byTooltip('Downvote thread'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Downvote thread'));
      await tester.pump();
      expect(find.text('141'), findsOneWidget);

      expect(find.byIcon(Icons.bookmark_border), findsOneWidget);
      await tester.ensureVisible(find.byTooltip('Bookmark thread'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Bookmark thread'));
      await tester.pump();
      expect(find.byIcon(Icons.bookmark), findsOneWidget);

      await tester.ensureVisible(find.byTooltip('Share thread'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Share thread'));
      await tester.pump();
      expect(find.text('Link copied to clipboard'), findsOneWidget);
    });

    testWidgets(
        'opens ThreadOptionsSheet with >=48dp rows and handles Save, Mute, Report, and Cancel',
        (tester) async {
      await _pumpThreadScreen(tester, viewport: const Size(360, 640));

      await tester.tap(find.byTooltip('Thread options'));
      await tester.pumpAndSettle();

      expect(find.text('Thread Options'), findsOneWidget);
      expect(find.text('Save Thread to Archives'), findsOneWidget);
      expect(find.text('Mute Author'), findsOneWidget);
      expect(find.text('Report Whisper'), findsOneWidget);
      expect(find.text('Cancel'), findsOneWidget);

      for (final label in <String>[
        'Save Thread to Archives',
        'Mute Author',
        'Report Whisper',
        'Cancel',
      ]) {
        final size = tester.getSize(
          find
              .ancestor(
                of: find.text(label),
                matching: find.byType(ConstrainedBox),
              )
              .first,
        );
        expect(size.height, greaterThanOrEqualTo(AppSpacing.minTouchTarget));
      }

      // Mute Author
      await tester.tap(find.text('Mute Author'));
      await tester.pumpAndSettle();
      expect(find.text('Author muted for this thread'), findsOneWidget);
      expect(find.text('Muted'), findsOneWidget);

      // Save Thread to Archives
      await tester.tap(find.byTooltip('Thread options'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save Thread to Archives'));
      await tester.pumpAndSettle();
      expect(find.text('Saved thread to archives'), findsOneWidget);
      expect(find.byIcon(Icons.bookmark), findsOneWidget);

      // Report Whisper
      await tester.tap(find.byTooltip('Thread options'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Report Whisper'));
      await tester.pumpAndSettle();
      expect(find.text('Whisper reported for review'), findsOneWidget);
      expect(find.text('Reported'), findsOneWidget);

      // Cancel
      await tester.tap(find.byTooltip('Thread options'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(find.text('Thread Options'), findsNothing);
    });

    testWidgets('sort selector changes comment order', (tester) async {
      await _pumpThreadScreen(tester, viewport: const Size(412, 915));

      final sortFinder =
          find.byKey(const ValueKey<String>('thread_sort_button'));
      await tester.ensureVisible(sortFinder);
      await tester.pumpAndSettle();
      await tester.tap(sortFinder);
      await tester.pumpAndSettle();

      await tester.tap(find.text(CommentSortOrder.newest.label).last);
      await tester.pumpAndSettle();

      expect(find.text('Sort: Newest'), findsOneWidget);

      // In Newest order, @campus_runner (3m) precedes @silent_circuit (14m).
      await tester.scrollUntilVisible(
        find.text('@silent_circuit'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      final runnerY = tester.getTopLeft(find.text('@campus_runner')).dy;
      final silentY = tester.getTopLeft(find.text('@silent_circuit')).dy;
      expect(runnerY, lessThan(silentY));
    });

    testWidgets(
        'renders nested OP comment badge, toggles comment upvote, and handles Reply target',
        (tester) async {
      await _pumpThreadScreen(tester, viewport: const Size(412, 915));

      await tester.scrollUntilVisible(
        find.text('@silent_circuit'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('@silent_circuit'), findsOneWidget);
      expect(find.text('OP'), findsNWidgets(2));

      await tester.scrollUntilVisible(
        find.text('@campus_runner'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('@campus_runner'), findsOneWidget);

      // Comment upvote toggles 19 -> 20 -> 19
      final upvoteFinder =
          find.byKey(const ValueKey<String>('comment_upvote_c1'));
      await tester.scrollUntilVisible(
        upvoteFinder,
        -200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('19'), findsOneWidget);
      await tester.tap(upvoteFinder);
      await tester.pump();
      expect(find.text('20'), findsOneWidget);

      await tester.tap(upvoteFinder);
      await tester.pump();
      expect(find.text('19'), findsOneWidget);

      // Tapping Reply sets target banner, and Cancel reply target clears it
      final replyButton = find.byKey(const ValueKey<String>('comment_reply_c1'));
      await tester.ensureVisible(replyButton);
      await tester.pumpAndSettle();
      await tester.tap(replyButton);
      await tester.pumpAndSettle();
      expect(find.text('Replying to @silent_circuit'), findsOneWidget);

      await tester.tap(find.byTooltip('Cancel reply target'));
      await tester.pumpAndSettle();
      expect(find.text('Replying to @silent_circuit'), findsNothing);

      // Tapping Reply again and submitting updates tree and response count
      await tester.tap(replyButton);
      await tester.pumpAndSettle();
      expect(find.text('Replying to @silent_circuit'), findsOneWidget);

      await tester.enterText(
        find.byType(TextField),
        'Meet at 1.8K mess at 8 AM sharp!',
      );
      await tester.tap(find.byTooltip('Send reply'));
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('Meet at 1.8K mess at 8 AM sharp!'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Meet at 1.8K mess at 8 AM sharp!'), findsOneWidget);
      expect(find.text('Replying to @silent_circuit'), findsNothing);
      expect(find.text('4'), findsWidgets);
    });

    testWidgets('empty or whitespace-only reply is blocked cleanly',
        (tester) async {
      await _pumpThreadScreen(tester, viewport: const Size(412, 915));

      await tester.tap(find.byTooltip('Send reply'));
      await tester.pump();
      expect(find.text('3'), findsWidgets);

      await tester.enterText(find.byType(TextField), '   \n\t  ');
      await tester.tap(find.byTooltip('Send reply'));
      await tester.pump();

      expect(find.text('3'), findsWidgets);
      expect(find.text('4'), findsNothing);
    });

    testWidgets('Back button navigates cleanly inside GoRouter', (tester) async {
      final router = GoRouter(
        initialLocation: AppRoutes.threadDetailPath('2'),
        routes: <RouteBase>[
          GoRoute(
            path: AppRoutes.feed,
            builder: (_, _) =>
                const Scaffold(body: Center(child: Text('Feed Home'))),
          ),
          GoRoute(
            path: AppRoutes.threadDetail,
            builder: (_, state) => ThreadDetailScreen(
              threadId: state.pathParameters['id'] ?? '1',
            ),
          ),
        ],
      );
      addTearDown(router.dispose);

      final backend = TestBackendBundle();
      await tester.pumpWidget(
        ProviderScope(
          overrides: backend.overrides,
          child: MaterialApp.router(
            theme: TrashlyTheme.light,
            routerConfig: router,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Thread View'), findsOneWidget);
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();

      expect(find.text('Feed Home'), findsOneWidget);
    });

    testWidgets(
        'renders interactive poll in ThreadDetailScreen and updates vote counts',
        (tester) async {
      await _pumpThreadScreen(
        tester,
        threadId: '1',
        viewport: const Size(360, 640),
      );

      expect(find.text('Best showtime for Friday?'), findsOneWidget);
      expect(find.text('6:30 PM Show'), findsOneWidget);
      expect(find.text('9:45 PM Show'), findsOneWidget);
      expect(find.text('40 votes'), findsOneWidget);

      final optionSize = tester.getSize(
        find
            .ancestor(
              of: find.text('6:30 PM Show'),
              matching: find.byType(ConstrainedBox),
            )
            .first,
      );
      expect(optionSize.height, greaterThanOrEqualTo(AppSpacing.minTouchTarget));

      await tester.ensureVisible(find.text('6:30 PM Show'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('6:30 PM Show'));
      await tester.pumpAndSettle();

      expect(find.text('41 votes'), findsOneWidget);
      expect(find.textContaining('Voted'), findsOneWidget);
      expect(find.text('37%'), findsOneWidget);
      expect(find.text('63%'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'renders audio whisper player in ThreadDetailScreen and toggles playback across themes',
        (tester) async {
      for (final mode in <ThemeMode>[ThemeMode.light, ThemeMode.dark]) {
        await _pumpThreadScreen(
          tester,
          threadId: '3',
          viewport: const Size(360, 640),
          themeMode: mode,
        );

        expect(
          find.text('Acoustic whisper from Innovation Garage terrace'),
          findsOneWidget,
        );
        expect(find.text('Whisper · 0:18'), findsOneWidget);
        expect(find.text('Deep Shadow'), findsOneWidget);
        expect(find.text('0:18'), findsOneWidget);
        expect(find.byTooltip('Play whisper audio'), findsOneWidget);

        final playSize = tester.getSize(find.byTooltip('Play whisper audio'));
        expect(playSize.width, greaterThanOrEqualTo(AppSpacing.minTouchTarget));
        expect(playSize.height, greaterThanOrEqualTo(AppSpacing.minTouchTarget));

        await tester.tap(find.byTooltip('Play whisper audio'));
        await tester.pumpAndSettle();

        expect(find.byTooltip('Pause whisper audio'), findsOneWidget);
        expect(find.text('Playing · 0:18'), findsOneWidget);

        await tester.tap(find.byTooltip('Pause whisper audio'));
        await tester.pumpAndSettle();

        expect(find.byTooltip('Play whisper audio'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets(
        'rapidly tapping Send reply posts only a single comment without duplicates',
        (tester) async {
      await _pumpThreadScreen(
        tester,
        threadId: '1',
        viewport: const Size(412, 915),
      );

      await tester.enterText(
        find.byType(TextField),
        'One single unique comment',
      );
      await tester.pump();

      final sendButton = find.byTooltip('Send reply');
      // Rapidly trigger send multiple times before settling.
      await tester.tap(sendButton);
      await tester.tap(sendButton, warnIfMissed: false);
      await tester.tap(sendButton, warnIfMissed: false);
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('One single unique comment'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('One single unique comment'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
