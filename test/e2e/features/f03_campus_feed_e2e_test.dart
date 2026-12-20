import 'dart:ui' show Tristate;

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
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

String _currentPath(GoRouter router) {
  final config = router.routerDelegate.currentConfiguration;
  if (config.matches.isEmpty) {
    return config.uri.path;
  }
  return router.state.uri.path;
}

Future<bool> _scrollFilterStripUntilFound(
  WidgetTester tester,
  Finder target, {
  int maxSwipes = 6,
}) async {
  if (target.evaluate().isNotEmpty) {
    await tester.ensureVisible(target.first);
    await pumpAndSettleBounded(tester);
    return true;
  }
  final horizontalScrollables = find.byWidgetPredicate(
    (w) => w is Scrollable && w.axisDirection == AxisDirection.right,
  );
  if (horizontalScrollables.evaluate().isEmpty) return false;
  final strip = horizontalScrollables.first;
  for (final delta in const <Offset>[Offset(-180, 0), Offset(180, 0)]) {
    for (var i = 0; i < maxSwipes; i++) {
      if (target.evaluate().isNotEmpty) {
        await tester.ensureVisible(target.first);
        await pumpAndSettleBounded(tester);
        return true;
      }
      await tester.drag(strip, delta);
      await pumpAndSettleBounded(tester);
    }
  }
  return target.evaluate().isNotEmpty;
}

Future<void> _tapVisible(WidgetTester tester, Finder finder) async {
  expect(finder, findsWidgets);
  await tester.ensureVisible(finder.first);
  await pumpAndSettleBounded(tester);
  await tester.tap(finder.first);
  await pumpAndSettleBounded(tester);
}

Finder _findUpvoteButton() {
  return find.byWidgetPredicate((widget) {
    if (widget is Icon) {
      return widget.icon == Icons.favorite_border ||
          widget.icon == Icons.favorite ||
          widget.icon == Icons.arrow_upward ||
          widget.icon == Icons.arrow_upward_rounded ||
          widget.icon == Icons.keyboard_arrow_up ||
          widget.icon == Icons.north ||
          widget.icon == Icons.thumb_up_outlined ||
          widget.icon == Icons.thumb_up;
    }
    if (widget is IconButton &&
        (widget.tooltip?.toLowerCase().contains('upvote') ?? false)) {
      return true;
    }
    return false;
  });
}

Future<void> _tapFloatingNavTab(WidgetTester tester, String label) async {
  final tab = find.descendant(
    of: find.byType(StitchFloatingNavBar),
    matching: find.bySemanticsLabel(label),
  );
  expect(tab, findsOneWidget);
  await tester.tap(tab);
  await pumpAndSettleBounded(tester);
}

Finder _findPlayButton() {
  return find.byWidgetPredicate((widget) {
    if (widget is Icon) {
      return widget.icon == Icons.play_arrow ||
          widget.icon == Icons.play_arrow_rounded ||
          widget.icon == Icons.play_circle ||
          widget.icon == Icons.play_circle_filled ||
          widget.icon == Icons.play_circle_outline;
    }
    return false;
  });
}

Finder _findPauseButton() {
  return find.byWidgetPredicate((widget) {
    if (widget is Icon) {
      return widget.icon == Icons.pause ||
          widget.icon == Icons.pause_rounded ||
          widget.icon == Icons.pause_circle ||
          widget.icon == Icons.pause_circle_filled ||
          widget.icon == Icons.pause_circle_outline;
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

  expect(
    foundScore,
    isNotNull,
    reason: 'Expected integer vote score adjacent to vote button.',
  );
  return foundScore!;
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

  group('Feature 3: Campus Feed Stream (/feed)', () {
    testWidgets(
      'F3_T1_renders_campus_feed_light_mode_with_4_tab_shell',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.feed,
            themeMode: ThemeMode.light,
          );

          expectThemeApplied(tester, Brightness.light);
          expect(find.textContaining('Live'), findsWidgets);
          expect(find.text('All'), findsOneWidget);
          expect(find.textContaining('Confessions'), findsWidgets);
          expect(
            await _scrollFilterStripUntilFound(
              tester,
              find.textContaining('Whisper'),
            ),
            isTrue,
          );
          expect(find.textContaining('Trending'), findsWidgets);
          expect(find.byType(FloatingActionButton), findsOneWidget);

          final navBar = find.byType(StitchFloatingNavBar);
          expect(navBar, findsOneWidget);
          for (final tab in <String>[
            'Feed',
            'Confess',
            'Campus',
            'Connect',
          ]) {
            expect(
              find.descendant(of: navBar, matching: find.bySemanticsLabel(tab)),
              findsOneWidget,
            );
          }
          expect(
            find.descendant(
              of: navBar,
              matching: find.bySemanticsLabel('Audio'),
            ),
            findsNothing,
          );

          expectNoLegacyBrandOrAiSlop(tester);
        });
      },
    );

    testWidgets(
      'F3_T1_renders_campus_feed_dark_mode',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.feed,
            themeMode: ThemeMode.dark,
          );

          expectThemeApplied(tester, Brightness.dark);
          expect(find.text('All'), findsOneWidget);
          expect(find.byType(FloatingActionButton), findsOneWidget);
          expectNoLegacyBrandOrAiSlop(tester);
        });
      },
    );

    testWidgets(
      'F3_T1_no_overflow_across_small_standard_tablet_viewports',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          for (final themeMode in <ThemeMode>[
            ThemeMode.light,
            ThemeMode.dark,
          ]) {
            await runAcrossViewports(tester, (viewport) async {
              await pumpTrashlyApp(
                tester,
                initialLocation: AppRoutes.feed,
                themeMode: themeMode,
                viewport: viewport,
              );

              final navFinder = viewport.width < 600.0
                  ? find.byType(StitchFloatingNavBar)
                  : find.byType(NavigationRail);
              expect(navFinder, findsOneWidget);
              expect(find.text('All'), findsOneWidget);
              expectNoLegacyBrandOrAiSlop(tester);
            });
          }
        });
      },
    );

    testWidgets(
      'F3_T1_no_overflow_at_1_3x_text_scale_on_small_viewport',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          await verifyWithLargeTextScale(tester, () async {
            await pumpTrashlyApp(
              tester,
              initialLocation: AppRoutes.feed,
              viewport: Viewports.smallAndroid,
              textScale: 1.3,
            );

            expect(find.textContaining('Live'), findsWidgets);
            expect(find.text('All'), findsOneWidget);
            expect(find.byType(StitchFloatingNavBar), findsOneWidget);
            expectNoLegacyBrandOrAiSlop(tester);
          });
        });
      },
    );

    testWidgets(
      'F3_T1_safe_area_and_minimum_48dp_touch_targets',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.feed,
            viewport: Viewports.smallAndroid,
          );

          expect(find.byIcon(Icons.search), findsWidgets);
          expect(find.byType(FloatingActionButton), findsOneWidget);
          expectSafeAreaRespected(tester);
          expectMinimumTouchTargets(tester);
          expectNoDeadInteractiveButtons(tester);
        });
      },
    );

    testWidgets(
      'F3_T1_rebrand_and_ai_slop_and_zone_consistency',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.feed,
          );

          expectNoLegacyBrandOrAiSlop(tester);
          expect(find.textContaining('Time Pass'), findsNothing);
          expect(find.textContaining('IIT-M Zone'), findsNothing);
          expect(find.textContaining('9:41'), findsNothing);
          expect(find.text('TP'), findsNothing);
          expect(
            find.byIcon(Icons.person).evaluate().length,
            lessThanOrEqualTo(1),
            reason: 'Duplicate header profile buttons must be removed.',
          );
        });
      },
    );

    testWidgets(
      'F3_T2_filter_pills_filter_feed_stream_and_update_selection',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.feed,
          );

          expect(
            await _scrollFilterStripUntilFound(tester, find.text('Confessions')),
            isTrue,
          );
          await _tapVisible(tester, find.text('Confessions'));
          expect(
            find.textContaining(
              RegExp(r'Guess Who|Confess', caseSensitive: false),
            ),
            findsWidgets,
          );

          expect(
            await _scrollFilterStripUntilFound(tester, find.text('Whisper')),
            isTrue,
          );
          await _tapVisible(tester, find.text('Whisper'));
          expect(
            find.textContaining(RegExp(r'Whisper', caseSensitive: false)),
            findsWidgets,
          );

          expect(
            await _scrollFilterStripUntilFound(tester, find.text('All')),
            isTrue,
          );
          await _tapVisible(tester, find.text('All'));
          expect(find.textContaining('@velvet_chai'), findsWidgets);
          expectNoLegacyBrandOrAiSlop(tester);
        });
      },
    );

    testWidgets(
      'F3_T2_like_toggle_updates_tabular_score',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.feed,
          );

          final upvoteFinder = _findUpvoteButton();
          expect(upvoteFinder, findsWidgets);
          await tester.ensureVisible(upvoteFinder.first);
          await pumpAndSettleBounded(tester);

          final before = _readAdjacentScore(tester, upvoteFinder.first);

          await tester.tap(upvoteFinder.first);
          await pumpAndSettleBounded(tester);
          expect(_readAdjacentScore(tester, upvoteFinder.first), before + 1);

          await tester.tap(upvoteFinder.first);
          await pumpAndSettleBounded(tester);
          expect(_readAdjacentScore(tester, upvoteFinder.first), before);
        });
      },
    );

    testWidgets(
      'F3_T2_search_icon_and_trending_banner_navigate_to_feed_search',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          final router1 = await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.feed,
          );

          await _tapVisible(tester, find.byIcon(Icons.search));
          expect(_currentPath(router1), AppRoutes.feedSearch);

          final router2 = await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.feed,
          );

          await _tapVisible(tester, find.textContaining('Trending'));
          expect(_currentPath(router2), AppRoutes.feedSearch);
        });
      },
    );

    testWidgets(
      'F3_T2_tapping_post_card_navigates_to_thread_detail',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          final router = await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.feed,
          );

          await _tapVisible(tester, find.textContaining('@velvet_chai'));
          expect(_currentPath(router), startsWith('/thread/'));
        });
      },
    );

    testWidgets(
      'F3_T2_submit_guess_cta_navigates_to_confessions_tab',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          final router = await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.feed,
          );

          final guessCta = find.textContaining('Submit Guess');
          final found = await _scrollUntilFound(tester, guessCta);
          expect(found, isTrue);

          await Scrollable.ensureVisible(
            tester.element(guessCta.first),
            alignment: 0.5,
          );
          await pumpAndSettleBounded(tester);
          await tester.tap(guessCta.first);
          await pumpAndSettleBounded(tester);
          expect(_currentPath(router), AppRoutes.confessions);
        });
      },
    );

    testWidgets(
      'F3_T2_inline_whisper_card_toggles_play_pause_state',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.feed,
          );

          expect(
            await _scrollFilterStripUntilFound(tester, find.text('Whisper')),
            isTrue,
          );
          await _tapVisible(tester, find.text('Whisper'));
          final playBtn = _findPlayButton();
          final found = await _scrollUntilFound(tester, playBtn);
          expect(found, isTrue);

          await tester.tap(playBtn.first);
          await pumpAndSettleBounded(tester);
          expect(_findPauseButton(), findsWidgets);

          await tester.tap(_findPauseButton().first);
          await pumpAndSettleBounded(tester);
          expect(_findPlayButton(), findsWidgets);
        });
      },
    );

    testWidgets(
      'F3_T2_compose_fab_opens_composer_and_submits_post',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.feed,
            viewport: Viewports.smallAndroid,
          );

          await _tapVisible(tester, find.byType(FloatingActionButton));

          expect(find.text('New Post'), findsOneWidget);

          final postBodyField = find.byType(TextField);
          expect(postBodyField, findsWidgets);

          final submitFinder = find.text('Post');
          expect(submitFinder, findsWidgets);

          await expectKeyboardInsetHandled(
            tester,
            postBodyField.first,
            submitButtonFinder: submitFinder.first,
          );

          await tester.enterText(postBodyField.first, '   ');
          await pumpAndSettleBounded(tester);
          await tester.tap(submitFinder.first);
          await pumpAndSettleBounded(tester);
          expect(
            find.text('New Post'),
            findsOneWidget,
            reason: 'Whitespace-only compose must keep the composer open.',
          );

          const postBody = 'Midnight maggi at 1.8K canteen!';
          await tester.enterText(postBodyField.first, postBody);
          await pumpAndSettleBounded(tester);
          await tester.tap(submitFinder.first);
          await pumpAndSettleBounded(tester);

          expect(
            find.text('New Post'),
            findsNothing,
            reason: 'Composer must close after publishing a valid post.',
          );
          expect(find.textContaining(postBody), findsWidgets);
          expectNoLegacyBrandOrAiSlop(tester);
        });
      },
    );

    testWidgets(
      'F3_T2_bottom_nav_switches_all_4_tabs_without_errors',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          final semantics = tester.ensureSemantics();
          try {
            final router = await pumpTrashlyApp(
              tester,
              initialLocation: AppRoutes.feed,
            );

            await tester.tap(find.text('Confessions'));
            await pumpAndSettleBounded(tester);

            await _tapFloatingNavTab(tester, 'Confess');
            expect(_currentPath(router), AppRoutes.confessions);

            await _tapFloatingNavTab(tester, 'Campus');
            expect(_currentPath(router), AppRoutes.campus);

            await _tapFloatingNavTab(tester, 'Connect');
            expect(_currentPath(router), AppRoutes.messages);

            await _tapFloatingNavTab(tester, 'Feed');
            expect(_currentPath(router), AppRoutes.feed);

            final confessionsPill = find.bySemanticsLabel(
              RegExp(r'(^|\n)Confessions filter(\n|$)'),
            );
            expect(
              await _scrollFilterStripUntilFound(tester, confessionsPill),
              isTrue,
            );
            expect(confessionsPill, findsOneWidget);
            final confessionsSelected = tester
                    .getSemantics(confessionsPill)
                    .getSemanticsData()
                    .flagsCollection
                    .isSelected ==
                Tristate.isTrue;
            final allPill = find.bySemanticsLabel(
              RegExp(r'(^|\n)All filter(\n|$)'),
            );
            expect(
              await _scrollFilterStripUntilFound(tester, allPill),
              isTrue,
            );
            expect(allPill, findsOneWidget);
            final allSelected = tester
                    .getSemantics(allPill)
                    .getSemanticsData()
                    .flagsCollection
                    .isSelected ==
                Tristate.isTrue;
            expect(
              confessionsSelected,
              isTrue,
              reason:
                  'Confessions filter pill must remain selected after cycling all 4 tabs.',
            );
            expect(
              allSelected,
              isFalse,
              reason:
                  'All filter pill must not reset to selected after cycling all 4 tabs.',
            );
            expect(
              find.textContaining(
                RegExp(r'Guess Who|@anonymous', caseSensitive: false),
              ),
              findsWidgets,
              reason:
                  'Confessions feed items must remain visible on return to Feed.',
            );
            expect(
              find.textContaining('@velvet_chai'),
              findsNothing,
              reason:
                  'Non-confession items must stay filtered out when Confessions filter persists.',
            );
            expectNoLegacyBrandOrAiSlop(tester);
          } finally {
            semantics.dispose();
          }
        });
      },
    );

    testWidgets(
      'F3_T2_post_options_sheet_and_toast_render_above_floating_nav',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.feed,
            viewport: Viewports.standardAndroid,
          );

          final moreBtn = find.byIcon(Icons.more_horiz).first;
          await _tapVisible(tester, moreBtn);

          expect(find.text('Post Options'), findsOneWidget);
          expect(find.text('Cancel'), findsOneWidget);

          // Tapping the lowest button in the Post Options sheet must hit Cancel directly
          // (not be occluded by StitchFloatingNavBar underneath).
          await tester.tap(find.text('Cancel'));
          await pumpAndSettleBounded(tester);
          expect(find.text('Post Options'), findsNothing);

          // Reopen Post Options and trigger Copy Post Link -> toast must clear above nav bar.
          await _tapVisible(tester, moreBtn);
          await tester.tap(find.text('Copy Post Link'));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 200));

          final navRect = tester.getRect(find.byType(StitchFloatingNavBar));
          final toastText = find.text('Post link copied to clipboard');
          expect(toastText, findsOneWidget);
          final toastRect = tester.getRect(toastText);
          expect(
            toastRect.bottom,
            lessThan(navRect.top),
            reason: 'Floating toast must clear above the floating bottom nav bar.',
          );
        });
      },
    );
  });
}
