import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:trashly/core/session/session_provider.dart';
import 'package:trashly/core/theme/app_colors.dart';
import 'package:trashly/core/theme/app_radius.dart';
import 'package:trashly/core/theme/app_spacing.dart';
import 'package:trashly/core/theme/app_theme.dart';
import 'package:trashly/core/theme/app_typography.dart';
import 'package:trashly/core/theme/theme_provider.dart';

void main() {
  group('AppColors & TrashlyColors', () {
    test('light palette tokens match TrashlyEditorialLight hex specs', () {
      expect(AppColors.lightCanvas, const Color(0xFFF3F5FB));
      expect(AppColors.lightSurface, const Color(0xFFFFFFFF));
      expect(AppColors.lightSurfaceRecessed, const Color(0xFFF6F7F8));
      expect(AppColors.lightSurfaceControl, const Color(0xFFF1F3F5));
      expect(AppColors.lightBorder, const Color(0xFFECEDEF));
      expect(AppColors.lightBorderSubtle, const Color(0xFFE7E8EA));
      expect(AppColors.lightInkPrimary, const Color(0xFF080909));
      expect(AppColors.lightInkSecondary, const Color(0xFF101112));
      expect(AppColors.lightInkMuted, const Color(0xFF70757D));
      expect(AppColors.lightInkGhost, const Color(0xFFC3C6CA));
      expect(AppColors.lightInkPlaceholder, const Color(0xFFA8ABB0));
      expect(AppColors.lightBlue, const Color(0xFF075CF2));
      expect(AppColors.lightBlueTint, const Color(0xFFDDE8FF));
      expect(AppColors.lightGreen, const Color(0xFF44B96A));
      expect(AppColors.lightGreenTint, const Color(0xFFE8F8EE));
      expect(AppColors.lightRed, const Color(0xFFEE5358));
      expect(AppColors.lightError, const Color(0xFFBA1A1A));
      expect(AppColors.lightOrange, const Color(0xFFFF9816));
      expect(AppColors.lightOrangeTint, const Color(0xFFFFF4E6));
      expect(AppColors.lightPurple, const Color(0xFF8B6EFF));
      expect(AppColors.lightPurpleTint, const Color(0xFFF3EFFF));
    });

    test('dark palette tokens match TrashlyObsidianDark hex specs', () {
      expect(AppColors.darkCanvas, const Color(0xFF000000));
      expect(AppColors.darkSurface, const Color(0xFF0B0B0C));
      expect(AppColors.darkSurfaceRecessed, const Color(0xFF141416));
      expect(AppColors.darkBorder, const Color(0xFF1E1E21));
      expect(AppColors.darkDivider, const Color(0xFF1F1F22));
      expect(AppColors.darkBorderModal, const Color(0xFF2A2A2E));
      expect(AppColors.darkInkPrimary, const Color(0xFFFFFFFF));
      expect(AppColors.darkInkSecondary, const Color(0xFFB3B6BC));
      expect(AppColors.darkInkMuted, const Color(0xFF6E727A));
      expect(AppColors.darkPrimaryAccent, const Color(0xFFFF2E2E));
      expect(AppColors.darkPrimaryAccentHover, const Color(0xFFE02626));
      expect(AppColors.darkPrimaryAccentPressed, const Color(0xFFC71F1F));
      expect(AppColors.darkRedTint, const Color(0xFF2A0C0C));
      expect(AppColors.darkRedTintBorder, const Color(0xFF4D1414));
      expect(AppColors.darkRedText, const Color(0xFFFF4545));
    });

    test('TrashlyColors copyWith and lerp behave accurately', () {
      const customColor = Color(0xFF123456);
      final copied = TrashlyColors.light.copyWith(canvas: customColor);
      expect(copied.canvas, customColor);
      expect(copied.surface, TrashlyColors.light.surface);

      final lerpedStart = TrashlyColors.light.lerp(TrashlyColors.dark, 0.0);
      expect(lerpedStart.canvas, TrashlyColors.light.canvas);

      final lerpedEnd = TrashlyColors.light.lerp(TrashlyColors.dark, 1.0);
      expect(lerpedEnd.canvas, TrashlyColors.dark.canvas);

      final lerpedMid = TrashlyColors.light.lerp(TrashlyColors.dark, 0.5);
      expect(
        lerpedMid.canvas,
        Color.lerp(TrashlyColors.light.canvas, TrashlyColors.dark.canvas, 0.5),
      );
    });
  });

  group('AppSpacing & AppRadius', () {
    test('spacing scale adheres strictly to 4pt/8pt constants', () {
      expect(AppSpacing.xxs, 4.0);
      expect(AppSpacing.xs, 8.0);
      expect(AppSpacing.sm, 12.0);
      expect(AppSpacing.md, 16.0);
      expect(AppSpacing.lg, 20.0);
      expect(AppSpacing.xl, 24.0);
      expect(AppSpacing.xxl, 32.0);
      expect(AppSpacing.screenMargin, 20.0);
      expect(AppSpacing.minTouchTarget, 48.0);
    });

    test('radius tokens match design system specs', () {
      expect(AppRadius.sm, 8.0);
      expect(AppRadius.md, 12.0);
      expect(AppRadius.input, 16.0);
      expect(AppRadius.card, 20.0);
      expect(AppRadius.cardLarge, 22.0);
      expect(AppRadius.pill, 28.0);
      expect(AppRadius.full, 999.0);
    });
  });

  group('TrashlyTheme & AppTypography', () {
    test('light and dark themes enforce Material 3 and zero elevation', () {
      final light = TrashlyTheme.light;
      final dark = TrashlyTheme.dark;

      expect(light.useMaterial3, isTrue);
      expect(dark.useMaterial3, isTrue);
      expect(light.scaffoldBackgroundColor, AppColors.lightCanvas);
      expect(dark.scaffoldBackgroundColor, AppColors.darkCanvas);
      expect(light.cardTheme.elevation, 0);
      expect(dark.cardTheme.elevation, 0);
      expect(light.dialogTheme.elevation, 0);
      expect(dark.dialogTheme.elevation, 0);
      expect(light.dialogTheme.backgroundColor, AppColors.lightSurface);
      expect(dark.dialogTheme.backgroundColor, AppColors.darkSurface);
      expect(light.dialogTheme.surfaceTintColor, Colors.transparent);
      expect(dark.dialogTheme.surfaceTintColor, Colors.transparent);
      expect(light.dialogTheme.shape, isA<RoundedRectangleBorder>());
      expect(dark.dialogTheme.shape, isA<RoundedRectangleBorder>());
      expect(light.appBarTheme.elevation, 0);
      expect(dark.appBarTheme.elevation, 0);
      expect(light.navigationBarTheme.elevation, 0);
      expect(dark.navigationBarTheme.elevation, 0);
      expect(light.extension<TrashlyColors>(), TrashlyColors.light);
      expect(dark.extension<TrashlyColors>(), TrashlyColors.dark);
    });

    test('AppTypography displayNumeric and tabular enable tabularFigures', () {
      final numeric = AppTypography.displayNumeric();
      expect(numeric.fontFeatures, contains(const FontFeature.tabularFigures()));
      expect(numeric.fontSize, 64.0);

      final compactNumeric = AppTypography.displayNumeric(compact: true);
      expect(compactNumeric.fontSize, 52.0);

      const base = TextStyle(fontSize: 14);
      final tabular = AppTypography.tabular(base);
      expect(
        tabular.fontFeatures,
        contains(const FontFeature.tabularFigures()),
      );
    });
  });

  group('themeModeProvider', () {
    test(
        'defaults to system theme, persists user override, and reverts cleanly to system',
        () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final prefs = await SharedPreferences.getInstance();

      final container = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      );
      addTearDown(container.dispose);

      // Default is system theme when user has not explicitly changed it.
      expect(container.read(themeModeProvider), ThemeMode.system);

      // Toggling from system with light platform brightness picks dark and persists it.
      container.read(themeModeProvider.notifier).toggle(Brightness.light);
      expect(container.read(themeModeProvider), ThemeMode.dark);

      // New container reads persisted user-specified dark theme.
      final restoredContainer = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      );
      addTearDown(restoredContainer.dispose);
      expect(restoredContainer.read(themeModeProvider), ThemeMode.dark);

      // Toggling again switches to light and persists it.
      restoredContainer.read(themeModeProvider.notifier).toggle();
      expect(restoredContainer.read(themeModeProvider), ThemeMode.light);

      // Setting back to system clears override so system theme is used again.
      restoredContainer
          .read(themeModeProvider.notifier)
          .setThemeMode(ThemeMode.system);
      expect(restoredContainer.read(themeModeProvider), ThemeMode.system);

      final resetContainer = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      );
      addTearDown(resetContainer.dispose);
      expect(resetContainer.read(themeModeProvider), ThemeMode.system);

      // Toggling from system with dark platform brightness picks light.
      resetContainer.read(themeModeProvider.notifier).toggle(Brightness.dark);
      expect(resetContainer.read(themeModeProvider), ThemeMode.light);
    });
  });
}
