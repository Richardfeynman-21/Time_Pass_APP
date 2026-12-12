import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trashly/core/router/app_routes.dart';
import 'package:trashly/core/widgets/trashly_wordmark.dart';

import '../helpers/e2e_environment.dart';
import '../helpers/error_guard.dart';
import '../helpers/layout_assertions.dart';
import '../helpers/rebrand_audit.dart';
import '../helpers/test_harness.dart';
import '../helpers/touch_target_verifier.dart';
import '../helpers/viewport_matrix.dart';

String _currentPath(GoRouter router) =>
    router.routerDelegate.currentConfiguration.uri.path;

Future<void> _tapVisible(WidgetTester tester, Finder finder) async {
  expect(finder, findsWidgets);
  await tester.ensureVisible(finder.first);
  await pumpAndSettleBounded(tester);
  await tester.tap(finder.first);
  await pumpAndSettleBounded(tester);
}

void main() {
  ensureE2eEnvironment();

  group('Feature 1: Role-Switched Google Sign-In (/sign-in)', () {
    testWidgets(
      'F1_T1_renders_sign_in_light_mode_without_errors',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.signIn,
            themeMode: ThemeMode.light,
          );

          expectThemeApplied(tester, Brightness.light);

          final hasWordmark =
              find.byType(TrashlyWordmark).evaluate().isNotEmpty ||
                  find.textContaining('Trashly').evaluate().isNotEmpty;
          expect(hasWordmark, isTrue);

          expect(find.textContaining('Student Access'), findsWidgets);
          expect(find.textContaining('Alumni Portal'), findsWidgets);
          expect(find.textContaining('@student.nitw.ac.in'), findsWidgets);
          expect(
            find.textContaining('Continue with NITW Google'),
            findsWidgets,
          );
          expect(find.textContaining('Honor Code'), findsWidgets);
          expect(find.textContaining('Anti-Doxxing'), findsWidgets);

          expectNoLegacyBrandOrAiSlop(tester);
        });
      },
    );

    testWidgets(
      'F1_T1_renders_sign_in_dark_mode_without_errors',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.signIn,
            themeMode: ThemeMode.dark,
          );

          expectThemeApplied(tester, Brightness.dark);
          expect(find.textContaining('Student Access'), findsWidgets);
          expect(find.textContaining('Alumni Portal'), findsWidgets);
          expect(
            find.textContaining('Continue with NITW Google'),
            findsWidgets,
          );

          final titleElement = tester.element(
            find.textContaining('Student Access').first,
          );
          final resolvedColor =
              DefaultTextStyle.of(titleElement).style.color ?? Colors.white;
          expect(
            resolvedColor.computeLuminance(),
            greaterThan(0.25),
            reason: 'Text must remain legible on #000000 dark canvas.',
          );

          expectNoLegacyBrandOrAiSlop(tester);
        });
      },
    );

    testWidgets(
      'F1_T1_no_overflow_across_small_standard_tablet_viewports',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          for (final themeMode in <ThemeMode>[
            ThemeMode.light,
            ThemeMode.dark,
          ]) {
            await runAcrossViewports(tester, (viewport) async {
              await pumpTrashlyApp(
                tester,
                initialLocation: AppRoutes.signIn,
                themeMode: themeMode,
                viewport: viewport,
              );

              expectThemeApplied(
                tester,
                themeMode == ThemeMode.dark
                    ? Brightness.dark
                    : Brightness.light,
              );
              expect(find.textContaining('Student Access'), findsWidgets);
              expect(
                find.textContaining('Continue with NITW Google'),
                findsWidgets,
              );
              expectNoLegacyBrandOrAiSlop(tester);
            });
          }
        });
      },
    );

    testWidgets(
      'F1_T1_no_overflow_at_1_3x_text_scale_on_small_viewport',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          await verifyWithLargeTextScale(tester, () async {
            await pumpTrashlyApp(
              tester,
              initialLocation: AppRoutes.signIn,
              viewport: Viewports.smallAndroid,
              textScale: 1.3,
            );

            expect(find.textContaining('Student Access'), findsWidgets);
            expect(find.textContaining('Alumni Portal'), findsWidgets);
            final cta = find.textContaining('Continue with NITW Google');
            expect(cta, findsWidgets);
            await tester.ensureVisible(cta.first);
            await pumpAndSettleBounded(tester);

            expectNoLegacyBrandOrAiSlop(tester);
          });
        });
      },
    );

    testWidgets(
      'F1_T1_safe_area_and_minimum_48dp_touch_targets',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.signIn,
            viewport: Viewports.smallAndroid,
          );

          expect(find.textContaining('Student Access'), findsWidgets);
          expect(find.textContaining('Alumni Portal'), findsWidgets);
          expect(
            find.textContaining('Continue with NITW Google'),
            findsWidgets,
          );
          expect(find.textContaining('Honor Code'), findsWidgets);
          expect(find.textContaining('Anti-Doxxing'), findsWidgets);

          expectSafeAreaRespected(tester);
          expectMinimumTouchTargets(tester);
          expectNoDeadInteractiveButtons(tester);
        });
      },
    );

    testWidgets(
      'F1_T1_rebrand_and_ai_slop_absent_on_sign_in',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          for (final themeMode in <ThemeMode>[
            ThemeMode.light,
            ThemeMode.dark,
          ]) {
            await pumpTrashlyApp(
              tester,
              initialLocation: AppRoutes.signIn,
              themeMode: themeMode,
            );

            expectNoLegacyBrandOrAiSlop(tester);
            expect(find.textContaining('Time Pass'), findsNothing);
            expect(find.textContaining('TimePass'), findsNothing);
            expect(find.textContaining('9:41'), findsNothing);
            expect(find.textContaining("Contacts Admins's"), findsNothing);
            expect(find.textContaining('Ug & PG STUDENT'), findsNothing);
            expect(
              find.textContaining('Zero-Knowledge Student Encryption'),
              findsNothing,
            );
            expect(
              find.textContaining('Cryptographic Identity Shield'),
              findsNothing,
            );
          }
        });
      },
    );

    testWidgets(
      'F1_T2_switches_from_student_to_alumni_portal_mode',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.signIn,
          );

          await _tapVisible(tester, find.textContaining('Alumni Portal'));

          expect(
            find.textContaining('Alumni login is coming soon'),
            findsWidgets,
          );
          expect(find.textContaining('Continue with Google'), findsNothing);
          expect(
            find.textContaining('Continue with NITW Google'),
            findsNothing,
          );
          expectNoLegacyBrandOrAiSlop(tester);
        });
      },
    );

    testWidgets(
      'F1_T2_switches_back_to_student_access_mode',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.signIn,
          );

          await _tapVisible(tester, find.textContaining('Alumni Portal'));
          expect(
            find.textContaining('Alumni login is coming soon'),
            findsWidgets,
          );

          await _tapVisible(tester, find.textContaining('Student Access'));
          expect(find.textContaining('@student.nitw.ac.in'), findsWidgets);
          expect(
            find.textContaining('Continue with NITW Google'),
            findsWidgets,
          );
        });
      },
    );

    testWidgets(
      'F1_T2_student_google_cta_navigates_to_identity_setup',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          final router = await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.signIn,
          );

          await _tapVisible(
            tester,
            find.textContaining('Continue with NITW Google'),
          );

          expect(_currentPath(router), AppRoutes.onboardingIdentity);
          expectNoLegacyBrandOrAiSlop(tester);
        });
      },
    );

    testWidgets(
      'F1_T2_alumni_portal_shows_coming_soon_wishlist_and_suggestion_cta',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          final router = await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.signIn,
          );

          await _tapVisible(tester, find.textContaining('Alumni Portal'));
          expect(
            find.textContaining('Alumni login is coming soon'),
            findsWidgets,
          );
          expect(find.textContaining('Continue with Google'), findsNothing);

          await _tapVisible(tester, find.textContaining('Notify me'));
          expect(find.textContaining("You're on the list"), findsWidgets);
          expect(_currentPath(router), AppRoutes.signIn);
          expectNoLegacyBrandOrAiSlop(tester);
        });
      },
    );

    testWidgets(
      'F1_T2_webmail_help_link_opens_troubleshooting_sheet_cleanly',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.signIn,
            viewport: Viewports.smallAndroid,
          );

          final helpLink = find.textContaining(
            RegExp(r'webmail|trouble', caseSensitive: false),
          );
          expect(helpLink, findsWidgets);

          final barrierCountBefore =
              find.byType(ModalBarrier).evaluate().length;
          await _tapVisible(tester, helpLink);

          final barrierCountAfter =
              find.byType(ModalBarrier).evaluate().length;
          final hasSheetOrDialog = barrierCountAfter > barrierCountBefore ||
              find.byType(BottomSheet).evaluate().isNotEmpty ||
              find.byType(Dialog).evaluate().isNotEmpty;
          expect(
            hasSheetOrDialog,
            isTrue,
            reason: 'Webmail help link must open a troubleshooting sheet/dialog.',
          );
          expectNoLegacyBrandOrAiSlop(tester);
          expectMinimumTouchTargets(tester);

          final dismissBtn = find.textContaining(
            RegExp(r'close|got it|dismiss|ok|done', caseSensitive: false),
          );
          if (dismissBtn.evaluate().isNotEmpty) {
            await tester.tap(dismissBtn.first);
            await pumpAndSettleBounded(tester);
          } else {
            await tester.tapAt(const Offset(10, 10));
            await pumpAndSettleBounded(tester);
          }
        });
      },
    );

    testWidgets(
      'F1_T2_honor_code_and_anti_doxxing_links_open_policy_dialog',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.signIn,
            viewport: Viewports.smallAndroid,
          );

          final honorLink = find.textContaining('Honor Code');
          expect(honorLink, findsWidgets);
          final barriersBefore = find.byType(ModalBarrier).evaluate().length;

          await _tapVisible(tester, honorLink);

          final barriersAfter = find.byType(ModalBarrier).evaluate().length;
          expect(
            barriersAfter > barriersBefore ||
                find.byType(Dialog).evaluate().isNotEmpty ||
                find.byType(BottomSheet).evaluate().isNotEmpty,
            isTrue,
            reason: 'Honor Code link must open a readable modal/dialog.',
          );
          expectNoLegacyBrandOrAiSlop(tester);

          final dialogScope = find.byType(AlertDialog).evaluate().isNotEmpty
              ? find.byType(AlertDialog)
              : find.byType(Dialog);
          final closeBtn = dialogScope.evaluate().isNotEmpty
              ? find.descendant(
                  of: dialogScope.first,
                  matching: find.textContaining(
                    RegExp(
                      r'close|got it|dismiss|ok|agree',
                      caseSensitive: false,
                    ),
                  ),
                )
              : find.textContaining(
                  RegExp(
                    r'close|got it|dismiss|ok|agree',
                    caseSensitive: false,
                  ),
                );
          if (closeBtn.evaluate().isNotEmpty) {
            await tester.tap(closeBtn.first);
          } else {
            await tester.tapAt(const Offset(10, 10));
          }
          await pumpAndSettleBounded(tester);

          final antiDoxxLink = find.textContaining('Anti-Doxxing');
          expect(antiDoxxLink, findsWidgets);
          final barriersBeforeSecond =
              find.byType(ModalBarrier).evaluate().length;
          await _tapVisible(tester, antiDoxxLink);
          final barriersAfterSecond =
              find.byType(ModalBarrier).evaluate().length;
          expect(
            barriersAfterSecond > barriersBeforeSecond ||
                find.byType(Dialog).evaluate().isNotEmpty ||
                find.byType(BottomSheet).evaluate().isNotEmpty,
            isTrue,
            reason: 'Anti-Doxxing link must open a readable modal/dialog.',
          );
        });
      },
    );

    testWidgets(
      'F1_T2_mode_switch_on_small_viewport_1_3x_scale_no_overflow',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          await verifyWithLargeTextScale(tester, () async {
            await pumpTrashlyApp(
              tester,
              initialLocation: AppRoutes.signIn,
              viewport: Viewports.smallAndroid,
              textScale: 1.3,
            );

            await _tapVisible(tester, find.textContaining('Alumni Portal'));
            expect(
              find.textContaining('Alumni login is coming soon'),
              findsWidgets,
            );
            expectNoLegacyBrandOrAiSlop(tester);

            await _tapVisible(tester, find.textContaining('Student Access'));
            expect(
              find.textContaining('Continue with NITW Google'),
              findsWidgets,
            );
            expectNoLegacyBrandOrAiSlop(tester);
          });
        });
      },
    );
  });
}
