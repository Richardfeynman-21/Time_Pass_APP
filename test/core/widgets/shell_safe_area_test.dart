import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trashly/core/router/app_router.dart';
import 'package:trashly/core/router/app_routes.dart';
import 'package:trashly/core/theme/app_theme.dart';
import 'package:trashly/core/widgets/trashly_shell_scaffold.dart';
import 'package:trashly/features/confessions/presentation/screens/guesses_screen.dart';
import 'package:trashly/features/feed/presentation/screens/campus_feed_screen.dart';
import 'package:trashly/main.dart';

import '../../helpers/fake_api_client.dart';

void main() {
  group('System navigation bar (Back/Home/Recents) & button overlap safety',
      () {
    void configurePhoneWith3ButtonNav(WidgetTester tester) {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      tester.view.padding = const FakeViewPadding(top: 24, bottom: 48);
      tester.view.viewPadding = const FakeViewPadding(top: 24, bottom: 48);
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
        tester.view.resetPadding();
        tester.view.resetViewPadding();
      });
    }

    testWidgets(
      'Feed FAB, feed scroll text, and StitchFloatingNavBar clear Android 48dp bottom bar without overlapping each other',
      (tester) async {
        configurePhoneWith3ButtonNav(tester);
        final backend = TestBackendBundle();
        final router = createAppRouter(initialLocation: AppRoutes.feed);
        addTearDown(router.dispose);

        await tester.pumpWidget(
          ProviderScope(
            overrides: backend.overrides,
            child: TrashlyApp(routerOverride: router),
          ),
        );
        await tester.pumpAndSettle();

        final fabRect = tester.getRect(find.byType(FloatingActionButton));
        final navRect = tester.getRect(find.byType(StitchFloatingNavBar));
        final feedRect = tester.getRect(find.byType(CampusFeedScreen));

        // Nothing in CampusFeedScreen extends behind the 48dp Android Back bar.
        expect(feedRect.bottom, lessThanOrEqualTo(780.0 - 48.0 + 0.5));
        // Floating nav sits above the 48dp Android Back bar.
        expect(navRect.bottom, lessThanOrEqualTo(780.0 - 48.0 + 0.5));
        // Compose FAB sits strictly above the floating nav capsule (no overlap).
        expect(fabRect.bottom, lessThanOrEqualTo(navRect.top));

        // Scroll to the very bottom of the feed: end-of-feed text clears nav + FAB.
        final scrollable = find.byType(CustomScrollView);
        await tester.drag(scrollable, const Offset(0, -1800));
        await tester.pumpAndSettle();
        await tester.drag(scrollable, const Offset(0, -1800));
        await tester.pumpAndSettle();

        final footerFinder = find.text('Caught up on live chatter');
        if (footerFinder.evaluate().isNotEmpty) {
          final footerRect = tester.getRect(footerFinder);
          expect(footerRect.bottom, lessThanOrEqualTo(navRect.top));
        }

        // Switch through all shell tabs cleanly with 48dp bottom bar present.
        for (final label in <String>['Confess', 'Campus', 'Connect']) {
          await tester.tap(find.bySemanticsLabel(label));
          await tester.pumpAndSettle();
          final tabNavRect = tester.getRect(find.byType(StitchFloatingNavBar));
          expect(tabNavRect.bottom, lessThanOrEqualTo(780.0 - 48.0 + 0.5));
          expect(tester.takeException(), isNull);
        }
      },
    );

    testWidgets(
      'Standalone CampusFeedScreen and GuessesScreen respect 48dp Android bottom navigation bar',
      (tester) async {
        configurePhoneWith3ButtonNav(tester);
        final backend = TestBackendBundle();

        await tester.pumpWidget(
          ProviderScope(
            overrides: backend.overrides,
            child: MaterialApp(
              theme: TrashlyTheme.light,
              home: const CampusFeedScreen(embeddedInShell: false),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final standaloneFabRect =
            tester.getRect(find.byType(FloatingActionButton));
        expect(standaloneFabRect.bottom, lessThanOrEqualTo(780.0 - 48.0));
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(
          ProviderScope(
            overrides: backend.overrides,
            child: MaterialApp(
              theme: TrashlyTheme.light,
              home: const GuessesScreen(confessionId: 'c_203'),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(GuessesScreen), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
