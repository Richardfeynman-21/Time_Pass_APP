import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trashly/core/router/app_router.dart';
import 'package:trashly/core/router/app_routes.dart';
import 'package:trashly/core/theme/app_theme.dart';
import 'package:trashly/core/widgets/trashly_shell_scaffold.dart';
import 'package:trashly/features/profile/domain/models/profile_models.dart';
import 'package:trashly/features/profile/presentation/providers/profile_provider.dart';
import 'package:trashly/features/profile/presentation/screens/about_me_screen.dart';
import 'package:trashly/features/profile/presentation/screens/account_security_screen.dart';
import 'package:trashly/features/profile/presentation/screens/change_deck_screen.dart';
import 'package:trashly/features/profile/presentation/screens/help_feedback_screen.dart';
import 'package:trashly/features/profile/presentation/screens/profile_settings_screen.dart';
import 'package:trashly/features/profile/presentation/widgets/profile_header.dart';
import 'package:trashly/features/profile/presentation/widgets/profile_settings_widgets.dart';
import 'package:trashly/main.dart';

import '../../helpers/fake_api_client.dart';

class _EmptyDeckPresetsNotifier extends DeckPresetsNotifier {
  @override
  DeckPresetsBundle build() => const DeckPresetsBundle();

  @override
  Future<void> loadPresets({bool force = false}) async {}
}

void main() {
  group('ProfileSettingsScreen & Edit My Deck', () {
    testWidgets(
      'renders cleanly across 360x640 and 412x915 with Edit my deck options and symmetric header padding',
      (tester) async {
        for (final viewport in <Size>[
          const Size(360, 640),
          const Size(412, 915),
        ]) {
          for (final theme in <ThemeData>[
            TrashlyTheme.light,
            TrashlyTheme.dark,
          ]) {
            tester.view.physicalSize = viewport;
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
                  theme: theme,
                  home: const ProfileSettingsScreen(),
                ),
              ),
            );
            await tester.pumpAndSettle();

            expect(find.byType(ProfileHeader), findsOneWidget);
            expect(find.byType(ProfileAvatarHeader), findsOneWidget);
            expect(find.byType(StitchProfileHeaderButton), findsOneWidget);
            expect(find.text('Edit my deck'), findsNWidgets(2));
            expect(tester.takeException(), isNull);
          }
        }
      },
    );

    testWidgets(
      'tapping Edit my deck opens ChangeDeckScreen and saves custom prompt & custom vibe even when presets are empty',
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
            overrides: [
              ...backend.overrides,
              deckPresetsProvider.overrideWith(_EmptyDeckPresetsNotifier.new),
            ],
            child: TrashlyApp(routerOverride: router),
          ),
        );
        await tester.pumpAndSettle();

        final container = ProviderScope.containerOf(
          tester.element(find.byType(TrashlyApp)),
        );

        await Scrollable.ensureVisible(
          tester.element(find.text('Edit my deck').first),
          alignment: 0.5,
        );
        await tester.tap(find.text('Edit my deck').first);
        await tester.pumpAndSettle();

        expect(find.byType(ChangeDeckScreen), findsOneWidget);
        expect(find.text('Edit My Deck'), findsOneWidget);

        final promptDropdown = find.byType(DropdownButtonFormField<String>);
        await tester.ensureVisible(promptDropdown);
        await tester.tap(promptDropdown);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Write custom prompt...').last);
        await tester.pumpAndSettle();

        final customPromptField = find.widgetWithText(
          TextField,
          'e.g., My ideal midnight snack is...',
        );
        await tester.ensureVisible(customPromptField);
        await tester.enterText(customPromptField, 'Favorite Night Spot');

        final answerField = find.widgetWithText(
          TextField,
          'Share something fun about yourself...',
        );
        await tester.ensureVisible(answerField);
        await tester.enterText(answerField, 'Main Gate chai stall after 11 PM');

        final customVibeField = find.widgetWithText(
          TextField,
          'Add a custom vibe chip...',
        );
        await tester.ensureVisible(customVibeField);
        await tester.enterText(customVibeField, 'Late Night Chai');
        await tester.tap(find.text('Add'));
        await tester.pump();

        expect(find.text('Late Night Chai'), findsWidgets);

        final saveButton = find.text('Save & Apply Deck');
        await tester.ensureVisible(saveButton);
        await tester.tap(saveButton);
        await tester.pump(const Duration(milliseconds: 300));

        expect(
          container.read(profileProvider).leadPromptLabel,
          'Favorite Night Spot',
        );
        expect(
          container.read(profileProvider).leadPromptAnswer,
          'Main Gate chai stall after 11 PM',
        );
        expect(
          container.read(profileProvider).vibeChips,
          contains('Late Night Chai'),
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'uncreated deck is never Live by default and uses no hardcoded deck values',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final parsed = UserProfileState.fromJson(const <String, dynamic>{
          'handle': 'fresh_student',
          'locked_email': 'fresh@student.nitw.ac.in',
          'deck': <String, dynamic>{
            'active_deck_id': '',
            'lead_prompt_label': '',
            'lead_prompt_answer': '',
            'vibe_chips': <String>[],
            'show_deck_in_connect': true,
          },
        });
        expect(parsed.hasConfiguredDeck, isFalse);
        expect(parsed.isDeckLive, isFalse);
        expect(parsed.showDeckInConnect, isFalse);

        final backend = TestBackendBundle();
        backend.adapter.userJson['deck'] = <String, dynamic>{
          'active_deck_id': '',
          'lead_prompt_label': '',
          'lead_prompt_answer': '',
          'vibe_chips': <String>[],
          'show_deck_in_connect': true,
        };

        final router = createAppRouter(initialLocation: AppRoutes.profile);
        addTearDown(router.dispose);

        await tester.pumpWidget(
          ProviderScope(
            overrides: backend.overrides,
            child: TrashlyApp(routerOverride: router),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Not created'), findsOneWidget);
        expect(find.text('Not created yet'), findsOneWidget);
        expect(find.text('Live'), findsNothing);
        expect(find.text('No deck created yet'), findsOneWidget);
        expect(find.text('Create my deck'), findsNWidgets(2));

        await tester.ensureVisible(find.text('Create my deck').first);
        await tester.tap(find.text('Create my deck').first);
        await tester.pumpAndSettle();

        expect(find.text('Create My Deck'), findsOneWidget);
        expect(find.text('Hidden from Match Deck'), findsOneWidget);
        expect(find.text('Shown in Match Deck'), findsNothing);
        expect(find.text('Draft'), findsOneWidget);
        expect(find.text('Custom Deck'), findsNothing);
        expect(find.text('CHOOSE A LEAD PROMPT'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'ProfileSettingsScreen and ChangeDeckScreen have 0 overflows at 360x640 with 1.3x text scale',
      (tester) async {
        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1.0;
        tester.platformDispatcher.textScaleFactorTestValue = 1.3;
        addTearDown(() {
          tester.platformDispatcher.clearTextScaleFactorTestValue();
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        for (final theme in <ThemeData>[
          TrashlyTheme.light,
          TrashlyTheme.dark,
        ]) {
          // 1) Live deck state on ProfileSettingsScreen + ChangeDeckScreen.
          final liveBackend = TestBackendBundle();
          final router = createAppRouter(initialLocation: AppRoutes.profile);
          addTearDown(router.dispose);

          await tester.pumpWidget(
            ProviderScope(
              key: ValueKey<String>('live_${theme.brightness.name}'),
              overrides: liveBackend.overrides,
              child: MaterialApp.router(
                theme: theme,
                routerConfig: router,
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(find.text('Live'), findsOneWidget);
          expect(tester.takeException(), isNull);

          await Scrollable.ensureVisible(
            tester.element(find.text('Edit my deck').first),
            alignment: 0.5,
          );
          await tester.tap(find.text('Edit my deck').first);
          await tester.pumpAndSettle();

          expect(find.byType(ChangeDeckScreen), findsOneWidget);
          expect(find.text('Shown in Match Deck'), findsOneWidget);
          expect(tester.takeException(), isNull);

          // Toggle to Hidden from Match Deck and verify 0 overflows.
          final switchTile = find.text('Show deck in Campus Connect');
          await tester.ensureVisible(switchTile);
          await tester.tap(switchTile);
          await tester.pumpAndSettle();

          expect(find.text('Hidden from Match Deck'), findsOneWidget);
          expect(tester.takeException(), isNull);

          // 2) Paused deck state on ProfileSettingsScreen (`Paused in Match Deck`).
          final pausedBackend = TestBackendBundle();
          (pausedBackend.adapter.userJson['deck']
              as Map<String, dynamic>)['show_deck_in_connect'] = false;

          await tester.pumpWidget(
            ProviderScope(
              key: ValueKey<String>('paused_${theme.brightness.name}'),
              overrides: pausedBackend.overrides,
              child: MaterialApp(
                theme: theme,
                home: const ProfileSettingsScreen(),
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(find.text('Paused'), findsOneWidget);
          expect(tester.takeException(), isNull);
        }
      },
    );

    testWidgets(
      'AboutMeScreen allows selecting interests only (no gender selector) and AccountSecurityScreen has no password fields',
      (tester) async {
        tester.view.physicalSize = const Size(360, 640);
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
              home: const AboutMeScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('About Me'), findsOneWidget);
        expect(find.text('Interests'), findsOneWidget);
        expect(find.text('Gender'), findsNothing);
        expect(find.text('Male'), findsNothing);
        expect(find.text('Female'), findsNothing);
        expect(find.text('Non-binary'), findsNothing);

        await tester.enterText(
          find.widgetWithText(TextField, 'Add a custom interest...'),
          'Badminton',
        );
        await tester.tap(find.text('Add'));
        await tester.pump();
        expect(find.text('Badminton'), findsOneWidget);
        await tester.tap(find.text('Save about me'));
        await tester.pumpAndSettle();
        expect(find.text('About me saved'), findsOneWidget);

        await tester.pumpWidget(
          ProviderScope(
            overrides: backend.overrides,
            child: MaterialApp(
              theme: TrashlyTheme.light,
              home: const AccountSecurityScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Account'), findsOneWidget);
        expect(find.text('Anonymous handle'), findsOneWidget);
        expect(find.text('Campus email (locked)'), findsOneWidget);
        expect(find.text('Security'), findsNothing);
        expect(find.text('Current password'), findsNothing);
        expect(find.text('New password'), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'HelpFeedbackScreen renders contacts, FAQs, feedback & Delete account across themes and 1.3x scale without overflow',
      (tester) async {
        for (final viewport in <Size>[
          const Size(360, 640),
          const Size(412, 915),
        ]) {
          for (final theme in <ThemeData>[
            TrashlyTheme.light,
            TrashlyTheme.dark,
          ]) {
            tester.view.physicalSize = viewport;
            tester.view.devicePixelRatio = 1.0;
            tester.platformDispatcher.textScaleFactorTestValue = 1.3;
            addTearDown(() {
              tester.platformDispatcher.clearTextScaleFactorTestValue();
              tester.view.resetPhysicalSize();
              tester.view.resetDevicePixelRatio();
            });

            final backend = TestBackendBundle();
            await tester.pumpWidget(
              ProviderScope(
                key: ValueKey<String>('${viewport}_$theme'),
                overrides: backend.overrides,
                child: MaterialApp(
                  theme: theme,
                  home: const HelpFeedbackScreen(),
                ),
              ),
            );
            await tester.pumpAndSettle();

            expect(find.text('Help & Feedback'), findsOneWidget);
            expect(find.text('admin@trashly.me'), findsWidgets);
            expect(find.text('support@trashly.me'), findsOneWidget);
            expect(find.text('grievance@trashly.me'), findsOneWidget);
            expect(find.text('+91 870 246 8000'), findsOneWidget);

            // Tap contact to copy email
            await tester.ensureVisible(find.text('support@trashly.me'));
            await tester.pumpAndSettle();
            await tester.tap(find.text('support@trashly.me'));
            await tester.pumpAndSettle();
            expect(
              find.text('Copied support@trashly.me to clipboard'),
              findsOneWidget,
            );

            // Expand second FAQ
            final faqQuestion = find.text(
              'Why are my campus email and gender locked?',
            );
            await tester.ensureVisible(faqQuestion);
            await tester.tap(faqQuestion);
            await tester.pumpAndSettle();
            expect(
              find.textContaining('locked after onboarding'),
              findsOneWidget,
            );

            final deleteTile = find.text('Delete account');
            await tester.ensureVisible(deleteTile);
            expect(deleteTile, findsOneWidget);
            expect(tester.takeException(), isNull);
          }
        }
      },
    );

    testWidgets(
      'ChangeDeckScreen edits First question and Second question independently and persists both at 360x640 1.3x scale',
      (tester) async {
        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1.0;
        tester.platformDispatcher.textScaleFactorTestValue = 1.3;
        addTearDown(() {
          tester.platformDispatcher.clearTextScaleFactorTestValue();
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final backend = TestBackendBundle();
        final router = createAppRouter(initialLocation: AppRoutes.profile);
        addTearDown(router.dispose);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              ...backend.overrides,
              deckPresetsProvider.overrideWith(_EmptyDeckPresetsNotifier.new),
            ],
            child: TrashlyApp(routerOverride: router),
          ),
        );
        await tester.pumpAndSettle();

        final container = ProviderScope.containerOf(
          tester.element(find.byType(TrashlyApp)),
        );

        await Scrollable.ensureVisible(
          tester.element(find.text('Edit my deck').first),
          alignment: 0.5,
        );
        await tester.tap(find.text('Edit my deck').first);
        await tester.pumpAndSettle();

        expect(find.byType(ChangeDeckScreen), findsOneWidget);
        expect(find.text('First question'), findsWidgets);
        expect(find.text('Second question'), findsOneWidget);

        // Switch to Second question slot
        final secondTab = find.text('Second question');
        await tester.ensureVisible(secondTab);
        await tester.tap(secondTab);
        await tester.pumpAndSettle();

        expect(find.text('Second question'), findsWidgets);

        final promptDropdown = find.byType(DropdownButtonFormField<String>);
        await tester.ensureVisible(promptDropdown);
        await tester.tap(promptDropdown);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Write custom prompt...').last);
        await tester.pumpAndSettle();

        final customPromptField = find.widgetWithText(
          TextField,
          'e.g., Favorite campus hangout...',
        );
        await tester.ensureVisible(customPromptField);
        await tester.enterText(customPromptField, 'Late Night Craving');

        final answerField = find.widgetWithText(
          TextField,
          'Write your answer for question 2...',
        );
        await tester.ensureVisible(answerField);
        await tester.enterText(answerField, 'Masala Maggi at Night Canteen');
        await tester.pump();

        expect(find.text('LATE NIGHT CRAVING'), findsOneWidget);
        expect(find.text('Masala Maggi at Night Canteen'), findsWidgets);

        final saveButton = find.text('Save & Apply Deck');
        await tester.ensureVisible(saveButton);
        await tester.tap(saveButton);
        await tester.pump(const Duration(milliseconds: 300));

        expect(
          container.read(profileProvider).secondPromptLabel,
          'Late Night Craving',
        );
        expect(
          container.read(profileProvider).secondPromptAnswer,
          'Masala Maggi at Night Canteen',
        );
        expect(tester.takeException(), isNull);
      },
    );
  });
}
