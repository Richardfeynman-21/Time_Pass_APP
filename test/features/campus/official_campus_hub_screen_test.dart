import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trashly/core/cache/local_cache_store.dart';
import 'package:trashly/core/theme/app_theme.dart';
import 'package:trashly/core/widgets/trashly_shell_scaffold.dart';
import 'package:trashly/features/campus/domain/models/campus_models.dart';
import 'package:trashly/features/campus/presentation/providers/campus_provider.dart';
import 'package:trashly/features/campus/presentation/screens/event_detail_screen.dart';
import 'package:trashly/features/campus/presentation/screens/official_campus_hub_screen.dart';
import 'package:trashly/features/campus/presentation/screens/opportunity_detail_screen.dart';
import 'package:trashly/features/campus/presentation/widgets/campus_event_card.dart';
import 'package:trashly/features/campus/presentation/widgets/campus_segmented_tabs.dart';

import '../../helpers/fake_api_client.dart';

class _EmptyCampusNotifier extends CampusNotifier {
  @override
  CampusState build() {
    return const CampusState(
      events: <CampusEvent>[],
      questions: <AlumniQuestion>[],
      opportunities: <CampusOpportunity>[],
    );
  }

  @override
  Future<void> ensureLoaded() async {}

  @override
  Future<void> loadAll() async {}
}

class _FixedEventsCampusNotifier extends CampusNotifier {
  _FixedEventsCampusNotifier(
    this._events, {
    this._savedEvents = const <String, CampusEvent>{},
    this._opportunities = const <CampusOpportunity>[],
  });

  final List<CampusEvent> _events;
  final Map<String, CampusEvent> _savedEvents;
  final List<CampusOpportunity> _opportunities;

  @override
  CampusState build() {
    return CampusState(
      events: _events,
      savedEvents: _savedEvents,
      questions: const <AlumniQuestion>[],
      opportunities: _opportunities,
      hasInitialized: true,
    );
  }

  @override
  Future<void> ensureLoaded() async {}

  @override
  Future<void> loadAll() async {}
}

List<String> _mockExternalBrowser({
  bool Function(String url)? onOpen,
  bool throwError = false,
}) {
  final launchedUrls = <String>[];
  const channel = MethodChannel('com.trashly.app/oauth');
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(channel, (call) async {
    if (call.method == 'openBrowser') {
      if (throwError) {
        throw PlatformException(code: 'BROWSER_ERROR', message: 'Cannot open');
      }
      final args = Map<String, dynamic>.from(call.arguments as Map);
      final url = args['url'] as String;
      launchedUrls.add(url);
      return onOpen?.call(url) ?? true;
    }
    return null;
  });
  addTearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });
  return launchedUrls;
}

Future<void> _pumpCampusHub(
  WidgetTester tester, {
  Size viewport = const Size(360, 640),
  ThemeMode themeMode = ThemeMode.light,
  double textScale = 1.0,
  EdgeInsets viewInsets = EdgeInsets.zero,
  List<Override> overrides = const <Override>[],
}) async {
  tester.view.physicalSize = viewport;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  final backend = TestBackendBundle();
  await tester.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
      overrides: <Override>[
        ...backend.overrides,
        ...overrides,
      ],
      child: MaterialApp(
        theme: TrashlyTheme.light,
        darkTheme: TrashlyTheme.dark,
        themeMode: themeMode,
        builder: (context, child) {
          final mq = MediaQuery.of(context);
          return MediaQuery(
            data: mq.copyWith(
              textScaler: TextScaler.linear(textScale),
              viewInsets: viewInsets,
            ),
            child: child!,
          );
        },
        home: const OfficialCampusHubScreen(),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 50));
}

void main() {
  group('OfficialCampusHubScreen', () {
    testWidgets(
        'renders cleanly across 360x640, 412x915, and 600x960 in Light and Dark themes with 1.3x and 1.5x text scale',
        (tester) async {
      for (final viewport in <Size>[
        const Size(360, 640),
        const Size(412, 915),
        const Size(600, 960),
      ]) {
        for (final mode in <ThemeMode>[ThemeMode.light, ThemeMode.dark]) {
          for (final scale in <double>[1.3, 1.5]) {
            await _pumpCampusHub(
              tester,
              viewport: viewport,
              themeMode: mode,
              textScale: scale,
            );

            expect(find.text('Official Hub'), findsOneWidget);
            expect(find.byIcon(Icons.verified), findsWidgets);
            expect(find.text('Events'), findsOneWidget);
            expect(find.text('Ask Alumni'), findsOneWidget);
            expect(find.text('Opportunities'), findsOneWidget);
            expect(find.byType(AppBar), findsNothing);
            expect(find.byType(NavigationBar), findsNothing);
            expect(find.byIcon(Icons.arrow_back), findsNothing);
            expect(find.byType(StitchProfileHeaderButton), findsOneWidget);
            expect(find.textContaining('TimePass'), findsNothing);
            expect(find.textContaining('9:41'), findsNothing);
            expect(find.text('Purge'), findsNothing);
            expect(tester.takeException(), isNull);

            await tester.tap(find.text('Ask Alumni'));
            await tester.pump();
            expect(find.text('Alumni network is coming soon'), findsOneWidget);
            expect(find.text("Suggest what you'd like to see"), findsOneWidget);
            expect(tester.takeException(), isNull);

            await tester.tap(find.text('Opportunities'));
            await tester.pump();
            expect(
              find.text('Summer Undergraduate Research Fellowship'),
              findsWidgets,
            );
            expect(tester.takeException(), isNull);
          }
        }
      }
    });

    testWidgets(
        'renders only All, Live, Upcoming, Completed event filters without category filters or day headers',
        (tester) async {
      await _pumpCampusHub(tester, viewport: const Size(412, 915));

      // Required status filters exist.
      expect(find.text('All'), findsWidgets);
      expect(find.text('Live'), findsOneWidget);
      expect(find.text('Upcoming'), findsOneWidget);
      expect(find.text('Completed'), findsWidgets);

      // Removed category filters and sticky date group headers do not exist.
      expect(find.text('Fests'), findsNothing);
      expect(find.text('Cultural'), findsNothing);
      expect(find.text('Sports'), findsNothing);
      expect(find.text('Workshops'), findsNothing);
      expect(find.text('TODAY'), findsNothing);
      expect(find.text('TOMORROW'), findsNothing);

      // Priority event (ev_1) is featured at the top with PRIORITY badge.
      expect(find.text('PRIORITY'), findsOneWidget);
      expect(find.text('Priority event'), findsOneWidget);
      expect(find.text('Annual Campus Hackathon 2026'), findsWidgets);

      // Tap Live filter -> only live event shown (ev_1 is upcoming, so hidden).
      await tester.tap(find.text('Live'));
      await tester.pump();
      expect(
        find.text('Summer Internship AMA with 2022 Alumni'),
        findsOneWidget,
      );
      expect(find.text('Annual Campus Hackathon 2026'), findsNothing);
      expect(find.text('PRIORITY'), findsNothing);

      // Tap Upcoming filter -> only upcoming priority event shown.
      await tester.tap(find.text('Upcoming'));
      await tester.pump();
      expect(find.text('Annual Campus Hackathon 2026'), findsWidgets);
      expect(find.text('PRIORITY'), findsOneWidget);
      expect(find.text('Summer Internship AMA with 2022 Alumni'), findsNothing);

      // Tap Completed filter -> completed event shown.
      await tester.tap(find.text('Completed').first);
      await tester.pump();
      expect(find.text('Autonomous Rover Field Trials'), findsOneWidget);
      expect(find.text('Annual Campus Hackathon 2026'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'enforces >= 48x48dp touch targets on segmented tabs and interactive buttons',
        (tester) async {
      await _pumpCampusHub(tester, viewport: const Size(360, 640));

      for (final tabLabel in <String>['Events', 'Ask Alumni', 'Opportunities']) {
        final tabFinder = find.ancestor(
          of: find.text(tabLabel),
          matching: find.byType(InkWell),
        );
        final size = tester.getSize(tabFinder.first);
        expect(size.width, greaterThanOrEqualTo(48));
        expect(size.height, greaterThanOrEqualTo(48));
      }

      for (final filterLabel in <String>['All', 'Live', 'Upcoming', 'Completed']) {
        final chipFinder = find.bySemanticsLabel('$filterLabel filter');
        if (chipFinder.evaluate().isNotEmpty) {
          final size = tester.getSize(chipFinder.first);
          expect(size.height, greaterThanOrEqualTo(48));
        }
      }

      expect(find.byType(CampusSegmentedTabs), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'handles offline Image.network failures via errorBuilder fallbacks without exceptions',
        (tester) async {
      await _pumpCampusHub(tester, viewport: const Size(412, 915));
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.byType(Image), findsWidgets);
      expect(find.byIcon(Icons.event_outlined), findsWidgets);
      expect(find.byIcon(Icons.person_outline), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'persists local Bookmark/Save toggle across tab switches',
        (tester) async {
      final memoryCache = PrefsLocalCacheStore(MemoryKeyValueBackend());
      await _pumpCampusHub(
        tester,
        viewport: const Size(412, 915),
        overrides: <Override>[
          localCacheStoreProvider.overrideWithValue(memoryCache),
        ],
      );

      expect(find.bySemanticsLabel('Bookmark event'), findsNWidgets(3));
      expect(find.text('Details'), findsNWidgets(2));

      final firstBookmark = find.bySemanticsLabel('Bookmark event').first;
      await Scrollable.ensureVisible(
        tester.element(firstBookmark),
        alignment: 0.5,
      );
      await tester.pump();
      await tester.tap(firstBookmark);
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.bySemanticsLabel('Saved event'), findsOneWidget);
      final savedAfterTap = memoryCache.readJson<List<dynamic>>(
        'saved_campus_events_v1',
        parser: (d) => d as List<dynamic>,
      );
      expect(savedAfterTap, isNotNull);
      expect(savedAfterTap!.value.length, 1);

      await tester.tap(find.text('Ask Alumni'));
      await tester.pump();
      expect(find.text('Alumni network is coming soon'), findsOneWidget);

      await tester.tap(find.text('Opportunities'));
      await tester.pump();
      expect(find.bySemanticsLabel('Save opportunity'), findsWidgets);

      await tester.tap(find.text('Events'));
      await tester.pump();

      expect(find.bySemanticsLabel('Saved event'), findsOneWidget);

      // Toggling the bookmark off removes it from UI and local storage.
      final savedButton = find.bySemanticsLabel('Saved event').first;
      await Scrollable.ensureVisible(
        tester.element(savedButton),
        alignment: 0.5,
      );
      await tester.pump();
      await tester.tap(savedButton);
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.bySemanticsLabel('Saved event'), findsNothing);
      final savedAfterRemove = memoryCache.readJson<List<dynamic>>(
        'saved_campus_events_v1',
        parser: (d) => d as List<dynamic>,
      );
      expect(savedAfterRemove?.value ?? const <dynamic>[], isEmpty);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'Ask Alumni tab excludes Events CTA card and composer adds suggestion safely with keyboard inset',
        (tester) async {
      await _pumpCampusHub(
        tester,
        viewport: const Size(360, 640),
        viewInsets: const EdgeInsets.only(bottom: 300),
      );

      expect(find.text('Ask NITW Alumni'), findsNothing);
      await tester.tap(find.text('Ask Alumni'));
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('Alumni network is coming soon'), findsOneWidget);
      final suggestionCta = find.text("Suggest what you'd like to see");
      expect(suggestionCta, findsOneWidget);

      await tester.ensureVisible(suggestionCta);
      await tester.pump();
      await tester.tap(suggestionCta);
      await tester.pumpAndSettle();

      expect(find.text('Submit Suggestion'), findsOneWidget);

      await tester.tap(find.text('Submit Suggestion'));
      await tester.pump();
      expect(find.text('Please enter your suggestion.'), findsOneWidget);

      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'Internships');
      await tester.enterText(fields.at(1), '2022 ECE · Qualcomm');
      await tester.enterText(
        fields.at(2),
        'Which core VLSI electives help most for 3rd-year internships?',
      );
      await tester.tap(find.text('Submit Suggestion'));
      await tester.pumpAndSettle();

      expect(
        find.text('Suggestion submitted! Thanks for your feedback.'),
        findsOneWidget,
      );
      expect(find.text('Submit Suggestion'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'Opportunities tab renders closing soon strip, cards, filter chips, and toggles bookmark',
        (tester) async {
      await _pumpCampusHub(tester, viewport: const Size(360, 640));

      await tester.tap(find.text('Opportunities'));
      await tester.pump();

      expect(find.text('CLOSING SOON'), findsOneWidget);
      expect(
        find.text('Summer Undergraduate Research Fellowship'),
        findsWidgets,
      );
      expect(find.bySemanticsLabel('Save opportunity'), findsWidgets);

      await tester.tap(find.bySemanticsLabel('Save opportunity').first);
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.bySemanticsLabel('Saved opportunity'), findsOneWidget);
      expect(find.text('Saved to your list'), findsOneWidget);

      await tester.tap(find.text('Events'));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tap(find.text('Opportunities'));
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.bySemanticsLabel('Saved opportunity'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'Register button opens single link, chooser sheet for multiple links, handles dismiss/Waitlist/Completed, and verifies footer copy',
        (tester) async {
      final launchedUrls = _mockExternalBrowser();

      const singleLinkEvent = CampusEvent(
        id: 'ev_link_1',
        organizer: 'Coding Club',
        categoryTag: 'Workshop',
        dateLabel: 'Mon, 16 Nov',
        title: 'Single Link Workshop',
        venueTimeLine: 'CS Hall · 4:00 PM',
        attendeeCount: 50,
        attendeeVerb: 'going',
        subtitle: 'Register here: https://forms.gle/single1',
      );
      const multiLinkEvent = CampusEvent(
        id: 'ev_link_2',
        organizer: 'Design Club',
        categoryTag: 'Event',
        dateLabel: 'Tue, 17 Nov',
        title: 'Multi Link Showcase',
        venueTimeLine: 'Studio · 5:00 PM',
        attendeeCount: 80,
        attendeeVerb: 'going',
        subtitle:
            'Apply: https://unstop.com/design-2026\nRulebook: https://drive.google.com/file/d/abc/view',
      );
      const waitlistEvent = CampusEvent(
        id: 'ev_link_3',
        organizer: 'AI Club',
        categoryTag: 'Talk',
        dateLabel: 'Wed, 18 Nov',
        title: 'Waitlist Talk',
        venueTimeLine: 'Hall C · 3:00 PM',
        attendeeCount: 120,
        attendeeVerb: 'going',
        isWaitlist: true,
        subtitle: 'Join waitlist: https://forms.gle/waitlist1',
      );
      const completedEvent = CampusEvent(
        id: 'ev_link_4',
        organizer: 'Robotics Club',
        categoryTag: 'Technical',
        dateLabel: 'Mon, 9 Nov',
        title: 'Completed Event With Link',
        venueTimeLine: 'Arena · 10:00 AM',
        attendeeCount: 90,
        attendeeVerb: 'attended',
        lifecycle: CampusEventLifecycle.completed,
        subtitle: 'Slides: https://drive.google.com/file/d/slides/view',
      );

      await _pumpCampusHub(
        tester,
        viewport: const Size(412, 915),
        overrides: <Override>[
          campusProvider.overrideWith(
            () => _FixedEventsCampusNotifier(
              <CampusEvent>[
                singleLinkEvent,
                multiLinkEvent,
                waitlistEvent,
                completedEvent,
              ],
            ),
          ),
        ],
      );

      expect(find.text('Register'), findsNWidgets(2));
      expect(find.text('Waitlist'), findsOneWidget);
      expect(find.text('View recap'), findsOneWidget);

      // Single link opens browser directly.
      await tester.tap(find.text('Register').first);
      await tester.pumpAndSettle();
      expect(launchedUrls, <String>['https://forms.gle/single1']);

      // Multiple links: dismissing chooser does not launch any URL.
      await tester.tap(find.text('Register').at(1));
      await tester.pumpAndSettle();
      expect(find.text('Choose a link'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.close));
      await tester.pumpAndSettle();
      expect(launchedUrls, <String>['https://forms.gle/single1']);

      // Multiple links: selecting an option opens that URL.
      await tester.tap(find.text('Register').at(1));
      await tester.pumpAndSettle();
      expect(find.text('Apply'), findsOneWidget);
      expect(find.text('Rulebook'), findsOneWidget);

      await tester.tap(find.text('Rulebook'));
      await tester.pumpAndSettle();
      expect(
        launchedUrls,
        <String>[
          'https://forms.gle/single1',
          'https://drive.google.com/file/d/abc/view',
        ],
      );

      // Waitlist pill opens its link directly.
      final waitlistBtn = find.text('Waitlist');
      await Scrollable.ensureVisible(
        tester.element(waitlistBtn),
        alignment: 0.5,
      );
      await tester.pump();
      await tester.tap(waitlistBtn);
      await tester.pumpAndSettle();
      expect(launchedUrls.last, 'https://forms.gle/waitlist1');
      expect(launchedUrls.length, 3);

      final footerFinder = find.text(
        'Official announcements verified by campus administration',
      );
      await tester.scrollUntilVisible(
        footerFinder,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pump(const Duration(milliseconds: 50));
      expect(footerFinder, findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'EventDetailScreen falls back to locally saved event and surfaces launch failure toast',
        (tester) async {
      final launchedUrls = _mockExternalBrowser(onOpen: (_) => false);
      const savedOnly = CampusEvent(
        id: 'ev_saved_only',
        organizer: 'Drama Club',
        categoryTag: 'Cultural',
        dateLabel: 'Sat, 28 Nov',
        title: 'Saved Offline Event',
        venueTimeLine: 'Open Air Theatre · 7:00 PM',
        attendeeCount: 15,
        attendeeVerb: 'going',
        releaseNote: 'Register at https://forms.gle/broken-open.',
      );

      final backend = TestBackendBundle();
      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          overrides: <Override>[
            ...backend.overrides,
            campusProvider.overrideWith(
              () => _FixedEventsCampusNotifier(
                const <CampusEvent>[],
                savedEvents: const <String, CampusEvent>{
                  'ev_saved_only': savedOnly,
                },
              ),
            ),
          ],
          child: MaterialApp(
            theme: TrashlyTheme.light,
            darkTheme: TrashlyTheme.dark,
            home: const EventDetailScreen(eventId: 'ev_saved_only'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Saved Offline Event'), findsOneWidget);
      expect(find.bySemanticsLabel('Saved event'), findsOneWidget);

      await tester.tap(find.text('Register'));
      await tester.pumpAndSettle();
      expect(launchedUrls, <String>['https://forms.gle/broken-open']);
      expect(find.text('Could not open registration link.'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'EventDetailScreen handles browser PlatformException gracefully',
        (tester) async {
      _mockExternalBrowser(throwError: true);
      const linked = CampusEvent(
        id: 'ev_throw',
        organizer: 'Tech Club',
        categoryTag: 'Talk',
        dateLabel: 'Sun, 29 Nov',
        title: 'Throwing Link Event',
        venueTimeLine: 'Hall D · 5:00 PM',
        attendeeCount: 22,
        attendeeVerb: 'going',
        releaseNote: 'Register at https://forms.gle/throw1.',
      );

      final backend = TestBackendBundle();
      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          overrides: <Override>[
            ...backend.overrides,
            campusProvider.overrideWith(
              () => _FixedEventsCampusNotifier(const <CampusEvent>[linked]),
            ),
          ],
          child: MaterialApp(
            theme: TrashlyTheme.light,
            home: const EventDetailScreen(eventId: 'ev_throw'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Register'));
      await tester.pumpAndSettle();
      expect(find.text('Could not open registration link.'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'EventDetailScreen renders release note, schedule, venue map, and posts thread reply',
        (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final backend = TestBackendBundle();
      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          overrides: backend.overrides,
          child: MaterialApp(
            theme: TrashlyTheme.light,
            darkTheme: TrashlyTheme.dark,
            themeMode: ThemeMode.dark,
            home: const EventDetailScreen(eventId: 'ev_1'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Annual Campus Hackathon 2026'), findsOneWidget);
      expect(find.text('Official release note'), findsOneWidget);
      expect(find.text('UPDATES'), findsOneWidget);
      expect(find.text('Schedule'), findsOneWidget);
      expect(find.text('Thread chat'), findsOneWidget);
      expect(find.text('No link available'), findsOneWidget);

      final input = find.byType(TextField);
      await tester.ensureVisible(input);
      await tester.pump();
      await tester.enterText(input, 'See everyone at Garage Hall B!');
      await tester.tap(find.bySemanticsLabel('Send reply'));
      await tester.pump();

      expect(find.text('See everyone at Garage Hall B!'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'EventDetailScreen renders inline description links as clickable spans',
        (tester) async {
      final launchedUrls = _mockExternalBrowser();

      const linkedEvent = CampusEvent(
        id: 'ev_inline_link',
        organizer: 'Innovation Cell',
        categoryTag: 'Hackathon',
        dateLabel: 'Fri, 20 Nov',
        title: 'Linked Description Event',
        venueTimeLine: 'Main Hall · 6:00 PM',
        attendeeCount: 40,
        attendeeVerb: 'going',
        releaseNote: 'Register at https://forms.gle/inline123.',
      );

      final backend = TestBackendBundle();
      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          overrides: <Override>[
            ...backend.overrides,
            campusProvider.overrideWith(
              () => _FixedEventsCampusNotifier(
                const <CampusEvent>[linkedEvent],
              ),
            ),
          ],
          child: MaterialApp(
            theme: TrashlyTheme.light,
            darkTheme: TrashlyTheme.dark,
            home: const EventDetailScreen(eventId: 'ev_inline_link'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Verify the URL text span has a TapGestureRecognizer and opens the URL.
      final richText = tester.widget<Text>(
        find.textContaining('https://forms.gle/inline123'),
      );
      final rootSpan = richText.textSpan! as TextSpan;
      final linkSpan = rootSpan.children!
          .whereType<TextSpan>()
          .firstWhere((s) => s.text == 'https://forms.gle/inline123');
      expect(linkSpan.recognizer, isNotNull);
      (linkSpan.recognizer! as TapGestureRecognizer).onTap!();
      await tester.pumpAndSettle();

      expect(launchedUrls, <String>['https://forms.gle/inline123']);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'renders clean empty states on Events, Ask Alumni, and Opportunities',
        (tester) async {
      await _pumpCampusHub(
        tester,
        viewport: const Size(360, 640),
        overrides: <Override>[
          campusProvider.overrideWith(_EmptyCampusNotifier.new),
        ],
      );

      expect(find.text('No upcoming campus events'), findsOneWidget);

      await tester.tap(find.text('Ask Alumni'));
      await tester.pump();
      expect(find.text('Alumni network is coming soon'), findsOneWidget);
      expect(find.text('Notify me / I want this'), findsOneWidget);

      await tester.tap(find.text('Opportunities'));
      await tester.pump();
      expect(find.text('No campus opportunities posted yet'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'survives 3 rapid tab taps within 200ms without duplicate-key or _dependents.isEmpty errors',
        (tester) async {
      final previousOnError = FlutterError.onError;
      final capturedErrors = <FlutterErrorDetails>[];
      FlutterError.onError = (details) {
        capturedErrors.add(details);
      };

      try {
        await _pumpCampusHub(tester, viewport: const Size(360, 640));

        // Prime on Opportunities, then rapidly toggle Opportunities -> Events -> Opportunities
        // within a single 200ms window (50ms intervals).
        await tester.tap(find.text('Opportunities'));
        await tester.pump(const Duration(milliseconds: 50));
        await tester.tap(find.text('Events'));
        await tester.pump(const Duration(milliseconds: 50));
        await tester.tap(find.text('Opportunities'));
        await tester.pump(const Duration(milliseconds: 50));

        // Also rapidly toggle Events -> Ask Alumni -> Opportunities -> Events.
        await tester.tap(find.text('Events'));
        await tester.pump(const Duration(milliseconds: 30));
        await tester.tap(find.text('Ask Alumni'));
        await tester.pump(const Duration(milliseconds: 30));
        await tester.tap(find.text('Opportunities'));
        await tester.pump(const Duration(milliseconds: 30));
        await tester.tap(find.text('Events'));
        await tester.pumpAndSettle();

        expect(capturedErrors, isEmpty);
        expect(tester.takeException(), isNull);
        expect(find.text('Annual Campus Hackathon 2026'), findsWidgets);

        // Switch back to Opportunities and verify interactive state still works cleanly.
        await tester.tap(find.text('Opportunities'));
        await tester.pump(const Duration(milliseconds: 50));
        expect(
          find.text('Summer Undergraduate Research Fellowship'),
          findsWidgets,
        );
        await tester.tap(find.bySemanticsLabel('Save opportunity').first);
        await tester.pump(const Duration(milliseconds: 50));
        expect(find.bySemanticsLabel('Saved opportunity'), findsOneWidget);
        expect(capturedErrors, isEmpty);
        expect(tester.takeException(), isNull);
      } finally {
        FlutterError.onError = previousOnError;
      }
    });

    testWidgets(
        'AskAlumniTab CTAs remain unobscured and hit-testable above StitchFloatingNavBar without prior scrolling',
        (tester) async {
      for (final viewport in <Size>[
        const Size(360, 640),
        const Size(390, 844),
      ]) {
        tester.view.physicalSize = viewport;
        tester.view.devicePixelRatio = 1.0;
        tester.view.viewPadding = const FakeViewPadding(top: 24, bottom: 24);
        tester.view.padding = const FakeViewPadding(top: 24, bottom: 24);
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
          tester.view.resetViewPadding();
          tester.view.resetPadding();
        });

        final backend = TestBackendBundle();
        await tester.pumpWidget(
          ProviderScope(
            key: UniqueKey(),
            overrides: backend.overrides,
            child: MaterialApp(
              theme: TrashlyTheme.light,
              home: TrashlyShellScaffold(
                selectedIndex: 2,
                onDestinationSelected: (_) {},
                body: const OfficialCampusHubScreen(),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Ask Alumni'));
        await tester.pumpAndSettle();

        final wishlistCta = find.text('Notify me / I want this');
        final suggestionCta = find.text("Suggest what you'd like to see");
        final navBar = find.byType(StitchFloatingNavBar);

        expect(wishlistCta.hitTestable(), findsOneWidget);
        expect(suggestionCta.hitTestable(), findsOneWidget);
        expect(navBar, findsOneWidget);

        final navTop = tester.getRect(navBar).top;
        expect(
          tester.getRect(wishlistCta).bottom,
          lessThanOrEqualTo(navTop),
        );
        expect(
          tester.getRect(suggestionCta).bottom,
          lessThanOrEqualTo(navTop),
        );

        // Tap lower CTA directly without any prior scrolling.
        await tester.tap(suggestionCta);
        await tester.pumpAndSettle();
        expect(find.text('Submit Suggestion'), findsOneWidget);

        await tester.tap(find.bySemanticsLabel('Close suggestion sheet'));
        await tester.pumpAndSettle();

        // Tap wishlist CTA directly without any prior scrolling.
        await tester.tap(wishlistCta);
        await tester.pumpAndSettle();
        expect(find.text("You're on the list"), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets(
        'OpportunityDetailScreen renders Dark and Light layouts with selection process, important dates, and Apply on portal',
        (tester) async {
      final launchedUrls = _mockExternalBrowser();
      tester.view.physicalSize = const Size(390, 884);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      const opp = CampusOpportunity(
        id: 'opp_detail_1',
        organization: 'Placement Cell',
        roleTitle: 'Summer SWE and Product Engineering Internship',
        typeBadge: 'Internship',
        deadline: 'Closes in 5 days',
        stipendOrPerk: '₹45,000 / month',
        stipendAmount: '₹45,000',
        stipendUnit: '/ month',
        durationLocation: '3 months · On-site / Hybrid · Bengaluru & Remote',
        eligibility: 'Pre-final year · CSE, ECE, EEE · CGPA 8.0+',
        eligibilityTags: <String>['Pre-final year', 'CSE, ECE, EEE', 'CGPA 8.0+'],
        daysRemaining: 5,
        description:
            'Work directly with core product engineering squads. Apply at https://portal.example.edu/swe.',
        applyUrl: 'https://portal.example.edu/swe',
        selectionProcess: <String>[
          '60-minute online coding & problem-solving assessment',
          'Two technical & system design conversations with engineers',
          'Results published directly via NITW Placement Cell',
        ],
        importantDates: <CampusOpportunityDate>[
          CampusOpportunityDate(
            label: 'Deadline',
            dateLabel: '26 Jan',
            timeLabel: '11:59 PM',
          ),
          CampusOpportunityDate(
            label: 'Test',
            dateLabel: '29 Jan',
            timeLabel: '7:00 PM',
          ),
          CampusOpportunityDate(
            label: 'Interviews',
            dateLabel: '2–4 Feb',
            timeLabel: 'Online',
          ),
        ],
      );

      for (final mode in <ThemeMode>[ThemeMode.dark, ThemeMode.light]) {
        launchedUrls.clear();
        final backend = TestBackendBundle();
        await tester.pumpWidget(
          ProviderScope(
            key: UniqueKey(),
            overrides: <Override>[
              ...backend.overrides,
              campusProvider.overrideWith(
                () => _FixedEventsCampusNotifier(
                  const <CampusEvent>[],
                  opportunities: const <CampusOpportunity>[opp],
                ),
              ),
            ],
            child: MaterialApp(
              theme: TrashlyTheme.light,
              darkTheme: TrashlyTheme.dark,
              themeMode: mode,
              home: const OpportunityDetailScreen(
                opportunityId: 'opp_detail_1',
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Verified · Placement Cell'), findsOneWidget);
        expect(find.text('Internship'), findsOneWidget);
        expect(find.text('Closes in 5 days'), findsOneWidget);
        expect(
          find.text('Summer SWE and Product Engineering Internship'),
          findsOneWidget,
        );
        expect(find.textContaining('₹45,000'), findsOneWidget);
        expect(find.textContaining('/ month'), findsOneWidget);
        expect(find.text('About this opportunity'), findsOneWidget);
        expect(find.text('Selection process'), findsOneWidget);
        expect(find.text('Important dates'), findsOneWidget);
        expect(find.text('DEADLINE'), findsOneWidget);
        expect(find.text('26 Jan'), findsOneWidget);
        expect(find.text('Apply on portal'), findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.tap(find.text('Apply on portal'));
        await tester.pumpAndSettle();
        expect(launchedUrls, <String>['https://portal.example.edu/swe']);
      }
    });

    testWidgets(
        'OpportunityDetailScreen handles 0 portal links, multiple portal links, and browser launch failure',
        (tester) async {
      final launchedUrls = _mockExternalBrowser(
        onOpen: (url) => !url.contains('fail.example.edu'),
      );
      const noLinkOpp = CampusOpportunity(
        id: 'opp_none',
        organization: 'Research Lab',
        roleTitle: 'Offline Fellowship',
        typeBadge: 'Research',
        deadline: 'Closes in 8 days',
        stipendOrPerk: '₹20,000 / month',
        eligibility: 'B.Tech',
      );
      const multiLinkOpp = CampusOpportunity(
        id: 'opp_multi',
        organization: 'Startup Cell',
        roleTitle: 'Multi Portal Role',
        typeBadge: 'Internship',
        deadline: 'Closes in 4 days',
        stipendOrPerk: '₹30,000 / month',
        eligibility: 'All years',
        applyUrl: 'https://fail.example.edu/apply',
        description: 'Info deck: https://docs.example.edu/deck',
      );

      final backend = TestBackendBundle();
      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          overrides: backend.overrides,
          child: MaterialApp(
            theme: TrashlyTheme.light,
            home: const OpportunityDetailScreen(
              opportunityId: 'opp_none',
              initialOpportunity: noLinkOpp,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('No portal link'), findsOneWidget);
      await tester.tap(find.text('No portal link'));
      await tester.pumpAndSettle();
      expect(
        find.text('No application link found for this opportunity.'),
        findsOneWidget,
      );
      expect(launchedUrls, isEmpty);

      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          overrides: backend.overrides,
          child: MaterialApp(
            theme: TrashlyTheme.light,
            home: const OpportunityDetailScreen(
              opportunityId: 'opp_multi',
              initialOpportunity: multiLinkOpp,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Apply on portal'));
      await tester.pumpAndSettle();
      expect(find.text('Choose a link'), findsOneWidget);
      await tester.tap(find.text('Info deck'));
      await tester.pumpAndSettle();
      expect(launchedUrls, <String>['https://docs.example.edu/deck']);

      // Re-open and pick the link whose browser launch returns false.
      await tester.tap(find.text('Apply on portal'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('fail.example.edu'));
      await tester.pumpAndSettle();
      expect(
        launchedUrls,
        <String>[
          'https://docs.example.edu/deck',
          'https://fail.example.edu/apply',
        ],
      );
      expect(find.text('Could not open registration link.'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'tapping View details on an opportunity card opens OpportunityDetailScreen',
        (tester) async {
      await _pumpCampusHub(tester, viewport: const Size(412, 915));

      await tester.tap(find.text('Opportunities'));
      await tester.pumpAndSettle();

      final viewDetails = find.text('View details').first;
      await tester.ensureVisible(viewDetails);
      await tester.pump();
      await tester.tap(viewDetails);
      await tester.pumpAndSettle();

      expect(find.byType(OpportunityDetailScreen), findsOneWidget);
      expect(find.text('About this opportunity'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'renders upcoming events at top and live/completed events at bottom in stable order',
        (tester) async {
      CampusEvent makeEvent(String id, CampusEventLifecycle lifecycle) {
        return CampusEvent(
          id: id,
          organizer: 'Student Council',
          categoryTag: 'Campus',
          lifecycle: lifecycle,
          dateLabel: 'Mon, 10 Nov',
          title: 'Title $id',
          venueTimeLine: 'Auditorium · 6:00 PM',
          attendeeCount: 25,
          attendeeVerb: 'going',
        );
      }

      final events = <CampusEvent>[
        makeEvent('completed_1', CampusEventLifecycle.completed),
        makeEvent('live_1', CampusEventLifecycle.live),
        makeEvent('upcoming_1', CampusEventLifecycle.upcoming),
        makeEvent('upcoming_2', CampusEventLifecycle.upcoming),
      ];

      await _pumpCampusHub(
        tester,
        viewport: const Size(412, 915),
        overrides: <Override>[
          campusProvider.overrideWith(
            () => _FixedEventsCampusNotifier(events),
          ),
        ],
      );

      final renderedIds = tester
          .widgetList<CampusEventCard>(find.byType(CampusEventCard))
          .map((card) => card.event.id)
          .toList();

      expect(
        renderedIds,
        <String>['upcoming_1', 'upcoming_2', 'live_1', 'completed_1'],
      );
      expect(tester.takeException(), isNull);
    });
  });
}
