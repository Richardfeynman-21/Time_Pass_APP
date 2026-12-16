import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trashly/core/widgets/trashly_button.dart';
import 'package:trashly/core/widgets/trashly_icon_button.dart';
import 'package:trashly/core/widgets/trashly_shell_scaffold.dart';

import 'error_guard.dart';
import 'test_harness.dart';

/// Verifies that the screen uses [SafeArea] (or [TrashlyShellScaffold] chrome)
/// and that visible primary interactive controls clear active system `padding`
/// (`top` and `bottom` insets when non-zero).
void expectSafeAreaRespected(WidgetTester tester) {
  final hasSafeArea = find.byType(SafeArea).evaluate().isNotEmpty;
  final hasShellChrome = find.byType(TrashlyShellScaffold).evaluate().isNotEmpty ||
      find.byType(StitchFloatingNavBar).evaluate().isNotEmpty ||
      find.byType(AppBar).evaluate().isNotEmpty ||
      find.byType(NavigationBar).evaluate().isNotEmpty;

  expect(
    hasSafeArea || hasShellChrome,
    isTrue,
    reason: 'Screen must wrap content in SafeArea or TrashlyShellScaffold.',
  );

  final dpr = tester.view.devicePixelRatio == 0
      ? 1.0
      : tester.view.devicePixelRatio;
  final topInset = tester.view.padding.top / dpr;
  final bottomInset = tester.view.padding.bottom / dpr;
  final viewportSize = tester.view.physicalSize / dpr;

  if (topInset <= 0 && bottomInset <= 0) {
    return;
  }

  final controlFinders = <Finder>[
    find.byType(TrashlyButton),
    find.byType(TrashlyIconButton),
    find.byType(ElevatedButton),
    find.byType(FilledButton),
    find.byType(TextButton),
    find.byType(OutlinedButton),
    find.byType(IconButton),
    find.byType(FloatingActionButton),
    find.byType(TextField),
  ];

  final violations = <String>[];

  for (final finder in controlFinders) {
    for (final element in finder.evaluate()) {
      final renderObject = element.renderObject;
      if (renderObject is! RenderBox || !renderObject.attached || !renderObject.hasSize) {
        continue;
      }
      final size = renderObject.size;
      if (size.width <= 0 || size.height <= 0) {
        continue;
      }

      final topLeft = renderObject.localToGlobal(Offset.zero);
      final rect = topLeft & size;

      // Compute visible vertical clip bounds (viewport intersected with any
      // ancestor Scrollable box so partially scrolled-off items are skipped).
      var clipTop = 0.0;
      var clipBottom = viewportSize.height;
      element.visitAncestorElements((ancestor) {
        if (ancestor.widget is Scrollable) {
          final scrollBox = ancestor.renderObject;
          if (scrollBox is RenderBox &&
              scrollBox.attached &&
              scrollBox.hasSize) {
            final scrollTopLeft = scrollBox.localToGlobal(Offset.zero);
            final scrollTop = scrollTopLeft.dy;
            final scrollBottom = scrollTop + scrollBox.size.height;
            if (scrollTop > clipTop) clipTop = scrollTop;
            if (scrollBottom < clipBottom) clipBottom = scrollBottom;
          }
        }
        return true;
      });

      // Skip items scrolled completely or partially outside visible clip bounds.
      if (rect.bottom <= clipTop || rect.top >= clipBottom) {
        continue;
      }
      if (rect.top < clipTop - 0.5 || rect.bottom > clipBottom + 0.5) {
        continue;
      }

      if (topInset > 0 && rect.top < topInset - 0.5) {
        violations.add(
          '${element.widget.runtimeType} top=${rect.top.toStringAsFixed(1)} '
          'intrudes into top system inset $topInset',
        );
      }

      if (bottomInset > 0 && rect.bottom > viewportSize.height - bottomInset + 0.5) {
        violations.add(
          '${element.widget.runtimeType} bottom=${rect.bottom.toStringAsFixed(1)} '
          'intrudes into bottom system inset '
          '${(viewportSize.height - bottomInset).toStringAsFixed(1)}',
        );
      }
    }
  }

  if (violations.isNotEmpty) {
    fail(
      'SafeArea padding violations detected:\n${violations.map((v) => ' - $v').join('\n')}',
    );
  }
}

/// Simulates a `300dp` soft keyboard inset (`viewInsets.bottom = 300`),
/// ensures `Scaffold.resizeToAvoidBottomInset != false`, guards against
/// `RenderFlex overflow`, calls `ensureVisible` on [textFieldFinder] (and
/// optional [submitButtonFinder]), and verifies their bottom bounds remain
/// above the keyboard (`<= viewportHeight - 300`).
Future<void> expectKeyboardInsetHandled(
  WidgetTester tester,
  Finder textFieldFinder, {
  Finder? submitButtonFinder,
}) async {
  expect(
    textFieldFinder,
    findsWidgets,
    reason: 'Expected target text field to exist before keyboard inset check.',
  );

  final scaffoldElements = find.byType(Scaffold).evaluate().toList();
  expect(
    scaffoldElements,
    isNotEmpty,
    reason: 'Expected at least one Scaffold before keyboard inset check.',
  );
  for (final element in scaffoldElements) {
    final scaffold = element.widget as Scaffold;
    expect(
      scaffold.resizeToAvoidBottomInset,
      isNot(false),
      reason: 'Scaffold must allow resizeToAvoidBottomInset for keyboard safety.',
    );
  }

  final previousViewInsets = tester.view.viewInsets;
  addTearDown(tester.view.resetViewInsets);
  tester.view.viewInsets = const FakeViewPadding(bottom: 300);

  try {
    await guardFlutterErrors(tester, () async {
      await pumpAndSettleBounded(tester);

      final targetField = textFieldFinder.first;
      await tester.ensureVisible(targetField);
      await pumpAndSettleBounded(tester);

      final dpr = tester.view.devicePixelRatio == 0
          ? 1.0
          : tester.view.devicePixelRatio;
      final viewportHeight = tester.view.physicalSize.height / dpr;
      final maxVisibleBottom = viewportHeight - 300.0;

      final fieldRect = tester.getRect(targetField);
      expect(
        fieldRect.bottom,
        lessThanOrEqualTo(maxVisibleBottom + 0.5),
        reason: 'Text field bottom (${fieldRect.bottom}) occluded by 300dp '
            'keyboard (maxVisibleBottom=$maxVisibleBottom).',
      );

      if (submitButtonFinder != null) {
        expect(
          submitButtonFinder,
          findsWidgets,
          reason: 'Expected submitButtonFinder to match at least one widget.',
        );
        final targetSubmit = submitButtonFinder.first;
        await tester.ensureVisible(targetSubmit);
        await pumpAndSettleBounded(tester);

        final submitRect = tester.getRect(targetSubmit);
        expect(
          submitRect.bottom,
          lessThanOrEqualTo(maxVisibleBottom + 0.5),
          reason: 'Submit button bottom (${submitRect.bottom}) occluded by 300dp '
              'keyboard (maxVisibleBottom=$maxVisibleBottom).',
        );
      }
    });
  } finally {
    tester.view.viewInsets = previousViewInsets;
    await pumpAndSettleBounded(tester);
  }
}
