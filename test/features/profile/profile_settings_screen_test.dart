import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trashly/core/router/app_router.dart';
import 'package:trashly/core/router/app_routes.dart';
import 'package:trashly/core/theme/app_theme.dart';
import 'package:trashly/core/widgets/trashly_shell_scaffold.dart';
import 'package:trashly/features/profile/domain/models/profile_models.dart';
import 'package:trashly/features/profile/presentation/providers/profile_provider.dart';
import 'package:trashly/features/profile/presentation/screens/change_deck_screen.dart';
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

        await tester.ensureVisible(find.text('Edit my deck').first);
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

        expect(find.text('Not created yet'), findsNWidgets(2));
        expect(find.text('Live in Match Deck'), findsNothing);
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
  });
}
