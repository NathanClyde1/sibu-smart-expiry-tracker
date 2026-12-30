import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// SibuPantry design tokens — ported from the Stitch design export
/// (`design-reference/stitch_sibu_food_saver_ui/sibupantry_design_system.md`). One source of
/// truth for colours, type, shape and surface layering so feature screens
/// stay consistent. Extend here, not inside screens.
abstract final class AppColors {
  static const brandGreen = Color(0xFF1F7A52);
  static const primary = Color(0xFF00603D);
  static const secondary = Color(0xFF466553);
  static const secondaryContainer = Color(0xFFC8EBD3);

  static const warning = Color(0xFFB45309);
  static const warningContainer = Color(0xFFFEF3C7);
  static const onWarningContainer = Color(0xFF78350F);
  static const overdue = Color(0xFFBA1A1A);
  static const overdueContainer = Color(0xFFFFDAD6);
  static const onOverdueContainer = Color(0xFF410002);

  static const background = Color(0xFFF4F6F4);
  static const surfaceLow = Color(0xFFF1F5EF);
  static const surfaceContainer = Color(0xFFEBEFE9);
  static const outlineVariant = Color(0xFFBEC9C0);
  static const onSurfaceMuted = Color(0xFF5D6F66);
  static const onSurfaceStrong = Color(0xFF20352A);
}

/// Soft drop shadow shared by every white card, so surfaces lift gently off
/// the warm off-white app background instead of relying on hairline borders.
const cardShadow = [
  BoxShadow(
    color: Color(0x0F1F2A22),
    blurRadius: 16,
    offset: Offset(0, 5),
  ),
];

ThemeData appTheme() {
  const scheme = ColorScheme(
    brightness: Brightness.light,
    primary: AppColors.primary,
    onPrimary: Colors.white,
    primaryContainer: AppColors.brandGreen,
    onPrimaryContainer: Colors.white,
    secondary: AppColors.secondary,
    onSecondary: Colors.white,
    secondaryContainer: AppColors.secondaryContainer,
    onSecondaryContainer: Color(0xFF183626),
    tertiary: Color(0xFF893B3E),
    onTertiary: Colors.white,
    tertiaryContainer: Color(0xFFFFDAD9),
    onTertiaryContainer: Color(0xFF3F030B),
    error: AppColors.overdue,
    onError: Colors.white,
    errorContainer: AppColors.overdueContainer,
    onErrorContainer: AppColors.onOverdueContainer,
    surface: AppColors.background,
    onSurface: Color(0xFF181D19),
    surfaceContainerLowest: Colors.white,
    surfaceContainerLow: AppColors.surfaceLow,
    surfaceContainer: AppColors.surfaceContainer,
    surfaceContainerHigh: Color(0xFFE5E9E4),
    surfaceContainerHighest: Color(0xFFDFE4DE),
    onSurfaceVariant: Color(0xFF3F4942),
    outline: Color(0xFF6F7A71),
    outlineVariant: AppColors.outlineVariant,
    inverseSurface: Color(0xFF2D322E),
    onInverseSurface: Color(0xFFEEF2EC),
    inversePrimary: Color(0xFF82D8A8),
    shadow: Colors.black,
    scrim: Colors.black,
    surfaceTint: AppColors.brandGreen,
  );

  // Instrument Sans is the workhorse; Instrument Serif only warms the big
  // greeting moments, per the design system typography scale.
  final base = GoogleFonts.instrumentSansTextTheme();
  final textTheme = base.copyWith(
    displaySmall: GoogleFonts.instrumentSerif(
      fontSize: 30,
      height: 36 / 30,
      color: AppColors.onSurfaceStrong,
    ),
    headlineMedium: GoogleFonts.instrumentSerif(
      fontSize: 26,
      height: 32 / 26,
      color: AppColors.onSurfaceStrong,
    ),
  );

  return ThemeData(
    colorScheme: scheme,
    useMaterial3: true,
    scaffoldBackgroundColor: AppColors.background,
    textTheme: textTheme,
    cardTheme: CardThemeData(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
    ),
    navigationBarTheme: const NavigationBarThemeData(
      indicatorColor: AppColors.secondaryContainer,
      overlayColor: WidgetStatePropertyAll(Colors.transparent),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.outlineVariant),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.outlineVariant),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(50),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
      ),
    ),
    // Outlined buttons (secondary actions like "Dispose" / "Disposal") get the
    // same 12 radius so they sit visually consistent next to filled buttons.
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(50),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
      ),
    ),
  );
}
