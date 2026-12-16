import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trashly/core/router/app_routes.dart';

import '../helpers/e2e_environment.dart';
import '../helpers/error_guard.dart';
import '../helpers/layout_assertions.dart';
import '../helpers/rebrand_audit.dart';
import '../helpers/test_harness.dart';
import '../helpers/touch_target_verifier.dart';
import '../helpers/viewport_matrix.dart';

String _currentPath(GoRouter router) =>
    router.routerDelegate.currentConfiguration.uri.path;

String _readHandleText(WidgetTester tester) {
  final field = tester.widget<TextField>(find.byType(TextField).first);
  return field.controller?.text ?? '';
}

Finder _findBackButton() {
  return find.byWidgetPredicate((widget) {
    if (widget is Icon) {
      return widget.icon == Icons.arrow_back ||
          widget.icon == Icons.arrow_back_ios ||
          widget.icon == Icons.arrow_back_ios_new ||
          widget.icon == Icons.arrow_back_rounded;
    }
    if (widget is Semantics && widget.properties.label == 'Back') {
      return true;
    }
    return false;
  });
}

Future<void> _tapVisible(WidgetTester tester, Finder finder) async {
  expect(finder, findsWidgets);
  await tester.ensureVisible(finder.first);
  await pumpAndSettleBounded(tester);
  await tester.tap(finder.first);
  await pumpAndSettleBounded(tester);
}

void main() {
  ensureE2eEnvironment();

  group('Feature 2: Identity & Handle Setup (/onboarding/identity)', () {
    testWidgets(
      'F2_T1_renders_identity_setup_light_mode',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.onboardingIdentity,
            themeMode: ThemeMode.light,
          );

          expectThemeApplied(tester, Brightness.light);
          expect(find.textContaining('Step 2 of 2'), findsWidgets);
          expect(find.textContaining('Your Campus Identity'), findsWidgets);
          expect(
            find.textContaining(
              RegExp('Verified From Google OAuth', caseSensitive: false),
            ),
            findsWidgets,
          );
          expect(find.textContaining('@student.nitw.ac.in'), findsWidgets);
          expect(find.byType(TextField), findsWidgets);
          expect(find.textContaining('@'), findsWidgets);
          expect(find.textContaining('Regenerate'), findsWidgets);
          expect(find.textContaining('mess_critic'), findsWidgets);
          expect(find.textContaining('Enter Campus'), findsWidgets);

          expectNoLegacyBrandOrAiSlop(tester);
        });
      },
    );

    testWidgets(
      'F2_T1_renders_identity_setup_dark_mode',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.onboardingIdentity,
            themeMode: ThemeMode.dark,
          );

          expectThemeApplied(tester, Brightness.dark);
          expect(find.textContaining('Your Campus Identity'), findsWidgets);
          expect(find.textContaining('Enter Campus'), findsWidgets);
          expectNoLegacyBrandOrAiSlop(tester);
        });
      },
    );

    testWidgets(
      'F2_T1_no_overflow_across_small_standard_tablet_viewports',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          for (final themeMode in <ThemeMode>[
            ThemeMode.light,
            ThemeMode.dark,
          ]) {
            await runAcrossViewports(tester, (viewport) async {
              await pumpTrashlyApp(
                tester,
                initialLocation: AppRoutes.onboardingIdentity,
                themeMode: themeMode,
                viewport: viewport,
              );

              expectThemeApplied(
                tester,
                themeMode == ThemeMode.dark
                    ? Brightness.dark
                    : Brightness.light,
              );
              expect(find.textContaining('Your Campus Identity'), findsWidgets);
              expect(find.textContaining('Enter Campus'), findsWidgets);
              expectNoLegacyBrandOrAiSlop(tester);
            });
          }
        });
      },
    );

    testWidgets(
      'F2_T1_no_overflow_at_1_3x_text_scale_on_small_viewport',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          await verifyWithLargeTextScale(tester, () async {
            await pumpTrashlyApp(
              tester,
              initialLocation: AppRoutes.onboardingIdentity,
              viewport: Viewports.smallAndroid,
              textScale: 1.3,
            );

            expect(find.textContaining('Your Campus Identity'), findsWidgets);
            expect(find.byType(TextField), findsWidgets);
            expect(find.textContaining('Available'), findsWidgets);
            await tester.ensureVisible(find.textContaining('Enter Campus').first);
            await pumpAndSettleBounded(tester);

            expectNoLegacyBrandOrAiSlop(tester);
          });
        });
      },
    );

    testWidgets(
      'F2_T1_safe_area_and_minimum_48dp_touch_targets',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.onboardingIdentity,
            viewport: Viewports.smallAndroid,
          );

          expect(_findBackButton(), findsWidgets);
          expect(find.textContaining('Regenerate'), findsWidgets);
          expect(find.textContaining('Enter Campus'), findsWidgets);

          expectSafeAreaRespected(tester);
          expectMinimumTouchTargets(tester);
          expectNoDeadInteractiveButtons(tester);
        });
      },
    );

    testWidgets(
      'F2_T1_rebrand_and_ai_slop_absent_on_identity_setup',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          for (final themeMode in <ThemeMode>[
            ThemeMode.light,
            ThemeMode.dark,
          ]) {
            await pumpTrashlyApp(
              tester,
              initialLocation: AppRoutes.onboardingIdentity,
              themeMode: themeMode,
            );

            expectNoLegacyBrandOrAiSlop(tester);
            expect(find.textContaining('Time Pass'), findsNothing);
            expect(find.textContaining('9:41'), findsNothing);
            expect(
              find.textContaining('Zero-Knowledge Architecture'),
              findsNothing,
            );
            expect(
              find.textContaining('cryptographic campus token'),
              findsNothing,
            );
          }
        });
      },
    );

    testWidgets(
      'F2_T2_regenerate_button_updates_handle_and_stays_available',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.onboardingIdentity,
          );

          final before = _readHandleText(tester);
          await _tapVisible(tester, find.textContaining('Regenerate'));

          final after = _readHandleText(tester);
          final normalized = after.replaceFirst('@', '').trim();
          expect(after, isNot(equals(before)));
          expect(normalized.length, greaterThanOrEqualTo(3));
          expect(normalized.length, lessThanOrEqualTo(20));
          expect(find.textContaining('Available'), findsWidgets);
        });
      },
    );

    testWidgets(
      'F2_T2_quick_pick_chip_populates_handle_input',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.onboardingIdentity,
          );

          await _tapVisible(tester, find.textContaining('mess_critic'));

          final current = _readHandleText(tester);
          expect(current, contains('mess_critic'));
          expect(find.textContaining('Available'), findsWidgets);
        });
      },
    );

    testWidgets(
      'F2_T2_short_or_empty_handle_shows_error_and_disables_cta',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          final router = await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.onboardingIdentity,
          );

          final handleField = find.byType(TextField).first;
          await tester.ensureVisible(handleField);
          await tester.enterText(handleField, '');
          await pumpAndSettleBounded(tester);

          await _tapVisible(tester, find.textContaining('Enter Campus'));
          expect(_currentPath(router), AppRoutes.onboardingIdentity);
          expectNoDeadInteractiveButtons(
            tester,
            allowedDisabledLabels: const <String>{'Enter Campus'},
          );

          await tester.enterText(handleField, 'ab');
          await pumpAndSettleBounded(tester);

          await _tapVisible(tester, find.textContaining('Enter Campus'));
          expect(_currentPath(router), AppRoutes.onboardingIdentity);
          expect(find.textContaining('Available'), findsNothing);
        });
      },
    );

    testWidgets(
      'F2_T2_special_chars_filtered_and_max_20_chars_enforced',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          final router = await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.onboardingIdentity,
          );

          final handleField = find.byType(TextField).first;
          await tester.ensureVisible(handleField);
          await tester.enterText(handleField, 'bad!@#handle_1234567890123');
          await pumpAndSettleBounded(tester);

          final sanitized = _readHandleText(tester).replaceFirst('@', '');
          final filteredAtInput =
              !sanitized.contains(RegExp(r'[!@#]')) && sanitized.length <= 20;

          if (!filteredAtInput) {
            await _tapVisible(tester, find.textContaining('Enter Campus'));
            expect(
              _currentPath(router),
              AppRoutes.onboardingIdentity,
              reason:
                  'Special characters or >20 chars must be filtered or rejected.',
            );
          } else {
            expect(sanitized.contains(RegExp(r'[!@#]')), isFalse);
            expect(sanitized.length, lessThanOrEqualTo(20));
          }
        });
      },
    );

    testWidgets(
      'F2_T2_exactly_3_char_handle_is_accepted',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          final router = await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.onboardingIdentity,
          );

          final handleField = find.byType(TextField).first;
          await tester.ensureVisible(handleField);
          await tester.enterText(handleField, 'nit');
          await tester.pump(const Duration(milliseconds: 420));
          await pumpAndSettleBounded(tester);

          expect(find.textContaining('Available'), findsWidgets);

          await _tapVisible(tester, find.textContaining('Enter Campus'));
          expect(_currentPath(router), AppRoutes.feed);
        });
      },
    );

    testWidgets(
      'F2_T2_keyboard_inset_300dp_keeps_input_and_cta_accessible',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.onboardingIdentity,
            viewport: Viewports.smallAndroid,
          );

          await expectKeyboardInsetHandled(
            tester,
            find.byType(TextField).first,
            submitButtonFinder: find.textContaining('Enter Campus'),
          );
        });
      },
    );

    testWidgets(
      'F2_T2_enter_campus_navigates_to_feed',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          final router = await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.onboardingIdentity,
          );

          await _tapVisible(tester, find.textContaining('mess_critic'));
          await _tapVisible(tester, find.textContaining('Enter Campus'));

          expect(_currentPath(router), AppRoutes.feed);
          expectNoLegacyBrandOrAiSlop(tester);
        });
      },
    );

    testWidgets(
      'F2_T2_back_button_returns_to_sign_in_cleanly',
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

          await _tapVisible(tester, _findBackButton());
          expect(_currentPath(router), AppRoutes.signIn);
        });
      },
    );
  });
}
