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

Finder _findBackIcons() {
  return find.byWidgetPredicate((widget) {
    if (widget is Icon) {
      return widget.icon == Icons.arrow_back ||
          widget.icon == Icons.arrow_back_ios ||
          widget.icon == Icons.arrow_back_ios_new ||
          widget.icon == Icons.arrow_back_rounded ||
          widget.icon == Icons.chevron_left;
    }
    return false;
  });
}

Finder _findClearSearchButton() {
  return find.byWidgetPredicate((widget) {
    if (widget is Icon &&
        (widget.icon == Icons.close || widget.icon == Icons.clear)) {
      return true;
    }
    if (widget is IconButton &&
        (widget.tooltip?.toLowerCase().contains('clear') ?? false)) {
      return true;
    }
    return false;
  });
}

Finder _findChipDeleteIconsOutsideTextField() {
  return find.byWidgetPredicate((widget) {
    if (widget is! Icon) return false;
    if (widget.icon != Icons.close &&
        widget.icon != Icons.cancel &&
        widget.icon != Icons.clear) {
      return false;
    }
    return true;
  }).hitTestable();
}

Future<void> _tapVisible(WidgetTester tester, Finder finder) async {
  expect(finder, findsWidgets);
  await tester.ensureVisible(finder.first);
  await pumpAndSettleBounded(tester);
  await tester.tap(finder.first);
  await pumpAndSettleBounded(tester);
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

  group('Feature 4: Feed Search & Trending (/feed/search)', () {
    testWidgets(
      'F4_T1_renders_feed_search_light_mode',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.feedSearch,
            themeMode: ThemeMode.light,
          );

          expectThemeApplied(tester, Brightness.light);
          expect(_findBackIcons(), findsOneWidget);
          expect(find.byType(TextField), findsWidgets);
          expect(
  find.textContaining(RegExp(r'recent searches', caseSensitive: false)),
  findsWidgets,
);
          expect(find.textContaining('Trending on Campus'), findsWidgets);
          expect(
            await _scrollUntilFound(
              tester,
              find.textContaining('Visual Whispers'),
            ),
            isTrue,
          );
          expect(
            await _scrollUntilFound(
              tester,
              find.textContaining('Suggested Channels'),
            ),
            isTrue,
          );
          expectNoLegacyBrandOrAiSlop(tester);
        });
      },
    );

    testWidgets(
      'F4_T1_renders_feed_search_dark_mode',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.feedSearch,
            themeMode: ThemeMode.dark,
          );

          expectThemeApplied(tester, Brightness.dark);
          expect(find.byType(TextField), findsWidgets);
          expect(find.textContaining('Trending on Campus'), findsWidgets);
          expectNoLegacyBrandOrAiSlop(tester);
        });
      },
    );

    testWidgets(
      'F4_T1_no_overflow_across_small_standard_tablet_viewports',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          for (final themeMode in <ThemeMode>[
            ThemeMode.light,
            ThemeMode.dark,
          ]) {
            await runAcrossViewports(tester, (viewport) async {
              await pumpTrashlyApp(
                tester,
                initialLocation: AppRoutes.feedSearch,
                themeMode: themeMode,
                viewport: viewport,
              );

              expect(find.byType(TextField), findsWidgets);
              expect(
                await _scrollUntilFound(
                  tester,
                  find.textContaining('Visual Whispers'),
                ),
                isTrue,
              );
              expectNoLegacyBrandOrAiSlop(tester);
            });
          }
        });
      },
    );

    testWidgets(
      'F4_T1_no_overflow_at_1_3x_text_scale_on_small_viewport',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          await verifyWithLargeTextScale(tester, () async {
            await pumpTrashlyApp(
              tester,
              initialLocation: AppRoutes.feedSearch,
              viewport: Viewports.smallAndroid,
              textScale: 1.3,
            );

            expect(find.byType(TextField), findsWidgets);
            expect(
  find.textContaining(RegExp(r'recent searches', caseSensitive: false)),
  findsWidgets,
);
            expect(
              await _scrollUntilFound(
                tester,
                find.textContaining('View All Tags'),
              ),
              isTrue,
            );
            expectNoLegacyBrandOrAiSlop(tester);
          });
        });
      },
    );

    testWidgets(
      'F4_T1_safe_area_and_minimum_48dp_touch_targets',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.feedSearch,
            viewport: Viewports.smallAndroid,
          );

          expectSafeAreaRespected(tester);
          expectMinimumTouchTargets(tester);
          expectNoDeadInteractiveButtons(tester);
        });
      },
    );

    testWidgets(
      'F4_T1_rebrand_and_ai_slop_absent_on_feed_search',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.feedSearch,
          );

          expect(
            _findBackIcons().evaluate().length,
            1,
            reason: 'Duplicate back buttons from Stitch HTML must be removed.',
          );
          expectNoLegacyBrandOrAiSlop(tester);
          expect(find.textContaining('Time Pass'), findsNothing);
          expect(find.textContaining('9:41'), findsNothing);
          expect(find.textContaining('Campus Mesh Active'), findsNothing);
          expect(find.textContaining('842 verified nodes online'), findsNothing);
          expect(
            find.textContaining('Encrypted ephemeral indexing'),
            findsNothing,
          );
        });
      },
    );

    testWidgets(
      'F4_T2_typing_query_filters_results_and_clear_button_resets',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.feedSearch,
          );

          final searchField = find.byType(TextField).first;
          await tester.enterText(searchField, 'dosa');
          await pumpAndSettleBounded(tester);

          expect(
            find.textContaining(RegExp(r'dosa', caseSensitive: false)),
            findsWidgets,
          );

          final clearBtn = _findClearSearchButton();
          expect(clearBtn, findsWidgets);
          await _tapVisible(tester, clearBtn);

          final fieldWidget = tester.widget<TextField>(searchField);
          expect(fieldWidget.controller?.text ?? '', isEmpty);
          expect(
  find.textContaining(RegExp(r'recent searches', caseSensitive: false)),
  findsWidgets,
);
          expect(find.textContaining('Trending on Campus'), findsWidgets);
        });
      },
    );

    testWidgets(
      'F4_T2_no_results_query_displays_graceful_empty_state',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.feedSearch,
          );

          final searchField = find.byType(TextField).first;
          await tester.enterText(searchField, 'zzzz_nonexistent_topic_999');
          await tester.pump(const Duration(milliseconds: 350));
          await pumpAndSettleBounded(tester);

          expect(
            find.textContaining(
              RegExp(
                r'no\s+(results|matches|threads|posts)|nothing found',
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
      'F4_T2_removing_all_recent_chips_individually_reveals_empty_state',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.feedSearch,
          );

          for (var i = 0; i < 12; i++) {
            if (find.textContaining('RECENT SEARCHES').evaluate().isEmpty) {
              break;
            }
            final candidates =
                _findChipDeleteIconsOutsideTextField().evaluate().where(
              (element) {
                var insideField = false;
                element.visitAncestorElements((ancestor) {
                  if (ancestor.widget is TextField) {
                    insideField = true;
                    return false;
                  }
                  return true;
                });
                return !insideField;
              },
            ).toList();
            if (candidates.isEmpty) break;
            await tester.tap(find.byElementPredicate((e) => e == candidates.first));
            await pumpAndSettleBounded(tester);
          }

          expect(find.textContaining('RECENT SEARCHES'), findsNothing);
          expect(
            find.textContaining('No recent searches saved'),
            findsNothing,
          );
        });
      },
    );

    testWidgets(
      'F4_T2_clear_all_recent_searches_hides_recent_searches_section',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.feedSearch,
          );

          await _tapVisible(tester, find.textContaining('Clear All'));

          expect(find.textContaining('RECENT SEARCHES'), findsNothing);
          expect(
            find.textContaining('No recent searches saved'),
            findsNothing,
          );
        });
      },
    );

    testWidgets(
      'F4_T2_tapping_recent_chip_or_trending_card_populates_or_navigates',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          final router = await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.feedSearch,
          );

          final chipText = find.textContaining('ECE Lab');
          await _tapVisible(tester, chipText);

          final field = tester.widget<TextField>(find.byType(TextField).first);
          expect(
            (field.controller?.text ?? '').contains('ECE Lab') ||
                _currentPath(router) != AppRoutes.feedSearch,
            isTrue,
          );

          final router2 = await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.feedSearch,
          );

          final trendingTag = find.textContaining('#SpringSpree26');
          expect(await _scrollUntilFound(tester, trendingTag), isTrue);
          await _tapVisible(tester, trendingTag);

          final fieldAfterTrending = tester.widget<TextField>(
            find.byType(TextField).first,
          );
          final queryAfterTrending = fieldAfterTrending.controller?.text ?? '';
          final navigatedAway = _currentPath(router2) != AppRoutes.feedSearch;
          expect(
            queryAfterTrending.contains('SpringSpree') || navigatedAway,
            isTrue,
            reason:
                'Tapping #SpringSpree26 must populate the search query or navigate away.',
          );
          if (!navigatedAway) {
            expect(
              find.textContaining('Trending on Campus'),
              findsNothing,
              reason:
                  'Search results or empty state must replace discovery view after tapping a trending card.',
            );
            expect(
              find.textContaining(
                RegExp(
                  r'matching thread|no threads match|no\s+(results|matches|threads)',
                  caseSensitive: false,
                ),
              ),
              findsWidgets,
            );
          }
          expectNoLegacyBrandOrAiSlop(tester);
        });
      },
    );

    testWidgets(
      'F4_T2_suggested_channels_and_view_all_tags_interactive',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          final router = await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.feedSearch,
          );

          final channel = find.textContaining('Film Club');
          expect(await _scrollUntilFound(tester, channel), isTrue);
          await _tapVisible(tester, channel);

          final channelNavigatedOrFiltered =
              _currentPath(router) != AppRoutes.feedSearch ||
                  (tester
                              .widget<TextField>(find.byType(TextField).first)
                              .controller
                              ?.text
                              .isNotEmpty ??
                      false);
          expect(channelNavigatedOrFiltered, isTrue);

          await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.feedSearch,
          );
          final viewAllTags = find.textContaining('View All Tags');
          expect(await _scrollUntilFound(tester, viewAllTags), isTrue);

          final barriersBefore = find.byType(ModalBarrier).evaluate().length;
          await _tapVisible(tester, viewAllTags);

          final openedTagsUi =
              find.byType(ModalBarrier).evaluate().length > barriersBefore ||
                  find.byType(BottomSheet).evaluate().isNotEmpty ||
                  find.byType(Dialog).evaluate().isNotEmpty ||
                  find.textContaining('#').evaluate().length > 3;
          expect(
            openedTagsUi,
            isTrue,
            reason: 'View All Tags must open an interactive tags view.',
          );
        });
      },
    );

    testWidgets(
      'F4_T2_keyboard_inset_and_back_navigation_on_small_viewport',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          final router = await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.feed,
            viewport: Viewports.smallAndroid,
          );

          await _tapVisible(tester, find.byIcon(Icons.search));
          expect(_currentPath(router), AppRoutes.feedSearch);

          await expectKeyboardInsetHandled(
            tester,
            find.byType(TextField).first,
          );

          await _tapVisible(tester, _findBackIcons());
          expect(_currentPath(router), AppRoutes.feed);
        });
      },
    );
  });
}
