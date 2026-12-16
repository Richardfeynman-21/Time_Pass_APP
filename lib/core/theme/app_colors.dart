import 'package:material_ui/material_ui.dart';

/// Raw color palette tokens extracted from the Stitch designs
/// (Light Editorial + Dark / AMOLED Red).
abstract final class AppColors {
  // Light — Editorial Light
  static const Color lightCanvas = Color(0xFFF3F5FB);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightSurfaceRecessed = Color(0xFFF6F7F8);
  static const Color lightRecessedVibrant = Color(0xFFEAEEF9);
  static const Color lightSurfaceSubtle = Color(0xFFF4F3EF);
  static const Color lightSurfaceAlt = Color(0xFFF8F9FB);
  static const Color lightSurfaceControl = Color(0xFFF1F3F5);
  static const Color lightSurfaceContainer = Color(0xFFEAEEF7);
  static const Color lightSurfaceContainerLow = Color(0xFFEFF4FD);
  static const Color lightSurfaceContainerHigh = Color(0xFFE4E8F1);
  static const Color lightSurfaceContainerHighest = Color(0xFFDEE3EC);
  static const Color lightSurfacePressed = Color(0xFFE9ECEF);
  static const Color lightBorder = Color(0xFFECEDEF);
  static const Color lightBorderSubtle = Color(0xFFE7E8EA);
  static const Color lightBorderVibrant = Color(0xFFDCE2F0);
  static const Color lightBorderSubtleVibrant = Color(0xFFE6EBF6);
  static const Color lightBorderCard = Color(0xFFE6E7EB);
  static const Color lightInkPrimary = Color(0xFF080909);
  static const Color lightInkSecondary = Color(0xFF101112);
  static const Color lightInkBody = Color(0xFF525866);
  static const Color lightInkMuted = Color(0xFF70757D);
  static const Color lightInkCaption = Color(0xFF555A60);
  static const Color lightInkNavMuted = Color(0xFF6B6E72);
  static const Color lightInkGhost = Color(0xFFC3C6CA);
  static const Color lightInkPlaceholder = Color(0xFFA8ABB0);
  static const Color lightBlue = Color(0xFF075CF2);
  static const Color lightBlueAccent = Color(0xFF2563EB);
  static const Color lightBlueSoft = Color(0xFFEFF6FF);
  static const Color lightBlueTint = Color(0xFFDDE8FF);
  static const Color lightGreen = Color(0xFF44B96A);
  static const Color lightEmerald = Color(0xFF10B981);
  static const Color lightGreenTint = Color(0xFFE8F8EE);
  static const Color lightEmeraldSoft = Color(0xFFEBFBF0);
  static const Color lightRed = Color(0xFFEE5358);
  static const Color lightBrandRed = Color(0xFFEE1C25);
  static const Color lightBrandRedShade = Color(0xFFBA121A);
  static const Color lightRose = Color(0xFFE11D48);
  static const Color lightRedTint = Color(0xFFFDECEC);
  static const Color lightRedTintBorder = Color(0xFFF9C8CA);
  static const Color lightError = Color(0xFFBA1A1A);
  static const Color lightDanger = Color(0xFFB91C1C);
  static const Color lightDangerSoft = Color(0xFFFEF2F2);
  static const Color lightOrange = Color(0xFFFF9816);
  static const Color lightAmber = Color(0xFFD97706);
  static const Color lightOrangeTint = Color(0xFFFFF4E6);
  static const Color lightAmberSoft = Color(0xFFFEF3C7);
  static const Color lightPurple = Color(0xFF8B6EFF);
  static const Color lightPurpleTint = Color(0xFFF3EFFF);
  static const Color lightScrim = Color(0x4D080909);
  static const Color lightConnectCanvas = Color(0xFFF6F1FA);
  static const Color lightConnectInk = Color(0xFF18181B);

  // Dark — Obsidian AMOLED & Red
  static const Color darkCanvas = Color(0xFF000000);
  static const Color darkSurface = Color(0xFF0B0B0C);
  static const Color darkCardSurface = Color(0xFF111214);
  static const Color darkSurfaceRecessed = Color(0xFF141416);
  static const Color darkSurfaceControl = Color(0xFF141416);
  static const Color darkSurfaceElevated = Color(0xFF18191D);
  static const Color darkPillBg = Color(0xFF1A1B1F);
  static const Color darkSurfacePressed = Color(0xFF1C1C20);
  static const Color darkPillPressed = Color(0xFF26272B);
  static const Color darkBorder = Color(0xFF1E1E21);
  static const Color darkDivider = Color(0xFF1F1F22);
  static const Color darkBorderModal = Color(0xFF2A2A2E);
  static const Color darkInkPrimary = Color(0xFFFFFFFF);
  static const Color darkInkSecondary = Color(0xFFB3B6BC);
  static const Color darkInkMuted = Color(0xFF6E727A);
  static const Color darkInkGray = Color(0xFF9CA3AF);
  static const Color darkInkNavMuted = Color(0xFF8E9297);
  static const Color darkInkGhost = Color(0xFF45484F);
  static const Color darkInkPlaceholder = Color(0xFF6E727A);
  static const Color darkPrimaryAccent = Color(0xFFFF2E2E);
  static const Color darkPrimaryAccentHover = Color(0xFFE02626);
  static const Color darkPrimaryAccentPressed = Color(0xFFC71F1F);
  static const Color darkBrandRedShade = Color(0xFFC81018);
  static const Color darkRose = Color(0xFFE11D48);
  static const Color darkRoseDot = Color(0xFFFF2E54);
  static const Color darkRedTint = Color(0xFF2A0C0C);
  static const Color darkRedTintBorder = Color(0xFF4D1414);
  static const Color darkRedText = Color(0xFFFF4545);
  static const Color darkBlue = Color(0xFF5B9BFF);
  static const Color darkBlueAccent = Color(0xFF60A5FA);
  static const Color darkBlueTint = Color(0xFF0F1D38);
  static const Color darkBlueSoft = Color(0xFF172554);
  static const Color darkGreen = Color(0xFF44B96A);
  static const Color darkEmerald = Color(0xFF34D399);
  static const Color darkGreenTint = Color(0xFF0E2918);
  static const Color darkEmeraldSoft = Color(0xFF064E3B);
  static const Color darkOrange = Color(0xFFFF9816);
  static const Color darkAmber = Color(0xFFFBBF24);
  static const Color darkOrangeTint = Color(0xFF2E1B06);
  static const Color darkAmberSoft = Color(0xFF451A03);
  static const Color darkPurple = Color(0xFFA38BFF);
  static const Color darkPurpleTint = Color(0xFF1E1638);
  static const Color darkScrim = Color(0xB3000000);

  // Shared Gradients (Sparks Match Card & Outbound Chat Bubbles)
  static const Color sparksGradientStart = Color(0xFF1E40AF);
  static const Color sparksGradientMid = Color(0xFF1D4ED8);
  static const Color sparksGradientEnd = Color(0xFF2563EB);
}

/// Semantic theme extension providing Light and Dark color tokens.
@immutable
class TrashlyColors extends ThemeExtension<TrashlyColors> {
  const TrashlyColors({
    required this.canvas,
    required this.surface,
    required this.cardSurface,
    required this.surfaceRecessed,
    required this.surfaceControl,
    required this.surfacePill,
    required this.surfacePressed,
    required this.border,
    required this.borderSubtle,
    required this.divider,
    required this.inkPrimary,
    required this.inkSecondary,
    required this.inkMuted,
    required this.inkGhost,
    required this.inkPlaceholder,
    required this.primaryAction,
    required this.onPrimaryAction,
    required this.primaryActionPressed,
    required this.roseAccent,
    required this.brandRed,
    required this.brandRedShade,
    required this.accentBlue,
    required this.accentBlueTint,
    required this.accentGreen,
    required this.accentGreenTint,
    required this.accentRed,
    required this.accentRedTint,
    required this.accentRedBorder,
    required this.accentOrange,
    required this.accentOrangeTint,
    required this.accentPurple,
    required this.accentPurpleTint,
    required this.error,
    required this.scrim,
    required this.connectCanvas,
  });

  final Color canvas;
  final Color surface;
  final Color cardSurface;
  final Color surfaceRecessed;
  final Color surfaceControl;
  final Color surfacePill;
  final Color surfacePressed;
  final Color border;
  final Color borderSubtle;
  final Color divider;
  final Color inkPrimary;
  final Color inkSecondary;
  final Color inkMuted;
  final Color inkGhost;
  final Color inkPlaceholder;
  final Color primaryAction;
  final Color onPrimaryAction;
  final Color primaryActionPressed;
  final Color roseAccent;
  final Color brandRed;
  final Color brandRedShade;
  final Color accentBlue;
  final Color accentBlueTint;
  final Color accentGreen;
  final Color accentGreenTint;
  final Color accentRed;
  final Color accentRedTint;
  final Color accentRedBorder;
  final Color accentOrange;
  final Color accentOrangeTint;
  final Color accentPurple;
  final Color accentPurpleTint;
  final Color error;
  final Color scrim;
  final Color connectCanvas;

  static const TrashlyColors light = TrashlyColors(
    canvas: AppColors.lightCanvas,
    surface: AppColors.lightSurface,
    cardSurface: AppColors.lightSurface,
    surfaceRecessed: AppColors.lightRecessedVibrant,
    surfaceControl: AppColors.lightSurfaceContainerLow,
    surfacePill: AppColors.lightSurfaceContainer,
    surfacePressed: AppColors.lightSurfacePressed,
    border: AppColors.lightBorderVibrant,
    borderSubtle: AppColors.lightBorderSubtleVibrant,
    divider: AppColors.lightBorderSubtleVibrant,
    inkPrimary: AppColors.lightInkPrimary,
    inkSecondary: AppColors.lightInkSecondary,
    inkMuted: AppColors.lightInkMuted,
    inkGhost: AppColors.lightInkGhost,
    inkPlaceholder: AppColors.lightInkPlaceholder,
    primaryAction: AppColors.lightRose,
    onPrimaryAction: AppColors.lightSurface,
    primaryActionPressed: AppColors.lightBrandRedShade,
    roseAccent: AppColors.lightRose,
    brandRed: AppColors.lightBrandRed,
    brandRedShade: AppColors.lightBrandRedShade,
    accentBlue: AppColors.lightBlueAccent,
    accentBlueTint: AppColors.lightBlueSoft,
    accentGreen: AppColors.lightGreen,
    accentGreenTint: AppColors.lightEmeraldSoft,
    accentRed: AppColors.lightRed,
    accentRedTint: AppColors.lightDangerSoft,
    accentRedBorder: AppColors.lightRedTintBorder,
    accentOrange: AppColors.lightAmber,
    accentOrangeTint: AppColors.lightAmberSoft,
    accentPurple: AppColors.lightPurple,
    accentPurpleTint: AppColors.lightPurpleTint,
    error: AppColors.lightDanger,
    scrim: AppColors.lightScrim,
    connectCanvas: AppColors.lightConnectCanvas,
  );

  static const TrashlyColors dark = TrashlyColors(
    canvas: AppColors.darkCanvas,
    surface: AppColors.darkSurface,
    cardSurface: AppColors.darkCardSurface,
    surfaceRecessed: AppColors.darkSurfaceRecessed,
    surfaceControl: AppColors.darkSurfaceControl,
    surfacePill: AppColors.darkPillBg,
    surfacePressed: AppColors.darkSurfacePressed,
    border: AppColors.darkBorder,
    borderSubtle: AppColors.darkBorderModal,
    divider: AppColors.darkDivider,
    inkPrimary: AppColors.darkInkPrimary,
    inkSecondary: AppColors.darkInkSecondary,
    inkMuted: AppColors.darkInkGray,
    inkGhost: AppColors.darkInkGhost,
    inkPlaceholder: AppColors.darkInkPlaceholder,
    primaryAction: AppColors.darkPrimaryAccent,
    onPrimaryAction: AppColors.darkInkPrimary,
    primaryActionPressed: AppColors.darkPrimaryAccentPressed,
    roseAccent: AppColors.darkRose,
    brandRed: AppColors.darkPrimaryAccent,
    brandRedShade: AppColors.darkBrandRedShade,
    accentBlue: AppColors.darkBlueAccent,
    accentBlueTint: AppColors.darkBlueSoft,
    accentGreen: AppColors.darkEmerald,
    accentGreenTint: AppColors.darkEmeraldSoft,
    accentRed: AppColors.darkRedText,
    accentRedTint: AppColors.darkRedTint,
    accentRedBorder: AppColors.darkRedTintBorder,
    accentOrange: AppColors.darkAmber,
    accentOrangeTint: AppColors.darkAmberSoft,
    accentPurple: AppColors.darkPurple,
    accentPurpleTint: AppColors.darkPurpleTint,
    error: AppColors.darkRedText,
    scrim: AppColors.darkScrim,
    connectCanvas: AppColors.darkCanvas,
  );

  @override
  TrashlyColors copyWith({
    Color? canvas,
    Color? surface,
    Color? cardSurface,
    Color? surfaceRecessed,
    Color? surfaceControl,
    Color? surfacePill,
    Color? surfacePressed,
    Color? border,
    Color? borderSubtle,
    Color? divider,
    Color? inkPrimary,
    Color? inkSecondary,
    Color? inkMuted,
    Color? inkGhost,
    Color? inkPlaceholder,
    Color? primaryAction,
    Color? onPrimaryAction,
    Color? primaryActionPressed,
    Color? roseAccent,
    Color? brandRed,
    Color? brandRedShade,
    Color? accentBlue,
    Color? accentBlueTint,
    Color? accentGreen,
    Color? accentGreenTint,
    Color? accentRed,
    Color? accentRedTint,
    Color? accentRedBorder,
    Color? accentOrange,
    Color? accentOrangeTint,
    Color? accentPurple,
    Color? accentPurpleTint,
    Color? error,
    Color? scrim,
    Color? connectCanvas,
  }) {
    return TrashlyColors(
      canvas: canvas ?? this.canvas,
      surface: surface ?? this.surface,
      cardSurface: cardSurface ?? this.cardSurface,
      surfaceRecessed: surfaceRecessed ?? this.surfaceRecessed,
      surfaceControl: surfaceControl ?? this.surfaceControl,
      surfacePill: surfacePill ?? this.surfacePill,
      surfacePressed: surfacePressed ?? this.surfacePressed,
      border: border ?? this.border,
      borderSubtle: borderSubtle ?? this.borderSubtle,
      divider: divider ?? this.divider,
      inkPrimary: inkPrimary ?? this.inkPrimary,
      inkSecondary: inkSecondary ?? this.inkSecondary,
      inkMuted: inkMuted ?? this.inkMuted,
      inkGhost: inkGhost ?? this.inkGhost,
      inkPlaceholder: inkPlaceholder ?? this.inkPlaceholder,
      primaryAction: primaryAction ?? this.primaryAction,
      onPrimaryAction: onPrimaryAction ?? this.onPrimaryAction,
      primaryActionPressed: primaryActionPressed ?? this.primaryActionPressed,
      roseAccent: roseAccent ?? this.roseAccent,
      brandRed: brandRed ?? this.brandRed,
      brandRedShade: brandRedShade ?? this.brandRedShade,
      accentBlue: accentBlue ?? this.accentBlue,
      accentBlueTint: accentBlueTint ?? this.accentBlueTint,
      accentGreen: accentGreen ?? this.accentGreen,
      accentGreenTint: accentGreenTint ?? this.accentGreenTint,
      accentRed: accentRed ?? this.accentRed,
      accentRedTint: accentRedTint ?? this.accentRedTint,
      accentRedBorder: accentRedBorder ?? this.accentRedBorder,
      accentOrange: accentOrange ?? this.accentOrange,
      accentOrangeTint: accentOrangeTint ?? this.accentOrangeTint,
      accentPurple: accentPurple ?? this.accentPurple,
      accentPurpleTint: accentPurpleTint ?? this.accentPurpleTint,
      error: error ?? this.error,
      scrim: scrim ?? this.scrim,
      connectCanvas: connectCanvas ?? this.connectCanvas,
    );
  }

  @override
  TrashlyColors lerp(covariant ThemeExtension<TrashlyColors>? other, double t) {
    if (other is! TrashlyColors) return this;
    return TrashlyColors(
      canvas: Color.lerp(canvas, other.canvas, t) ?? canvas,
      surface: Color.lerp(surface, other.surface, t) ?? surface,
      cardSurface: Color.lerp(cardSurface, other.cardSurface, t) ?? cardSurface,
      surfaceRecessed:
          Color.lerp(surfaceRecessed, other.surfaceRecessed, t) ??
              surfaceRecessed,
      surfaceControl:
          Color.lerp(surfaceControl, other.surfaceControl, t) ?? surfaceControl,
      surfacePill: Color.lerp(surfacePill, other.surfacePill, t) ?? surfacePill,
      surfacePressed:
          Color.lerp(surfacePressed, other.surfacePressed, t) ?? surfacePressed,
      border: Color.lerp(border, other.border, t) ?? border,
      borderSubtle:
          Color.lerp(borderSubtle, other.borderSubtle, t) ?? borderSubtle,
      divider: Color.lerp(divider, other.divider, t) ?? divider,
      inkPrimary: Color.lerp(inkPrimary, other.inkPrimary, t) ?? inkPrimary,
      inkSecondary:
          Color.lerp(inkSecondary, other.inkSecondary, t) ?? inkSecondary,
      inkMuted: Color.lerp(inkMuted, other.inkMuted, t) ?? inkMuted,
      inkGhost: Color.lerp(inkGhost, other.inkGhost, t) ?? inkGhost,
      inkPlaceholder:
          Color.lerp(inkPlaceholder, other.inkPlaceholder, t) ?? inkPlaceholder,
      primaryAction:
          Color.lerp(primaryAction, other.primaryAction, t) ?? primaryAction,
      onPrimaryAction:
          Color.lerp(onPrimaryAction, other.onPrimaryAction, t) ??
              onPrimaryAction,
      primaryActionPressed:
          Color.lerp(primaryActionPressed, other.primaryActionPressed, t) ??
              primaryActionPressed,
      roseAccent: Color.lerp(roseAccent, other.roseAccent, t) ?? roseAccent,
      brandRed: Color.lerp(brandRed, other.brandRed, t) ?? brandRed,
      brandRedShade:
          Color.lerp(brandRedShade, other.brandRedShade, t) ?? brandRedShade,
      accentBlue: Color.lerp(accentBlue, other.accentBlue, t) ?? accentBlue,
      accentBlueTint:
          Color.lerp(accentBlueTint, other.accentBlueTint, t) ?? accentBlueTint,
      accentGreen: Color.lerp(accentGreen, other.accentGreen, t) ?? accentGreen,
      accentGreenTint:
          Color.lerp(accentGreenTint, other.accentGreenTint, t) ??
              accentGreenTint,
      accentRed: Color.lerp(accentRed, other.accentRed, t) ?? accentRed,
      accentRedTint:
          Color.lerp(accentRedTint, other.accentRedTint, t) ?? accentRedTint,
      accentRedBorder:
          Color.lerp(accentRedBorder, other.accentRedBorder, t) ??
              accentRedBorder,
      accentOrange:
          Color.lerp(accentOrange, other.accentOrange, t) ?? accentOrange,
      accentOrangeTint:
          Color.lerp(accentOrangeTint, other.accentOrangeTint, t) ??
              accentOrangeTint,
      accentPurple:
          Color.lerp(accentPurple, other.accentPurple, t) ?? accentPurple,
      accentPurpleTint:
          Color.lerp(accentPurpleTint, other.accentPurpleTint, t) ??
              accentPurpleTint,
      error: Color.lerp(error, other.error, t) ?? error,
      scrim: Color.lerp(scrim, other.scrim, t) ?? scrim,
      connectCanvas:
          Color.lerp(connectCanvas, other.connectCanvas, t) ?? connectCanvas,
    );
  }
}

/// Convenience accessor for [TrashlyColors] from [BuildContext].
extension TrashlyColorsContext on BuildContext {
  TrashlyColors get trashlyColors {
    final ext = Theme.of(this).extension<TrashlyColors>();
    if (ext != null) return ext;
    return Theme.of(this).brightness == Brightness.dark
        ? TrashlyColors.dark
        : TrashlyColors.light;
  }
}
