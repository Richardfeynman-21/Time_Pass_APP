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

int _extractGuessCount(WidgetTester tester, String prefixOrSuffixRegex) {
  final finder = find.textContaining(
    RegExp(prefixOrSuffixRegex, caseSensitive: false),
  );
  expect(finder, findsWidgets);
  for (final element in finder.evaluate()) {
    final widget = element.widget;
    final text = widget is Text
        ? (widget.data ?? widget.textSpan?.toPlainText() ?? '')
        : '';
    final match = RegExp(r'(\d+)\s*guesses', caseSensitive: false)
        .firstMatch(text);
    if (match != null) {
      return int.parse(match.group(1)!);
    }
  }
  fail('Could not extract guess count matching $prefixOrSuffixRegex');
}

Finder _findSendGuessButton() {
  final byText = find.textContaining('Send');
  if (byText.evaluate().isNotEmpty) {
    return byText.first;
  }
  final byIcon = find.byWidgetPredicate(
    (w) =>
        w is Icon && (w.icon == Icons.send || w.icon == Icons.send_rounded),
  );
  if (byIcon.evaluate().isNotEmpty) {
    return byIcon.first;
  }
  return find.bySemanticsLabel(RegExp('send', caseSensitive: false)).first;
}

Finder _findComposerFieldByHint(String pattern) {
  final regex = RegExp(pattern, caseSensitive: false);
  final sheet = find.byType(BottomSheet);
  final scope = sheet.evaluate().isNotEmpty ? sheet.last : null;

  final byDecoration = find.byWidgetPredicate((widget) {
    if (widget is TextField) {
      final hint = widget.decoration?.hintText ?? '';
      final label = widget.decoration?.labelText ?? '';
      return regex.hasMatch('$hint $label');
    }
    return false;
  });
  final scopedByDecoration = scope != null
      ? find.descendant(of: scope, matching: byDecoration)
      : byDecoration;
  if (scopedByDecoration.evaluate().isNotEmpty) {
    return scopedByDecoration.first;
  }

  final dynamicColumnField = find.byElementPredicate((element) {
    if (element.widget is! TextField) return false;
    var matched = false;
    element.visitAncestorElements((ancestor) {
      if (ancestor.widget is Column) {
        final colFinder = find.byWidget(ancestor.widget);
        final fieldsInColumn = find
            .descendant(of: colFinder, matching: find.byType(TextField))
            .evaluate()
            .length;
        if (fieldsInColumn == 1) {
          final hasLabel = find
              .descendant(
                of: colFinder,
                matching: find.byWidgetPredicate((widget) {
                  if (widget is Text) {
                    final value =
                        (widget.data ?? widget.textSpan?.toPlainText() ?? '')
                            .trim();
                    return regex.hasMatch(value);
                  }
                  return false;
                }),
              )
              .evaluate()
              .isNotEmpty;
          if (hasLabel) {
            matched = true;
            return false;
          }
        }
      }
      return true;
    });
    return matched;
  });

  final scopedDynamic = scope != null
      ? find.descendant(of: find.byType(BottomSheet).last, matching: dynamicColumnField)
      : dynamicColumnField;
  if (scopedDynamic.evaluate().isNotEmpty) {
    return scopedDynamic;
  }

  return find.byWidgetPredicate((_) => false);
}

void main() {
  ensureE2eEnvironment();

  group('Feature 7: Guess Who Confessions (/confessions)', () {
    testWidgets(
      'F7_T1_confessions_feed_renders_clue_cards_and_post_cta',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.confessions,
            themeMode: ThemeMode.light,
          );

          expectThemeApplied(tester, Brightness.light);
          expectNoLegacyBrandOrAiSlop(tester);

          expect(find.textContaining('Guess Who'), findsWidgets);
          expect(find.textContaining('Post'), findsWidgets);

          expect(find.textContaining('#204'), findsWidgets);
          expect(find.textContaining('1.8K'), findsWidgets);
          expect(find.textContaining('CSE'), findsWidgets);
          expect(find.textContaining('guesses dropped'), findsWidgets);
          expect(find.textContaining('Drop a guess'), findsWidgets);

          await _scrollIntoView(tester, find.textContaining('#203'));
          expect(find.textContaining('LH-B'), findsWidgets);
          expect(find.textContaining('ECE'), findsWidgets);
          expect(find.textContaining('Inspect'), findsWidgets);

          final navBar = find.byType(NavigationBar);
          expect(navBar, findsOneWidget);
          expect(tester.widget<NavigationBar>(navBar).selectedIndex, 2);
          expect(
            find.descendant(of: navBar, matching: find.text('Confess')),
            findsOneWidget,
          );
          expectNoDeadInteractiveButtons(tester);
        });
      },
    );

    testWidgets(
      'F7_T1_drop_a_guess_expands_inline_drawer_and_submits_guess',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.confessions,
          );

          final beforeCount = _extractGuessCount(tester, r'\d+\s*guesses');

          final dropGuessBtn = find.textContaining('Drop a guess').first;
          await _scrollIntoView(tester, dropGuessBtn);
          await tester.tap(dropGuessBtn);
          await pumpAndSettleBounded(tester);

          final guessField = find.byType(TextField).last;
          await _scrollIntoView(tester, guessField);
          await tester.enterText(guessField, '@aarav_k');
          await pumpAndSettleBounded(tester);

          final sendBtn = _findSendGuessButton();
          await _scrollIntoView(tester, sendBtn);
          await tester.tap(sendBtn);
          await pumpAndSettleBounded(tester);

          final afterCount = _extractGuessCount(tester, r'\d+\s*guesses');
          expect(afterCount, beforeCount + 1);
          expect(find.textContaining('Clout score +10'), findsNothing);
          expectNoLegacyBrandOrAiSlop(tester);
        });
      },
    );

    testWidgets(
      'F7_T1_inspect_button_opens_or_expands_confession_guesses',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.confessions,
          );

          final bottomSheetsBefore =
              find.byType(BottomSheet).evaluate().length;
          final modalBarriersBefore =
              find.byType(ModalBarrier).evaluate().length;

          final inspectBtn = find.textContaining('Inspect').first;
          await _scrollIntoView(tester, inspectBtn);
          await tester.tap(inspectBtn);
          await pumpAndSettleBounded(tester);

          final bottomSheetsAfter = find.byType(BottomSheet).evaluate().length;
          final modalBarriersAfter =
              find.byType(ModalBarrier).evaluate().length;
          expect(
            bottomSheetsAfter > bottomSheetsBefore ||
                modalBarriersAfter > modalBarriersBefore,
            isTrue,
            reason:
                'Tapping Inspect must open a modal sheet displaying confession guesses.',
          );
          expect(
            find.textContaining('Guesses for #'),
            findsOneWidget,
            reason:
                'InspectGuessesSheet must display the sheet-exclusive "Guesses for #" header.',
          );
          expect(
            find.textContaining(
              RegExp(
                r'#Alias\d+|No guesses dropped yet',
                caseSensitive: false,
              ),
            ),
            findsWidgets,
            reason:
                'InspectGuessesSheet must display sheet-exclusive guess entries or empty message.',
          );
          expectNoDeadInteractiveButtons(tester);
          expectNoLegacyBrandOrAiSlop(tester);
        });
      },
    );

    testWidgets(
      'F7_T1_post_button_opens_confession_composer_and_publishes',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.confessions,
          );

          await _scrollIntoView(tester, find.textContaining('Post'));
          await tester.tap(find.textContaining('Post').first);
          await pumpAndSettleBounded(tester);

          expect(
            find.textContaining('Write Anonymous Confession'),
            findsWidgets,
          );

          final bodyField = _findComposerFieldByHint('speak|confession|mind');
          expect(bodyField, findsOneWidget);
          await _scrollIntoView(tester, bodyField);
          await tester.enterText(
            bodyField,
            'Spotted someone coding in the library at midnight.',
          );

          final hostelField = _findComposerFieldByHint('hostel');
          final initialField = _findComposerFieldByHint('first letter|initial');
          final branchField = _findComposerFieldByHint('branch');

          expect(hostelField, findsOneWidget);
          expect(initialField, findsOneWidget);
          expect(branchField, findsOneWidget);

          await _scrollIntoView(tester, hostelField);
          await tester.enterText(hostelField, '1.8K');
          await _scrollIntoView(tester, initialField);
          await tester.enterText(initialField, 'R');
          await _scrollIntoView(tester, branchField);
          await tester.enterText(branchField, 'CSE');
          await pumpAndSettleBounded(tester);

          final publishBtn = find.textContaining('Publish Clue').first;
          await _scrollIntoView(tester, publishBtn);
          await tester.tap(publishBtn);
          await pumpAndSettleBounded(tester);

          expect(
            find.textContaining(
              'Spotted someone coding in the library at midnight.',
            ),
            findsWidgets,
          );
          expectNoLegacyBrandOrAiSlop(tester);
        });
      },
    );

    testWidgets(
      'F7_T1_close_composer_discards_without_publishing',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.confessions,
          );

          await _scrollIntoView(tester, find.textContaining('Post'));
          await tester.tap(find.textContaining('Post').first);
          await pumpAndSettleBounded(tester);

          final targetBody = find.byType(TextField).first;
          await tester.enterText(targetBody, 'Unsaved confession draft xyz');
          await pumpAndSettleBounded(tester);

          final closeBtn = find.byWidgetPredicate(
            (w) => w is Icon && w.icon == Icons.close,
          );
          expect(closeBtn, findsWidgets);
          await _scrollIntoView(tester, closeBtn.first);
          await tester.tap(closeBtn.first);
          await pumpAndSettleBounded(tester);

          expect(
            find.textContaining('Unsaved confession draft xyz'),
            findsNothing,
          );
        });
      },
    );

    testWidgets(
      'F7_T1_dark_theme_renders_confessions_and_composer_cleanly',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.confessions,
            themeMode: ThemeMode.dark,
          );

          expectThemeApplied(tester, Brightness.dark);
          expectNoLegacyBrandOrAiSlop(tester);

          await _scrollIntoView(tester, find.textContaining('Post'));
          await tester.tap(find.textContaining('Post').first);
          await pumpAndSettleBounded(tester);

          expect(
            find.textContaining('Write Anonymous Confession'),
            findsWidgets,
          );
          expectNoLegacyBrandOrAiSlop(tester);
        });
      },
    );

    testWidgets(
      'F7_T2_anti_doxx_blocks_phone_numbers_and_roll_ids',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.confessions,
          );

          await _scrollIntoView(tester, find.textContaining('Post'));
          await tester.tap(find.textContaining('Post').first);
          await pumpAndSettleBounded(tester);

          final bodyField = _findComposerFieldByHint('speak|confession|mind');
          expect(bodyField, findsOneWidget);

          final hostelField = _findComposerFieldByHint('hostel');
          final initialField = _findComposerFieldByHint('first letter|initial');
          final branchField = _findComposerFieldByHint('branch');
          expect(hostelField, findsOneWidget);
          expect(initialField, findsOneWidget);
          expect(branchField, findsOneWidget);

          await _scrollIntoView(tester, hostelField);
          await tester.enterText(hostelField, '1.8K');
          await _scrollIntoView(tester, initialField);
          await tester.enterText(initialField, 'A');
          await _scrollIntoView(tester, branchField);
          await tester.enterText(branchField, 'CSE');

          await _scrollIntoView(tester, bodyField);
          await tester.enterText(bodyField, 'Call me at 9876543210 tonight');
          await pumpAndSettleBounded(tester);

          final publishBtn = find.textContaining('Publish Clue').first;
          await _scrollIntoView(tester, publishBtn);
          await tester.tap(publishBtn);
          await pumpAndSettleBounded(tester);

          final composerStillOpen = find
              .textContaining('Write Anonymous Confession')
              .evaluate()
              .isNotEmpty;
          if (!composerStillOpen) {
            expect(
              find.textContaining('9876543210'),
              findsNothing,
              reason:
                  'Published confession must never expose raw 10-digit phone numbers.',
            );
          } else {
            expect(
              find.descendant(
                of: find.byType(BottomSheet),
                matching: find.textContaining(
                  RegExp('blocked|privacy|doxx|remove|personal', caseSensitive: false),
                ),
              ),
              findsWidgets,
            );
          }

          if (!composerStillOpen) {
            await _scrollIntoView(tester, find.textContaining('Post'));
            await tester.tap(find.textContaining('Post').first);
            await pumpAndSettleBounded(tester);
          }

          final rollBodyTarget = _findComposerFieldByHint('speak|confession|mind');
          expect(rollBodyTarget, findsOneWidget);
          await _scrollIntoView(tester, rollBodyTarget);
          await tester.enterText(
            rollBodyTarget,
            'Saw 22CSB0A12 near the auditorium',
          );
          await pumpAndSettleBounded(tester);

          final publishBtn2 = find.textContaining('Publish Clue').first;
          await _scrollIntoView(tester, publishBtn2);
          await tester.tap(publishBtn2);
          await pumpAndSettleBounded(tester);

          final composerStillOpen2 = find
              .textContaining('Write Anonymous Confession')
              .evaluate()
              .isNotEmpty;
          if (!composerStillOpen2) {
            expect(
              find.textContaining('22CSB0A12'),
              findsNothing,
              reason:
                  'Published confession must never expose raw student roll IDs.',
            );
          } else {
            expect(
              find.descendant(
                of: find.byType(BottomSheet),
                matching: find.textContaining(
                  RegExp('blocked|privacy|doxx|remove|personal', caseSensitive: false),
                ),
              ),
              findsWidgets,
            );
          }
        });
      },
    );

    testWidgets(
      'F7_T2_first_letter_clue_clamped_to_single_character',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.confessions,
          );

          await _scrollIntoView(tester, find.textContaining('Post'));
          await tester.tap(find.textContaining('Post').first);
          await pumpAndSettleBounded(tester);

          final initialField = _findComposerFieldByHint('first letter|initial');
          expect(initialField, findsOneWidget);
          await _scrollIntoView(tester, initialField);
          await tester.enterText(initialField, 'ABCDE');
          await pumpAndSettleBounded(tester);

          final textFieldWidget = tester.widget<TextField>(initialField);
          final actualValue = textFieldWidget.controller?.text ?? '';
          expect(
            actualValue.length,
            lessThanOrEqualTo(1),
            reason:
                'First Letter clue input must be clamped/validated to 1 character.',
          );
          expect(actualValue, isNotEmpty);
        });
      },
    );

    testWidgets(
      'F7_T2_empty_confession_and_empty_guess_submission_prevented',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.confessions,
          );

          final beforeCount = _extractGuessCount(tester, r'\d+\s*guesses');

          final dropGuessBtn = find.textContaining('Drop a guess').first;
          await _scrollIntoView(tester, dropGuessBtn);
          await tester.tap(dropGuessBtn);
          await pumpAndSettleBounded(tester);

          final guessField = find.byType(TextField).last;
          await tester.enterText(guessField, '   ');
          await pumpAndSettleBounded(tester);

          final sendBtn = _findSendGuessButton();
          await _scrollIntoView(tester, sendBtn);
          await tester.tap(sendBtn);
          await pumpAndSettleBounded(tester);

          expect(_extractGuessCount(tester, r'\d+\s*guesses'), beforeCount);

          await _scrollIntoView(tester, find.textContaining('Post'));
          await tester.tap(find.textContaining('Post').first);
          await pumpAndSettleBounded(tester);

          final publishBtn = find.textContaining('Publish Clue').first;
          await _scrollIntoView(tester, publishBtn);
          await tester.tap(publishBtn);
          await pumpAndSettleBounded(tester);

          expect(
            find.textContaining('Write Anonymous Confession'),
            findsWidgets,
            reason: 'Empty confession must not close and publish a blank card.',
          );
        });
      },
    );

    testWidgets(
      'F7_T2_keyboard_insets_do_not_overflow_composer_or_inline_guess',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.confessions,
            viewport: Viewports.smallAndroid,
          );

          final dropGuessBtn = find.textContaining('Drop a guess').first;
          await _scrollIntoView(tester, dropGuessBtn);
          await tester.tap(dropGuessBtn);
          await pumpAndSettleBounded(tester);

          await expectKeyboardInsetHandled(
            tester,
            find.byType(TextField).last,
            submitButtonFinder: _findSendGuessButton(),
          );

          await _scrollIntoView(tester, find.textContaining('Post'));
          await tester.tap(find.textContaining('Post').first);
          await pumpAndSettleBounded(tester);

          final bodyField = _findComposerFieldByHint('speak|confession|mind');
          expect(bodyField, findsOneWidget);
          await expectKeyboardInsetHandled(
            tester,
            bodyField,
            submitButtonFinder: find.textContaining('Publish Clue'),
          );
        });
      },
    );

    testWidgets(
      'F7_T2_small_screen_360x640_and_130_percent_text_scale',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          await verifyWithLargeTextScale(tester, () async {
            await pumpTrashlyApp(
              tester,
              initialLocation: AppRoutes.confessions,
              viewport: Viewports.smallAndroid,
              textScale: 1.3,
            );

            expectSafeAreaRespected(tester);
            expectMinimumTouchTargets(tester);
            await _scrollIntoView(tester, find.textContaining('#203'));
            expectMinimumTouchTargets(tester);
          });
        });
      },
    );

    testWidgets(
      'F7_T2_no_static_clout_toast_or_slop_strings_on_initial_render',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.confessions,
          );

          for (final forbidden in const <String>[
            'Clue registered! Clout score +10',
            'Campus Decryption Pool',
            'Cryptographically sealed',
            'Anti-doxx system',
            'Time Pass',
            '9:41',
          ]) {
            expect(find.textContaining(forbidden), findsNothing);
          }

          expectNoLegacyBrandOrAiSlop(tester);
          expect(
            find.byWidgetPredicate(
              (w) =>
                  w is Icon &&
                  (w.icon == Icons.arrow_back ||
                      w.icon == Icons.arrow_back_ios ||
                      w.icon == Icons.arrow_back_ios_new ||
                      w.icon == Icons.chevron_left),
            ),
            findsNothing,
            reason:
                'Confess shell tab must not display a redundant back arrow.',
          );
        });
      },
    );
  });
}
