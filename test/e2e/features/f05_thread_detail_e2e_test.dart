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

String _currentPath(GoRouter router) {
  final config = router.routerDelegate.currentConfiguration;
  if (config.matches.isEmpty) {
    return config.uri.path;
  }
  return router.state.uri.path;
}

Future<void> _tapVisible(WidgetTester tester, Finder finder) async {
  expect(finder, findsWidgets);
  await tester.ensureVisible(finder.first);
  await pumpAndSettleBounded(tester);
  await tester.tap(finder.first);
  await pumpAndSettleBounded(tester);
}

Finder _findBackIcons() {
  return find.byWidgetPredicate((widget) {
    if (widget is Icon) {
      return widget.icon == Icons.arrow_back ||
          widget.icon == Icons.arrow_back_ios ||
          widget.icon == Icons.arrow_back_ios_new ||
          widget.icon == Icons.arrow_back_rounded;
    }
    return false;
  });
}

Finder _findUpvoteIcons() {
  return find.byWidgetPredicate((widget) {
    if (widget is Icon) {
      return widget.icon == Icons.arrow_upward ||
          widget.icon == Icons.arrow_upward_rounded ||
          widget.icon == Icons.keyboard_arrow_up ||
          widget.icon == Icons.north ||
          widget.icon == Icons.thumb_up_outlined ||
          widget.icon == Icons.thumb_up;
    }
    return false;
  });
}

Finder _findDownvoteIcons() {
  return find.byWidgetPredicate((widget) {
    if (widget is Icon) {
      return widget.icon == Icons.arrow_downward ||
          widget.icon == Icons.arrow_downward_rounded ||
          widget.icon == Icons.keyboard_arrow_down ||
          widget.icon == Icons.south ||
          widget.icon == Icons.thumb_down_outlined ||
          widget.icon == Icons.thumb_down;
    }
    return false;
  });
}

Finder _findBookmarkIcons() {
  return find.byWidgetPredicate((widget) {
    if (widget is Icon) {
      return widget.icon == Icons.bookmark ||
          widget.icon == Icons.bookmark_border ||
          widget.icon == Icons.bookmark_outline ||
          widget.icon == Icons.bookmark_added;
    }
    return false;
  });
}

Finder _findShareIcons() {
  return find.byWidgetPredicate((widget) {
    if (widget is Icon) {
      return widget.icon == Icons.share ||
          widget.icon == Icons.share_outlined ||
          widget.icon == Icons.ios_share;
    }
    return false;
  });
}

Finder _findSendButton() {
  return find.byWidgetPredicate((widget) {
    if (widget is Icon) {
      return widget.icon == Icons.send ||
          widget.icon == Icons.send_rounded ||
          widget.icon == Icons.arrow_upward;
    }
    if (widget is Semantics &&
        (widget.properties.label?.toLowerCase() == 'send')) {
      return true;
    }
    return false;
  });
}

int _readAdjacentScore(WidgetTester tester, Finder voteButton) {
  final buttonElement = voteButton.evaluate().first;
  final intPattern = RegExp(r'^-?\d+$');
  int? foundScore;

  buttonElement.visitAncestorElements((ancestor) {
    if (ancestor.widget is Row || ancestor.widget is Column) {
      final texts = find
          .descendant(
            of: find.byWidget(ancestor.widget),
            matching: find.byType(Text),
          )
          .evaluate();
      for (final textEl in texts) {
        final w = textEl.widget as Text;
        final raw = (w.data ?? w.textSpan?.toPlainText() ?? '').trim();
        if (intPattern.hasMatch(raw)) {
          foundScore = int.parse(raw);
          return false;
        }
      }
    }
    return true;
  });

  expect(foundScore, isNotNull);
  return foundScore!;
}

int _readResponseCount(WidgetTester tester) {
  final singleTextPattern = RegExp(
    r'(?:Campus\s+)?Responses?\s*\(?(\d+)\)?|(\d+)\s*Responses?',
    caseSensitive: false,
  );
  for (final element in find.byType(Text).evaluate()) {
    final w = element.widget as Text;
    final text = w.data ?? w.textSpan?.toPlainText() ?? '';
    final match = singleTextPattern.firstMatch(text);
    if (match != null) {
      final rawNum = match.group(1) ?? match.group(2);
      if (rawNum != null) {
        return int.parse(rawNum);
      }
    }
  }

  final intOnlyPattern = RegExp(r'^\d+$');
  final responseLabels = find.textContaining(
    RegExp(r'responses?', caseSensitive: false),
  );
  for (final labelElement in responseLabels.evaluate()) {
    int? adjacentCount;
    labelElement.visitAncestorElements((ancestor) {
      if (ancestor.widget is Row || ancestor.widget is Wrap) {
        final texts = find
            .descendant(
              of: find.byWidget(ancestor.widget),
              matching: find.byType(Text),
            )
            .evaluate();
        for (final textEl in texts) {
          final w = textEl.widget as Text;
          final raw = (w.data ?? w.textSpan?.toPlainText() ?? '').trim();
          if (intOnlyPattern.hasMatch(raw)) {
            adjacentCount = int.parse(raw);
            return false;
          }
        }
      }
      return true;
    });
    if (adjacentCount != null) {
      return adjacentCount!;
    }
  }

  fail('Could not locate Responses count header.');
}

Future<bool> _scrollUntilFound(
  WidgetTester tester,
  Finder target, {
  int maxSwipes = 8,
}) async {
  for (var i = 0; i < maxSwipes; i++) {
    if (target.evaluate().isNotEmpty) {
      await tester.ensureVisible(target.first);
      await pumpAndSettleBounded(tester);
      return true;
    }
    final scrollables = find.byType(Scrollable);
    if (scrollables.evaluate().isEmpty) break;
    await tester.drag(scrollables.first, const Offset(0, -280));
    await pumpAndSettleBounded(tester);
  }
  return target.evaluate().isNotEmpty;
}

void main() {
  ensureE2eEnvironment();

  group('Feature 5: Thread Detail & Nested Comments (/thread/:id)', () {
    testWidgets(
      'F5_T1_renders_thread_detail_light_mode',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.threadDetailPath('1'),
            themeMode: ThemeMode.light,
          );

          expectThemeApplied(tester, Brightness.light);
          expect(find.textContaining('@velvet_chai'), findsWidgets);
          expect(
            find.textContaining(RegExp(r'dosa', caseSensitive: false)),
            findsWidgets,
          );
          expect(_findBookmarkIcons(), findsWidgets);
          expect(_findShareIcons(), findsWidgets);
          expect(find.textContaining('Responses'), findsWidgets);
          expect(find.textContaining('Sort:'), findsWidgets);

          expect(
            await _scrollUntilFound(
              tester,
              find.textContaining('@silent_circuit'),
            ),
            isTrue,
          );
          expect(
            await _scrollUntilFound(
              tester,
              find.textContaining('@campus_runner'),
            ),
            isTrue,
          );
          expect(find.textContaining('OP'), findsWidgets);
          expect(find.byType(TextField), findsWidgets);

          expectNoLegacyBrandOrAiSlop(tester);
        });
      },
    );

    testWidgets(
      'F5_T1_renders_thread_detail_dark_mode',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.threadDetailPath('1'),
            themeMode: ThemeMode.dark,
          );

          expectThemeApplied(tester, Brightness.dark);
          expect(find.textContaining('@velvet_chai'), findsWidgets);
          expect(find.byType(TextField), findsWidgets);
          expectNoLegacyBrandOrAiSlop(tester);
        });
      },
    );

    testWidgets(
      'F5_T1_no_overflow_on_360x640_sticky_reply_bar_and_viewports',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          for (final themeMode in <ThemeMode>[
            ThemeMode.light,
            ThemeMode.dark,
          ]) {
            await runAcrossViewports(tester, (viewport) async {
              await pumpTrashlyApp(
                tester,
                initialLocation: AppRoutes.threadDetailPath('1'),
                themeMode: themeMode,
                viewport: viewport,
              );

              final replyField = find.byType(TextField).last;
              final fieldRect = tester.getRect(replyField);
              expect(
                fieldRect.right,
                lessThanOrEqualTo(viewport.width + 0.5),
                reason:
                    'Sticky reply bar must not overflow ${viewport.width}dp.',
              );
              expectNoLegacyBrandOrAiSlop(tester);
            });
          }
        });
      },
    );

    testWidgets(
      'F5_T1_no_overflow_at_1_3x_text_scale_on_small_viewport',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          await verifyWithLargeTextScale(tester, () async {
            await pumpTrashlyApp(
              tester,
              initialLocation: AppRoutes.threadDetailPath('1'),
              viewport: Viewports.smallAndroid,
              textScale: 1.3,
            );

            expect(find.textContaining('@velvet_chai'), findsWidgets);
            expect(find.byType(TextField), findsWidgets);
            expect(
              await _scrollUntilFound(
                tester,
                find.textContaining('@silent_circuit'),
              ),
              isTrue,
            );
            expectNoLegacyBrandOrAiSlop(tester);
          });
        });
      },
    );

    testWidgets(
      'F5_T1_safe_area_and_minimum_48dp_touch_targets',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.threadDetailPath('1'),
            viewport: Viewports.smallAndroid,
          );

          expect(_findBackIcons(), findsWidgets);
          expect(find.byIcon(Icons.more_horiz), findsWidgets);
          expect(_findBookmarkIcons(), findsWidgets);
          expect(_findShareIcons(), findsWidgets);
          expect(_findSendButton(), findsWidgets);

          expectSafeAreaRespected(tester);
          expectMinimumTouchTargets(tester);
          expectNoDeadInteractiveButtons(
            tester,
            allowedDisabledLabels: const <String>{'Send'},
          );
        });
      },
    );

    testWidgets(
      'F5_T1_rebrand_and_ai_slop_absent_on_thread_detail',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          for (final themeMode in <ThemeMode>[
            ThemeMode.light,
            ThemeMode.dark,
          ]) {
            await pumpTrashlyApp(
              tester,
              initialLocation: AppRoutes.threadDetailPath('1'),
              themeMode: themeMode,
            );

            expectNoLegacyBrandOrAiSlop(tester);
            expect(find.textContaining('Time Pass'), findsNothing);
            expect(find.textContaining('9:41'), findsNothing);
            expect(
              find.textContaining('High Chutney Volume Forecast'),
              findsNothing,
            );
            expect(
              find.textContaining('Cryptographic thread integrity verified'),
              findsNothing,
            );
          }
        });
      },
    );

    testWidgets(
      'F5_T2_post_upvote_downvote_and_bookmark_toggle',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.threadDetailPath('1'),
          );

          final upvote = _findUpvoteIcons().first;
          await tester.ensureVisible(upvote);
          await pumpAndSettleBounded(tester);

          final before = _readAdjacentScore(tester, upvote);
          await tester.tap(upvote);
          await pumpAndSettleBounded(tester);
          expect(_readAdjacentScore(tester, upvote), before + 1);

          await tester.tap(upvote);
          await pumpAndSettleBounded(tester);
          expect(_readAdjacentScore(tester, upvote), before);

          final downvote = _findDownvoteIcons().first;
          await tester.ensureVisible(downvote);
          await tester.tap(downvote);
          await pumpAndSettleBounded(tester);
          expect(_readAdjacentScore(tester, upvote), before - 1);

          final bookmarkFinder = _findBookmarkIcons();
          final iconBefore =
              tester.widget<Icon>(bookmarkFinder.first).icon;
          await _tapVisible(tester, bookmarkFinder);
          final iconAfter =
              tester.widget<Icon>(_findBookmarkIcons().first).icon;
          expect(
            iconAfter != iconBefore ||
                find.byType(SnackBar).evaluate().isNotEmpty,
            isTrue,
          );
        });
      },
    );

    testWidgets(
      'F5_T2_thread_options_sheet_opens_and_handles_actions',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.threadDetailPath('1'),
            viewport: Viewports.smallAndroid,
          );

          await _tapVisible(tester, find.byIcon(Icons.more_horiz));

          expect(find.textContaining('Thread Options'), findsWidgets);
          expect(find.textContaining('Save'), findsWidgets);
          expect(find.textContaining('Mute'), findsWidgets);
          expect(find.textContaining('Report'), findsWidgets);
          expect(find.textContaining('Cancel'), findsWidgets);
          expectMinimumTouchTargets(tester);
          expectNoLegacyBrandOrAiSlop(tester);

          await _tapVisible(tester, find.textContaining('Cancel'));
          expect(find.textContaining('Thread Options'), findsNothing);
        });
      },
    );

    testWidgets(
      'F5_T2_share_button_shows_clipboard_or_share_feedback',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.threadDetailPath('1'),
          );

          await _tapVisible(tester, _findShareIcons());

          final hasFeedback = find.byType(SnackBar).evaluate().isNotEmpty ||
              find
                  .textContaining(
                    RegExp(r'copied|share|link', caseSensitive: false),
                  )
                  .evaluate()
                  .isNotEmpty;
          expect(hasFeedback, isTrue);
        });
      },
    );

    testWidgets(
      'F5_T2_comment_sort_selector_reorders_comments',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.threadDetailPath('1'),
          );

          final sortFinder = find.textContaining('Sort:');
          expect(await _scrollUntilFound(tester, sortFinder), isTrue);

          expect(
            await _scrollUntilFound(
              tester,
              find.textContaining('@campus_runner'),
            ),
            isTrue,
          );
          expect(
            find.textContaining('@silent_circuit'),
            findsWidgets,
            reason: 'Expected @silent_circuit comment to be visible pre-sort.',
          );
          final silentBeforeDy =
              tester.getTopLeft(find.textContaining('@silent_circuit').first).dy;
          final runnerBeforeDy =
              tester.getTopLeft(find.textContaining('@campus_runner').first).dy;
          expect(
            silentBeforeDy,
            lessThan(runnerBeforeDy),
            reason:
                'Under default Best sort, @silent_circuit must appear above @campus_runner.',
          );

          if (sortFinder.evaluate().isEmpty) {
            final scrollables = find.byType(Scrollable);
            for (var i = 0; i < 6 && sortFinder.evaluate().isEmpty; i++) {
              await tester.drag(scrollables.first, const Offset(0, 280));
              await pumpAndSettleBounded(tester);
            }
          }
          await _tapVisible(tester, sortFinder);

          final altOption = find.textContaining(
            RegExp(r'Newest|Latest', caseSensitive: false),
          );
          expect(
            altOption,
            findsWidgets,
            reason: 'Sort menu must offer a Newest/Latest option.',
          );
          await tester.tap(altOption.last);
          await pumpAndSettleBounded(tester);

          expect(
            find.textContaining(
              RegExp(r'Sort:\s*(Newest|Latest)', caseSensitive: false),
            ),
            findsOneWidget,
            reason: 'Sort selector label must update after selecting Newest.',
          );

          expect(
            await _scrollUntilFound(
              tester,
              find.textContaining('@silent_circuit'),
            ),
            isTrue,
          );
          expect(find.textContaining('@campus_runner'), findsWidgets);

          final runnerAfterDy =
              tester.getTopLeft(find.textContaining('@campus_runner').first).dy;
          final silentAfterDy =
              tester.getTopLeft(find.textContaining('@silent_circuit').first).dy;
          expect(
            runnerAfterDy,
            lessThan(silentAfterDy),
            reason:
                'Switching sort to Newest must reorder @campus_runner above @silent_circuit.',
          );
          expectNoLegacyBrandOrAiSlop(tester);
        });
      },
    );

    testWidgets(
      'F5_T2_comment_upvote_and_reply_prefills_sticky_input',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.threadDetailPath('1'),
          );

          final silentFinder = find.textContaining('@silent_circuit');
          expect(await _scrollUntilFound(tester, silentFinder), isTrue);

          final upvoteIcons = _findUpvoteIcons();
          expect(upvoteIcons.evaluate().length, greaterThanOrEqualTo(2));
          final commentUpvote = upvoteIcons.at(1);
          await tester.ensureVisible(commentUpvote);
          await pumpAndSettleBounded(tester);

          final before = _readAdjacentScore(tester, commentUpvote);
          await tester.tap(commentUpvote);
          await pumpAndSettleBounded(tester);
          expect(_readAdjacentScore(tester, commentUpvote), before + 1);

          final replyBtn = find.text('Reply');
          expect(replyBtn, findsWidgets);
          await _tapVisible(tester, replyBtn);

          final stickyField = tester.widget<TextField>(
            find.byType(TextField).last,
          );
          final prefilled = stickyField.controller?.text ?? '';
          expect(
            prefilled.contains('@silent_circuit') ||
                find.textContaining('Replying to @silent_circuit')
                    .evaluate()
                    .isNotEmpty,
            isTrue,
            reason:
                'Tapping Reply must target @silent_circuit in sticky reply bar.',
          );
        });
      },
    );

    testWidgets(
      'F5_T2_submitting_reply_appends_comment_and_clears_input',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.threadDetailPath('1'),
          );

          final beforeCount = _readResponseCount(tester);

          const replyBody = 'Totally agree, coconut chutney is peak!';
          final replyField = find.byType(TextField).last;
          await tester.enterText(replyField, replyBody);
          await pumpAndSettleBounded(tester);

          await _tapVisible(tester, _findSendButton().last);

          expect(_readResponseCount(tester), beforeCount + 1);
          expect(
            await _scrollUntilFound(tester, find.textContaining(replyBody)),
            isTrue,
          );

          final fieldAfter = tester.widget<TextField>(replyField);
          expect(fieldAfter.controller?.text ?? '', isEmpty);
        });
      },
    );

    testWidgets(
      'F5_T2_empty_or_whitespace_reply_is_blocked',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.threadDetailPath('1'),
          );

          final beforeCount = _readResponseCount(tester);
          final replyField = find.byType(TextField).last;

          await tester.enterText(replyField, '');
          await pumpAndSettleBounded(tester);
          await _tapVisible(tester, _findSendButton().last);
          expect(_readResponseCount(tester), beforeCount);

          await tester.enterText(replyField, '   ');
          await pumpAndSettleBounded(tester);
          await _tapVisible(tester, _findSendButton().last);
          expect(_readResponseCount(tester), beforeCount);
        });
      },
    );

    testWidgets(
      'F5_T2_keyboard_inset_300dp_lifts_sticky_reply_bar_without_overflow',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.threadDetailPath('1'),
            viewport: Viewports.smallAndroid,
          );

          await expectKeyboardInsetHandled(
            tester,
            find.byType(TextField).last,
            submitButtonFinder: _findSendButton().last,
          );
        });
      },
    );

    testWidgets(
      'F5_T2_back_navigation_returns_to_feed_cleanly',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          final router = await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.feed,
          );

          await _tapVisible(tester, find.textContaining('@velvet_chai'));
          expect(_currentPath(router), startsWith('/thread/'));

          await _tapVisible(tester, _findBackIcons());
          expect(_currentPath(router), AppRoutes.feed);
        });
      },
    );
  });
}
