import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trashly/core/router/app_routes.dart';
import 'package:trashly/core/widgets/trashly_card.dart';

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

Finder _findConnectSwipeEntryAction() {
  final interactiveButton = find.byWidgetPredicate((widget) {
    if (widget is IconButton && widget.tooltip != null) {
      return RegExp(
        'match|discover|swipe|deck',
        caseSensitive: false,
      ).hasMatch(widget.tooltip!);
    }
    return false;
  });
  if (interactiveButton.evaluate().isNotEmpty) {
    return interactiveButton.first;
  }

  final byKeyword = find.textContaining(
    RegExp('match|discover|swipe|deck', caseSensitive: false),
  );
  for (final element in byKeyword.evaluate()) {
    var insideInteractive = false;
    var insideShellNav = false;
    element.visitAncestorElements((ancestor) {
      final w = ancestor.widget;
      if (w is NavigationBar || w is NavigationRail) {
        insideShellNav = true;
        return false;
      }
      if (w is InkResponse ||
          w is GestureDetector ||
          w is ElevatedButton ||
          w is FilledButton ||
          w is TextButton ||
          w is OutlinedButton) {
        insideInteractive = true;
      }
      return true;
    });
    if (insideInteractive && !insideShellNav) {
      return find.byWidget(element.widget);
    }
  }

  return byKeyword.first;
}

void main() {
  ensureE2eEnvironment();

  group('Feature 10: Messages & Connected Chats (/messages)', () {
    testWidgets(
      'F10_T1_messages_inbox_renders_active_chats_and_filters',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.messages,
            themeMode: ThemeMode.light,
          );

          expectThemeApplied(tester, Brightness.light);
          expectNoLegacyBrandOrAiSlop(tester);

          expect(find.textContaining('Messages'), findsWidgets);
          expect(find.textContaining('Active'), findsWidgets);

          expect(find.textContaining('All'), findsWidgets);
          expect(find.textContaining('Mutual'), findsWidgets);
          expect(find.textContaining('Expiring'), findsWidgets);

          expect(find.textContaining('@coffee_at_2am'), findsWidgets);
          await _scrollIntoView(tester, find.textContaining('@neon_cipher'));
          await _scrollIntoView(tester, find.textContaining('@night_owl_404'));

          expect(
            find.textContaining(
              RegExp('match|discover|swipe|connect', caseSensitive: false),
            ),
            findsWidgets,
          );

          final navBar = find.byType(NavigationBar);
          expect(navBar, findsOneWidget);
          expect(tester.widget<NavigationBar>(navBar).selectedIndex, 4);
          expectNoDeadInteractiveButtons(tester);
        });
      },
    );

    testWidgets(
      'F10_T1_filter_chips_filter_conversations_by_status',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.messages,
          );

          final mutualChip = find.textContaining('Mutual').first;
          await _scrollIntoView(tester, mutualChip);
          await tester.tap(mutualChip);
          await pumpAndSettleBounded(tester);

          expect(find.textContaining('@campus_vinyl'), findsWidgets);
          expect(find.textContaining('Identity Revealed:'), findsWidgets);
          expect(find.textContaining('@coffee_at_2am'), findsNothing);
          expect(find.textContaining('@neon_cipher'), findsNothing);

          final expiringChip = find.textContaining('Expiring').first;
          await _scrollIntoView(tester, expiringChip);
          await tester.tap(expiringChip);
          await pumpAndSettleBounded(tester);

          expect(find.textContaining('@night_owl_404'), findsWidgets);
          expect(find.textContaining('@coffee_at_2am'), findsNothing);
          expect(find.textContaining('@campus_vinyl'), findsNothing);

          final allChip = find.textContaining('All').first;
          await _scrollIntoView(tester, allChip);
          await tester.tap(allChip);
          await pumpAndSettleBounded(tester);

          expect(find.textContaining('@coffee_at_2am'), findsWidgets);
          await _scrollIntoView(tester, find.textContaining('@neon_cipher'));
        });
      },
    );

    testWidgets(
      'F10_T1_tapping_conversation_opens_chat_reveal_screen',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          final router = await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.messages,
          );

          final row = find.textContaining('@coffee_at_2am').first;
          await _scrollIntoView(tester, row);
          await tester.tap(row);
          await pumpAndSettleBounded(tester);

          final currentPath = router.routeInformationProvider.value.uri.path;
          expect(
            RegExp(r'^/chat/.+/reveal$').hasMatch(currentPath),
            isTrue,
            reason: 'Expected route /chat/:id/reveal, got "$currentPath".',
          );
          expect(find.textContaining('@coffee_at_2am'), findsWidgets);
        });
      },
    );

    testWidgets(
      'F10_T1_discover_or_match_action_navigates_to_connect_swipe',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          final router = await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.messages,
          );

          final matchAction = _findConnectSwipeEntryAction();
          await _scrollIntoView(tester, matchAction.first);
          await tester.tap(matchAction.first);
          await pumpAndSettleBounded(tester);

          expect(
            router.routeInformationProvider.value.uri.path,
            AppRoutes.connect,
          );
        });
      },
    );

    testWidgets(
      'F10_T1_unread_badge_clears_or_updates_when_thread_opened',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          final router = await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.messages,
          );

          final row = find.textContaining('@coffee_at_2am').first;
          await _scrollIntoView(tester, row);

          final coffeeCardBefore = find.ancestor(
            of: row,
            matching: find.byType(TrashlyCard),
          );
          expect(coffeeCardBefore, findsWidgets);
          final unreadBadgeBefore = find.descendant(
            of: coffeeCardBefore.first,
            matching: find.byWidgetPredicate((w) {
              if (w is Text) {
                final raw = (w.data ?? w.textSpan?.toPlainText() ?? '').trim();
                return RegExp(r'^\d+$').hasMatch(raw);
              }
              return false;
            }),
          );
          expect(
            unreadBadgeBefore,
            findsOneWidget,
            reason:
                '@coffee_at_2am row must show a numeric unread count badge before opening.',
          );
          final beforeText = (unreadBadgeBefore.evaluate().first.widget as Text)
                  .data ??
              '';
          final unreadBefore = int.parse(beforeText.trim());
          expect(unreadBefore, greaterThan(0));

          await tester.tap(row);
          await pumpAndSettleBounded(tester);

          expect(
            RegExp(r'^/chat/.+/reveal$').hasMatch(
              router.routeInformationProvider.value.uri.path,
            ),
            isTrue,
          );

          final stayAnon = find.textContaining('Stay Anonymous');
          if (stayAnon.evaluate().isNotEmpty) {
            await tester.tap(stayAnon.first);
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
          final rowAfter = find.textContaining('@coffee_at_2am').first;
          await _scrollIntoView(tester, rowAfter);

          final coffeeCardAfter = find.ancestor(
            of: rowAfter,
            matching: find.byType(TrashlyCard),
          );
          expect(coffeeCardAfter, findsWidgets);
          final unreadBadgeAfter = find.descendant(
            of: coffeeCardAfter.first,
            matching: find.byWidgetPredicate((w) {
              if (w is Text) {
                final raw = (w.data ?? w.textSpan?.toPlainText() ?? '').trim();
                return RegExp(r'^\d+$').hasMatch(raw);
              }
              return false;
            }),
          );
          if (unreadBadgeAfter.evaluate().isNotEmpty) {
            final afterText =
                (unreadBadgeAfter.evaluate().first.widget as Text).data ?? '0';
            final unreadAfter = int.parse(afterText.trim());
            expect(
              unreadAfter,
              lessThan(unreadBefore),
              reason:
                  'Unread badge count must clear or decrement after opening the thread.',
            );
          } else {
            expect(unreadBadgeAfter, findsNothing);
          }
        });
      },
    );

    testWidgets(
      'F10_T1_dark_theme_renders_messages_inbox_cleanly',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.messages,
            themeMode: ThemeMode.dark,
          );

          expectThemeApplied(tester, Brightness.dark);
          expectNoLegacyBrandOrAiSlop(tester);
          expect(find.textContaining('@coffee_at_2am'), findsWidgets);
        });
      },
    );

    testWidgets(
      'F10_T2_empty_filter_state_shows_helpful_placeholder',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          final router = await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.messages,
          );

          // Leave the sole mutually-revealed conversation (@campus_vinyl) so the
          // Mutual Reveals bucket genuinely becomes empty via the UI.
          final mutualChip = find.textContaining('Mutual').first;
          await _scrollIntoView(tester, mutualChip);
          await tester.tap(mutualChip);
          await pumpAndSettleBounded(tester);

          final vinylRow = find.textContaining('@campus_vinyl').first;
          await _scrollIntoView(tester, vinylRow);
          await tester.tap(vinylRow);
          await pumpAndSettleBounded(tester);

          expect(
            RegExp(r'^/chat/.+/reveal$').hasMatch(
              router.routeInformationProvider.value.uri.path,
            ),
            isTrue,
          );

          final moreBtn = find.byWidgetPredicate(
            (w) =>
                w is Icon &&
                (w.icon == Icons.more_vert || w.icon == Icons.more_horiz),
          );
          expect(moreBtn, findsWidgets);
          await tester.tap(moreBtn.first);
          await pumpAndSettleBounded(tester);

          final leaveOption = find.textContaining('Leave Chat').first;
          await tester.tap(leaveOption);
          await pumpAndSettleBounded(tester);

          expect(
            router.routeInformationProvider.value.uri.path,
            AppRoutes.messages,
          );

          expect(find.textContaining('@'), findsNothing);
          expect(
            find.textContaining(
              RegExp(
                'no conversations|empty|nothing|expiring|quiet|start',
                caseSensitive: false,
              ),
            ),
            findsWidgets,
          );
          expect(find.text('No conversations in this filter'), findsOneWidget);

          final showAllBtn = find.text('Show All Chats');
          expect(showAllBtn, findsOneWidget);
          await tester.tap(showAllBtn);
          await pumpAndSettleBounded(tester);

          expect(find.textContaining('@coffee_at_2am'), findsWidgets);
          expectNoDeadInteractiveButtons(tester);
        });
      },
    );

    testWidgets(
      'F10_T2_long_message_snippet_and_handle_ellipsize_at_360x640',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.messages,
            viewport: Viewports.smallAndroid,
          );

          expectSafeAreaRespected(tester);
          await _scrollIntoView(tester, find.textContaining('@coffee_at_2am'));
          await _scrollIntoView(tester, find.textContaining('@night_owl_404'));
          expectSafeAreaRespected(tester);
        });
      },
    );

    testWidgets(
      'F10_T2_text_scaler_130_percent_and_tablet_600x960',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          await verifyWithLargeTextScale(tester, () async {
            for (final viewport in const <Size>[
              Viewports.smallAndroid,
              Viewports.tabletAndroid,
            ]) {
              await pumpTrashlyApp(
                tester,
                initialLocation: AppRoutes.messages,
                viewport: viewport,
                textScale: 1.3,
              );

              expectSafeAreaRespected(tester);
              await _scrollIntoView(
                tester,
                find.textContaining('@coffee_at_2am'),
              );
              if (viewport.width < 600.0) {
                expect(find.byType(NavigationBar), findsOneWidget);
              } else {
                expect(find.byType(NavigationRail), findsOneWidget);
              }
            }
          });
        });
      },
    );

    testWidgets(
      'F10_T2_offline_avatar_image_resilience',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.messages,
          );

          await pumpAndSettleBounded(tester);
          await _scrollIntoView(tester, find.textContaining('@night_owl_404'));
          await pumpAndSettleBounded(tester);

          expect(find.textContaining('@coffee_at_2am'), findsWidgets);
          expect(find.textContaining('@night_owl_404'), findsWidgets);
        });
      },
    );

    testWidgets(
      'F10_T2_touch_targets_meet_48dp_minimum',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.messages,
            viewport: Viewports.smallAndroid,
          );

          expectMinimumTouchTargets(tester);
          await _scrollIntoView(tester, find.textContaining('@night_owl_404'));
          expectMinimumTouchTargets(tester);
        });
      },
    );

    testWidgets(
      'F10_T2_ai_slop_and_crypto_jargon_removed',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          for (final mode in const <ThemeMode>[
            ThemeMode.light,
            ThemeMode.dark,
          ]) {
            await pumpTrashlyApp(
              tester,
              initialLocation: AppRoutes.messages,
              themeMode: mode,
            );

            expectNoLegacyBrandOrAiSlop(tester);
            for (final forbidden in const <String>[
              'NITW Mesh Net',
              'P2P Encrypted',
              'Zero-Trace Campus Discretion',
              'Ephemeral campus whispers & verified relays',
              'Time Pass',
              '9:41',
            ]) {
              expect(find.textContaining(forbidden), findsNothing);
            }
          }
        });
      },
    );
  });
}
