import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trashly/core/theme/app_theme.dart';
import 'package:trashly/core/widgets/trashly_button.dart';
import 'package:trashly/core/widgets/trashly_shell_scaffold.dart';
import 'package:trashly/features/campus/domain/models/campus_models.dart';
import 'package:trashly/features/campus/presentation/providers/campus_provider.dart';
import 'package:trashly/features/campus/presentation/screens/official_campus_hub_screen.dart';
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
              findsOneWidget,
            );
            expect(tester.takeException(), isNull);
          }
        }
      }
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

      final reminderButtons = find.byType(TrashlyButton);
      expect(reminderButtons, findsWidgets);
      for (var i = 0; i < reminderButtons.evaluate().length; i++) {
        final size = tester.getSize(reminderButtons.at(i));
        expect(size.width, greaterThanOrEqualTo(48));
        expect(size.height, greaterThanOrEqualTo(48));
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
      expect(find.byIcon(Icons.event_outlined), findsOneWidget);
      expect(find.byIcon(Icons.person_outline), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'persists Add Reminder -> Reminded toggle across tab switches',
        (tester) async {
      await _pumpCampusHub(tester, viewport: const Size(412, 915));

      expect(find.text('Add Reminder'), findsNWidgets(2));
      expect(find.text('312 confirmed'), findsOneWidget);

      await tester.tap(find.text('Add Reminder').first);
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.text('Reminded'), findsOneWidget);
      expect(find.text('313 confirmed'), findsOneWidget);

      await tester.tap(find.text('Ask Alumni'));
      await tester.pump();
      expect(find.text('Alumni network is coming soon'), findsOneWidget);

      await tester.tap(find.text('Opportunities'));
      await tester.pump();
      expect(find.text('Save'), findsWidgets);

      await tester.tap(find.text('Events'));
      await tester.pump();

      expect(find.text('Reminded'), findsOneWidget);
      expect(find.text('313 confirmed'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'Ask NITW Alumni CTA navigates to Ask Alumni tab and composer adds question safely with keyboard inset',
        (tester) async {
      await _pumpCampusHub(
        tester,
        viewport: const Size(360, 640),
        viewInsets: const EdgeInsets.only(bottom: 300),
      );

      final ctaFinder = find.text('Ask NITW Alumni');
      await tester.scrollUntilVisible(
        ctaFinder,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pump();
      await tester.tap(ctaFinder);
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

    testWidgets('Opportunities tab renders cards and toggles Save / Saved',
        (tester) async {
      await _pumpCampusHub(tester, viewport: const Size(360, 640));

      await tester.tap(find.text('Opportunities'));
      await tester.pump();

      expect(find.text('Summer Undergraduate Research Fellowship'), findsOneWidget);
      expect(find.text('Save'), findsWidgets);

      await tester.tap(find.text('Save').first);
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.text('Saved'), findsOneWidget);
      expect(find.text('Saved to your list'), findsOneWidget);

      await tester.tap(find.text('Events'));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tap(find.text('Opportunities'));
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.text('Saved'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'toggles event reminders independently and verifies official footer copy',
        (tester) async {
      await _pumpCampusHub(tester, viewport: const Size(412, 915));

      expect(find.text('Annual Campus Hackathon 2026'), findsOneWidget);
      expect(find.text('Summer Internship AMA with 2022 Alumni'), findsOneWidget);
      expect(find.text('312 confirmed'), findsOneWidget);
      expect(find.text('188 going'), findsOneWidget);

      await tester.tap(find.text('Add Reminder').at(1));
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.text('312 confirmed'), findsOneWidget);
      expect(find.text('189 going'), findsOneWidget);
      expect(find.text('Reminded'), findsOneWidget);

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
        expect(find.text('Annual Campus Hackathon 2026'), findsOneWidget);

        // Switch back to Opportunities and verify interactive state still works cleanly.
        await tester.tap(find.text('Opportunities'));
        await tester.pump(const Duration(milliseconds: 50));
        expect(
          find.text('Summer Undergraduate Research Fellowship'),
          findsOneWidget,
        );
        await tester.tap(find.text('Save').first);
        await tester.pump(const Duration(milliseconds: 50));
        expect(find.text('Saved'), findsOneWidget);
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
  });
}
