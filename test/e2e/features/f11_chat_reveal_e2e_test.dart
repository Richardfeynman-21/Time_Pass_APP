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

Future<void> _dismissRevealSheetIfOpen(WidgetTester tester) async {
  final stayAnon = find.textContaining('Stay Anonymous');
  if (stayAnon.evaluate().isNotEmpty) {
    await tester.ensureVisible(stayAnon.first);
    await tester.tap(stayAnon.first);
    await pumpAndSettleBounded(tester);
  }
}

Future<void> _openRevealSheetIfClosed(WidgetTester tester) async {
  if (find.textContaining('Reveal Real Identity?').evaluate().isNotEmpty) {
    return;
  }
  final triggerByText = find.textContaining(
    RegExp('reveal|identity', caseSensitive: false),
  );
  for (final element in triggerByText.evaluate()) {
    var insideInteractive = false;
    element.visitAncestorElements((ancestor) {
      final w = ancestor.widget;
      if (w is InkResponse ||
          w is GestureDetector ||
          w is ElevatedButton ||
          w is FilledButton ||
          w is TextButton ||
          w is OutlinedButton) {
        insideInteractive = true;
        return false;
      }
      return true;
    });
    if (insideInteractive) {
      final target = find.byWidget(element.widget);
      await _scrollIntoView(tester, target);
      await tester.tap(target);
      await pumpAndSettleBounded(tester);
      return;
    }
  }
  final triggerByKey = find.byWidgetPredicate(
    (w) => w is Icon && (w.icon == Icons.key || w.icon == Icons.lock_open),
  );
  expect(triggerByKey, findsWidgets);
  await _scrollIntoView(tester, triggerByKey.first);
  await tester.tap(triggerByKey.first);
  await pumpAndSettleBounded(tester);
}

Finder _findSendButton() {
  final byIcon = find.byWidgetPredicate(
    (w) =>
        w is Icon &&
        (w.icon == Icons.send ||
            w.icon == Icons.send_rounded ||
            w.icon == Icons.arrow_upward),
  );
  if (byIcon.evaluate().isNotEmpty) {
    return byIcon.last;
  }
  return find.textContaining(RegExp('send', caseSensitive: false)).last;
}

void main() {
  ensureE2eEnvironment();

  group('Feature 11: Anonymous 1-on-1 Chat & Reveal (/chat/:id/reveal)', () {
    testWidgets(
      'F11_T1_chat_screen_renders_header_bubbles_and_composer',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.chatRevealPath('1'),
            themeMode: ThemeMode.light,
          );

          expectThemeApplied(tester, Brightness.light);
          expectNoLegacyBrandOrAiSlop(tester);

          expect(find.textContaining('@coffee_at_2am'), findsWidgets);
          expect(
            find.byWidgetPredicate(
              (w) =>
                  w is Icon &&
                  (w.icon == Icons.verified_user || w.icon == Icons.verified),
            ),
            findsWidgets,
          );
          expect(
            find.textContaining(RegExp(r'\b\d{1,2}:\d{2}\b')),
            findsWidgets,
          );

          await _dismissRevealSheetIfOpen(tester);

          expect(
            find.textContaining(
              RegExp('Dune|IMAX|ECE', caseSensitive: false),
            ),
            findsWidgets,
          );
          expect(find.byType(TextField), findsWidgets);
          expect(_findSendButton(), findsWidgets);
          expect(
            find.textContaining(RegExp('reveal', caseSensitive: false)),
            findsWidgets,
          );
          expectNoDeadInteractiveButtons(tester);
        });
      },
    );

    testWidgets(
      'F11_T1_sending_message_appends_outbound_bubble_and_clears_input',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.chatRevealPath('1'),
          );

          await _dismissRevealSheetIfOpen(tester);

          final composer = find.byType(TextField).last;
          await _scrollIntoView(tester, composer);
          await tester.enterText(
            composer,
            'See you at the library terrace!',
          );
          await pumpAndSettleBounded(tester);

          final sendBtn = _findSendButton();
          await _scrollIntoView(tester, sendBtn);
          await tester.tap(sendBtn);
          await pumpAndSettleBounded(tester);

          expect(
            find.textContaining('See you at the library terrace!'),
            findsOneWidget,
          );
          final updatedField = tester.widget<TextField>(
            find.byType(TextField).last,
          );
          expect(updatedField.controller?.text ?? '', isEmpty);
        });
      },
    );

    testWidgets(
      'F11_T1_stay_anonymous_dismisses_reveal_sheet_without_leaking_identity',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.chatRevealPath('1'),
          );

          await _openRevealSheetIfClosed(tester);

          expect(find.textContaining('Reveal Real Identity?'), findsWidgets);
          expect(find.textContaining('Stay Anonymous'), findsWidgets);

          await tester.tap(find.textContaining('Stay Anonymous').first);
          await pumpAndSettleBounded(tester);

          expect(find.textContaining('Reveal Real Identity?'), findsNothing);
          expect(find.textContaining('@coffee_at_2am'), findsWidgets);
          expect(find.textContaining('Identity Revealed:'), findsNothing);
        });
      },
    );

    testWidgets(
      'F11_T1_request_mutual_reveal_shows_request_dispatched_confirmation',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.chatRevealPath('1'),
          );

          await _openRevealSheetIfClosed(tester);

          final confirmBtn = find.textContaining('Request Mutual Reveal').first;
          await _scrollIntoView(tester, confirmBtn);
          await tester.tap(confirmBtn);
          await pumpAndSettleBounded(tester);

          expect(find.textContaining('Request Dispatched'), findsWidgets);
          final returnBtn = find.textContaining('Return to Conversation').first;
          await _scrollIntoView(tester, returnBtn);
          await tester.tap(returnBtn);
          await pumpAndSettleBounded(tester);

          expect(find.byType(BottomSheet), findsNothing);
          expect(find.textContaining('Return to Conversation'), findsNothing);
          expect(find.textContaining('Request Dispatched'), findsWidgets);
          expect(find.textContaining('Identity Revealed:'), findsNothing);
          expect(find.textContaining('@coffee_at_2am'), findsWidgets);
        });
      },
    );

    testWidgets(
      'F11_T1_options_menu_and_back_navigation_work_cleanly',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          final router = await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.chatRevealPath('1'),
          );

          await _dismissRevealSheetIfOpen(tester);

          final moreBtn = find.byWidgetPredicate(
            (w) =>
                w is Icon &&
                (w.icon == Icons.more_vert || w.icon == Icons.more_horiz),
          );
          expect(moreBtn, findsWidgets);
          await tester.tap(moreBtn.first);
          await pumpAndSettleBounded(tester);

          expect(
            find.textContaining(
              RegExp(
                'reveal|mute|report|block|expire|clear|cancel',
                caseSensitive: false,
              ),
            ),
            findsWidgets,
          );

          final cancelOrClose = find.textContaining(
            RegExp('cancel|close', caseSensitive: false),
          );
          if (cancelOrClose.evaluate().isNotEmpty) {
            await tester.tap(cancelOrClose.first);
            await pumpAndSettleBounded(tester);
          } else {
            await tester.tapAt(const Offset(10, 300));
            await pumpAndSettleBounded(tester);
          }

          final backBtn = find.byWidgetPredicate(
            (w) =>
                w is Icon &&
                (w.icon == Icons.arrow_back ||
                    w.icon == Icons.arrow_back_ios ||
                    w.icon == Icons.arrow_back_ios_new ||
                    w.icon == Icons.chevron_left),
          );
          expect(backBtn, findsWidgets);
          await tester.tap(backBtn.first);
          await pumpAndSettleBounded(tester);

          expect(
            router.routeInformationProvider.value.uri.path,
            AppRoutes.messages,
          );
        });
      },
    );

    testWidgets(
      'F11_T1_dark_theme_renders_chat_and_reveal_sheet_cleanly',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.chatRevealPath('1'),
            themeMode: ThemeMode.dark,
          );

          expectThemeApplied(tester, Brightness.dark);
          expectNoLegacyBrandOrAiSlop(tester);

          await _openRevealSheetIfClosed(tester);
          expect(find.textContaining('Reveal Real Identity?'), findsWidgets);
          expectNoLegacyBrandOrAiSlop(tester);
        });
      },
    );

    testWidgets(
      'F11_T2_empty_message_send_is_blocked',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.chatRevealPath('1'),
          );

          await _dismissRevealSheetIfOpen(tester);

          final initialTextCount = find.byType(Text).evaluate().length;

          final composer = find.byType(TextField).last;
          await _scrollIntoView(tester, composer);
          await tester.enterText(composer, '   ');
          await pumpAndSettleBounded(tester);

          final sendBtn = _findSendButton();
          await _scrollIntoView(tester, sendBtn);
          await tester.tap(sendBtn);
          await pumpAndSettleBounded(tester);

          expect(find.text('   '), findsNothing);
          expect(
            find.byType(Text).evaluate().length,
            lessThanOrEqualTo(initialTextCount + 1),
          );
        });
      },
    );

    testWidgets(
      'F11_T2_double_blind_consent_never_exposes_real_identity_on_single_request',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.chatRevealPath('1'),
          );

          await _openRevealSheetIfClosed(tester);

          expect(
            find.textContaining(
              RegExp('mutual consent|one-way', caseSensitive: false),
            ),
            findsWidgets,
          );

          await tester.tap(find.textContaining('Request Mutual Reveal').first);
          await pumpAndSettleBounded(tester);

          expect(find.textContaining('Request Dispatched'), findsWidgets);
          await tester.tap(find.textContaining('Return to Conversation').first);
          await pumpAndSettleBounded(tester);

          expect(find.textContaining('@coffee_at_2am'), findsWidgets);
          expect(find.textContaining('Identity Revealed:'), findsNothing);
          expect(find.textContaining('Ananya S.'), findsNothing);
        });
      },
    );

    testWidgets(
      'F11_T2_compact_360x640_no_367px_modal_or_bubble_overflow',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.chatRevealPath('1'),
            viewport: Viewports.smallAndroid,
          );

          expectSafeAreaRespected(tester);
          await _openRevealSheetIfClosed(tester);
          expect(find.textContaining('Reveal Real Identity?'), findsWidgets);
          expect(
            tester
                .getRect(find.textContaining('Reveal Real Identity?').first)
                .right,
            lessThanOrEqualTo(360.0),
          );
        });
      },
    );

    testWidgets(
      'F11_T2_keyboard_insets_and_130_percent_text_scale',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          await verifyWithLargeTextScale(tester, () async {
            await pumpTrashlyApp(
              tester,
              initialLocation: AppRoutes.chatRevealPath('1'),
              viewport: Viewports.smallAndroid,
              textScale: 1.3,
            );

            await _dismissRevealSheetIfOpen(tester);
            expectSafeAreaRespected(tester);
            await expectKeyboardInsetHandled(
              tester,
              find.byType(TextField).last,
              submitButtonFinder: _findSendButton(),
            );
          });
        });
      },
    );

    testWidgets(
      'F11_T2_touch_targets_meet_48dp_minimum',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.chatRevealPath('1'),
            viewport: Viewports.smallAndroid,
          );

          await _dismissRevealSheetIfOpen(tester);
          expectMinimumTouchTargets(tester);

          await _openRevealSheetIfClosed(tester);
          expectMinimumTouchTargets(tester);
        });
      },
    );

    testWidgets(
      'F11_T2_rebrand_and_fake_ios_chrome_absent',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          for (final mode in const <ThemeMode>[
            ThemeMode.light,
            ThemeMode.dark,
          ]) {
            await pumpTrashlyApp(
              tester,
              initialLocation: AppRoutes.chatRevealPath('1'),
              themeMode: mode,
            );

            expectNoLegacyBrandOrAiSlop(tester);
            expect(find.textContaining('Time Pass'), findsNothing);
            expect(find.textContaining('9:41'), findsNothing);

            await _openRevealSheetIfClosed(tester);
            expectNoLegacyBrandOrAiSlop(tester);
          }
        });
      },
    );
  });
}
