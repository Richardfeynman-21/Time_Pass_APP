import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trashly/core/router/app_router.dart';
import 'package:trashly/core/router/app_routes.dart';
import 'package:trashly/core/theme/app_colors.dart';
import 'package:trashly/core/theme/theme_provider.dart';
import 'package:trashly/core/widgets/trashly_shell_scaffold.dart';
import 'package:trashly/features/confessions/presentation/screens/guesses_screen.dart';
import 'package:trashly/features/profile/presentation/providers/my_activity_provider.dart';
import 'package:trashly/features/profile/presentation/screens/my_activity_screen.dart';
import 'package:trashly/features/profile/presentation/screens/profile_settings_screen.dart';
import 'package:trashly/features/thread/presentation/screens/thread_detail_screen.dart';
import 'package:trashly/main.dart';

import '../../helpers/fake_api_client.dart';

void main() {
  group('MyActivityScreen & Profile Linking', () {
    for (final mode in <ThemeMode>[ThemeMode.light, ThemeMode.dark]) {
      testWidgets(
        'tapping Posts and Confessions in ProfileStatsRow opens MyActivityScreen on matching tab in $mode',
        (tester) async {
          tester.view.physicalSize = const Size(412, 915);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(() {
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
          });

          final backend = TestBackendBundle();
          final router = createAppRouter(initialLocation: AppRoutes.profile);
          addTearDown(router.dispose);

          await tester.pumpWidget(
            ProviderScope(
              overrides: backend.overrides,
              child: TrashlyApp(routerOverride: router),
            ),
          );
          await tester.pumpAndSettle();

          final container = ProviderScope.containerOf(
            tester.element(find.byType(TrashlyApp)),
          );
          container.read(themeModeProvider.notifier).setThemeMode(mode);
          await tester.pumpAndSettle();

          expect(find.byType(ProfileSettingsScreen), findsOneWidget);

          // Tap Posts stat cell -> opens MyActivityScreen filtered to Posts.
          final postsStat = find.byKey(const ValueKey<String>('profile_stat_posts'));
          await tester.ensureVisible(postsStat);
          await tester.tap(postsStat);
          await tester.pumpAndSettle();

          expect(find.byType(MyActivityScreen), findsOneWidget);
          expect(
            container.read(myActivityProvider).activeFilter.name,
            'posts',
          );
          expect(find.text('View thread'), findsWidgets);
          expect(find.text('View guesses'), findsNothing);

          // Verify canvas matches Light or AMOLED Dark mode.
          final scaffold = tester.widget<Scaffold>(find.byType(Scaffold).last);
          expect(
            scaffold.backgroundColor,
            mode == ThemeMode.dark
                ? TrashlyColors.dark.canvas
                : TrashlyColors.light.canvas,
          );

          // Back to Profile.
          await tester.tap(find.text('Profile'));
          await tester.pumpAndSettle();
          expect(find.byType(ProfileSettingsScreen), findsOneWidget);

          // Tap Confessions stat cell -> opens MyActivityScreen filtered to Confessions.
          final confessionsStat = find.byKey(
            const ValueKey<String>('profile_stat_confessions'),
          );
          await tester.ensureVisible(confessionsStat);
          await tester.tap(confessionsStat);
          await tester.pumpAndSettle();

          expect(find.byType(MyActivityScreen), findsOneWidget);
          expect(
            container.read(myActivityProvider).activeFilter.name,
            'confessions',
          );
          expect(find.text('View guesses'), findsWidgets);
          expect(find.text('View thread'), findsNothing);
          expect(find.byIcon(Icons.delete_outline), findsNothing);
        },
      );
    }

    testWidgets(
      'renders cleanly across 360x640 and 412x915 at 1.3x text scale in Light and Dark with >= 48dp touch targets and zero shadows',
      (tester) async {
        for (final viewport in <Size>[
          const Size(360, 640),
          const Size(412, 915),
        ]) {
          for (final mode in <ThemeMode>[ThemeMode.light, ThemeMode.dark]) {
            tester.view.physicalSize = viewport;
            tester.view.devicePixelRatio = 1.0;
            addTearDown(() {
              tester.view.resetPhysicalSize();
              tester.view.resetDevicePixelRatio();
            });

            final backend = TestBackendBundle();
            final router =
                createAppRouter(initialLocation: AppRoutes.profileActivity);
            addTearDown(router.dispose);

            await tester.pumpWidget(
              ProviderScope(
                overrides: backend.overrides,
                child: MediaQuery(
                  data: const MediaQueryData(
                    textScaler: TextScaler.linear(1.3),
                  ),
                  child: TrashlyApp(routerOverride: router),
                ),
              ),
            );
            await tester.pumpAndSettle();

            final container = ProviderScope.containerOf(
              tester.element(find.byType(TrashlyApp)),
            );
            container.read(themeModeProvider.notifier).setThemeMode(mode);
            await tester.pumpAndSettle();

            expect(find.text('My Activity'), findsOneWidget);
            await tester.scrollUntilVisible(
              find.text('New post'),
              300,
              scrollable: find.byType(Scrollable).first,
            );
            await tester.pumpAndSettle();
            expect(find.text('New post'), findsOneWidget);
            expect(find.text('New confession'), findsOneWidget);

            // Scroll back to top to inspect segmented tabs.
            await tester.scrollUntilVisible(
              find.byKey(const ValueKey<String>('activity_tab_all')),
              -300,
              scrollable: find.byType(Scrollable).first,
            );
            await tester.pumpAndSettle();

            // Zero BoxShadow across containers.
            for (final containerWidget
                in tester.widgetList<Container>(find.byType(Container))) {
              final decoration = containerWidget.decoration;
              if (decoration is BoxDecoration) {
                expect(decoration.boxShadow, isNull);
              }
            }

            // Segmented tabs and theme toggle meet >= 48x48dp touch target.
            for (final keyName in <String>[
              'activity_tab_all',
              'activity_tab_posts',
              'activity_tab_confessions',
            ]) {
              final size = tester.getSize(
                find.byKey(ValueKey<String>(keyName)),
              );
              expect(size.width, greaterThanOrEqualTo(48));
              expect(size.height, greaterThanOrEqualTo(48));
            }
            final toggleSize =
                tester.getSize(find.byType(TrashlyThemeToggleButton));
            expect(toggleSize.width, greaterThanOrEqualTo(48));
            expect(toggleSize.height, greaterThanOrEqualTo(48));

            expect(tester.takeException(), isNull);
          }
        }
      },
    );

    testWidgets(
      'supports theme toggle, tab switching, deleting a post, and opening thread/guesses',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final backend = TestBackendBundle();
        final router =
            createAppRouter(initialLocation: AppRoutes.profileActivity);
        addTearDown(router.dispose);

        await tester.pumpWidget(
          ProviderScope(
            overrides: backend.overrides,
            child: TrashlyApp(routerOverride: router),
          ),
        );
        await tester.pumpAndSettle();

        final container = ProviderScope.containerOf(
          tester.element(find.byType(TrashlyApp)),
        );
        container.read(themeModeProvider.notifier).setThemeMode(ThemeMode.light);
        await tester.pumpAndSettle();

        // Quick theme toggle switches Light -> Dark.
        await tester.tap(find.byType(TrashlyThemeToggleButton));
        await tester.pumpAndSettle();
        expect(container.read(themeModeProvider), ThemeMode.dark);

        // Delete first post and verify post count drops from 4 to 3.
        expect(container.read(myActivityProvider).postsCount, 4);
        final firstDelete = find.byKey(
          const ValueKey<String>('delete_activity_my_post_1'),
        );
        await tester.tap(firstDelete);
        await tester.pumpAndSettle();

        expect(container.read(myActivityProvider).postsCount, 3);
        expect(
          find.byKey(const ValueKey<String>('delete_activity_my_post_1')),
          findsNothing,
        );

        // Switch to Confessions tab and open View guesses.
        await tester.tap(
          find.byKey(const ValueKey<String>('activity_tab_confessions')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('View guesses').first);
        await tester.pumpAndSettle();
        expect(find.byType(GuessesScreen), findsOneWidget);

        // Return to Activity, switch to Posts tab, and open View thread.
        await tester.tap(find.byIcon(Icons.arrow_back_ios_new).first);
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey<String>('activity_tab_posts')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('View thread').first);
        await tester.pumpAndSettle();
        expect(find.byType(ThreadDetailScreen), findsOneWidget);
      },
    );
  });
}
