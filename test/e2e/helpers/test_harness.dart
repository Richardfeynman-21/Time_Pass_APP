import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trashly/core/router/app_router.dart';
import 'package:trashly/core/router/app_routes.dart';
import 'package:trashly/core/session/session_provider.dart';
import 'package:trashly/core/theme/app_colors.dart';
import 'package:trashly/core/theme/theme_provider.dart';
import 'package:trashly/core/widgets/trashly_shell_scaffold.dart';
import 'package:trashly/main.dart';

import '../../helpers/fake_api_client.dart';
import 'e2e_environment.dart';
import 'viewport_matrix.dart';

class _SeededSessionNotifier extends SessionNotifier {
  _SeededSessionNotifier(this._initial);

  final SessionState _initial;

  @override
  SessionState build() => _initial;
}

class _SeededThemeModeNotifier extends ThemeModeNotifier {
  _SeededThemeModeNotifier(this._initialMode);

  final ThemeMode _initialMode;

  @override
  ThemeMode build() => _initialMode;
}

/// Pumps the production [TrashlyApp] wrapped in [ProviderScope] and configured
/// with a real [GoRouter] at [initialLocation], viewport geometry, system
/// insets, and seeded [themeMode] (retaining runtime `.toggle()` support).
Future<GoRouter> pumpTrashlyApp(
  WidgetTester tester, {
  String initialLocation = AppRoutes.signIn,
  ThemeMode themeMode = ThemeMode.light,
  Size viewport = Viewports.standardAndroid,
  double textScale = 1.0,
  EdgeInsets viewPadding = const EdgeInsets.only(top: 24, bottom: 24),
  EdgeInsets viewInsets = EdgeInsets.zero,
  List<Override> providerOverrides = const <Override>[],
}) async {
  ensureE2eEnvironment();

  tester.view.physicalSize = viewport;
  tester.view.devicePixelRatio = 1.0;

  final fakeViewPadding = FakeViewPadding(
    left: viewPadding.left,
    top: viewPadding.top,
    right: viewPadding.right,
    bottom: viewPadding.bottom,
  );
  tester.view.viewPadding = fakeViewPadding;
  tester.view.padding = fakeViewPadding;

  tester.view.viewInsets = FakeViewPadding(
    left: viewInsets.left,
    top: viewInsets.top,
    right: viewInsets.right,
    bottom: viewInsets.bottom,
  );

  tester.platformDispatcher.textScaleFactorTestValue = textScale;

  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
    tester.view.resetViewPadding();
    tester.view.resetPadding();
    tester.view.resetViewInsets();
    tester.platformDispatcher.clearTextScaleFactorTestValue();
  });

  final isAuthRoute = initialLocation == AppRoutes.signIn ||
      initialLocation == AppRoutes.onboardingIdentity;
  final backend = TestBackendBundle(authenticated: !isAuthRoute);
  final seededSession = isAuthRoute
      ? SessionState.fromSeedJson(
          status: initialLocation == AppRoutes.onboardingIdentity
              ? SessionStatus.onboarding
              : SessionStatus.unauthenticated,
          verifiedProfileJson: backend.adapter.verifiedProfileJson,
          userJson: initialLocation == AppRoutes.onboardingIdentity
              ? const <String, dynamic>{'handle': 'campus_owl_26'}
              : null,
        )
      : SessionState.fromSeedJson(
          status: SessionStatus.authenticated,
          userJson: backend.adapter.userJson,
          verifiedProfileJson: backend.adapter.verifiedProfileJson,
          unreadConnectCount: 1,
        );

  final router = createAppRouter(initialLocation: initialLocation);
  addTearDown(router.dispose);

  await tester.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
      overrides: <Override>[
        themeModeProvider.overrideWith(
          () => _SeededThemeModeNotifier(themeMode),
        ),
        sessionProvider.overrideWith(
          () => _SeededSessionNotifier(seededSession),
        ),
        ...backend.overrides,
        ...providerOverrides,
      ],
      child: TrashlyApp(routerOverride: router),
    ),
  );

  await pumpAndSettleBounded(tester);
  return router;
}

/// Pumps frames until settled or up to [timeout], falling back to a single
/// frame pump if a screen has an intentional continuous animation or timer.
Future<void> pumpAndSettleBounded(
  WidgetTester tester, {
  Duration timeout = const Duration(seconds: 2),
}) async {
  try {
    await tester.pumpAndSettle(
      const Duration(milliseconds: 50),
      EnginePhase.sendSemanticsUpdate,
      timeout,
    );
  } on FlutterError catch (error) {
    if (!error.message.contains('pumpAndSettle timed out')) {
      rethrow;
    }
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// Verifies the active [ThemeData] matches [expectedBrightness] and uses the
/// canonical Trashly canvas color (`#FCFCFA` light or `#000000` dark).
void expectThemeApplied(
  WidgetTester tester,
  Brightness expectedBrightness,
) {
  final scaffoldFinder = find.byType(Scaffold);
  expect(
    scaffoldFinder,
    findsWidgets,
    reason: 'Expected at least one Scaffold to verify applied theme.',
  );

  final element = tester.element(scaffoldFinder.first);
  final theme = Theme.of(element);
  final expectedCanvas = expectedBrightness == Brightness.dark
      ? AppColors.darkCanvas
      : AppColors.lightCanvas;

  expect(theme.brightness, expectedBrightness);
  expect(theme.scaffoldBackgroundColor, expectedCanvas);
  expect(theme.extension<TrashlyColors>()?.canvas, expectedCanvas);
}

/// Taps a primary shell destination by [label], adapting between
/// [StitchFloatingNavBar] (`width < 600`) and [NavigationRail] (`width >= 600`).
Future<void> tapShellDestination(WidgetTester tester, String label) async {
  final dpr = tester.view.devicePixelRatio;
  final size = tester.view.physicalSize / (dpr == 0 ? 1.0 : dpr);
  final width = size.width;
  final height = size.height;

  final bool useCompactNav = width < 600.0 &&
      find.byType(StitchFloatingNavBar).evaluate().isNotEmpty;
  final Finder navFinder = useCompactNav
      ? find.byType(StitchFloatingNavBar)
      : find.byType(NavigationRail);

  expect(
    navFinder,
    findsOneWidget,
    reason: 'Expected adaptive shell navigation widget for width $width.',
  );

  final destination = find.descendant(
    of: navFinder,
    matching: useCompactNav
        ? find.bySemanticsLabel(label)
        : find.text(label),
  );
  expect(
    destination,
    findsOneWidget,
    reason: 'Shell destination "$label" should exist in $navFinder.',
  );

  if (useCompactNav) {
    final center = tester.getCenter(destination);
    if (center.dy >= height || center.dy < 0) {
      final verticalScrollables = find.byWidgetPredicate(
        (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
      );
      if (verticalScrollables.evaluate().isNotEmpty) {
        await tester.drag(verticalScrollables.first, const Offset(0, 180));
        await pumpAndSettleBounded(tester);
      }
    }
  }

  await tester.ensureVisible(destination);
  await tester.tap(destination);
  await pumpAndSettleBounded(tester);
}
