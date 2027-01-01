import 'package:flutter/material.dart';

/// Design tokens Apple iOS / Health style untuk CORTIS-PRESS
class JknColors {
  // iOS System Blue & Accents
  static const Color primaryDeep = Color(0xFF005ECB);
  static const Color primary = Color(0xFF007AFF);
  static const Color primaryLight = Color(0xFF5AC8FA);
  static const Color primarySky = Color(0xFF64D2FF);
  static const Color primaryTint = Color(0xFFE5F1FF);
  static const Color primarySurface = Color(0xFFF5F9FF);

  // iOS Grouped Canvas & Neutrals
  static const Color bg = Color(0xFFF2F2F7);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color border = Color(0xFFE5E5EA);
  static const Color textDark = Color(0xFF1C1C1E);
  static const Color textMuted = Color(0xFF636366);
  static const Color textSoft = Color(0xFF8E8E93);

  // Semantic iOS Status
  static const Color success = Color(0xFF248A3D);
  static const Color successSoft = Color(0xFFEAF9EE);
  static const Color warning = Color(0xFFB86C00);
  static const Color warningSoft = Color(0xFFFFF5E0);
  static const Color danger = Color(0xFFD70015);
  static const Color dangerSoft = Color(0xFFFFEAEA);

  // Biomarker Channel Accents
  static const Color kanalA = Color(0xFFD82C7D); // BT-TMAH Magenta
  static const Color kanalB = Color(0xFF007AFF); // Klorida (Cl⁻) bebas merkuri
}

ThemeData buildJknTheme() {
  return ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(
      seedColor: JknColors.primary,
      primary: JknColors.primary,
      secondary: JknColors.primaryDeep,
      surface: JknColors.bg,
    ),
    scaffoldBackgroundColor: JknColors.bg,
    appBarTheme: const AppBarTheme(
      centerTitle: false,
      backgroundColor: JknColors.bg,
      foregroundColor: JknColors.textDark,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      color: JknColors.surface,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
      ),
    ),
    textTheme: const TextTheme(
      titleLarge: TextStyle(fontSize: 19, fontWeight: FontWeight.w700, color: JknColors.textDark, letterSpacing: -0.3),
      titleMedium: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: JknColors.textDark, letterSpacing: -0.2),
      bodyMedium: TextStyle(fontSize: 13.5, color: JknColors.textDark),
      bodySmall: TextStyle(fontSize: 12, color: JknColors.textMuted),
    ),
  );
}
