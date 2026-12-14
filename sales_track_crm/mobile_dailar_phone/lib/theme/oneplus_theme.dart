import 'package:flutter/material.dart';

/// Exact OnePlus 11R / Material 3 dark dialer palette matching the reference screenshots.
class OnePlusColors {
  static const Color bgDark = Color(0xFF111219);
  static const Color drawerBg = Color(0xFF171923);
  static const Color surfaceDark = Color(0xFF1B1D26);
  static const Color surfaceElevated = Color(0xFF232530);
  static const Color pillDark = Color(0xFF2A2D3A);
  static const Color navPillActive = Color(0xFF3E425D);
  static const Color borderDark = Color(0xFF2F3342);

  static const Color onePlusRed = Color(0xFFE53935);
  static const Color callGreen = Color(0xFF6BC47A);
  static const Color callGreenText = Color(0xFF0A1F0E);
  static const Color accentBlue = Color(0xFF9AB0F5);
  static const Color sectionLabel = Color(0xFFB4BFEB);
  static const Color accentAmber = Color(0xFFF5A623);

  static const Color textPrimary = Color(0xFFE6E8F0);
  static const Color textSecondary = Color(0xFFA0A5B8);
  static const Color textMuted = Color(0xFF70768C);

  static const List<Color> avatarPalette = [
    Color(0xFF8C4A27),
    Color(0xFF1B7A43),
    Color(0xFF7C4D2B),
    Color(0xFF4A6FA5),
    Color(0xFF8E4585),
    Color(0xFF2E6F6E),
    Color(0xFF9E3B3B),
    Color(0xFF555E9E),
  ];

  static Color avatarColorFor(String seed) {
    if (seed.isEmpty) return avatarPalette[0];
    int hash = 0;
    for (int i = 0; i < seed.length; i++) {
      hash = (hash * 31 + seed.codeUnitAt(i)) & 0x7FFFFFFF;
    }
    return avatarPalette[hash % avatarPalette.length];
  }
}

ThemeData buildOnePlusDarkTheme() {
  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    scaffoldBackgroundColor: OnePlusColors.bgDark,
    colorScheme: const ColorScheme.dark(
      primary: OnePlusColors.accentBlue,
      secondary: OnePlusColors.callGreen,
      error: OnePlusColors.onePlusRed,
      surface: OnePlusColors.surfaceDark,
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: OnePlusColors.bgDark,
      elevation: 0,
      centerTitle: false,
      foregroundColor: OnePlusColors.textPrimary,
    ),
    cardTheme: CardThemeData(
      color: OnePlusColors.surfaceDark,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
      ),
    ),
    dividerColor: OnePlusColors.borderDark,
  );
}
