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

const List<String> _kAllCanonicalRoutes = <String>[
  AppRoutes.signIn,
  AppRoutes.onboardingIdentity,
  AppRoutes.feed,
  AppRoutes.feedSearch,
  AppRoutes.createPost,
  '/thread/1',
  AppRoutes.confessions,
  AppRoutes.campus,
  AppRoutes.connect,
  AppRoutes.messages,
  '/chat/1/reveal',
  AppRoutes.profile,
];

const List<String> _kShellTabs = <String>[
  'Feed',
  'Confess',
  'Campus',
  'Connect',
];

const List<String> _kExcludedHiddenTitles = <String>[
  'Midnight Purge',
  'Campus Movie Picks',
  'Moderation Queue',
  'Campus Operations Overview',
  'Profile & Clout',
  'Clout Badges',
  'Alumni Network Shell',
  'Hash Bans',
  'Officials & Alumni Verification',
];

Finder _findTextInsensitive(String substring) {
  final lower = substring.toLowerCase();
  return find.byWidgetPredicate((widget) {
    if (widget is Text) {
      final value = widget.data ?? widget.textSpan?.toPlainText() ?? '';
      return value.toLowerCase().contains(lower);
    }
    if (widget is RichText) {
      return widget.text.toPlainText().toLowerCase().contains(lower);
    }
    return false;
  });
}

Finder _findFirstMatchingText(List<String> candidates) {
  for (final candidate in candidates) {
    final exact = find.text(candidate);
    if (exact.evaluate().isNotEmpty) {
      return exact.first;
    }
  }
  for (final candidate in candidates) {
    final partial = _findTextInsensitive(candidate);
    if (partial.evaluate().isNotEmpty) {
      return partial.first;
    }
  }
  return find.text(candidates.first);
}

Finder _findBackControl() {
  for (final candidate in <Finder>[
    find.byKey(const ValueKey<String>('connect_back_button')),
    find.byType(BackButton),
    find.byTooltip('Back'),
    find.bySemanticsLabel('Back'),
    find.byIcon(Icons.arrow_back),
    find.byIcon(Icons.arrow_back_ios_new),
    find.byIcon(Icons.arrow_back_ios),
    find.byIcon(Icons.chevron_left),
  ]) {
    if (candidate.evaluate().isNotEmpty) {
      return candidate.first;
    }
  }
  return find.byIcon(Icons.arrow_back);
}

Future<void> _waitForToastToClear(WidgetTester tester) async {
  if (find.byType(SnackBar).evaluate().isEmpty) return;
  await tester.pump(const Duration(milliseconds: 2500));
  await pumpAndSettleBounded(tester);
}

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

Future<void> _scrollToVisible(
  WidgetTester tester,
  Finder finder, {
  Finder? scrollable,
}) async {
  if (finder.evaluate().isEmpty) {
    final targetScrollable = scrollable ?? _findBodyVerticalScrollable();
    if (targetScrollable != null) {
      try {
        await tester.scrollUntilVisible(
          finder,
          220.0,
          scrollable: targetScrollable,
        );
      } on StateError {
        try {
          await tester.scrollUntilVisible(
            finder,
            -220.0,
            scrollable: targetScrollable,
          );
        } on StateError {
          // Fall through to horizontal scrollable check if omitted.
        }
      }
      await pumpAndSettleBounded(tester);
    }

    if (finder.evaluate().isEmpty && scrollable == null) {
      final horizontalScrollables = find.byWidgetPredicate(
        (w) =>
            w is Scrollable &&
            (w.axisDirection == AxisDirection.right ||
                w.axisDirection == AxisDirection.left),
      );
      if (horizontalScrollables.evaluate().isNotEmpty) {
        final strip = horizontalScrollables.first;
        for (final delta in const <Offset>[Offset(-180, 0), Offset(180, 0)]) {
          for (var i = 0; i < 6 && finder.evaluate().isEmpty; i++) {
            await tester.drag(strip, delta);
            await pumpAndSettleBounded(tester);
          }
        }
      }
    }
  }
  expect(finder, findsWidgets);
  await tester.ensureVisible(finder.first);
  await pumpAndSettleBounded(tester);
}

Future<void> _scrollToAndTap(
  WidgetTester tester,
  Finder finder, {
  Finder? scrollable,
}) async {
  await _scrollToVisible(tester, finder, scrollable: scrollable);
  await tester.tap(finder.first);
  await pumpAndSettleBounded(tester);
}

int _parseFirstInt(String raw) {
  final match = RegExp(r'-?\d+').firstMatch(raw);
  if (match == null) {
    throw StateError('Expected integer in "$raw".');
  }
  return int.parse(match.group(0)!);
}

String _readTextWidget(WidgetTester tester, Finder finder) {
  final widget = tester.widget(finder.first);
  if (widget is Text) {
    return widget.data ?? widget.textSpan?.toPlainText() ?? '';
  }
  if (widget is RichText) {
    return widget.text.toPlainText();
  }
  return '';
}

int _readResponsesCount(WidgetTester tester) {
  final responsesFinder = _findTextInsensitive('Responses');
  expect(responsesFinder, findsWidgets);

  final directText = _readTextWidget(tester, responsesFinder);
  final directMatch = RegExp(r'-?\d+').firstMatch(directText);
  if (directMatch != null) {
    return int.parse(directMatch.group(0)!);
  }

  final labelElement = responsesFinder.evaluate().first;
  int? count;
  for (final containerType in <Type>[Row, Wrap]) {
    labelElement.visitAncestorElements((ancestor) {
      if (ancestor.widget.runtimeType == containerType) {
        final descendantTexts = find.descendant(
          of: find.byWidget(ancestor.widget),
          matching: find.byWidgetPredicate(
            (w) => w is Text || w is RichText,
          ),
        );
        for (final textEl in descendantTexts.evaluate()) {
          final w = textEl.widget;
          final raw = w is Text
              ? (w.data ?? w.textSpan?.toPlainText() ?? '').trim()
              : (w as RichText).text.toPlainText().trim();
          if (RegExp(r'^\d+$').hasMatch(raw)) {
            count = int.parse(raw);
            return false;
          }
        }
        return false;
      }
      return true;
    });
    if (count != null) {
      return count!;
    }
  }

  fail('Could not locate integer response count adjacent to "Responses".');
}

Finder _findSelectableOption(String label) {
  final textMatches = find.text(label);
  for (final element in textMatches.evaluate()) {
    var hasSelectionControl = false;
    element.visitAncestorElements((ancestor) {
      final w = ancestor.widget;
      if (w is ChoiceChip ||
          w is FilterChip ||
          (w is Semantics && w.properties.selected != null)) {
        hasSelectionControl = true;
        return false;
      }
      return true;
    });
    if (hasSelectionControl) {
      return find.byWidget(element.widget);
    }
  }
  final bySemantics = find.bySemanticsLabel(
    RegExp('^${RegExp.escape(label)}(?:\\s+filter)?\$', caseSensitive: false),
  );
  if (bySemantics.evaluate().isNotEmpty) {
    return bySemantics.first;
  }
  return find.text(label);
}

bool _isOptionSelected(WidgetTester tester, String label) {
  final textMatches = find.text(label);
  for (final element in textMatches.evaluate()) {
    bool? selected;
    element.visitAncestorElements((ancestor) {
      final w = ancestor.widget;
      if (w is ChoiceChip) {
        selected = w.selected;
        return false;
      }
      if (w is FilterChip) {
        selected = w.selected;
        return false;
      }
      if (w is Semantics && w.properties.selected != null) {
        selected = w.properties.selected;
        return false;
      }
      return true;
    });
    if (selected != null) {
      return selected!;
    }
  }

  final bySemantics = find.bySemanticsLabel(
    RegExp('^${RegExp.escape(label)}(?:\\s+filter)?\$', caseSensitive: false),
  );
  if (bySemantics.evaluate().isNotEmpty) {
    final data = tester.getSemantics(bySemantics.first).getSemanticsData();
    return data.flagsCollection.isSelected == Tristate.isTrue;
  }

  fail('Could not determine selection state for option "$label".');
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
    RegExp(
      'discover|match deck|campus connect|match|swipe|deck',
      caseSensitive: false,
    ),
  );
  for (final element in byKeyword.evaluate()) {
    var insideInteractive = false;
    var insideShellNav = false;
    element.visitAncestorElements((ancestor) {
      final w = ancestor.widget;
      if (w is NavigationBar ||
          w is NavigationRail ||
          w is StitchFloatingNavBar) {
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

  return find.byWidgetPredicate((_) => false);
}

Finder _findReplyOrChatSendButton() {
  final bySemantics = find.bySemanticsLabel(
    RegExp(r'^send(?:\s+(?:reply|message))?$', caseSensitive: false),
  );
  if (bySemantics.evaluate().isNotEmpty) {
    return bySemantics.last;
  }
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
  return _findTextInsensitive('Send').last;
}

void main() {
  ensureE2eEnvironment();

  group('Tier 3: Cross-Feature Integration Tests', () {
    testWidgets(
      'T3_01_all_canonical_routes_reachable_and_unknown_route_handled',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          for (final route in _kAllCanonicalRoutes) {
            await pumpTrashlyApp(
              tester,
              initialLocation: route,
              viewport: Viewports.standardAndroid,
            );

            expect(find.byType(Scaffold), findsWidgets);
            expect(
              find.text('Page Not Found'),
              findsNothing,
              reason: 'Canonical route "$route" must not hit 404.',
            );
            expectNoLegacyBrandOrAiSlop(tester);
            expectSafeAreaRespected(tester);
            expectMinimumTouchTargets(tester);
            expectNoDeadInteractiveButtons(
              tester,
              allowedDisabledLabels: const <String>{
                'Enter Campus',
                'Publish',
                'Send',
              },
            );
          }

          final GoRouter router = await pumpTrashlyApp(
            tester,
            initialLocation: '/unknown-404',
            viewport: Viewports.standardAndroid,
          );
          expect(find.text('Page Not Found'), findsOneWidget);
          expect(find.text('404'), findsOneWidget);
          expectNoLegacyBrandOrAiSlop(tester);
          expectSafeAreaRespected(tester);
          expectMinimumTouchTargets(tester);

          final recoveryFinder = _findFirstMatchingText(const <String>[
            'Return to Campus Feed',
            'Campus Feed',
            'Back to Feed',
          ]);
          await _scrollToAndTap(tester, recoveryFinder);
          expect(
            router.routeInformationProvider.value.uri.path,
            AppRoutes.feed,
          );
          expect(find.text('Page Not Found'), findsNothing);
        });
      },
    );

    testWidgets(
      'T3_02_four_tab_shell_navigation_and_active_indicator',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          final router = await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.feed,
            viewport: Viewports.standardAndroid,
          );

          final navBarFinder = find.byType(StitchFloatingNavBar);
          expect(navBarFinder, findsOneWidget);

          for (final tab in _kShellTabs) {
            expect(
              find.descendant(
                of: navBarFinder,
                matching: find.bySemanticsLabel(tab),
              ),
              findsOneWidget,
            );
          }
          expect(
            find.descendant(
              of: navBarFinder,
              matching: find.bySemanticsLabel('Audio'),
            ),
            findsNothing,
          );
          expect(
            find.descendant(
              of: navBarFinder,
              matching: find.bySemanticsLabel('Purge'),
            ),
            findsNothing,
          );

          const expectedPaths = <String>[
            AppRoutes.feed,
            AppRoutes.confessions,
            AppRoutes.campus,
            AppRoutes.messages,
          ];

          for (var i = 0; i < _kShellTabs.length; i++) {
            await tapShellDestination(tester, _kShellTabs[i]);

            final navBar = tester.widget<StitchFloatingNavBar>(navBarFinder);
            expect(navBar.selectedIndex, i);
            expect(
              router.routeInformationProvider.value.uri.path,
              expectedPaths[i],
            );
            expect(
              find.descendant(
                of: navBarFinder,
                matching: find.text(_kShellTabs[i]),
              ),
              findsOneWidget,
            );
            for (var j = 0; j < _kShellTabs.length; j++) {
              if (j != i) {
                expect(
                  find.descendant(
                    of: navBarFinder,
                    matching: find.text(_kShellTabs[j]),
                  ),
                  findsNothing,
                );
              }
            }

            // Tab roots must not display a redundant back arrow.
            expect(find.byType(BackButton), findsNothing);
            expect(find.byTooltip('Back'), findsNothing);
            expect(find.byIcon(Icons.arrow_back_ios_new), findsNothing);

            expectNoLegacyBrandOrAiSlop(tester);
            expectSafeAreaRespected(tester);
            expectMinimumTouchTargets(tester);
            expectNoDeadInteractiveButtons(tester);
          }

          await tapShellDestination(tester, 'Feed');
          expect(
            tester.widget<StitchFloatingNavBar>(navBarFinder).selectedIndex,
            0,
          );
          expect(
            find.descendant(of: navBarFinder, matching: find.text('Feed')),
            findsOneWidget,
          );
        });
      },
    );

    testWidgets(
      'T3_03_stateful_shell_preserves_state_across_tab_switches',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.feed,
            viewport: Viewports.standardAndroid,
          );

          // 1. Select a non-default feed filter on Feed tab.
          final whisperFilter = _findSelectableOption('Whisper');
          await _scrollToAndTap(tester, whisperFilter);
          await _scrollToVisible(tester, _findSelectableOption('Whisper'));
          expect(_isOptionSelected(tester, 'Whisper'), isTrue);
          await _scrollToVisible(tester, _findSelectableOption('All'));
          expect(_isOptionSelected(tester, 'All'), isFalse);
          expect(_findTextInsensitive('@silent_circuit'), findsWidgets);
          expect(_findTextInsensitive('@velvet_chai'), findsNothing);

          // 2. Switch to Confess tab and expand an inline guess drawer.
          await tapShellDestination(tester, 'Confess');
          expect(_findTextInsensitive('Guess Who Confessions'), findsWidgets);
          await _scrollToAndTap(tester, _findTextInsensitive('Drop a guess').first);
          expect(
            _findTextInsensitive('YOUR ANONYMIZED GUESS'),
            findsWidgets,
          );

          // 3. Switch to Campus tab and toggle an event reminder.
          await tapShellDestination(tester, 'Campus');
          final addReminder = find.text('Add Reminder');
          expect(addReminder, findsWidgets);
          final initialAddCount = addReminder.evaluate().length;
          await _scrollToAndTap(tester, addReminder);
          expect(find.text('Reminded'), findsWidgets);
          expect(find.text('Add Reminder').evaluate().length, initialAddCount - 1);
          await _waitForToastToClear(tester);

          // 4. Return to Feed and verify filter state persisted unconditionally.
          await tapShellDestination(tester, 'Feed');
          await _scrollToVisible(tester, _findSelectableOption('Whisper'));
          expect(_isOptionSelected(tester, 'Whisper'), isTrue);
          await _scrollToVisible(tester, _findSelectableOption('All'));
          expect(_isOptionSelected(tester, 'All'), isFalse);
          expect(_findTextInsensitive('@silent_circuit'), findsWidgets);
          expect(_findTextInsensitive('@velvet_chai'), findsNothing);

          // 5. Return to Confess and verify inline guess drawer stayed open.
          await tapShellDestination(tester, 'Confess');
          await _scrollToVisible(
            tester,
            _findTextInsensitive('YOUR ANONYMIZED GUESS'),
          );
          expect(
            _findTextInsensitive('YOUR ANONYMIZED GUESS'),
            findsWidgets,
          );

          // 6. Return to Campus and verify reminder state persisted.
          await tapShellDestination(tester, 'Campus');
          expect(find.text('Reminded'), findsWidgets);
          expect(find.text('Add Reminder').evaluate().length, initialAddCount - 1);
        });
      },
    );

    testWidgets(
      'T3_04_light_and_dark_theme_toggle_across_all_screens',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          for (final viewport in <Size>[
            Viewports.smallAndroid,
            Viewports.standardAndroid,
          ]) {
            for (final route in _kAllCanonicalRoutes) {
              await pumpTrashlyApp(
                tester,
                initialLocation: route,
                themeMode: ThemeMode.light,
                viewport: viewport,
              );
              expectThemeApplied(tester, Brightness.light);
              expectNoLegacyBrandOrAiSlop(tester);
              expectSafeAreaRespected(tester);
              expectMinimumTouchTargets(tester);

              await pumpTrashlyApp(
                tester,
                initialLocation: route,
                themeMode: ThemeMode.dark,
                viewport: viewport,
              );
              expectThemeApplied(tester, Brightness.dark);
              expectNoLegacyBrandOrAiSlop(tester);
              expectSafeAreaRespected(tester);
              expectMinimumTouchTargets(tester);
            }
          }

          // Verify runtime theme toggle button on /profile flips Light <-> Dark cleanly.
          await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.profile,
            themeMode: ThemeMode.light,
            viewport: Viewports.standardAndroid,
          );
          expectThemeApplied(tester, Brightness.light);
          final toggleButton = find.byType(TrashlyThemeToggleButton);
          expect(toggleButton, findsOneWidget);
          await tester.tap(toggleButton);
          await pumpAndSettleBounded(tester);
          expectThemeApplied(tester, Brightness.dark);
          await tester.tap(toggleButton);
          await pumpAndSettleBounded(tester);
          expectThemeApplied(tester, Brightness.light);

          // Verify runtime theme toggle button in >=600dp NavigationRail shell.
          await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.feed,
            themeMode: ThemeMode.light,
            viewport: Viewports.tabletAndroid,
          );
          expectThemeApplied(tester, Brightness.light);
          final railToggle = find.byType(TrashlyThemeToggleButton);
          expect(railToggle, findsOneWidget);
          await tester.tap(railToggle);
          await pumpAndSettleBounded(tester);
          expectThemeApplied(tester, Brightness.dark);
        });
      },
    );

    testWidgets(
      'T3_05_sign_in_to_identity_setup_to_feed_onboarding_flow',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          final router = await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.signIn,
            viewport: Viewports.standardAndroid,
          );

          expect(_findTextInsensitive('Students'), findsWidgets);
          expect(_findTextInsensitive('Alumni'), findsWidgets);

          await _scrollToAndTap(tester, _findTextInsensitive('Alumni'));
          expect(
            _findTextInsensitive('Alumni login is coming soon'),
            findsWidgets,
          );

          await _scrollToAndTap(tester, _findTextInsensitive('Students'));
          expect(_findTextInsensitive('@student.nitw.ac.in'), findsWidgets);

          final googleCta = _findFirstMatchingText(const <String>[
            'Continue with NITW Google',
            'Continue with Google',
          ]);
          await _scrollToAndTap(tester, googleCta);

          expect(
            router.routeInformationProvider.value.uri.path,
            AppRoutes.onboardingIdentity,
          );
          expect(_findTextInsensitive('Your Campus Identity'), findsWidgets);
          expect(_findTextInsensitive('Verified From Google OAuth'), findsWidgets);

          await _scrollToAndTap(tester, _findTextInsensitive('Regenerate'));
          expect(_findTextInsensitive('Available'), findsWidgets);

          await _scrollToAndTap(tester, _findTextInsensitive('Enter Campus'));
          expect(
            router.routeInformationProvider.value.uri.path,
            AppRoutes.feed,
          );
          expect(find.byType(StitchFloatingNavBar), findsOneWidget);
          expectNoLegacyBrandOrAiSlop(tester);
        });
      },
    );

    testWidgets(
      'T3_06_feed_to_thread_detail_reply_and_back_flow',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          final router = await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.feed,
            viewport: Viewports.standardAndroid,
          );

          final postTarget = _findFirstMatchingText(const <String>[
            '1.8K mess dosa',
            '@velvet_chai',
          ]);
          await _scrollToAndTap(tester, postTarget);

          expect(
            router.routeInformationProvider.value.uri.path,
            startsWith('/thread/'),
          );
          expect(_findTextInsensitive('@velvet_chai'), findsWidgets);

          final initialCount = _readResponsesCount(tester);

          final bookmarkFinder = find.byIcon(Icons.bookmark_border);
          expect(bookmarkFinder, findsWidgets);
          await _scrollToAndTap(tester, bookmarkFinder);
          expect(find.byIcon(Icons.bookmark), findsWidgets);

          final replyField = find.byType(TextField).last;
          await tester.ensureVisible(replyField);
          await tester.enterText(replyField, 'Dosa counter 2 is unbeatable');
          await pumpAndSettleBounded(tester);

          final sendButton = _findReplyOrChatSendButton();
          await tester.ensureVisible(sendButton);
          await tester.tap(sendButton);
          await pumpAndSettleBounded(tester);

          final updatedCount = _readResponsesCount(tester);
          expect(updatedCount, initialCount + 1);
          await _scrollToVisible(
            tester,
            find.textContaining('Dosa counter 2 is unbeatable'),
          );

          await _scrollToAndTap(tester, _findBackControl());
          expect(
            router.routeInformationProvider.value.uri.path,
            AppRoutes.feed,
          );
          expect(find.byType(StitchFloatingNavBar), findsOneWidget);
        });
      },
    );

    testWidgets(
      'T3_07_feed_to_search_clear_chips_and_open_topic',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          final router = await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.feed,
            viewport: Viewports.standardAndroid,
          );

          final searchTrigger = find.byIcon(Icons.search);
          expect(searchTrigger, findsWidgets);
          await _scrollToAndTap(tester, searchTrigger.first);

          expect(
            router.routeInformationProvider.value.uri.path,
            AppRoutes.feedSearch,
          );
          expect(_findTextInsensitive('Recent Searches'), findsWidgets);
          expect(_findTextInsensitive('Trending on Campus'), findsWidgets);
          expect(find.text('Interstellar'), findsOneWidget);

          await _scrollToAndTap(tester, _findTextInsensitive('Clear All'));
          expect(_findTextInsensitive('Recent Searches'), findsNothing);
          expect(_findTextInsensitive('Clear All'), findsNothing);
          expect(find.text('Interstellar'), findsNothing);
          expect(find.text('Hostel Wi-Fi'), findsNothing);
          expect(_findTextInsensitive('Trending on Campus'), findsWidgets);

          final topicFinder = _findFirstMatchingText(const <String>[
            '#SpringSpree26',
            'Film Club',
          ]);
          await _scrollToAndTap(tester, topicFinder);
          expect(_findTextInsensitive('1 matching thread'), findsWidgets);
          expect(_findTextInsensitive('Midnight mess chai counter'), findsWidgets);

          expectNoLegacyBrandOrAiSlop(tester);
          await _scrollToAndTap(tester, _findBackControl());
          if (router.routeInformationProvider.value.uri.path != AppRoutes.feed) {
            await _scrollToAndTap(tester, _findBackControl());
          }
          expect(
            router.routeInformationProvider.value.uri.path,
            AppRoutes.feed,
          );
        });
      },
    );

    testWidgets(
      'T3_08_feed_guess_who_cta_routes_to_confessions_and_submits',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          final router = await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.feed,
            viewport: Viewports.standardAndroid,
          );

          final submitGuessCta = _findFirstMatchingText(const <String>[
            'Submit Guess',
            'Guess Who',
          ]);
          await _scrollToAndTap(tester, submitGuessCta);

          expect(
            router.routeInformationProvider.value.uri.path,
            AppRoutes.confessions,
          );
          expect(_findTextInsensitive('Guess Who'), findsWidgets);

          final guessesCounter = _findTextInsensitive('guesses dropped');
          expect(guessesCounter, findsWidgets);
          final beforeGuesses = _parseFirstInt(
            _readTextWidget(tester, guessesCounter),
          );

          final dropGuessButton = _findTextInsensitive('Drop a guess');
          expect(dropGuessButton, findsWidgets);
          await _scrollToAndTap(tester, dropGuessButton.first);

          final guessInput = find.byType(TextField);
          expect(guessInput, findsWidgets);
          await tester.ensureVisible(guessInput.first);
          await tester.enterText(guessInput.first, '@aarav_k');
          await pumpAndSettleBounded(tester);

          final sendFinder = _findTextInsensitive('Send').evaluate().isNotEmpty
              ? _findTextInsensitive('Send').first
              : find.byIcon(Icons.send).first;
          await _scrollToAndTap(tester, sendFinder);

          final afterGuesses = _parseFirstInt(
            _readTextWidget(tester, _findTextInsensitive('guesses dropped')),
          );
          expect(afterGuesses, beforeGuesses + 1);
          expectNoLegacyBrandOrAiSlop(tester);
        });
      },
    );

    testWidgets(
      'T3_09_feed_inline_whisper_card_and_composer_recorder_coherence',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.feed,
            viewport: Viewports.standardAndroid,
          );

          // Filter to Whisper and verify @silent_circuit inline Whisper playback toggle.
          final whisperPill = _findSelectableOption('Whisper');
          await _scrollToAndTap(tester, whisperPill);
          expect(_findTextInsensitive('@silent_circuit'), findsWidgets);
          expect(_findTextInsensitive('@velvet_chai'), findsNothing);

          final feedPlayButton = find.byIcon(Icons.play_arrow);
          expect(feedPlayButton, findsOneWidget);
          expect(find.byIcon(Icons.pause), findsNothing);
          await _scrollToAndTap(tester, feedPlayButton);
          expect(find.byIcon(Icons.pause), findsOneWidget);
          expect(find.textContaining('Playing ·'), findsOneWidget);

          await _scrollToAndTap(tester, find.byIcon(Icons.pause));
          expect(find.byIcon(Icons.pause), findsNothing);
          expect(find.byIcon(Icons.play_arrow), findsOneWidget);

          // Open NewPostScreen Whisper recorder from Feed compose bar and toggle mask.
          await _scrollToAndTap(
            tester,
            find.bySemanticsLabel('Record audio'),
          );
          expect(_findTextInsensitive('Record a Whisper Tape'), findsWidgets);
          expect(
            _findTextInsensitive('VOICE MODULATION MASK'),
            findsWidgets,
          );
          final roboticMask = _findSelectableOption('Robotic');
          await _scrollToAndTap(tester, roboticMask);
          expect(_isOptionSelected(tester, 'Robotic'), isTrue);
          expect(_isOptionSelected(tester, 'Neutral Shift'), isFalse);

          await _scrollToAndTap(
            tester,
            find.bySemanticsLabel('Close composer'),
          );
          expect(find.byType(StitchFloatingNavBar), findsOneWidget);
          expect(_isOptionSelected(tester, 'Whisper'), isTrue);
          expectNoLegacyBrandOrAiSlop(tester);
        });
      },
    );

    testWidgets(
      'T3_10_messages_inbox_to_connect_match_swipe_and_return',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          final router = await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.messages,
            viewport: Viewports.standardAndroid,
          );

          expect(_findTextInsensitive('Messages'), findsWidgets);
          final switchToConnect = _findConnectSwipeEntryAction();
          await _scrollToAndTap(tester, switchToConnect);

          expect(
            router.routeInformationProvider.value.uri.path,
            AppRoutes.connect,
          );
          expect(_findTextInsensitive('Campus Connect'), findsWidgets);

          final passButton = find.byIcon(Icons.close).evaluate().isNotEmpty
              ? find.byIcon(Icons.close).first
              : _findTextInsensitive('Pass').first;
          await _scrollToAndTap(tester, passButton);

          expectNoLegacyBrandOrAiSlop(tester);

          await _scrollToAndTap(tester, _findBackControl());
          expect(
            router.routeInformationProvider.value.uri.path,
            AppRoutes.messages,
          );
          expect(find.byType(StitchFloatingNavBar), findsOneWidget);
        });
      },
    );

    testWidgets(
      'T3_11_messages_search_to_chat_reveal_and_back',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          final router = await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.messages,
            viewport: Viewports.standardAndroid,
          );

          // Search inbox for the mutually revealed conversation (@campus_vinyl).
          final searchField = find.byType(TextField).first;
          await tester.ensureVisible(searchField);
          await tester.enterText(searchField, 'Kabir');
          await pumpAndSettleBounded(tester);

          expect(_findTextInsensitive('@campus_vinyl'), findsWidgets);
          expect(_findTextInsensitive('Kabir V.'), findsWidgets);
          expect(
            find.bySemanticsLabel(RegExp(r'^Spark @coffee_at_2am')),
            findsOneWidget,
          );
          expect(
            find.text('Bringing cold brew to the greenhouse walk?'),
            findsNothing,
          );

          await _scrollToAndTap(tester, _findTextInsensitive('@campus_vinyl'));
          expect(
            router.routeInformationProvider.value.uri.path,
            '/chat/4/reveal',
          );
          expect(_findTextInsensitive('Identity Revealed:'), findsWidgets);

          await _scrollToAndTap(tester, _findBackControl());
          expect(
            router.routeInformationProvider.value.uri.path,
            AppRoutes.messages,
          );

          // Clear search and open @coffee_at_2am anonymous chat.
          await _scrollToAndTap(
            tester,
            find.bySemanticsLabel('Clear search'),
          );
          final peerTile = _findTextInsensitive('@coffee_at_2am').last;
          await _scrollToAndTap(tester, peerTile);

          expect(
            router.routeInformationProvider.value.uri.path,
            startsWith('/chat/'),
          );
          expect(_findTextInsensitive('@coffee_at_2am'), findsWidgets);

          // Open Mutual Reveal sheet from header menu and choose Stay Anonymous.
          await _scrollToAndTap(tester, find.byTooltip('More options'));
          await _scrollToAndTap(tester, _findTextInsensitive('Mutual Reveal'));
          await _scrollToAndTap(
            tester,
            _findTextInsensitive('Stay Anonymous'),
          );

          final messageField = find.byType(TextField).last;
          await tester.ensureVisible(messageField);
          await tester.enterText(
            messageField,
            'See you at the library terrace!',
          );
          await pumpAndSettleBounded(tester);

          final sendButton = _findReplyOrChatSendButton();
          await _scrollToAndTap(tester, sendButton);

          expect(
            find.textContaining('See you at the library terrace!'),
            findsWidgets,
          );

          await _scrollToAndTap(tester, _findBackControl());
          expect(
            router.routeInformationProvider.value.uri.path,
            AppRoutes.messages,
          );
        });
      },
    );

    testWidgets(
      'T3_12_campus_hub_tabs_and_ask_alumni_banner_integration',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.campus,
            viewport: Viewports.standardAndroid,
          );

          expect(_findTextInsensitive('Official Hub'), findsWidgets);
          final addReminder = find.text('Add Reminder');
          expect(addReminder, findsWidgets);
          await _scrollToAndTap(tester, addReminder.first);
          expect(find.text('Reminded'), findsWidgets);
          await _waitForToastToClear(tester);

          await _scrollToAndTap(tester, _findTextInsensitive('Ask NITW Alumni'));
          expect(
            _findTextInsensitive('Alumni network is coming soon'),
            findsWidgets,
          );
          await _scrollToAndTap(tester, _findTextInsensitive('Opportunities'));
          expectNoLegacyBrandOrAiSlop(tester);

          // Switch shell tabs and return to verify persistence.
          await tapShellDestination(tester, 'Feed');
          expect(_findTextInsensitive('Campus Feed'), findsWidgets);
          await tapShellDestination(tester, 'Campus');
          expect(_findTextInsensitive('Official Hub'), findsWidgets);

          final eventsTab = find.text('Events');
          if (eventsTab.evaluate().isNotEmpty) {
            await _scrollToAndTap(tester, eventsTab.first);
          }
          expect(find.text('Reminded'), findsWidgets);
        });
      },
    );

    testWidgets(
      'T3_13_responsive_shell_360x640_vs_600x960_at_130_percent_scale',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          for (final viewport in <Size>[
            Viewports.smallAndroid,
            Viewports.tabletAndroid,
          ]) {
            await pumpTrashlyApp(
              tester,
              initialLocation: AppRoutes.feed,
              viewport: viewport,
              textScale: 1.3,
            );

            if (viewport.width < 600.0) {
              expect(find.byType(StitchFloatingNavBar), findsOneWidget);
              expect(find.byType(NavigationRail), findsNothing);
            } else {
              expect(find.byType(NavigationRail), findsOneWidget);
              expect(find.byType(StitchFloatingNavBar), findsNothing);
            }

            for (final tab in _kShellTabs) {
              await tapShellDestination(tester, tab);
              expectNoLegacyBrandOrAiSlop(tester);
              expectSafeAreaRespected(tester);
              expectMinimumTouchTargets(tester);
            }
          }
        });
      },
    );

    testWidgets(
      'T3_14_global_rebrand_and_excluded_hidden_screens_audit',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          for (final themeMode in <ThemeMode>[ThemeMode.light, ThemeMode.dark]) {
            for (final route in _kAllCanonicalRoutes) {
              await pumpTrashlyApp(
                tester,
                initialLocation: route,
                themeMode: themeMode,
                viewport: Viewports.smallAndroid,
              );

              expectNoLegacyBrandOrAiSlop(tester);
              for (final hiddenTitle in _kExcludedHiddenTitles) {
                expect(
                  _findTextInsensitive(hiddenTitle),
                  findsNothing,
                  reason: 'Excluded hidden screen "$hiddenTitle" leaked on "$route".',
                );
              }
            }
          }

          await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.feed,
            viewport: Viewports.standardAndroid,
          );
          final navFinder = find.byType(StitchFloatingNavBar);
          expect(navFinder, findsOneWidget);
          for (final excludedTab in const <String>['Purge', 'Admin', 'Audio']) {
            expect(
              find.descendant(of: navFinder, matching: find.text(excludedTab)),
              findsNothing,
            );
            expect(
              find.descendant(
                of: navFinder,
                matching: find.bySemanticsLabel(excludedTab),
              ),
              findsNothing,
            );
          }

          for (final hiddenRoute in const <String>[
            '/midnight-purge',
            '/movie-picks',
            '/admin',
            '/audio',
            '/clout',
          ]) {
            await pumpTrashlyApp(
              tester,
              initialLocation: hiddenRoute,
              viewport: Viewports.standardAndroid,
            );
            expect(find.text('Page Not Found'), findsOneWidget);
            expect(find.text('404'), findsOneWidget);
          }
        });
      },
    );
  });
}
