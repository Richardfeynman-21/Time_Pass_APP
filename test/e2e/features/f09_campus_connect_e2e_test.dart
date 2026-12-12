import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trashly/core/router/app_routes.dart';

import '../helpers/e2e_environment.dart';
import '../helpers/error_guard.dart';
import '../helpers/layout_assertions.dart';
import '../helpers/rebrand_audit.dart';
import '../helpers/test_harness.dart';
import '../helpers/touch_target_verifier.dart';
import '../helpers/viewport_matrix.dart';

Future<void> _scrollIntoView(WidgetTester tester, Finder finder) async {
  if (finder.evaluate().isEmpty) {
    final scrollables = find.byType(Scrollable);
    if (scrollables.evaluate().isNotEmpty) {
      await tester.scrollUntilVisible(
        finder,
        200,
        scrollable: scrollables.first,
      );
      await pumpAndSettleBounded(tester);
    }
  }
  expect(finder, findsWidgets);
  await tester.ensureVisible(finder.first);
  await pumpAndSettleBounded(tester);
}

Finder _findConnectActionButton({
  required IconData icon,
  required String semanticHint,
}) {
  final byIcon = find.byWidgetPredicate(
    (w) => w is Icon && w.icon == icon,
  );
  if (byIcon.evaluate().isNotEmpty) {
    return byIcon.first;
  }
  final bySemantics = find.bySemanticsLabel(
    RegExp(semanticHint, caseSensitive: false),
  );
  if (bySemantics.evaluate().isNotEmpty) {
    return bySemantics.first;
  }
  return find.textContaining(RegExp(semanticHint, caseSensitive: false)).first;
}

void main() {
  ensureE2eEnvironment();

  group('Feature 9: Campus Dating Match Swipe (/connect)', () {
    testWidgets(
      'F9_T1_connect_renders_active_profile_card_and_action_dock',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.connect,
            themeMode: ThemeMode.light,
          );

          expectThemeApplied(tester, Brightness.light);
          expectNoLegacyBrandOrAiSlop(tester);

          expect(find.textContaining('Connect'), findsWidgets);
          expect(find.textContaining('Verified Students'), findsWidgets);
          expect(find.textContaining('@coffee_at_2am'), findsWidgets);

          expect(
            find.textContaining(
              RegExp('Currently Watching', caseSensitive: false),
            ),
            findsWidgets,
          );
          expect(find.textContaining('Dune'), findsWidgets);
          expect(
            find.textContaining(
              RegExp('Favorite Campus Spot', caseSensitive: false),
            ),
            findsWidgets,
          );
          expect(find.textContaining('Library terrace'), findsWidgets);

          expect(find.textContaining('Night Owl'), findsWidgets);
          expect(find.textContaining('Movie Buff'), findsWidgets);
          expect(find.textContaining('Ambient Techno'), findsWidgets);

          await _scrollIntoView(
            tester,
            find.textContaining(
              RegExp('mutual reveal', caseSensitive: false),
            ),
          );

          final passBtn = _findConnectActionButton(
            icon: Icons.close,
            semanticHint: 'Pass',
          );
          final waveBtn = _findConnectActionButton(
            icon: Icons.waving_hand,
            semanticHint: 'Wave',
          );
          final likeBtn = _findConnectActionButton(
            icon: Icons.favorite,
            semanticHint: 'Like',
          );
          await _scrollIntoView(tester, passBtn);
          await _scrollIntoView(tester, waveBtn);
          await _scrollIntoView(tester, likeBtn);

          expectNoDeadInteractiveButtons(tester);
        });
      },
    );

    testWidgets(
      'F9_T1_pass_button_advances_deck_to_next_profile',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.connect,
          );

          expect(find.textContaining('@coffee_at_2am'), findsWidgets);

          final passBtn = _findConnectActionButton(
            icon: Icons.close,
            semanticHint: 'Pass',
          );
          await _scrollIntoView(tester, passBtn);
          await tester.tap(passBtn);
          await pumpAndSettleBounded(tester);

          expect(find.text('@coffee_at_2am'), findsNothing);
          expect(find.textContaining('@botanics_dept'), findsWidgets);
          expect(
            find.textContaining(RegExp(r'@[a-zA-Z0-9_]+')),
            findsWidgets,
          );
        });
      },
    );

    testWidgets(
      'F9_T1_like_button_advances_deck_and_triggers_match_feedback',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.connect,
          );

          expect(find.textContaining('@coffee_at_2am'), findsWidgets);

          final likeBtn = _findConnectActionButton(
            icon: Icons.favorite,
            semanticHint: 'Like',
          );
          await _scrollIntoView(tester, likeBtn);
          await tester.tap(likeBtn);
          await pumpAndSettleBounded(tester);

          final advanced =
              find.textContaining('@coffee_at_2am').evaluate().isEmpty;
          final showedMatch = find
              .textContaining(
                RegExp(
                  'match|liked|spark|connected|message',
                  caseSensitive: false,
                ),
              )
              .evaluate()
              .isNotEmpty;
          expect(advanced || showedMatch, isTrue);
        });
      },
    );

    testWidgets(
      'F9_T1_wave_button_triggers_nudge_feedback_without_skipping_or_crashing',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.connect,
          );

          expect(find.textContaining('@coffee_at_2am'), findsWidgets);

          final waveBtn = _findConnectActionButton(
            icon: Icons.waving_hand,
            semanticHint: 'Wave',
          );
          await _scrollIntoView(tester, waveBtn);
          await tester.tap(waveBtn);
          await pumpAndSettleBounded(tester);

          expect(
            find.textContaining('@coffee_at_2am'),
            findsWidgets,
            reason: 'Wave nudges the current profile without skipping.',
          );
          expect(
            find.textContaining(
              RegExp('wave|nudge|sent|poked', caseSensitive: false),
            ),
            findsWidgets,
          );
        });
      },
    );

    testWidgets(
      'F9_T1_filter_dropdown_allows_switching_audience_filter',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.connect,
          );

          expect(find.text('Verified Students'), findsOneWidget);
          final filterBtn = find.textContaining('Verified Students').first;
          await _scrollIntoView(tester, filterBtn);
          await tester.tap(filterBtn);
          await pumpAndSettleBounded(tester);

          final popupItems = find.byType(PopupMenuItem<dynamic>);
          final dropdownItems = find.byType(DropdownMenuItem<dynamic>);
          final sheetItems = find.byType(ListTile);

          if (popupItems.evaluate().length >= 2) {
            await tester.tap(popupItems.at(1));
          } else if (dropdownItems.evaluate().length >= 2) {
            await tester.tap(dropdownItems.at(1));
          } else if (sheetItems.evaluate().isNotEmpty) {
            await tester.tap(sheetItems.last);
          } else {
            final altFilter = find.textContaining(
              RegExp(
                r'Night Owls|Movie & Music|STEM & Outdoors|Same Branch|Senior|Alumni|Sophomore|Junior',
                caseSensitive: false,
              ),
            );
            expect(altFilter, findsWidgets);
            await tester.tap(altFilter.first);
          }
          await pumpAndSettleBounded(tester);
          expect(
            find.text('Verified Students'),
            findsNothing,
            reason:
                'Active filter button text must change from Verified Students after selecting another filter.',
          );
          expect(
            find.textContaining(
              RegExp(
                r'Night Owls|Movie & Music|STEM & Outdoors|Same Branch|Senior|Alumni|Sophomore|Junior',
                caseSensitive: false,
              ),
            ),
            findsWidgets,
          );
          expectNoLegacyBrandOrAiSlop(tester);
        });
      },
    );

    testWidgets(
      'F9_T1_dark_theme_renders_connect_deck_cleanly',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.connect,
            themeMode: ThemeMode.dark,
          );

          expectThemeApplied(tester, Brightness.dark);
          expectNoLegacyBrandOrAiSlop(tester);
          expect(find.textContaining('@coffee_at_2am'), findsWidgets);
        });
      },
    );

    testWidgets(
      'F9_T2_exhausting_deck_shows_end_of_deck_empty_state',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.connect,
          );

          var reachedEnd = false;
          for (var i = 0; i < 15; i++) {
            final endMarkers = find.textContaining(
              RegExp(
                'no more|caught up|end of|seen everyone|all profiles|reset deck|check back',
                caseSensitive: false,
              ),
            );
            if (endMarkers.evaluate().isNotEmpty) {
              reachedEnd = true;
              break;
            }
            final passCandidates = find.byWidgetPredicate(
              (w) => w is Icon && w.icon == Icons.close,
            );
            if (passCandidates.evaluate().isEmpty) {
              reachedEnd = true;
              break;
            }
            await _scrollIntoView(tester, passCandidates.first);
            await tester.tap(passCandidates.first);
            await pumpAndSettleBounded(tester);
          }

          expect(
            reachedEnd,
            isTrue,
            reason:
                'Deck must reach a bounded end-of-deck empty state rather than looping infinitely.',
          );
          expectNoDeadInteractiveButtons(tester);
        });
      },
    );

    testWidgets(
      'F9_T2_compact_360x640_vertical_fit_without_overflow',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.connect,
            viewport: Viewports.smallAndroid,
          );

          expectSafeAreaRespected(tester);
          final likeBtn = _findConnectActionButton(
            icon: Icons.favorite,
            semanticHint: 'Like',
          );
          await _scrollIntoView(tester, likeBtn);
          expectSafeAreaRespected(tester);
        });
      },
    );

    testWidgets(
      'F9_T2_text_scaler_130_percent_and_tablet_600x960',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          await verifyWithLargeTextScale(tester, () async {
            for (final viewport in const <Size>[
              Viewports.smallAndroid,
              Viewports.tabletAndroid,
            ]) {
              await pumpTrashlyApp(
                tester,
                initialLocation: AppRoutes.connect,
                viewport: viewport,
                textScale: 1.3,
              );

              expectSafeAreaRespected(tester);
              expectNoLegacyBrandOrAiSlop(tester);
              final likeBtn = _findConnectActionButton(
                icon: Icons.favorite,
                semanticHint: 'Like',
              );
              await _scrollIntoView(tester, likeBtn);
            }
          });
        });
      },
    );

    testWidgets(
      'F9_T2_more_options_menu_is_wired_not_dead_stub',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.connect,
          );

          final moreBtn = find.byWidgetPredicate(
            (w) =>
                w is Icon &&
                (w.icon == Icons.more_horiz || w.icon == Icons.more_vert),
          );
          expect(moreBtn, findsWidgets);
          await _scrollIntoView(tester, moreBtn.first);
          await tester.tap(moreBtn.first);
          await pumpAndSettleBounded(tester);

          expect(
            find.textContaining(
              RegExp(
                'report|hide|block|skip|filter|reset|cancel',
                caseSensitive: false,
              ),
            ),
            findsWidgets,
          );
          expectNoDeadInteractiveButtons(tester);
        });
      },
    );

    testWidgets(
      'F9_T2_touch_targets_meet_48dp_minimum',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.connect,
            viewport: Viewports.smallAndroid,
          );

          expectMinimumTouchTargets(tester);
          final likeBtn = _findConnectActionButton(
            icon: Icons.favorite,
            semanticHint: 'Like',
          );
          await _scrollIntoView(tester, likeBtn);
          expectMinimumTouchTargets(tester);
        });
      },
    );

    testWidgets(
      'F9_T2_rebrand_and_ai_slop_absent',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          for (final mode in const <ThemeMode>[
            ThemeMode.light,
            ThemeMode.dark,
          ]) {
            await pumpTrashlyApp(
              tester,
              initialLocation: AppRoutes.connect,
              themeMode: mode,
            );

            expectNoLegacyBrandOrAiSlop(tester);
            for (final forbidden in const <String>[
              'Time Pass',
              'why 9:41',
              '9:41',
              '142 anonymous matches sparked tonight',
            ]) {
              expect(find.textContaining(forbidden), findsNothing);
            }
          }
        });
      },
    );
  });
}
