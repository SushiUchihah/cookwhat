import 'package:flutter/material.dart';

/// Warm, appetising colours: sunny yellow + amber, tomato-red accents, cream background.
/// Text stays dark brown so it is easy to read on yellow.
class AppColors {
  static const yellow = Color(0xFFFFC22E); // main buttons, highlights
  static const amber = Color(0xFFF59E0B); // stronger yellow-orange
  static const tomato = Color(0xFFE4572E); // accents: "buy", badges
  static const cream = Color(0xFFFFF8E8); // page background
  static const butter = Color(0xFFFFEDB8); // soft yellow fills
  static const brown = Color(0xFF3B2A1A); // text on yellow
  static const herb = Color(0xFF3F9142); // "you have it" green
  static const star = Color(0xFFFFB300);

  /// Header gradient (Home banner, splash, login)
  static const sunrise = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFFFD54F), Color(0xFFFFB74D)],
  );
}

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: AppColors.yellow,
    brightness: Brightness.light,
  ).copyWith(
    primary: AppColors.amber,
    onPrimary: Colors.white,
    primaryContainer: AppColors.butter,
    onPrimaryContainer: AppColors.brown,
    secondary: AppColors.tomato,
    onSecondary: Colors.white,
    secondaryContainer: const Color(0xFFFFDCCF),
    onSecondaryContainer: const Color(0xFF5A1A08),
    surface: AppColors.cream,
    onSurface: AppColors.brown,
    surfaceContainerLowest: Colors.white,
    surfaceContainerLow: const Color(0xFFFFFBF2),
    surfaceContainer: const Color(0xFFFFF3D6),
    surfaceContainerHigh: const Color(0xFFFFEDC4),
    surfaceContainerHighest: const Color(0xFFFFE6B0),
    onSurfaceVariant: const Color(0xFF6B5640),
    outline: const Color(0xFFD9C29A),
    outlineVariant: const Color(0xFFEFDDB8),
  );

  final rounded = RoundedRectangleBorder(borderRadius: BorderRadius.circular(16));

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: AppColors.cream,
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.cream,
      foregroundColor: AppColors.brown,
      elevation: 0,
      scrolledUnderElevation: 2,
      centerTitle: false,
      titleTextStyle: TextStyle(
          fontSize: 22, fontWeight: FontWeight.w800, color: AppColors.brown, letterSpacing: -0.3),
    ),
    cardTheme: CardThemeData(
      color: Colors.white,
      elevation: 2,
      shadowColor: const Color(0x33B8860B),
      surfaceTintColor: Colors.transparent,
      margin: const EdgeInsets.symmetric(vertical: 6),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.yellow,
        foregroundColor: AppColors.brown,
        textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        shape: rounded,
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.yellow,
        foregroundColor: AppColors.brown,
        textStyle: const TextStyle(fontWeight: FontWeight.w700),
        shape: rounded,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.brown,
        side: const BorderSide(color: AppColors.amber, width: 1.4),
        shape: rounded,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: const Color(0xFFB45309)),
    ),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: AppColors.yellow,
      foregroundColor: AppColors.brown,
    ),
    chipTheme: ChipThemeData(
      backgroundColor: Colors.white,
      selectedColor: AppColors.butter,
      side: const BorderSide(color: Color(0xFFEFDDB8)),
      labelStyle: const TextStyle(color: AppColors.brown, fontWeight: FontWeight.w500),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Color(0xFFEFDDB8)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.amber, width: 2),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: Colors.white,
      indicatorColor: AppColors.butter,
      elevation: 8,
      shadowColor: const Color(0x33B8860B),
      labelTextStyle: WidgetStateProperty.resolveWith((s) => TextStyle(
            fontSize: 12,
            fontWeight: s.contains(WidgetState.selected) ? FontWeight.w700 : FontWeight.w500,
            color: AppColors.brown,
          )),
      iconTheme: WidgetStateProperty.resolveWith((s) => IconThemeData(
            color: s.contains(WidgetState.selected) ? const Color(0xFFB45309) : const Color(0xFF8A7560),
          )),
    ),
    snackBarTheme: const SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: AppColors.brown,
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(color: AppColors.amber),
    dividerTheme: const DividerThemeData(color: Color(0xFFEFDDB8)),
  );
}
