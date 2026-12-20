import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trashly/core/theme/app_theme.dart';
import 'package:trashly/core/widgets/trashly_button.dart';
import 'package:trashly/core/widgets/trashly_icon_button.dart';
import 'package:trashly/core/widgets/trashly_shell_scaffold.dart';
import 'package:trashly/features/confessions/domain/models/confession_models.dart';
import 'package:trashly/features/confessions/presentation/screens/guess_who_screen.dart';
import 'package:trashly/features/confessions/presentation/widgets/confession_card.dart';
import 'package:trashly/features/confessions/presentation/widgets/confession_glass_style.dart';

import '../../../helpers/fake_api_client.dart';

Future<void> _pumpGuessWhoScreen(
  WidgetTester tester, {
  Size viewport = const Size(360, 640),
  ThemeMode themeMode = ThemeMode.light,
  double textScale = 1.0,
  double viewInsetsBottom = 0.0,
  EdgeInsets viewPadding = EdgeInsets.zero,
  bool wrapInShell = false,
}) async {
  tester.view.physicalSize = viewport;
  tester.view.devicePixelRatio = 1.0;
  tester.view.viewPadding = FakeViewPadding(
    top: viewPadding.top,
    bottom: viewPadding.bottom,
    left: viewPadding.left,
    right: viewPadding.right,
  );
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
    tester.view.resetViewPadding();
  });

  final Widget screen = wrapInShell
      ? TrashlyShellScaffold(
          selectedIndex: 1,
          onDestinationSelected: (_) {},
          title: 'Guess Who',
          body: const GuessWhoScreen(),
        )
      : const GuessWhoScreen();

  final backend = TestBackendBundle();
  await tester.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
      overrides: backend.overrides,
      child: MaterialApp(
        theme: TrashlyTheme.light,
        darkTheme: TrashlyTheme.dark,
        themeMode: themeMode,
        builder: (context, child) {
          final mq = MediaQuery.of(context);
          return MediaQuery(
            data: mq.copyWith(
              textScaler: TextScaler.linear(textScale),
              viewInsets: EdgeInsets.only(bottom: viewInsetsBottom),
            ),
            child: child!,
          );
        },
        home: screen,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('GuessWhoScreen layout, themes, a11y & de-slop', () {
    testWidgets(
      'renders cleanly without overflow across 360x640, 412x915, 600x960 in light/dark and 1.3x/1.5x scale',
      (tester) async {
        for (final viewport in <Size>[
          const Size(360, 640),
          const Size(412, 915),
          const Size(600, 960),
        ]) {
          for (final mode in <ThemeMode>[ThemeMode.light, ThemeMode.dark]) {
            for (final scale in <double>[1.3, 1.5]) {
              final errors = <FlutterErrorDetails>[];
              final prevOnError = FlutterError.onError;
              FlutterError.onError = errors.add;
              try {
                await _pumpGuessWhoScreen(
                  tester,
                  viewport: viewport,
                  themeMode: mode,
                  textScale: scale,
                  viewPadding: const EdgeInsets.only(top: 24, bottom: 24),
                );
              } finally {
                FlutterError.onError = prevOnError;
              }

              expect(
                errors,
                isEmpty,
                reason:
                    'Viewport $viewport $mode scale=$scale: ${errors.map((e) => e.toString()).join('\n')}',
              );
              expect(find.byType(SafeArea), findsWidgets);
              expect(find.text('Confessions'), findsOneWidget);
              expect(find.byType(FloatingActionButton), findsOneWidget);
              expect(find.byType(ConfessionCard), findsWidgets);
              expect(find.byType(AppBar), findsNothing);
              expect(find.byType(NavigationBar), findsNothing);
              expect(find.byIcon(Icons.arrow_back), findsNothing);
              expect(find.byIcon(Icons.arrow_back_ios_new), findsNothing);
              expect(tester.takeException(), isNull);
            }
          }
        }
      },
    );

    testWidgets('contains zero banned AI-slop, BoxShadow, or TimePass strings',
        (tester) async {
      await _pumpGuessWhoScreen(tester);

      const bannedSubstrings = <String>[
        'TimePass',
        'Time pass',
        '9:41',
        'Clue registered! Clout score +10.',
        'Campus Decryption Pool',
        'Cryptographically sealed',
        'Anti-doxx system',
      ];

      final allTexts = tester
          .widgetList<Text>(find.byType(Text))
          .map((t) => t.data ?? '')
          .join('\n');

      for (final banned in bannedSubstrings) {
        expect(
          allTexts.toLowerCase().contains(banned.toLowerCase()),
          isFalse,
          reason: 'Found banned string "$banned" in GuessWhoScreen',
        );
      }

      // Ensure planar zero-BoxShadow styling across all DecoratedBox/Container.
      for (final decorated
          in tester.widgetList<DecoratedBox>(find.byType(DecoratedBox))) {
        final decoration = decorated.decoration;
        if (decoration is BoxDecoration) {
          expect(
            decoration.boxShadow == null || decoration.boxShadow!.isEmpty,
            isTrue,
            reason: 'Found non-planar BoxShadow in GuessWhoScreen',
          );
        }
      }
    });

    testWidgets('all interactive buttons meet >= 48x48dp target size',
        (tester) async {
      await _pumpGuessWhoScreen(tester, viewport: const Size(360, 640));

      final buttons = tester.widgetList<TrashlyButton>(
        find.byType(TrashlyButton),
      );
      expect(buttons.length, greaterThanOrEqualTo(2));

      for (final buttonElement in find.byType(TrashlyButton).evaluate()) {
        final box = buttonElement.renderObject! as RenderBox;
        expect(box.size.width, greaterThanOrEqualTo(48.0));
        expect(box.size.height, greaterThanOrEqualTo(48.0));
      }

      final fabBox = tester.renderObject<RenderBox>(
        find.byType(FloatingActionButton),
      );
      expect(fabBox.size.width, greaterThanOrEqualTo(48.0));
      expect(fabBox.size.height, greaterThanOrEqualTo(48.0));

      // Also verify icon buttons in the composer sheet meet >= 48x48dp.
      await tester.tap(find.byType(FloatingActionButton));
      await tester.pumpAndSettle();

      for (final iconButtonElement
          in find.byType(TrashlyIconButton).evaluate()) {
        final box = iconButtonElement.renderObject! as RenderBox;
        expect(box.size.width, greaterThanOrEqualTo(48.0));
        expect(box.size.height, greaterThanOrEqualTo(48.0));
      }
    });
  });

  group('GuessWhoScreen interactions', () {
    testWidgets(
      'inline Drop a guess drawer handles keyboard inset, blocks empty guess, submits guess, updates count and Inspect sheet',
      (tester) async {
        await _pumpGuessWhoScreen(
          tester,
          viewport: const Size(360, 640),
          viewInsetsBottom: 300,
        );

        expect(find.text('19 guesses dropped'), findsOneWidget);

        // Verify View replies and Reply stay side by side on 360dp width.
        final viewRepliesRect = tester.getRect(find.text('View replies').first);
        final replyRect = tester.getRect(find.text('Reply').first);
        expect(
          (viewRepliesRect.center.dy - replyRect.center.dy).abs(),
          lessThan(4.0),
        );
        expect(viewRepliesRect.right, lessThan(replyRect.left));

        await Scrollable.ensureVisible(
          tester.element(find.text('Reply').first),
          alignment: 0.5,
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Reply').first);
        await tester.pumpAndSettle();

        expect(find.text('Send'), findsOneWidget);
        expect(tester.takeException(), isNull);

        // Empty/whitespace guess is blocked cleanly.
        await tester.enterText(
          find.byKey(const ValueKey<String>('inline_guess_field_conf_204')),
          '   ',
        );
        await tester.pump();
        await Scrollable.ensureVisible(
          tester.element(find.text('Send')),
          alignment: 0.5,
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Send'));
        await tester.pumpAndSettle();

        expect(find.text('19 guesses dropped'), findsOneWidget);
        expect(find.text('Enter a guess before sending.'), findsOneWidget);

        // Valid guess increments count and appears in Inspect sheet.
        await tester.enterText(
          find.byKey(const ValueKey<String>('inline_guess_field_conf_204')),
          'Aditi from CSE?',
        );
        await tester.pump();

        await Scrollable.ensureVisible(
          tester.element(find.text('Send')),
          alignment: 0.5,
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Send'));
        await tester.pumpAndSettle();

        expect(find.text('20 guesses dropped'), findsOneWidget);
        expect(find.textContaining('Clout score +10'), findsNothing);
        expect(tester.takeException(), isNull);

        await tester.ensureVisible(find.text('View replies').first);
        await tester.pumpAndSettle();
        await tester.tap(find.text('View replies').first);
        await tester.pumpAndSettle();

        expect(find.text('Guesses'), findsOneWidget);
        expect(find.text('20'), findsOneWidget);
        await tester.scrollUntilVisible(
          find.textContaining('Aditi from CSE?'),
          120,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.textContaining('Aditi from CSE?'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'View guesses screen opens for card #202 and shows seeded guesses',
      (tester) async {
        await _pumpGuessWhoScreen(tester, viewport: const Size(412, 915));

        final viewRepliesButtons = find.text('View replies');
        await tester.ensureVisible(viewRepliesButtons.at(1));
        await tester.pumpAndSettle();
        await tester.tap(viewRepliesButtons.at(1));
        await tester.pumpAndSettle();

        expect(find.text('Guesses'), findsOneWidget);
        expect(find.text('8'), findsOneWidget);
        expect(
          find.textContaining('Guitarist from 4th floor wing C?'),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'close composer discards draft without publishing',
      (tester) async {
        await _pumpGuessWhoScreen(tester, viewport: const Size(360, 640));

        await tester.tap(find.byType(FloatingActionButton));
        await tester.pumpAndSettle();

        expect(find.text('Post confession'), findsWidgets);
        await tester.enterText(
          find.byKey(const ValueKey<String>('new_confession_body_field')),
          'Unsaved confession draft',
        );
        await tester.pump();

        await tester.tap(find.byIcon(Icons.close));
        await tester.pumpAndSettle();

        expect(find.text('Post confession'), findsNothing);
        expect(find.text('#306'), findsNothing);
        expect(find.textContaining('Unsaved confession draft'), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'New Confession composer handles keyboard inset, blocks empty/phone/roll IDs, and publishes new card with custom clues',
      (tester) async {
        await _pumpGuessWhoScreen(
          tester,
          viewport: const Size(360, 640),
          viewInsetsBottom: 300,
        );

        await tester.tap(find.byType(FloatingActionButton));
        await tester.pumpAndSettle();

        expect(find.text('Post confession'), findsWidgets);
        expect(tester.takeException(), isNull);

        // Attempt empty submit
        await tester.ensureVisible(
          find.widgetWithText(TrashlyButton, 'Post confession'),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(TrashlyButton, 'Post confession'));
        await tester.pumpAndSettle();

        expect(find.text('Post confession'), findsWidgets);
        expect(
          find.text('Please write your confession before publishing.'),
          findsOneWidget,
        );

        // Attempt phone number rejection
        await tester.enterText(
          find.byKey(const ValueKey<String>('new_confession_body_field')),
          'Call 9876543210 if you see this',
        );
        await tester.pumpAndSettle();

        await tester.ensureVisible(
          find.widgetWithText(TrashlyButton, 'Post confession'),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(TrashlyButton, 'Post confession'));
        await tester.pumpAndSettle();

        expect(find.text('Post confession'), findsWidgets);
        expect(
          find.text('Phone numbers are blocked for privacy.'),
          findsOneWidget,
        );

        // Attempt roll ID rejection
        await tester.enterText(
          find.byKey(const ValueKey<String>('new_confession_body_field')),
          'Shoutout to 21CSB0A12 from robotics club',
        );
        await tester.pumpAndSettle();

        await tester.ensureVisible(
          find.widgetWithText(TrashlyButton, 'Post confession'),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(TrashlyButton, 'Post confession'));
        await tester.pumpAndSettle();

        expect(find.text('Post confession'), findsWidgets);
        expect(
          find.text('Student roll IDs are blocked for privacy.'),
          findsOneWidget,
        );

        // Select custom title and toggle off "Post without clues" + add custom clue.
        final titleFieldFinder = find.byKey(
          const ValueKey<String>('new_confession_title_field'),
        );
        await tester.ensureVisible(titleFieldFinder);
        await tester.pumpAndSettle();
        await tester.enterText(titleFieldFinder, 'Studio note');
        await tester.pumpAndSettle();
        // Unfocus title field before scrolling down so EditableText does not
        // scroll back up to keep caret visible while toggling Switch below.
        FocusManager.instance.primaryFocus?.unfocus();
        await tester.pumpAndSettle();

        await tester.ensureVisible(find.byType(Switch));
        await tester.pumpAndSettle();
        await tester.tap(find.byType(Switch));
        await tester.pumpAndSettle();

        await tester.ensureVisible(find.text('Add a clue'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Add a clue'));
        await tester.pumpAndSettle();

        final bodyFieldFinder = find.byKey(
          const ValueKey<String>('new_confession_body_field'),
        );
        await tester.ensureVisible(bodyFieldFinder);
        await tester.pumpAndSettle();
        await tester.enterText(
          bodyFieldFinder,
          'Whoever left a sketchbook near the studio bench, it is safe at reception.',
        );
        await tester.pumpAndSettle();
        FocusManager.instance.primaryFocus?.unfocus();
        await tester.pumpAndSettle();

        final clueFieldFinder = find.byKey(
          const ValueKey<String>('custom_clue_field_0'),
        );
        await tester.ensureVisible(clueFieldFinder);
        await tester.pumpAndSettle();
        await tester.enterText(clueFieldFinder, 'Starts with R');
        await tester.pumpAndSettle();

        await tester.ensureVisible(
          find.widgetWithText(TrashlyButton, 'Post confession'),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(TrashlyButton, 'Post confession'));
        await tester.pumpAndSettle();

        expect(find.text('Post confession'), findsNothing);
        expect(find.text('#306'), findsOneWidget);
        expect(find.text('Studio note'), findsOneWidget);
        expect(
          find.textContaining('sketchbook near the studio bench'),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'inline Drop a guess drawer renders without overflow across 360x640, 412x915, 600x960 at 1.3x/1.5x (standalone & shell, light & dark)',
      (tester) async {
        for (final viewport in <Size>[
          const Size(360, 640),
          const Size(412, 915),
          const Size(600, 960),
        ]) {
          for (final scale in <double>[1.3, 1.5]) {
            for (final mode in <ThemeMode>[ThemeMode.light, ThemeMode.dark]) {
              for (final wrapInShell in <bool>[false, true]) {
                final errors = <FlutterErrorDetails>[];
                final prevOnError = FlutterError.onError;
                FlutterError.onError = errors.add;
                try {
                  await _pumpGuessWhoScreen(
                    tester,
                    viewport: viewport,
                    themeMode: mode,
                    textScale: scale,
                    wrapInShell: wrapInShell,
                    viewPadding: const EdgeInsets.only(top: 24, bottom: 24),
                  );

                  await Scrollable.ensureVisible(
                    tester.element(find.text('Reply').first),
                    alignment: 0.5,
                  );
                  await tester.pumpAndSettle();
                  await tester.tap(find.text('Reply').first);
                  await tester.pumpAndSettle();
                } finally {
                  FlutterError.onError = prevOnError;
                }

                expect(
                  errors,
                  isEmpty,
                  reason:
                      'Inline drawer $viewport scale=$scale $mode shell=$wrapInShell: ${errors.map((e) => e.toString()).join('\n')}',
                );
                expect(find.text('YOUR ANONYMIZED GUESS'), findsOneWidget);
                expect(
                  find.text('Masked with auto-assigned alias'),
                  findsOneWidget,
                );
                final aliasText = tester.widget<Text>(
                  find.text('Masked with auto-assigned alias'),
                );
                expect(aliasText.overflow, isNot(TextOverflow.ellipsis));
                expect(tester.takeException(), isNull);
              }
            }
          }
        }
      },
    );

    testWidgets(
      'NewConfessionScreen renders without overflow at 360x640 1.5x with keyboard inset and blocks clue-field doxxing',
      (tester) async {
        for (final mode in <ThemeMode>[ThemeMode.light, ThemeMode.dark]) {
          final errors = <FlutterErrorDetails>[];
          final prevOnError = FlutterError.onError;
          FlutterError.onError = errors.add;
          try {
            await _pumpGuessWhoScreen(
              tester,
              viewport: const Size(360, 640),
              themeMode: mode,
              textScale: 1.5,
              viewInsetsBottom: 300,
            );

            await tester.tap(find.byType(FloatingActionButton));
            await tester.pumpAndSettle();
          } finally {
            FlutterError.onError = prevOnError;
          }

          expect(
            errors,
            isEmpty,
            reason:
                'NewConfessionScreen 360x640 1.5x $mode: ${errors.map((e) => e.toString()).join('\n')}',
          );
          expect(find.text('Posted anonymously'), findsOneWidget);
          expect(
            find.widgetWithText(TrashlyButton, 'Post confession'),
            findsOneWidget,
          );
          expect(tester.takeException(), isNull);

          // Toggle off "Post without clues" and add 2 custom clue rows.
          await tester.ensureVisible(find.byType(Switch));
          await tester.pumpAndSettle();
          await tester.tap(find.byType(Switch));
          await tester.pumpAndSettle();

          await tester.ensureVisible(find.text('Add a clue'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Add a clue'));
          await tester.pumpAndSettle();
          await tester.ensureVisible(find.text('Add a clue'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Add a clue'));
          await tester.pumpAndSettle();

          // Verify custom clue fields reject phone & roll IDs in UI.
          await tester.enterText(
            find.byKey(const ValueKey<String>('new_confession_body_field')),
            'Saw you near the library steps today.',
          );
          await tester.enterText(
            find.byKey(const ValueKey<String>('custom_clue_field_0')),
            '(987) 654-3210',
          );
          await tester.enterText(
            find.byKey(const ValueKey<String>('custom_clue_field_1')),
            '22CSB0A12345',
          );
          await tester.pumpAndSettle();

          await tester.ensureVisible(
            find.widgetWithText(TrashlyButton, 'Post confession'),
          );
          await tester.pumpAndSettle();
          await tester.tap(find.widgetWithText(TrashlyButton, 'Post confession'));
          await tester.pumpAndSettle();

          expect(find.text('Post confession'), findsWidgets);
          expect(
            find.text('Phone numbers are blocked for privacy.'),
            findsOneWidget,
          );
          expect(
            find.text('Student roll IDs are blocked for privacy.'),
            findsOneWidget,
          );
          expect(tester.takeException(), isNull);

          await tester.ensureVisible(find.byTooltip('Close'));
          await tester.pumpAndSettle();
          await tester.tap(find.byTooltip('Close'));
          await tester.pumpAndSettle();
        }
      },
    );

    testWidgets(
      'category filter bar switches views, uses Playfair Display quotes, and GuessesScreen renders sticky Reply CTA',
      (tester) async {
        await _pumpGuessWhoScreen(tester, viewport: const Size(412, 915));

        expect(find.byType(ConfessionCategoryFilterBar), findsOneWidget);
        expect(find.text('All'), findsOneWidget);
        expect(find.text('NGL'), findsOneWidget);
        expect(find.text('Crush'), findsOneWidget);

        // Quote renders with Playfair Display font family.
        final quoteText = tester.widget<Text>(
          find.textContaining('debugging our DSP lab'),
        );
        expect(quoteText.style?.fontFamily, 'Playfair Display');

        // Switching to a category with 0 items renders empty state cleanly.
        final filterScrollable = find.descendant(
          of: find.byType(ConfessionCategoryFilterBar),
          matching: find.byType(Scrollable),
        );
        await tester.scrollUntilVisible(
          find.text('Crush'),
          120,
          scrollable: filterScrollable,
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Crush'));
        await tester.pumpAndSettle();
        expect(find.text('Quiet night in Crush'), findsOneWidget);

        // Switching back to Guess Who restores confession cards.
        await tester.scrollUntilVisible(
          find.text('Guess Who'),
          -120,
          scrollable: filterScrollable,
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Guess Who'));
        await tester.pumpAndSettle();
        expect(find.byType(ConfessionCard), findsWidgets);

        // Open View guesses and verify sticky Reply CTA renders cleanly.
        await tester.ensureVisible(find.text('View replies').first);
        await tester.pumpAndSettle();
        await tester.tap(find.text('View replies').first);
        await tester.pumpAndSettle();
        expect(find.text('Reply to #204'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'anonymous confession card displays confessionTitle instead of @anonymous without duplicating chip',
      (tester) async {
        const anonItem = ConfessionItem(
          id: 'conf_anon_title',
          number: 404,
          authorHandle: '@anonymous',
          confessionTitle: 'Library crush',
          genderLabel: 'He/Him',
          timeAgo: '5m ago',
          body: 'Saw you reading near the window seat.',
          guessCount: 0,
          guesses: <ConfessionGuess>[],
        );
        await tester.pumpWidget(
          MaterialApp(
            theme: TrashlyTheme.dark,
            home: Scaffold(
              body: ConfessionCard(
                item: anonItem,
                isDrawerOpen: false,
                onToggleDrawer: () {},
                onViewGuesses: () {},
                onSubmitGuess: (_) async => null,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('@anonymous'), findsNothing);
        expect(find.text('Library crush'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
