import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Canonical Android viewport sizes covered by Trashly E2E boundary tests.
abstract final class Viewports {
  static const Size smallAndroid = Size(360, 640);
  static const Size standardAndroid = Size(412, 915);
  static const Size tabletAndroid = Size(600, 960);

  static const List<Size> all = <Size>[
    smallAndroid,
    standardAndroid,
    tabletAndroid,
  ];
}

/// Runs [body] across [Viewports.all] (`360x640`, `412x915`, `600x960`) with
/// `devicePixelRatio = 1.0`, restoring the view geometry on exit.
Future<void> runAcrossViewports(
  WidgetTester tester,
  Future<void> Function(Size viewport) body,
) async {
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  try {
    for (final viewport in Viewports.all) {
      tester.view.physicalSize = viewport;
      tester.view.devicePixelRatio = 1.0;
      await body(viewport);
    }
  } finally {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  }
}

/// Runs [body] with accessibility text scaling set to [scale] (default `1.3x`)
/// via `tester.platformDispatcher.textScaleFactorTestValue`, restoring on exit.
Future<void> verifyWithLargeTextScale(
  WidgetTester tester,
  Future<void> Function() body, {
  double scale = 1.3,
}) async {
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  try {
    await body();
  } finally {
    tester.platformDispatcher.clearTextScaleFactorTestValue();
  }
}
