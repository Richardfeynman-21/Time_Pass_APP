import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trashly/core/theme/app_colors.dart';
import 'package:trashly/core/theme/app_spacing.dart';
import 'package:trashly/core/theme/app_theme.dart';
import 'package:trashly/core/widgets/trashly_avatar.dart';
import 'package:trashly/core/widgets/trashly_badge.dart';
import 'package:trashly/core/widgets/trashly_button.dart';
import 'package:trashly/core/widgets/trashly_card.dart';
import 'package:trashly/core/widgets/trashly_chrome_visibility.dart';
import 'package:trashly/core/widgets/trashly_icon_button.dart';
import 'package:trashly/core/widgets/trashly_logo.dart';
import 'package:trashly/core/widgets/trashly_shell_scaffold.dart';
import 'package:trashly/core/widgets/trashly_text_field.dart';
import 'package:trashly/core/widgets/trashly_wordmark.dart';

Future<void> _pumpScopedWidget(
  WidgetTester tester, {
  required Widget child,
  Size viewport = const Size(360, 640),
  ThemeMode themeMode = ThemeMode.light,
  bool settle = true,
}) async {
  tester.view.physicalSize = viewport;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  await tester.pumpWidget(
    ProviderScope(
      child: MaterialApp(
        theme: TrashlyTheme.light,
        darkTheme: TrashlyTheme.dark,
        themeMode: themeMode,
        home: Scaffold(
          body: SafeArea(child: child),
        ),
      ),
    ),
  );
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

void main() {
  group('TrashlyWordmark', () {
    testWidgets('renders Trashly label cleanly in light and dark modes',
        (tester) async {
      for (final mode in <ThemeMode>[ThemeMode.light, ThemeMode.dark]) {
        await _pumpScopedWidget(
          tester,
          themeMode: mode,
          child: const TrashlyWordmark(),
        );
        expect(find.text('Trashly'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets('hides label when showLabel is false', (tester) async {
      await _pumpScopedWidget(
        tester,
        child: const TrashlyWordmark(showLabel: false),
      );
      expect(find.text('Trashly'), findsNothing);
      expect(find.byType(Image), findsWidgets);
    });

    testWidgets(
        'exposes single clean semantics label without duplicating child text',
        (tester) async {
      final semantics = tester.ensureSemantics();
      try {
        await _pumpScopedWidget(
          tester,
          child: const TrashlyWordmark(),
        );

        final node = tester.getSemantics(find.byType(TrashlyWordmark));
        expect(node.label, 'Trashly');
        expect(find.bySemanticsLabel('Trashly'), findsOneWidget);
        expect(tester.takeException(), isNull);
      } finally {
        semantics.dispose();
      }
    });
  });

  group('TrashlyButton', () {
    testWidgets(
        'enforces >= 48x48dp hitbox across variants/sizes and handles loading',
        (tester) async {
      var tapCount = 0;
      var loadingTapCount = 0;

      for (final viewport in <Size>[
        const Size(360, 640),
        const Size(412, 915),
        const Size(700, 900),
      ]) {
        for (final mode in <ThemeMode>[ThemeMode.light, ThemeMode.dark]) {
          await _pumpScopedWidget(
            tester,
            viewport: viewport,
            themeMode: mode,
            settle: false,
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  TrashlyButton(
                    key: const ValueKey<String>('regular_btn'),
                    label: 'Primary Action',
                    variant: TrashlyButtonVariant.primary,
                    onPressed: () => tapCount++,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  TrashlyButton(
                    key: const ValueKey<String>('compact_btn'),
                    label: 'Subtle Compact',
                    variant: TrashlyButtonVariant.subtle,
                    size: TrashlyButtonSize.compact,
                    onPressed: () => tapCount++,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  TrashlyButton(
                    label:
                        'Very long editorial action label that truncates cleanly',
                    variant: TrashlyButtonVariant.ghost,
                    isExpanded: true,
                    onPressed: () {},
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  TrashlyButton(
                    key: const ValueKey<String>('loading_btn'),
                    label: 'Submitting',
                    variant: TrashlyButtonVariant.destructive,
                    isLoading: true,
                    onPressed: () => loadingTapCount++,
                  ),
                ],
              ),
            ),
          );

          final regSize = tester.getSize(
            find.byKey(const ValueKey<String>('regular_btn')),
          );
          final compactSize = tester.getSize(
            find.byKey(const ValueKey<String>('compact_btn')),
          );
          expect(regSize.width, greaterThanOrEqualTo(48));
          expect(regSize.height, greaterThanOrEqualTo(48));
          expect(compactSize.width, greaterThanOrEqualTo(48));
          expect(compactSize.height, greaterThanOrEqualTo(48));
          expect(tester.takeException(), isNull);
        }
      }

      await tester.tap(find.byKey(const ValueKey<String>('regular_btn')));
      await tester.tap(find.byKey(const ValueKey<String>('compact_btn')));
      await tester.tap(find.byKey(const ValueKey<String>('loading_btn')));
      await tester.pump();

      expect(tapCount, greaterThanOrEqualTo(2));
      expect(loadingTapCount, 0);
    });

    testWidgets(
        'exposes single clean semantics label without duplicating child text',
        (tester) async {
      final semantics = tester.ensureSemantics();
      try {
        const enabledLabel = 'Continue to Campus';
        const disabledLabel = 'Disabled Button';

        await _pumpScopedWidget(
          tester,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              TrashlyButton(
                key: const ValueKey<String>('enabled_semantics_btn'),
                label: enabledLabel,
                onPressed: () {},
              ),
              const SizedBox(height: AppSpacing.xs),
              const TrashlyButton(
                key: ValueKey<String>('disabled_semantics_btn'),
                label: disabledLabel,
                onPressed: null,
              ),
            ],
          ),
        );

        final enabledNode = tester.getSemantics(
          find.byKey(const ValueKey<String>('enabled_semantics_btn')),
        );
        expect(enabledNode.label, enabledLabel);
        expect(find.bySemanticsLabel(enabledLabel), findsOneWidget);
        expect(enabledNode.getSemanticsData().hasAction(SemanticsAction.tap),
            isTrue);

        final disabledNode = tester.getSemantics(
          find.byKey(const ValueKey<String>('disabled_semantics_btn')),
        );
        expect(disabledNode.label, disabledLabel);
        expect(find.bySemanticsLabel(disabledLabel), findsOneWidget);
        expect(disabledNode.getSemanticsData().hasAction(SemanticsAction.tap),
            isFalse);
      } finally {
        semantics.dispose();
      }
    });
  });

  group('TrashlyIconButton', () {
    testWidgets('enforces >= 48x48dp touch target and invokes callback',
        (tester) async {
      var tapped = false;
      await _pumpScopedWidget(
        tester,
        child: TrashlyIconButton(
          icon: Icons.bookmark_border,
          semanticLabel: 'Bookmark',
          onPressed: () => tapped = true,
        ),
      );

      final size = tester.getSize(find.byType(TrashlyIconButton));
      expect(size.width, greaterThanOrEqualTo(48));
      expect(size.height, greaterThanOrEqualTo(48));

      await tester.tap(find.byType(TrashlyIconButton));
      await tester.pump();
      expect(tapped, isTrue);
    });
  });

  group('TrashlyCard & TrashlyBadge', () {
    testWidgets('renders planar card with zero elevation and all badge tones',
        (tester) async {
      var cardTapped = false;
      await _pumpScopedWidget(
        tester,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: TrashlyCard(
            onTap: () => cardTapped = true,
            child: const Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: <Widget>[
                TrashlyBadge(
                  label: 'Live',
                  tone: TrashlyBadgeTone.live,
                  showDot: true,
                ),
                TrashlyBadge(
                  label: 'Verified',
                  tone: TrashlyBadgeTone.verified,
                  icon: Icons.verified,
                ),
                TrashlyBadge(label: 'Purge', tone: TrashlyBadgeTone.purge),
                TrashlyBadge(label: 'Info', tone: TrashlyBadgeTone.info),
                TrashlyBadge(label: 'Warning', tone: TrashlyBadgeTone.warning),
                TrashlyBadge(label: 'Whisper', tone: TrashlyBadgeTone.purple),
                TrashlyBadge(label: 'Neutral', tone: TrashlyBadgeTone.neutral),
              ],
            ),
          ),
        ),
      );

      final material = tester.widget<Material>(
        find
            .descendant(
              of: find.byType(TrashlyCard),
              matching: find.byType(Material),
            )
            .first,
      );
      expect(material.elevation, 0);
      expect(tester.takeException(), isNull);

      await tester.tap(find.byType(TrashlyCard));
      await tester.pump();
      expect(cardTapped, isTrue);
    });
  });

  group('TrashlyAvatar', () {
    testWidgets('falls back cleanly to initials when network image fails',
        (tester) async {
      var avatarTapped = false;
      await _pumpScopedWidget(
        tester,
        child: Row(
          children: <Widget>[
            TrashlyAvatar(
              key: const ValueKey<String>('net_avatar'),
              imageUrl: 'https://127.0.0.1:1/nonexistent.png',
              initials: 'AK',
              size: 36,
              onTap: () => avatarTapped = true,
            ),
            const SizedBox(width: AppSpacing.sm),
            const TrashlyAvatar(emoji: '🦊', size: 40),
          ],
        ),
      );

      // Force Image.network errorBuilder execution cleanly.
      await tester.pump(const Duration(milliseconds: 50));

      final size = tester.getSize(
        find.byKey(const ValueKey<String>('net_avatar')),
      );
      expect(size.width, greaterThanOrEqualTo(48));
      expect(size.height, greaterThanOrEqualTo(48));

      await tester.tap(find.byKey(const ValueKey<String>('net_avatar')));
      await tester.pump();
      expect(avatarTapped, isTrue);
    });

    testWidgets(
        'slices initials safely without splitting UTF-16 surrogate pairs',
        (tester) async {
      await _pumpScopedWidget(
        tester,
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            TrashlyAvatar(initials: 'A🔥'),
            SizedBox(width: AppSpacing.xs),
            TrashlyAvatar(initials: 'a🔥b'),
            SizedBox(width: AppSpacing.xs),
            TrashlyAvatar(initials: '🔥🎉✨'),
          ],
        ),
      );

      expect(find.text('A🔥'), findsNWidgets(2));
      expect(find.text('🔥🎉'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'exposes single clean semantics label without duplicating child text',
        (tester) async {
      final semantics = tester.ensureSemantics();
      try {
        var tapped = false;
        await _pumpScopedWidget(
          tester,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const TrashlyAvatar(
                key: ValueKey<String>('static_avatar'),
                initials: 'AK',
              ),
              const SizedBox(width: AppSpacing.xs),
              TrashlyAvatar(
                key: const ValueKey<String>('tappable_avatar'),
                initials: 'AK',
                semanticLabel: 'Profile avatar',
                onTap: () => tapped = true,
              ),
            ],
          ),
        );

        final staticNode = tester.getSemantics(
          find.byKey(const ValueKey<String>('static_avatar')),
        );
        expect(staticNode.label, 'User avatar');
        expect(
          staticNode.getSemanticsData().hasAction(SemanticsAction.tap),
          isFalse,
        );

        final tappableNode = tester.getSemantics(
          find.byKey(const ValueKey<String>('tappable_avatar')),
        );
        expect(tappableNode.label, 'Profile avatar');
        expect(
          tappableNode.getSemanticsData().hasAction(SemanticsAction.tap),
          isTrue,
        );
        expect(find.bySemanticsLabel('User avatar'), findsOneWidget);
        expect(find.bySemanticsLabel('Profile avatar'), findsOneWidget);
        tester.semantics.tap(find.semantics.byLabel('Profile avatar'));
        await tester.pump();
        expect(tapped, isTrue);
        expect(tester.takeException(), isNull);
      } finally {
        semantics.dispose();
      }
    });

    testWidgets(
        'renders bundled anonymous avatar assets and assigns them randomly per key',
        (tester) async {
      TrashlyAnonAvatars.resetAssignmentsForTest();
      expect(
        TrashlyAnonAvatars.assetForPost(
          itemId: 'post:1',
          authorHandle: '@velvet_chai',
          isAnon: false,
        ),
        isNull,
      );

      final picks = <String>{};
      for (var i = 0; i < 40; i++) {
        final chosen = TrashlyAnonAvatars.assetForPost(
          itemId: 'post:anon_$i',
          authorHandle: '@anonymous',
        );
        expect(chosen, isIn(TrashlyAnonAvatars.assets));
        expect(
          TrashlyAnonAvatars.assetForPost(
            itemId: 'post:anon_$i',
            authorHandle: '@anonymous',
          ),
          chosen,
        );
        if (chosen != null) picks.add(chosen);
      }
      expect(picks.length, 2);

      await _pumpScopedWidget(
        tester,
        child: TrashlyAvatar(
          assetPath: TrashlyAnonAvatars.assets.first,
          initials: 'AN',
          size: 40,
        ),
      );
      final image = tester.widget<Image>(find.byType(Image));
      expect(image.image, isA<ResizeImage>());
      expect(tester.takeException(), isNull);
    });
  });

  group('TrashlyTextField', () {
    testWidgets('clear button enforces >= 48x48dp hitbox and clears text',
        (tester) async {
      final controller = TextEditingController(text: 'Campus library');
      addTearDown(controller.dispose);
      String? lastChanged;

      await _pumpScopedWidget(
        tester,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: TrashlyTextField(
            controller: controller,
            label: 'Search',
            hintText: 'Search campus threads',
            showClearButton: true,
            onChanged: (value) => lastChanged = value,
          ),
        ),
      );

      final clearFinder = find.byIcon(Icons.close);
      expect(clearFinder, findsOneWidget);

      final clearButtonSize = tester.getSize(find.byType(TrashlyIconButton));
      expect(clearButtonSize.width, greaterThanOrEqualTo(48));
      expect(clearButtonSize.height, greaterThanOrEqualTo(48));

      await tester.tap(clearFinder);
      await tester.pump();

      expect(controller.text, isEmpty);
      expect(lastChanged, '');
      expect(find.byIcon(Icons.close), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'hides clear button and omits suffixIcon gap when empty, shows when non-empty',
        (tester) async {
      final controller = TextEditingController();
      addTearDown(controller.dispose);

      await _pumpScopedWidget(
        tester,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: TrashlyTextField(
            controller: controller,
            label: 'Handle',
            hintText: 'Choose a campus handle',
            showClearButton: true,
          ),
        ),
      );

      expect(find.byIcon(Icons.close), findsNothing);
      expect(find.byType(TrashlyIconButton), findsNothing);
      final emptyDecorator = tester.widget<InputDecorator>(
        find.byType(InputDecorator),
      );
      expect(emptyDecorator.decoration.suffixIcon, isNull);
      expect(emptyDecorator.decoration.suffixIconConstraints, isNull);

      await tester.enterText(find.byType(TextFormField), 'nitw_owl');
      await tester.pump();

      expect(find.byIcon(Icons.close), findsOneWidget);
      expect(find.byType(TrashlyIconButton), findsOneWidget);
      final populatedDecorator = tester.widget<InputDecorator>(
        find.byType(InputDecorator),
      );
      expect(populatedDecorator.decoration.suffixIcon, isNotNull);
      expect(populatedDecorator.decoration.suffixIconConstraints, isNotNull);

      await tester.tap(find.byIcon(Icons.close));
      await tester.pump();

      expect(controller.text, isEmpty);
      expect(find.byIcon(Icons.close), findsNothing);
      final clearedDecorator = tester.widget<InputDecorator>(
        find.byType(InputDecorator),
      );
      expect(clearedDecorator.decoration.suffixIcon, isNull);
      expect(clearedDecorator.decoration.suffixIconConstraints, isNull);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'renders cleanly when obscureText is true alongside minLines > 1',
        (tester) async {
      await _pumpScopedWidget(
        tester,
        child: const Padding(
          padding: EdgeInsets.all(AppSpacing.md),
          child: TrashlyTextField(
            label: 'Passcode',
            hintText: 'Enter passcode',
            obscureText: true,
            minLines: 2,
            maxLines: 3,
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      await tester.enterText(find.byType(TextFormField), 'secret123');
      await tester.pump();
      expect(tester.takeException(), isNull);
    });
  });

  group('TrashlyShellScaffold', () {
    testWidgets('renders StitchFloatingNavBar < 600dp and NavigationRail >= 600dp',
        (tester) async {
      var selected = 0;

      // Compact phone 360x640 -> StitchFloatingNavBar
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: TrashlyTheme.light,
            home: TrashlyShellScaffold(
              selectedIndex: selected,
              title: 'Campus Feed',
              onDestinationSelected: (i) => selected = i,
              body: const Center(child: Text('Feed Body')),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(StitchFloatingNavBar), findsOneWidget);
      expect(find.byType(NavigationRail), findsNothing);

      for (final label in <String>['Feed', 'Confess', 'Campus', 'Connect']) {
        final itemFinder = find.bySemanticsLabel(label);
        expect(itemFinder, findsOneWidget);
        await tester.tap(itemFinder);
        await tester.pump();
      }
      expect(selected, 3);
      expect(tester.takeException(), isNull);

      // Tablet 700x900 -> NavigationRail
      tester.view.physicalSize = const Size(700, 900);
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: TrashlyTheme.dark,
            home: TrashlyShellScaffold(
              selectedIndex: 1,
              title: 'Guess Who',
              onDestinationSelected: (i) => selected = i,
              body: const Center(child: Text('Confess Body')),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(NavigationRail), findsOneWidget);
      expect(find.byType(StitchFloatingNavBar), findsNothing);
      expect(find.byType(TrashlyThemeToggleButton), findsOneWidget);

      await tester.ensureVisible(find.byType(TrashlyThemeToggleButton));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Confess'));
      await tester.pump();
      expect(selected, 1);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'renders NavigationRail cleanly in 640x360 landscape without overflow',
        (tester) async {
      var selected = 0;
      tester.view.physicalSize = const Size(640, 360);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: TrashlyTheme.light,
            home: TrashlyShellScaffold(
              selectedIndex: selected,
              title: 'Campus Feed',
              onDestinationSelected: (i) => selected = i,
              body: const Center(child: Text('Landscape Feed')),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(NavigationRail), findsOneWidget);
      expect(find.byType(StitchFloatingNavBar), findsNothing);
      expect(find.byType(TrashlyThemeToggleButton), findsOneWidget);

      await tester.ensureVisible(find.byType(TrashlyThemeToggleButton));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Confess'));
      await tester.pump();
      expect(selected, 1);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'StitchFloatingNavBar renders cleanly at 1.5x text scale on 320px and 360px viewports',
        (tester) async {
      for (final viewport in <Size>[
        const Size(320, 533),
        const Size(360, 640),
      ]) {
        tester.view.physicalSize = viewport;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(
          ProviderScope(
            child: MaterialApp(
              theme: TrashlyTheme.light,
              builder: (context, child) {
                final mq = MediaQuery.of(context);
                return MediaQuery(
                  data: mq.copyWith(textScaler: const TextScaler.linear(1.5)),
                  child: child!,
                );
              },
              home: TrashlyShellScaffold(
                selectedIndex: 3,
                onDestinationSelected: (_) {},
                body: const Center(child: Text('Shell Body')),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(StitchFloatingNavBar), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets(
        'StitchFloatingNavBar and TrashlyShellScaffold animate tab transitions smoothly',
        (tester) async {
      var selected = 0;
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: TrashlyTheme.dark,
            home: StatefulBuilder(
              builder: (context, setState) {
                return TrashlyShellScaffold(
                  selectedIndex: selected,
                  onDestinationSelected: (i) => setState(() => selected = i),
                  body: Center(child: Text('Tab $selected')),
                );
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Initially Feed label is visible, Confess label is hidden.
      expect(find.text('Feed'), findsOneWidget);
      expect(find.text('Confess'), findsNothing);

      // Tap Confess -> mid-transition frames run without overflow or errors.
      await tester.tap(find.bySemanticsLabel('Confess'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));
      expect(tester.takeException(), isNull);

      await tester.pumpAndSettle();
      expect(selected, 1);
      expect(find.text('Tab 1'), findsOneWidget);
      expect(find.text('Confess'), findsOneWidget);
      expect(find.text('Feed'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'TrashlyLogoMark renders light PNG in light mode and dark SVG in dark mode',
        (tester) async {
      await _pumpScopedWidget(
        tester,
        themeMode: ThemeMode.light,
        child: const Center(child: TrashlyLogoMark(size: 30)),
      );
      final image = tester.widget<Image>(find.byType(Image));
      final provider = image.image as AssetImage;
      expect(provider.assetName, kTrashlyLogoAssetPath);
      expect(find.byType(SvgPicture), findsNothing);
      expect(tester.takeException(), isNull);

      await _pumpScopedWidget(
        tester,
        themeMode: ThemeMode.dark,
        child: const Center(child: TrashlyLogoMark(size: 30)),
      );
      final svg = tester.widget<SvgPicture>(find.byType(SvgPicture));
      final loader = svg.bytesLoader as SvgAssetLoader;
      expect(loader.assetName, kTrashlyDarkLogoAssetPath);
      expect(find.byType(Image), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'StitchProfileHeaderButton displays a red circular ring in light and dark modes',
        (tester) async {
      for (final mode in <ThemeMode>[ThemeMode.light, ThemeMode.dark]) {
        await _pumpScopedWidget(
          tester,
          themeMode: mode,
          child: const Center(child: StitchProfileHeaderButton()),
        );
        final expectedRing = mode == ThemeMode.dark
            ? AppColors.darkPrimaryAccent
            : AppColors.lightBrandRed;
        final ringContainer = tester.widgetList<Container>(
          find.descendant(
            of: find.byType(StitchProfileHeaderButton),
            matching: find.byType(Container),
          ),
        ).firstWhere((c) {
          final dec = c.decoration;
          return dec is BoxDecoration &&
              dec.shape == BoxShape.circle &&
              dec.border != null;
        });
        final dec = ringContainer.decoration! as BoxDecoration;
        expect((dec.border! as Border).top.color, expectedRing);
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets(
        'StitchFloatingNavBar renders taller >= 68dp capsule and auto-hides with TrashlyAutoHideHeader on scroll',
        (tester) async {
      tester.view.physicalSize = const Size(412, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: TrashlyTheme.light,
            home: TrashlyShellScaffold(
              selectedIndex: 0,
              onDestinationSelected: (_) {},
              body: Column(
                children: <Widget>[
                  const TrashlyAutoHideHeader(
                    child: SizedBox(
                      height: 56,
                      child: Center(child: Text('Top Header Bar')),
                    ),
                  ),
                  Expanded(
                    child: ListView.builder(
                      itemCount: 40,
                      itemBuilder: (_, index) => SizedBox(
                        height: 80,
                        child: Text('Item $index'),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Bigger/taller floating nav bar & visible header initially.
      final navSize = tester.getSize(find.byType(StitchFloatingNavBar));
      expect(navSize.height, greaterThanOrEqualTo(76));
      expect(tester.getSize(find.text('Top Header Bar').hitTestable()).height, greaterThan(0));

      final scrollView = find.byType(ListView);
      // Scroll down into middle of feed -> both top header & nav bar hide.
      await tester.drag(scrollView, const Offset(0, -400));
      await tester.pumpAndSettle();

      expect(
        tester.getSize(
          find.ancestor(
            of: find.text('Top Header Bar'),
            matching: find.byType(ClipRect),
          ).first,
        ).height,
        0,
      );
      final navFinderHidden = find.byType(
        StitchFloatingNavBar,
        skipOffstage: false,
      );
      final slideWidget = tester.widget<SlideTransition>(
        find
            .ancestor(
              of: navFinderHidden,
              matching: find.byType(SlideTransition, skipOffstage: false),
            )
            .first,
      );
      expect(slideWidget.position.value.dy, greaterThan(0));
      expect(
        tester
            .widget<Offstage>(
              find
                  .ancestor(
                    of: navFinderHidden,
                    matching: find.byType(Offstage, skipOffstage: false),
                  )
                  .first,
            )
            .offstage,
        isTrue,
      );

      // Scroll up -> both top header bar & nav bar immediately reappear.
      await tester.drag(scrollView, const Offset(0, 180));
      await tester.pumpAndSettle();

      expect(
        tester.getSize(
          find.ancestor(
            of: find.text('Top Header Bar'),
            matching: find.byType(ClipRect),
          ).first,
        ).height,
        56,
      );
      final restoredSlide = tester.widget<SlideTransition>(
        find
            .ancestor(
              of: find.byType(StitchFloatingNavBar),
              matching: find.byType(SlideTransition),
            )
            .first,
      );
      expect(restoredSlide.position.value, Offset.zero);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'auto-hides top header and bottom nav bar inside TrashlyShellPageView without depth drop',
        (tester) async {
      tester.view.physicalSize = const Size(412, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      var selectedIndex = 0;
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: TrashlyTheme.light,
            home: StatefulBuilder(
              builder: (context, setState) {
                return TrashlyShellScaffold(
                  selectedIndex: selectedIndex,
                  animateBodyTransitions: false,
                  onDestinationSelected: (idx) =>
                      setState(() => selectedIndex = idx),
                  body: TrashlyShellPageView(
                    currentIndex: selectedIndex,
                    onPageChanged: (idx) =>
                        setState(() => selectedIndex = idx),
                    children: <Widget>[
                      Column(
                        children: <Widget>[
                          const TrashlyAutoHideHeader(
                            child: SizedBox(
                              height: 56,
                              child: Center(child: Text('Feed Page Header')),
                            ),
                          ),
                          Expanded(
                            child: ListView.builder(
                              itemCount: 40,
                              itemBuilder: (_, index) => SizedBox(
                                height: 80,
                                child: Text('Feed Row $index'),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const Center(child: Text('Second Tab')),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final headerClip = find
          .ancestor(
            of: find.text('Feed Page Header'),
            matching: find.byType(ClipRect),
          )
          .first;
      expect(tester.getSize(headerClip).height, 56);

      // Scroll down inside the PageView tab -> both header and nav bar hide.
      await tester.drag(find.byType(ListView), const Offset(0, -320));
      await tester.pumpAndSettle();

      expect(tester.getSize(headerClip).height, 0);
      final navFinderHidden = find.byType(
        StitchFloatingNavBar,
        skipOffstage: false,
      );
      final hiddenSlide = tester.widget<SlideTransition>(
        find
            .ancestor(
              of: navFinderHidden,
              matching: find.byType(SlideTransition, skipOffstage: false),
            )
            .first,
      );
      expect(hiddenSlide.position.value.dy, greaterThan(0));
      expect(
        tester
            .widget<Offstage>(
              find
                  .ancestor(
                    of: navFinderHidden,
                    matching: find.byType(Offstage, skipOffstage: false),
                  )
                  .first,
            )
            .offstage,
        isTrue,
      );

      // Scroll up -> both header and nav bar reappear.
      await tester.drag(find.byType(ListView), const Offset(0, 140));
      await tester.pumpAndSettle();

      expect(tester.getSize(headerClip).height, 56);
      final shownSlide = tester.widget<SlideTransition>(
        find
            .ancestor(
              of: find.byType(StitchFloatingNavBar),
              matching: find.byType(SlideTransition),
            )
            .first,
      );
      expect(shownSlide.position.value, Offset.zero);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'TrashlyXHeaderOverlay hides child into feathered status-bar scrim with zero child rebuilds',
        (tester) async {
      tester.view.physicalSize = const Size(412, 844);
      tester.view.devicePixelRatio = 1.0;
      tester.view.padding = const FakeViewPadding(top: 44);
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
        tester.view.resetPadding();
      });

      var childBuilds = 0;
      final headerChild = Builder(
        builder: (_) {
          childBuilds++;
          return const SizedBox(
            height: 56,
            child: Center(child: Text('Universal X Header')),
          );
        },
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: TrashlyTheme.light,
          home: Scaffold(
            body: TrashlyAutoHideChromeHost(
              child: Stack(
                children: <Widget>[
                  Positioned.fill(
                    child: ListView.builder(
                      itemCount: 40,
                      itemBuilder: (_, index) => SizedBox(
                        height: 80,
                        child: Text('Row $index'),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    child: TrashlyXHeaderOverlay(
                      canvasColor: Colors.white,
                      isDark: false,
                      child: headerChild,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final initialBuilds = childBuilds;
      expect(tester.getSize(find.byType(TrashlyAutoHideHeader)).height, 56);
      expect(find.byType(BackdropFilter), findsNothing);

      // Scroll down -> header hides, compact feathered status scrim covers
      // (44 + 28) * 0.45 = 32.4dp (less than half of the previous 72dp height).
      await tester.drag(find.byType(ListView), const Offset(0, -320));
      await tester.pumpAndSettle();

      expect(tester.getSize(find.byType(TrashlyAutoHideHeader)).height, 0);
      expect(
        tester.getRect(find.byKey(const ValueKey<String>('trashly_x_status_scrim'))).height,
        closeTo(32.4, 0.5),
      );
      expect(childBuilds, initialBuilds);

      // Scroll back up -> header restores with zero extra child rebuilds.
      await tester.drag(find.byType(ListView), const Offset(0, 140));
      await tester.pumpAndSettle();

      expect(tester.getSize(find.byType(TrashlyAutoHideHeader)).height, 56);
      expect(childBuilds, initialBuilds);
      expect(tester.takeException(), isNull);
    });
  });
}
