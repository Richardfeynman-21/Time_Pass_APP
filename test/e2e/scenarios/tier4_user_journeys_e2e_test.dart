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

const List<String> _kAllCanonicalRoutes = <String>[
  AppRoutes.signIn,
  AppRoutes.onboardingIdentity,
  AppRoutes.feed,
  AppRoutes.feedSearch,
  AppRoutes.createPost,
  '/thread/1',
  AppRoutes.confessions,
  AppRoutes.confessionNew,
  AppRoutes.campus,
  AppRoutes.connect,
  AppRoutes.messages,
  '/chat/1/reveal',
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
    find.byType(BackButton),
    find.byKey(const ValueKey<String>('connect_back_button')),
    find.byKey(const ValueKey<String>('chat_back_button')),
    find.byTooltip('Back'),
    find.bySemanticsLabel(RegExp(r'^Back\b')),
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

Finder? _findBodyVerticalScrollable() {
  final sheets = find.byType(BottomSheet);
  if (sheets.evaluate().isNotEmpty) {
    final sheetScrollables = find.descendant(
      of: sheets.last,
      matching: find.byWidgetPredicate(
        (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
      ),
    );
    if (sheetScrollables.evaluate().isNotEmpty) {
      final targetEl = sheetScrollables.evaluate().first;
      return find.byElementPredicate((candidate) => candidate == targetEl);
    }
  }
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

Future<void> _scrollToVisible(WidgetTester tester, Finder finder) async {
  if (finder.evaluate().isEmpty) {
    final scrollable = _findBodyVerticalScrollable();
    if (scrollable != null) {
      try {
        await tester.scrollUntilVisible(
          finder,
          220.0,
          scrollable: scrollable,
        );
      } on StateError {
        try {
          await tester.scrollUntilVisible(
            finder,
            -220.0,
            scrollable: scrollable,
          );
        } on StateError {
          // Fall through to horizontal scrollable check.
        }
      }
      await pumpAndSettleBounded(tester);
    }

    if (finder.evaluate().isEmpty) {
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
  final element = finder.first.evaluate().first;
  if (tester.getCenter(finder.first).dy < 120.0 &&
      Scrollable.maybeOf(element) != null) {
    await Scrollable.ensureVisible(
      element,
      alignment: 0.35,
      duration: Duration.zero,
    );
    await pumpAndSettleBounded(tester);
  }
}

Future<void> _scrollToAndTap(WidgetTester tester, Finder finder) async {
  await _scrollToVisible(tester, finder);
  await tester.tap(finder.first);
  await pumpAndSettleBounded(tester);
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

bool _hasInteractiveAncestor(Element element, {bool excludeShellNav = false}) {
  var insideInteractive = false;
  var insideShellNav = false;
  element.visitAncestorElements((ancestor) {
    final w = ancestor.widget;
    if (excludeShellNav &&
        (w is NavigationBar ||
            w is NavigationRail ||
            w is StitchFloatingNavBar)) {
      insideShellNav = true;
      return false;
    }
    if (w is InkResponse ||
        w is GestureDetector ||
        w is ElevatedButton ||
        w is FilledButton ||
        w is TextButton ||
        w is OutlinedButton ||
        w is IconButton) {
      insideInteractive = true;
    }
    return true;
  });
  return insideInteractive && (!excludeShellNav || !insideShellNav);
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

Finder _findWhisperStartRecordButton() {
  final bySemantics = find.bySemanticsLabel(
    RegExp(r'start recording', caseSensitive: false),
  );
  if (bySemantics.evaluate().isNotEmpty) {
    return bySemantics.first;
  }

  final byMicIcon = find.byWidgetPredicate(
    (w) =>
        w is Icon &&
        (w.icon == Icons.mic ||
            w.icon == Icons.mic_none ||
            w.icon == Icons.fiber_manual_record),
  );
  for (final element in byMicIcon.evaluate()) {
    if (_hasInteractiveAncestor(element)) {
      return find.byWidget(element.widget);
    }
  }

  final byText = _findTextInsensitive('Record');
  for (final element in byText.evaluate()) {
    if (_hasInteractiveAncestor(element)) {
      return find.byWidget(element.widget);
    }
  }

  return find.byWidgetPredicate((_) => false);
}

Finder _findWhisperStopRecordButton() {
  final bySemantics = find.bySemanticsLabel(
    RegExp(r'stop recording', caseSensitive: false),
  );
  if (bySemantics.evaluate().isNotEmpty) {
    return bySemantics.first;
  }

  final byStopIcon = find.byWidgetPredicate(
    (w) =>
        w is Icon &&
        (w.icon == Icons.stop ||
            w.icon == Icons.stop_rounded ||
            w.icon == Icons.stop_circle),
  );
  for (final element in byStopIcon.evaluate()) {
    if (_hasInteractiveAncestor(element)) {
      return find.byWidget(element.widget);
    }
  }

  return find.byWidgetPredicate((_) => false);
}

Finder _findInteractiveExactText(String label) {
  return find.byElementPredicate((element) {
    final w = element.widget;
    if (w is! Text) return false;
    final value = w.data ?? w.textSpan?.toPlainText() ?? '';
    return value == label &&
        _hasInteractiveAncestor(element, excludeShellNav: true);
  });
}

Finder _findInteractiveButtonInSheet(List<String> candidates) {
  final sheet = find.byType(BottomSheet);
  final scope = sheet.evaluate().isNotEmpty ? sheet.last : null;

  for (final candidate in candidates) {
    final exact = scope != null
        ? find.descendant(of: scope, matching: find.text(candidate))
        : find.text(candidate);
    if (exact.evaluate().any(_hasInteractiveAncestor)) {
      final activeSheet = find.byType(BottomSheet);
      final matcher = find.byElementPredicate(
        (el) =>
            el.widget is Text &&
            ((el.widget as Text).data ??
                    (el.widget as Text).textSpan?.toPlainText() ??
                    '') ==
                candidate &&
            _hasInteractiveAncestor(el),
      );
      return activeSheet.evaluate().isNotEmpty
          ? find.descendant(of: activeSheet.last, matching: matcher)
          : matcher;
    }
  }

  for (final candidate in candidates) {
    final regex = RegExp(RegExp.escape(candidate), caseSensitive: false);
    final partial = scope != null
        ? find.descendant(
            of: scope,
            matching: find.textContaining(regex),
          )
        : find.textContaining(regex);
    if (partial.evaluate().any(_hasInteractiveAncestor)) {
      final activeSheet = find.byType(BottomSheet);
      final matcher = find.byElementPredicate(
        (el) =>
            el.widget is Text &&
            regex.hasMatch(
              (el.widget as Text).data ??
                  (el.widget as Text).textSpan?.toPlainText() ??
                  '',
            ) &&
            _hasInteractiveAncestor(el),
      );
      return activeSheet.evaluate().isNotEmpty
          ? find.descendant(of: activeSheet.last, matching: matcher)
          : matcher;
    }
  }

  return find.byWidgetPredicate((_) => false);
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

  final keywordRegex = RegExp(
    'discover|match deck|campus connect|match|swipe|deck',
    caseSensitive: false,
  );
  return find.byElementPredicate((element) {
    final w = element.widget;
    if (w is! Text) return false;
    final value = w.data ?? w.textSpan?.toPlainText() ?? '';
    return keywordRegex.hasMatch(value) &&
        _hasInteractiveAncestor(element, excludeShellNav: true);
  });
}

Future<void> _openMutualRevealSheet(WidgetTester tester) async {
  final moreButton = find.byWidgetPredicate(
    (w) =>
        w is Icon && (w.icon == Icons.more_horiz || w.icon == Icons.more_vert),
  );
  expect(moreButton, findsWidgets);
  await _scrollToAndTap(tester, moreButton.first);

  final mutualRevealItem = find.text('Mutual Reveal');
  expect(mutualRevealItem, findsOneWidget);
  await tester.tap(mutualRevealItem);
  await pumpAndSettleBounded(tester);
}

void main() {
  ensureE2eEnvironment();

  group('Tier 4: Real-World End-to-End User Journeys', () {
    testWidgets(
      'T4_01_student_onboarding_to_first_thread_participation',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          final router = await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.signIn,
            viewport: Viewports.standardAndroid,
          );

          expect(_findTextInsensitive('Students'), findsWidgets);
          expect(_findTextInsensitive('@student.nitw.ac.in'), findsWidgets);
          expectNoLegacyBrandOrAiSlop(tester);

          final googleCta = _findFirstMatchingText(const <String>[
            'Continue with NITW Google',
            'Continue with Google',
          ]);
          await _scrollToAndTap(tester, googleCta);
          expect(
            router.routeInformationProvider.value.uri.path,
            AppRoutes.onboardingIdentity,
          );

          await _scrollToAndTap(tester, _findTextInsensitive('@mess_critic'));
          expect(_findTextInsensitive('Available'), findsWidgets);
          await _scrollToAndTap(tester, _findTextInsensitive('Enter Campus'));

          expect(
            router.routeInformationProvider.value.uri.path,
            AppRoutes.feed,
          );
          expect(find.byType(StitchFloatingNavBar), findsOneWidget);

          // Like a feed post before drilling into its thread detail.
          final likeIcon = find.byIcon(Icons.favorite_border);
          expect(likeIcon, findsWidgets);
          await _scrollToAndTap(tester, likeIcon.first);
          expect(find.byIcon(Icons.favorite), findsWidgets);

          final postCardTarget = _findFirstMatchingText(const <String>[
            '1.8K mess dosa',
            '@velvet_chai',
          ]);
          await _scrollToAndTap(tester, postCardTarget);

          expect(
            router.routeInformationProvider.value.uri.path,
            startsWith('/thread/'),
          );
          expect(_findTextInsensitive('@velvet_chai'), findsWidgets);

          final beforeReplies = _readResponsesCount(tester);

          final replyField = find.byType(TextField).last;
          await tester.ensureVisible(replyField);
          await tester.enterText(
            replyField,
            'Totally agree, chutney makes it elite',
          );
          await pumpAndSettleBounded(tester);

          final sendButton = _findReplyOrChatSendButton();
          await _scrollToAndTap(tester, sendButton);

          final afterReplies = _readResponsesCount(tester);
          expect(afterReplies, beforeReplies + 1);
          await _scrollToVisible(
            tester,
            find.textContaining('Totally agree, chutney makes it elite'),
          );

          await _scrollToAndTap(tester, _findBackControl());
          expect(
            router.routeInformationProvider.value.uri.path,
            AppRoutes.feed,
          );
          expectNoLegacyBrandOrAiSlop(tester);
          expectSafeAreaRespected(tester);
          expectMinimumTouchTargets(tester);
        });
      },
    );

    testWidgets(
      'T4_02_feed_search_hygiene_and_topic_exploration',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          final router = await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.feed,
            viewport: Viewports.standardAndroid,
          );

          await _scrollToAndTap(tester, find.byIcon(Icons.search).first);
          expect(
            router.routeInformationProvider.value.uri.path,
            AppRoutes.feedSearch,
          );
          expect(_findTextInsensitive('Recent Searches'), findsWidgets);

          // Remove all recent searches cleanly and verify section hides.
          await _scrollToAndTap(tester, _findTextInsensitive('Clear All'));
          expect(_findTextInsensitive('Recent Searches'), findsNothing);
          expect(_findTextInsensitive('Clear All'), findsNothing);

          // Query with zero matches renders graceful empty-search state.
          final searchInput = find.byType(TextField).first;
          await tester.ensureVisible(searchInput);
          await tester.enterText(searchInput, 'zzzz_nonexistent_topic_999');
          await pumpAndSettleBounded(tester);
          expectNoLegacyBrandOrAiSlop(tester);

          // Clear query, then search a matching topic and explore a thread.
          final clearButton = find.byTooltip('Clear text').evaluate().isNotEmpty
              ? find.byTooltip('Clear text').first
              : find.byIcon(Icons.close).first;
          await _scrollToAndTap(tester, clearButton);

          await tester.enterText(searchInput, 'dosa');
          await pumpAndSettleBounded(tester);

          final matchingTopic = _findFirstMatchingText(const <String>[
            '1.8K',
            'dosa',
            '@velvet_chai',
            '#18KMess',
          ]);
          await _scrollToAndTap(tester, matchingTopic);

          expectNoLegacyBrandOrAiSlop(tester);
          expectSafeAreaRespected(tester);

          // Navigate back cleanly to /feed.
          while (router.routeInformationProvider.value.uri.path != AppRoutes.feed) {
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
      'T4_03_whisper_tape_recording_and_anti_doxx_confession_flow',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          final router = await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.createPost,
            viewport: Viewports.standardAndroid,
          );

          expect(_findTextInsensitive('New Post'), findsWidgets);

          final audioToggle = find.bySemanticsLabel('Record audio');
          await _scrollToAndTap(tester, audioToggle);

          // Select voice modulation mask and record for 2s without audio plugin crashes.
          await _scrollToVisible(
            tester,
            find.textContaining('Record a Whisper Tape'),
          );
          await _scrollToAndTap(tester, _findTextInsensitive('Deep Shadow'));
          final recordButton = _findWhisperStartRecordButton();
          await _scrollToVisible(tester, recordButton);
          await tester.tap(recordButton);
          await tester.pump(const Duration(seconds: 1));

          // Confirm recording actually started before advancing and stopping.
          expect(
            find.textContaining(RegExp(r'0?0:01|Recording', caseSensitive: false)),
            findsWidgets,
            reason: 'Whisper recorder must actively start and advance timer.',
          );
          final stopButton = _findWhisperStopRecordButton();
          expect(stopButton, findsWidgets);

          await tester.pump(const Duration(seconds: 1));
          expect(
            find.textContaining(RegExp(r'0?0:02')),
            findsWidgets,
          );

          await _scrollToVisible(tester, stopButton);
          await tester.tap(stopButton);
          await pumpAndSettleBounded(tester);
          expect(_findTextInsensitive('Ready to post'), findsWidgets);

          // Switch to Confess tab via feed and exercise anti-doxx validation + clue publish.
          await tester.tap(find.bySemanticsLabel('Close composer'));
          await pumpAndSettleBounded(tester);
          await tapShellDestination(tester, 'Confess');
          expect(_findTextInsensitive('Guess Who'), findsWidgets);

          final postButton = _findInteractiveExactText('Post');
          await _scrollToAndTap(tester, postButton);
          expect(
            router.routeInformationProvider.value.uri.path,
            AppRoutes.confessionNew,
          );
          expect(find.text('New Confession'), findsOneWidget);

          final bodyField = find.byKey(
            const ValueKey<String>('new_confession_body_field'),
          );
          expect(bodyField, findsOneWidget);

          // Toggle off "Post without clues" and add a custom clue before testing anti-doxx.
          final cluesSwitch = find.byType(Switch);
          expect(cluesSwitch, findsOneWidget);
          await _scrollToAndTap(tester, cluesSwitch);

          final addClueButton = find.text('Add a clue');
          await _scrollToAndTap(tester, addClueButton);

          final clueField = find.byKey(
            const ValueKey<String>('custom_clue_field_0'),
          );
          expect(clueField, findsOneWidget);
          await tester.ensureVisible(clueField);
          await tester.enterText(clueField, '1.8K · CSE');
          await pumpAndSettleBounded(tester);

          await tester.ensureVisible(bodyField);
          await tester.enterText(
            bodyField,
            'Call me at 9876543210 or 22CSB0A12',
          );
          await pumpAndSettleBounded(tester);

          final publishButton = find.text('Publish').first;
          await _scrollToAndTap(tester, publishButton);

          // Anti-doxx protection must block submission and show privacy error.
          expect(find.text('New Confession'), findsOneWidget);
          expect(
            router.routeInformationProvider.value.uri.path,
            AppRoutes.confessionNew,
          );
          expect(
            find.textContaining(
              RegExp('blocked|privacy|phone|roll', caseSensitive: false),
            ),
            findsWidgets,
          );

          // Enter valid anonymous confession and publish cleanly.
          await tester.ensureVisible(bodyField);
          await tester.enterText(
            bodyField,
            'Heard acoustic guitar on 1.8K terrace at midnight',
          );
          await pumpAndSettleBounded(tester);
          await _scrollToAndTap(tester, publishButton);

          expect(find.text('New Confession'), findsNothing);
          expect(
            router.routeInformationProvider.value.uri.path,
            AppRoutes.confessions,
          );
          expect(
            find.textContaining('Heard acoustic guitar on 1.8K terrace at midnight'),
            findsWidgets,
          );
          expect(find.textContaining('1.8K · CSE'), findsWidgets);
          expect(find.textContaining('9876543210'), findsNothing);
          expect(find.textContaining('22CSB0A12'), findsNothing);
          expectNoLegacyBrandOrAiSlop(tester);
        });
      },
    );

    testWidgets(
      'T4_04_campus_hub_event_reminder_and_alumni_opportunities_flow',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.campus,
            viewport: Viewports.standardAndroid,
          );

          expect(_findTextInsensitive('Official Hub'), findsWidgets);
          await _scrollToAndTap(tester, find.text('Add Reminder'));
          expect(find.text('Reminded'), findsWidgets);

          await _scrollToAndTap(tester, _findTextInsensitive('Ask Alumni'));
          expectNoLegacyBrandOrAiSlop(tester);

          await _scrollToAndTap(tester, _findTextInsensitive('Opportunities'));
          expectNoLegacyBrandOrAiSlop(tester);

          await _scrollToAndTap(tester, find.text('Events'));
          expect(find.text('Reminded'), findsWidgets);

          // Switch to Feed, compose a new post via '+' FAB, and confirm Campus state holds.
          await tapShellDestination(tester, 'Feed');
          final fab = find.byType(FloatingActionButton);
          expect(fab, findsOneWidget);
          await _scrollToAndTap(tester, fab);
          expect(find.text('New Post'), findsOneWidget);

          final submitPost = find.text('Post');
          // Empty post submission must be blocked (stays on NewPostScreen).
          await _scrollToAndTap(tester, submitPost);
          expect(find.text('New Post'), findsOneWidget);

          final composeField = find.byType(TextField).first;
          expect(composeField, findsOneWidget);
          await tester.ensureVisible(composeField);
          await tester.enterText(
            composeField,
            'See everyone at Hackathon 2026 this Saturday!',
          );
          await pumpAndSettleBounded(tester);

          await _scrollToAndTap(tester, submitPost);
          expect(find.text('New Post'), findsNothing);

          expect(
            find.textContaining('See everyone at Hackathon 2026 this Saturday!'),
            findsWidgets,
          );

          await tester.pump(const Duration(milliseconds: 2400));
          await pumpAndSettleBounded(tester);

          await tapShellDestination(tester, 'Campus');
          expect(find.text('Reminded'), findsWidgets);
        });
      },
    );

    testWidgets(
      'T4_05_connect_match_swipe_to_messages_and_double_blind_reveal',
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
          expect(_findTextInsensitive('@coffee_at_2am'), findsWidgets);

          // Exercise Pass and Like actions cleanly (Wave removed).
          expect(
            find.byKey(const ValueKey<String>('connect_wave_button')),
            findsNothing,
          );

          final passFinder = find.byIcon(Icons.close).evaluate().isNotEmpty
              ? find.byIcon(Icons.close).first
              : _findTextInsensitive('Pass').first;
          await _scrollToAndTap(tester, passFinder);

          final likeFinder = find.byIcon(Icons.favorite).evaluate().isNotEmpty
              ? find.byIcon(Icons.favorite).first
              : _findTextInsensitive('Like').first;
          await _scrollToAndTap(tester, likeFinder);

          // Return to Messages inbox and open 1-on-1 encrypted chat.
          await _scrollToAndTap(tester, _findBackControl());
          expect(
            router.routeInformationProvider.value.uri.path,
            AppRoutes.messages,
          );

          await _scrollToAndTap(tester, _findTextInsensitive('@coffee_at_2am'));
          expect(
            router.routeInformationProvider.value.uri.path,
            startsWith('/chat/'),
          );

          // Verify Stay Anonymous closes modal without leaking real PII.
          final stayAnonymous = _findTextInsensitive('Stay Anonymous');
          if (stayAnonymous.evaluate().isNotEmpty) {
            await _scrollToAndTap(tester, stayAnonymous);
          }

          final messageInput = find.byType(TextField).last;
          await tester.ensureVisible(messageInput);
          await tester.enterText(messageInput, 'Loved Severance too!');
          await pumpAndSettleBounded(tester);

          final sendButton = _findReplyOrChatSendButton();
          await _scrollToAndTap(tester, sendButton);
          expect(
            find.descendant(
              of: find.byWidgetPredicate(
                (w) => w.runtimeType.toString() == 'ChatBubble',
              ),
              matching: find.textContaining('Loved Severance too!'),
            ),
            findsOneWidget,
          );

          // Open Mutual Reveal modal via more_horiz -> Mutual Reveal and verify Stay Anonymous + double-blind consent.
          await _openMutualRevealSheet(tester);
          expect(_findTextInsensitive('Reveal Real Identity?'), findsWidgets);

          await _scrollToAndTap(tester, _findTextInsensitive('Stay Anonymous'));
          expect(_findTextInsensitive('Reveal Real Identity?'), findsNothing);
          expect(find.textContaining('Ananya S.'), findsNothing);

          await _openMutualRevealSheet(tester);
          expect(_findTextInsensitive('Reveal Real Identity?'), findsWidgets);

          final requestReveal = _findInteractiveButtonInSheet(const <String>[
            'Request Mutual Reveal',
          ]);
          await _scrollToAndTap(tester, requestReveal);
          expect(_findTextInsensitive('Request Dispatched'), findsWidgets);
          expect(find.textContaining('Ananya S.'), findsNothing);
          expect(find.textContaining('Identity Revealed:'), findsNothing);

          final returnToChat = _findInteractiveButtonInSheet(const <String>[
            'Return to Conversation',
          ]);
          await _scrollToAndTap(tester, returnToChat);

          await _scrollToAndTap(tester, _findBackControl());
          expect(
            router.routeInformationProvider.value.uri.path,
            AppRoutes.messages,
          );
          expectNoLegacyBrandOrAiSlop(tester);
        });
      },
    );

    testWidgets(
      'T4_06_amoled_dark_mode_compact_android_accessibility_journey',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          for (final route in _kAllCanonicalRoutes) {
            await pumpTrashlyApp(
              tester,
              initialLocation: route,
              themeMode: ThemeMode.dark,
              viewport: Viewports.smallAndroid,
              textScale: 1.3,
            );

            expectThemeApplied(tester, Brightness.dark);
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

          // Verify 300dp keyboard inset handling at 360x640 + 1.3x scale on input routes.
          for (final route in const <String>[
            AppRoutes.onboardingIdentity,
            AppRoutes.feedSearch,
            '/thread/1',
            '/chat/1/reveal',
          ]) {
            await pumpTrashlyApp(
              tester,
              initialLocation: route,
              themeMode: ThemeMode.dark,
              viewport: Viewports.smallAndroid,
              textScale: 1.3,
            );

            final stayAnon = _findTextInsensitive('Stay Anonymous');
            if (stayAnon.evaluate().isNotEmpty) {
              await _scrollToAndTap(tester, stayAnon);
            }

            final fields = find.byType(TextField);
            expect(fields, findsWidgets);
            await expectKeyboardInsetHandled(tester, fields.last);
          }
        });
      },
    );

    testWidgets(
      'T4_07_alumni_portal_sign_in_to_campus_opportunities_journey',
      (tester) async {
        await guardFlutterErrors(tester, () async {
          final router = await pumpTrashlyApp(
            tester,
            initialLocation: AppRoutes.signIn,
            viewport: Viewports.standardAndroid,
          );

          await _scrollToAndTap(tester, _findTextInsensitive('Alumni'));
          expect(
            _findTextInsensitive('Alumni login is coming soon'),
            findsWidgets,
          );
          await _scrollToAndTap(tester, _findTextInsensitive('Students'));
          await _scrollToAndTap(
            tester,
            _findTextInsensitive('Continue with NITW Google'),
          );

          expect(
            router.routeInformationProvider.value.uri.path,
            AppRoutes.onboardingIdentity,
          );

          // Lower-bound 3-char handle validation check (wait for 350ms debounce timer).
          final handleField = find.byType(TextField).first;
          await tester.ensureVisible(handleField);
          await tester.enterText(handleField, 'nit');
          await tester.pump(const Duration(milliseconds: 420));
          await pumpAndSettleBounded(tester);
          expect(_findTextInsensitive('Available'), findsWidgets);

          await _scrollToAndTap(tester, _findTextInsensitive('Enter Campus'));
          expect(
            router.routeInformationProvider.value.uri.path,
            AppRoutes.feed,
          );

          await tapShellDestination(tester, 'Campus');
          expect(_findTextInsensitive('Official Hub'), findsWidgets);

          await _scrollToAndTap(tester, _findTextInsensitive('Ask Alumni'));
          await _scrollToAndTap(tester, _findTextInsensitive('Opportunities'));

          expectNoLegacyBrandOrAiSlop(tester);
          expectSafeAreaRespected(tester);
          expectMinimumTouchTargets(tester);
        });
      },
    );
  });
}
