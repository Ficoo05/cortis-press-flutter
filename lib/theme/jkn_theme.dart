import 'package:flutter/material.dart';

/// Design tokens diekstrak dari file Figma:
/// "Mobile JKN — UI/UX Case Study & Redesign" (Style page 6:1076)
class JknColors {
  // Brand Blue-Cyan (Mobile JKN Redesign)
  static const Color primaryDeep = Color(0xFF005B80);
  static const Color primary = Color(0xFF1496C9);
  static const Color primaryLight = Color(0xFF26A8DB);
  static const Color primarySky = Color(0xFF3FB8E8);
  static const Color primaryTint = Color(0xFFE1F6FF);
  static const Color primarySurface = Color(0xFFF5FCFF);

  // Neutral
  static const Color bg = Color(0xFFF8FCFF);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color border = Color(0xFFE2E2E2);
  static const Color textDark = Color(0xFF221C1C);
  static const Color textMuted = Color(0xFF828282);
  static const Color textSoft = Color(0xFFABABAB);

  // Semantic Status
  static const Color success = Color(0xFF0C9D61);
  static const Color successSoft = Color(0xFFE5F5EC);
  static const Color warning = Color(0xFFFE9B0E);
  static const Color warningSoft = Color(0xFFFFF7E1);
  static const Color danger = Color(0xFFEC2D30);
  static const Color dangerSoft = Color(0xFFFEF2F2);

  // Biomarker Channel Accents
  static const Color kanalA = Color(0xFFC82B78); // BT-TMAH Magenta
  static const Color kanalB = Color(0xFF1496C9); // Bromothymol Blue / NaCl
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
      backgroundColor: JknColors.surface,
      foregroundColor: JknColors.textDark,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      color: JknColors.surface,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: JknColors.border),
      ),
    ),
    textTheme: const TextTheme(
      titleLarge: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: JknColors.textDark),
      titleMedium: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: JknColors.textDark),
      bodyMedium: TextStyle(fontSize: 13.5, color: JknColors.textDark),
      bodySmall: TextStyle(fontSize: 12, color: JknColors.textMuted),
    ),
  );
}
