/// Colours and text styles for the castle.
library;

import 'package:flutter/material.dart';

class CastleColors {
  static const background = Color(0xFF0D0B11);
  static const surface = Color(0xFF191420);
  static const surfaceHigh = Color(0xFF241C2C);
  static const line = Color(0xFF3A2F42);
  static const gold = Color(0xFFC9A227);
  static const goldSoft = Color(0xFFE3C871);
  static const parchment = Color(0xFFEDE6DA);
  static const muted = Color(0xFF9C93A6);
  static const blood = Color(0xFFA4161A);
  static const traitorRed = Color(0xFFD14646);

  /// Colours for the player avatars.
  static const avatars = [
    Color(0xFF6C5B7B),
    Color(0xFF355C7D),
    Color(0xFF8C5E58),
    Color(0xFF4E6E58),
    Color(0xFF7A5C3E),
    Color(0xFF5A6B8C),
    Color(0xFF8C4A5E),
    Color(0xFF506A63),
    Color(0xFF69507B),
    Color(0xFFC9A227),
  ];

  static Color avatar(int index) => avatars[index % avatars.length];
}

ThemeData buildTheme() {
  final base = ThemeData.dark(useMaterial3: true);
  return base.copyWith(
    scaffoldBackgroundColor: CastleColors.background,
    colorScheme: base.colorScheme.copyWith(
      primary: CastleColors.gold,
      secondary: CastleColors.goldSoft,
      surface: CastleColors.surface,
      error: CastleColors.blood,
    ),
    textTheme: base.textTheme.apply(
      bodyColor: CastleColors.parchment,
      displayColor: CastleColors.parchment,
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.transparent,
      elevation: 0,
      centerTitle: true,
      foregroundColor: CastleColors.parchment,
    ),
    dividerColor: CastleColors.line,
    snackBarTheme: const SnackBarThemeData(
      backgroundColor: CastleColors.surfaceHigh,
      contentTextStyle: TextStyle(color: CastleColors.parchment),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: CastleColors.surface,
      hintStyle: const TextStyle(color: CastleColors.muted),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: CastleColors.line),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: CastleColors.line),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: CastleColors.gold),
      ),
    ),
  );
}

class CastleText {
  static const display = TextStyle(
    fontFamily: 'serif',
    fontSize: 30,
    height: 1.15,
    fontWeight: FontWeight.w600,
    color: CastleColors.parchment,
    letterSpacing: 0.4,
  );

  static const title = TextStyle(
    fontFamily: 'serif',
    fontSize: 21,
    height: 1.25,
    fontWeight: FontWeight.w600,
    color: CastleColors.parchment,
  );

  static const body = TextStyle(
    fontSize: 16.5,
    height: 1.45,
    color: CastleColors.parchment,
  );

  static const small = TextStyle(
    fontSize: 14,
    height: 1.4,
    color: CastleColors.muted,
  );

  static const label = TextStyle(
    fontSize: 12.5,
    letterSpacing: 1.6,
    fontWeight: FontWeight.w600,
    color: CastleColors.goldSoft,
  );
}
