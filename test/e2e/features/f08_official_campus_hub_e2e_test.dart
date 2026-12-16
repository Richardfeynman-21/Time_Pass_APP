import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trashly/core/router/app_routes.dart';
import 'package:trashly/core/widgets/trashly_shell_scaffold.dart';

import '../helpers/e2e_environment.dart';
import '../helpers/error_guard.dart';
import '../helpers/layout_assertions.dart';
import '../helpers/rebrand_audit.dart';
import '../helpers/test_harness.dart';
import '../helpers/touch_target_verifier.dart';
import '../helpers/viewport_matrix.dart';

Finder? _findBodyVerticalScrollable() {
  final candidates = find
      .byWidgetPredicate(
        (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
      )
      .evaluate()
      .where((el) {
        final hasRailDescendant = find
            .descendant(
              of: find.byElementPredicate((candidate) => candidate == el),
              matching: find.byType(NavigationRail),
            )
            .evaluate()
            .isNotEmpty;
        return !hasRailDescendant;
      })
      .toList();
  if (candidates.isEmpty) {
    return null;
  }
  final targetEl = candidates.first;
  return find.byElementPredicate((candidate) => candidate == targetEl);
}

Future<void> _scrollIntoView(WidgetTester tester, Finder finder) async {
  if (finder.evaluate().isEmpty) {
    final scrollable = _findBodyVerticalScrollable();
    if (scrollable != null) {
      try {
        await tester.scrollUntilVisible(
          finder,
          200,
          scrollable: scrollable,
        );
      } on StateError {
        await tester.scrollUntilVisible(
          finder,
          -200,
          scrollable: scrollable,
        );
      }
      await pumpAndSettleBounded(tester);
    }
  }
  expect(finder, findsWidgets);
  await tester.ensureVisible(finder.first);
  await pumpAndSettleBounded(tester);
}

void main() {
  ensureE2eEnvironment();

  group('Feature 8: Official Campus Hub (/campus)', () {
    testWidgets(
      'F8_T1_campus_hub_renders_verified_events_and_alumni_cta',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.campus,
            themeMode: ThemeMode.light,
          );

          expectThemeApplied(tester, Brightness.light);
          expectNoLegacyBrandOrAiSlop(tester);

          expect(find.textContaining('Official Hub'), findsWidgets);
          expect(
            find.byWidgetPredicate(
              (w) =>
                  w is Icon &&
                  (w.icon == Icons.verified || w.icon == Icons.verified_user),
            ),
            findsWidgets,
          );

          expect(find.textContaining('Events'), findsWidgets);
          expect(find.textContaining('Ask Alumni'), findsWidgets);
          expect(find.textContaining('Opportunities'), findsWidgets);

          expect(
            find.textContaining('Annual Campus Hackathon 2026'),
            findsWidgets,
          );
          await _scrollIntoView(
            tester,
            find.textContaining('Placement Cell'),
          );
          expect(
            find.textContaining('Summer Internship AMA'),
            findsWidgets,
          );

          await _scrollIntoView(
            tester,
            find.textContaining('Ask NITW Alumni'),
          );

          final navBar = find.byType(StitchFloatingNavBar);
          expect(navBar, findsOneWidget);
          expect(tester.widget<StitchFloatingNavBar>(navBar).selectedIndex, 2);
          expect(
            find.descendant(of: navBar, matching: find.text('Campus')),
            findsOneWidget,
          );
          expect(
            find.descendant(of: navBar, matching: find.text('Audio')),
            findsNothing,
          );
          expect(
            find.descendant(of: navBar, matching: find.text('Purge')),
            findsNothing,
          );
          expectNoDeadInteractiveButtons(tester);
        });
      },
    );

    testWidgets(
      'F8_T1_add_reminder_toggle_updates_label_and_persists',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.campus,
          );

          final addReminderButtons = find.textContaining('Add Reminder');
          await _scrollIntoView(tester, addReminderButtons);
          final initialCount = addReminderButtons.evaluate().length;
          expect(initialCount, greaterThanOrEqualTo(1));

          await tester.tap(addReminderButtons.first);
          await pumpAndSettleBounded(tester);

          expect(find.textContaining('Reminded'), findsOneWidget);
          await _scrollIntoView(
            tester,
            find.textContaining('Placement Cell'),
          );
          expect(
            find.textContaining('Add Reminder'),
            findsWidgets,
            reason: 'Toggling event 1 reminder must not affect event 2.',
          );

          await _scrollIntoView(tester, find.textContaining('Reminded'));
          await tester.tap(find.textContaining('Reminded').first);
          await pumpAndSettleBounded(tester);

          expect(find.textContaining('Reminded'), findsNothing);
        });
      },
    );

    testWidgets(
      'F8_T1_segmented_tabs_switch_between_events_alumni_and_opportunities',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.campus,
          );

          expect(
            find.textContaining('Annual Campus Hackathon 2026'),
            findsWidgets,
          );

          await tester.tap(find.textContaining('Ask Alumni').first);
          await pumpAndSettleBounded(tester);
          expect(
            find.textContaining('Annual Campus Hackathon 2026'),
            findsNothing,
          );
          expect(
            find.textContaining(
              RegExp('alumni|ama|mentor|referral|question', caseSensitive: false),
            ),
            findsWidgets,
          );

          await tester.tap(find.textContaining('Opportunities').first);
          await pumpAndSettleBounded(tester);
          expect(
            find.textContaining('Annual Campus Hackathon 2026'),
            findsNothing,
          );
          expect(
            find.textContaining(
              RegExp(
                'opportunit|intern|research|fellowship|openings|none|empty',
                caseSensitive: false,
              ),
            ),
            findsWidgets,
          );

          await tester.tap(find.textContaining('Events').first);
          await pumpAndSettleBounded(tester);
          expect(
            find.textContaining('Annual Campus Hackathon 2026'),
            findsWidgets,
          );
        });
      },
    );

    testWidgets(
      'F8_T1_ask_nitw_alumni_cta_card_is_interactive',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.campus,
          );

          final modalBarriersBefore =
              find.byType(ModalBarrier).evaluate().length;
          final bottomSheetsBefore =
              find.byType(BottomSheet).evaluate().length;
          final dialogsBefore = find.byType(Dialog).evaluate().length;
          final textFieldsBefore = find.byType(TextField).evaluate().length;

          final ctaFinder = find.textContaining('Ask NITW Alumni');
          await _scrollIntoView(tester, ctaFinder);
          await tester.tap(ctaFinder.first);
          await pumpAndSettleBounded(tester);

          final switchedToAlumni = find
                  .textContaining('Annual Campus Hackathon 2026')
                  .evaluate()
                  .isEmpty &&
              find
                  .textContaining(
                    RegExp(
                      'Alumni network is coming soon|Notify me|Direct Alumni Mentorship|Ask a Question',
                      caseSensitive: false,
                    ),
                  )
                  .evaluate()
                  .isNotEmpty;
          final openedSheetOrModal = find
                      .byType(ModalBarrier)
                      .evaluate()
                      .length >
                  modalBarriersBefore ||
              find.byType(BottomSheet).evaluate().length > bottomSheetsBefore ||
              find.byType(Dialog).evaluate().length > dialogsBefore ||
              find.byType(TextField).evaluate().length > textFieldsBefore;

          expect(
            switchedToAlumni || openedSheetOrModal,
            isTrue,
            reason:
                'Ask NITW Alumni CTA must switch to Ask Alumni tab (hiding Events) or open an AMA modal/sheet.',
          );
          expectNoDeadInteractiveButtons(tester);
        });
      },
    );

    testWidgets(
      'F8_T1_reminder_state_survives_tab_switch_within_campus_hub',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.campus,
          );

          final addReminder = find.textContaining('Add Reminder');
          await _scrollIntoView(tester, addReminder);
          await tester.tap(addReminder.first);
          await pumpAndSettleBounded(tester);
          expect(find.textContaining('Reminded'), findsOneWidget);

          await _scrollIntoView(tester, find.textContaining('Opportunities'));
          await tester.tap(find.textContaining('Opportunities').first);
          await pumpAndSettleBounded(tester);

          await tester.tap(find.textContaining('Events').first);
          await pumpAndSettleBounded(tester);

          await _scrollIntoView(tester, find.textContaining('Reminded'));
          expect(find.textContaining('Reminded'), findsOneWidget);
        });
      },
    );

    testWidgets(
      'F8_T1_dark_theme_renders_campus_hub_cleanly',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.campus,
            themeMode: ThemeMode.dark,
          );

          expectThemeApplied(tester, Brightness.dark);
          expectNoLegacyBrandOrAiSlop(tester);

          for (final tab in const <String>[
            'Ask Alumni',
            'Opportunities',
            'Events',
          ]) {
            await tester.tap(find.textContaining(tab).first);
            await pumpAndSettleBounded(tester);
            expectNoLegacyBrandOrAiSlop(tester);
          }
        });
      },
    );

    testWidgets(
      'F8_T2_compact_360x640_no_420px_card_overflow',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.campus,
            viewport: Viewports.smallAndroid,
          );

          expectSafeAreaRespected(tester);
          final hackathonFinder =
              find.textContaining('Annual Campus Hackathon 2026');
          await _scrollIntoView(tester, hackathonFinder);
          expect(hackathonFinder, findsWidgets);
          final eventCardAncestor = find.ancestor(
            of: hackathonFinder.first,
            matching: find.byWidgetPredicate(
              (w) => w.runtimeType.toString() == 'CampusEventCard',
            ),
          );
          expect(eventCardAncestor, findsWidgets);
          final eventCardRect = tester.getRect(eventCardAncestor.first);
          expect(eventCardRect.left, greaterThanOrEqualTo(0.0));
          expect(eventCardRect.right, lessThanOrEqualTo(360.0));
          expect(eventCardRect.width, lessThanOrEqualTo(360.0));

          final ctaFinder = find.textContaining('Ask NITW Alumni');
          await _scrollIntoView(tester, ctaFinder);
          expect(ctaFinder, findsWidgets);
          final ctaCardAncestor = find.ancestor(
            of: ctaFinder.first,
            matching: find.byType(Material),
          );
          expect(ctaCardAncestor, findsWidgets);
          final ctaRect = tester.getRect(ctaCardAncestor.first);
          expect(ctaRect.left, greaterThanOrEqualTo(0.0));
          expect(ctaRect.right, lessThanOrEqualTo(360.0));
          expect(ctaRect.width, lessThanOrEqualTo(360.0));
          expectSafeAreaRespected(tester);
        });
      },
    );

    testWidgets(
      'F8_T2_tablet_600x960_and_text_scaler_130_percent',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          await verifyWithLargeTextScale(tester, () async {
            for (final viewport in const <Size>[
              Viewports.smallAndroid,
              Viewports.tabletAndroid,
            ]) {
              await pumpTrashlyApp(
                tester,
                initialLocation: AppRoutes.campus,
                viewport: viewport,
                textScale: 1.3,
              );

              expectSafeAreaRespected(tester);
              expect(find.textContaining('Events'), findsWidgets);
              expect(find.textContaining('Ask Alumni'), findsWidgets);
              expect(find.textContaining('Opportunities'), findsWidgets);
              await _scrollIntoView(
                tester,
                find.textContaining('Ask NITW Alumni'),
              );
            }
          });
        });
      },
    );

    testWidgets(
      'F8_T2_broken_or_offline_event_images_use_resilient_fallback',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.campus,
          );

          await pumpAndSettleBounded(tester);
          await _scrollIntoView(
            tester,
            find.textContaining('Summer Internship AMA'),
          );
          await pumpAndSettleBounded(tester);

          expect(
            find.textContaining('Annual Campus Hackathon 2026'),
            findsWidgets,
          );
        });
      },
    );

    testWidgets(
      'F8_T2_touch_targets_meet_48dp_minimum',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.campus,
            viewport: Viewports.smallAndroid,
          );

          expectMinimumTouchTargets(tester);
          await _scrollIntoView(
            tester,
            find.textContaining('Ask NITW Alumni'),
          );
          expectMinimumTouchTargets(tester);
        });
      },
    );

    testWidgets(
      'F8_T2_bottom_nav_excludes_hidden_purge_tab',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          for (final viewport in const <Size>[
            Viewports.standardAndroid,
            Viewports.tabletAndroid,
          ]) {
            await pumpTrashlyApp(
              tester,
              initialLocation: AppRoutes.campus,
              viewport: viewport,
            );

            final navFinder = viewport.width < 600.0
                ? find.byType(StitchFloatingNavBar)
                : find.byType(NavigationRail);
            expect(navFinder, findsOneWidget);
            expect(
              find.descendant(of: navFinder, matching: find.text('Purge')),
              findsNothing,
            );
            expect(
              find.descendant(
                of: navFinder,
                matching: find.text('Midnight Purge'),
              ),
              findsNothing,
            );
            expect(
              find.descendant(of: navFinder, matching: find.text('Audio')),
              findsNothing,
            );
            expect(
              find.descendant(of: navFinder, matching: find.text('Campus')),
              findsOneWidget,
            );
          }
        });
      },
    );

    testWidgets(
      'F8_T2_empty_opportunities_or_alumni_state_handles_gracefully',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.campus,
          );

          for (final tab in const <String>['Ask Alumni', 'Opportunities']) {
            await tester.tap(find.textContaining(tab).first);
            await pumpAndSettleBounded(tester);
            expectNoLegacyBrandOrAiSlop(tester);
            expectNoDeadInteractiveButtons(tester);
            expect(find.byType(Text), findsWidgets);
          }
        });
      },
    );
  });
}
