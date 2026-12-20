import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';

/// Typography scale matching the Stitch design tokens (`Inter`, `Nunito`,
/// `Playfair Display`, and `Plus Jakarta Sans`).
abstract final class AppTypography {
  static bool get _isTestEnvironment =>
      !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');

  /// Disabled automatically in `flutter test` so offline tests never trigger
  /// unawaited `GoogleFonts` async font loader exceptions.
  @visibleForTesting
  static bool useGoogleFonts = !_isTestEnvironment;

  static const List<String> _fallbackFamilies = <String>[
    'Roboto',
    'sans-serif',
  ];

  static TextStyle _inter({
    required double fontSize,
    required FontWeight fontWeight,
    required double height,
    required double letterSpacing,
    Color? color,
    List<FontFeature>? fontFeatures,
  }) {
    final base = TextStyle(
      fontFamily: 'Inter',
      fontFamilyFallback: _fallbackFamilies,
      fontSize: fontSize,
      fontWeight: fontWeight,
      height: height,
      letterSpacing: letterSpacing,
      color: color,
      fontFeatures: fontFeatures,
    );
    if (!useGoogleFonts || !GoogleFonts.config.allowRuntimeFetching) {
      return base;
    }
    return GoogleFonts.inter(textStyle: base);
  }

  /// ExtraBold `Nunito` wordmark typography (`Trashly`) matching Stitch headers & sign-in.
  static TextStyle nunitoWordmark({
    double fontSize = 28,
    Color? color,
  }) {
    final base = TextStyle(
      fontFamily: 'Nunito',
      fontFamilyFallback: _fallbackFamilies,
      fontSize: fontSize,
      fontWeight: FontWeight.w800,
      height: 1.0,
      letterSpacing: -0.025 * fontSize,
      color: color,
    );
    if (!useGoogleFonts || !GoogleFonts.config.allowRuntimeFetching) {
      return base;
    }
    return GoogleFonts.nunito(textStyle: base);
  }

  /// Editorial `Playfair Display` quote typography used on Campus Connect cards.
  static TextStyle playfairQuote({
    double fontSize = 18,
    Color? color,
  }) {
    final base = TextStyle(
      fontFamily: 'Playfair Display',
      fontFamilyFallback: const <String>['Georgia', 'serif'],
      fontSize: fontSize,
      fontWeight: FontWeight.w500,
      height: 1.35,
      color: color,
    );
    if (!useGoogleFonts || !GoogleFonts.config.allowRuntimeFetching) {
      return base;
    }
    return GoogleFonts.playfairDisplay(textStyle: base);
  }

  /// Bold `Playfair Display` editorial heading/metric typography used across
  /// Official Campus Hub screens.
  static TextStyle playfairEditorial({
    required double fontSize,
    Color? color,
    FontWeight fontWeight = FontWeight.w700,
    double height = 1.2,
    double letterSpacing = -0.2,
    bool tabular = false,
  }) {
    final base = TextStyle(
      fontFamily: 'Playfair Display',
      fontFamilyFallback: const <String>['Georgia', 'serif'],
      fontSize: fontSize,
      fontWeight: fontWeight,
      height: height,
      letterSpacing: letterSpacing,
      color: color,
      fontFeatures: tabular
          ? const <FontFeature>[FontFeature.tabularFigures()]
          : null,
    );
    if (!useGoogleFonts || !GoogleFonts.config.allowRuntimeFetching) {
      return base;
    }
    return GoogleFonts.playfairDisplay(textStyle: base);
  }

  /// `Plus Jakarta Sans` UI typography used on Campus Dating Match screens.
  static TextStyle plusJakarta({
    required double fontSize,
    FontWeight fontWeight = FontWeight.w600,
    double? height,
    double? letterSpacing,
    Color? color,
  }) {
    final base = TextStyle(
      fontFamily: 'Plus Jakarta Sans',
      fontFamilyFallback: _fallbackFamilies,
      fontSize: fontSize,
      fontWeight: fontWeight,
      height: height,
      letterSpacing: letterSpacing,
      color: color,
    );
    if (!useGoogleFonts || !GoogleFonts.config.allowRuntimeFetching) {
      return base;
    }
    return GoogleFonts.plusJakartaSans(textStyle: base);
  }

  /// Material 3 [TextTheme] configured for the given [TrashlyColors] palette.
  static TextTheme textTheme(TrashlyColors colors) {
    return TextTheme(
      displayLarge: _inter(
        fontSize: 32,
        fontWeight: FontWeight.w600,
        height: 38 / 32,
        letterSpacing: -0.96,
        color: colors.inkPrimary,
      ),
      headlineLarge: _inter(
        fontSize: 28,
        fontWeight: FontWeight.w700,
        height: 34 / 28,
        letterSpacing: -0.56,
        color: colors.inkPrimary,
      ),
      headlineMedium: _inter(
        fontSize: 24,
        fontWeight: FontWeight.w600,
        height: 30 / 24,
        letterSpacing: -0.48,
        color: colors.inkPrimary,
      ),
      headlineSmall: _inter(
        fontSize: 20,
        fontWeight: FontWeight.w600,
        height: 26 / 20,
        letterSpacing: -0.30,
        color: colors.inkPrimary,
      ),
      titleLarge: _inter(
        fontSize: 20,
        fontWeight: FontWeight.w600,
        height: 26 / 20,
        letterSpacing: -0.20,
        color: colors.inkPrimary,
      ),
      titleMedium: _inter(
        fontSize: 17,
        fontWeight: FontWeight.w600,
        height: 22 / 17,
        letterSpacing: -0.17,
        color: colors.inkPrimary,
      ),
      titleSmall: _inter(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        height: 18 / 14,
        letterSpacing: 0.0,
        color: colors.inkPrimary,
      ),
      bodyLarge: _inter(
        fontSize: 16,
        fontWeight: FontWeight.w400,
        height: 24 / 16,
        letterSpacing: -0.08,
        color: colors.inkSecondary,
      ),
      bodyMedium: _inter(
        fontSize: 15,
        fontWeight: FontWeight.w400,
        height: 22 / 15,
        letterSpacing: 0,
        color: colors.inkSecondary,
      ),
      bodySmall: _inter(
        fontSize: 13,
        fontWeight: FontWeight.w400,
        height: 18 / 13,
        letterSpacing: 0.065,
        color: colors.inkMuted,
      ),
      labelLarge: _inter(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        height: 18 / 14,
        letterSpacing: 0.14,
        color: colors.inkPrimary,
      ),
      labelMedium: _inter(
        fontSize: 12,
        fontWeight: FontWeight.w500,
        height: 16 / 12,
        letterSpacing: 0.24,
        color: colors.inkMuted,
      ),
      labelSmall: _inter(
        fontSize: 11,
        fontWeight: FontWeight.w600,
        height: 14 / 11,
        letterSpacing: 0.44,
        color: colors.inkMuted,
      ),
    );
  }

  /// Large tabular numeric display style for timers, counters, and metrics.
  static TextStyle displayNumeric({Color? color, bool compact = false}) {
    final size = compact ? 52.0 : 64.0;
    return _inter(
      fontSize: size,
      fontWeight: FontWeight.w600,
      height: 1.05,
      letterSpacing: -0.05 * size,
      color: color,
      fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
    );
  }

  /// Applies tabular lining figures to any [TextStyle] for aligned counters.
  static TextStyle tabular(TextStyle base) {
    return base.copyWith(
      fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
    );
  }
}
