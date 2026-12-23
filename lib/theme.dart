import 'package:flutter/material.dart';

/// Farben und Schriften von Manna: weisses Papier, Petrol, rotes Bändchen.
abstract final class MannaColors {
  static const petrol = Color(0xFF0E4A57);
  static const ribbon = Color(0xFFC4164F);
  static const ink = Color(0xFF10272D);
  static const muted = Color(0xFF4B6066);
  static const line = Color(0x1F10272D);
  static const mist = Color(0xFFE9F1EE);
  static const night = Color(0xFF33397E);
}

/// Die Schriften sind variabel: Die Stärke steht zusätzlich als Achse da.
TextStyle serif(double size, {Color? color, double height = 1.2}) => TextStyle(
      fontFamily: 'Literata',
      fontSize: size,
      height: height,
      color: color,
      fontVariations: const [FontVariation('wght', 480)],
    );

TextStyle sans(double size, {Color? color, bool strong = false, double height = 1.4}) => TextStyle(
      fontFamily: 'HankenGrotesk',
      fontSize: size,
      height: height,
      color: color,
      fontWeight: strong ? FontWeight.w600 : FontWeight.w400,
      fontVariations: [FontVariation('wght', strong ? 600 : 430)],
    );

ThemeData mannaTheme() {
  final scheme = ColorScheme.fromSeed(seedColor: MannaColors.petrol).copyWith(
    primary: MannaColors.petrol,
    onPrimary: Colors.white,
    surface: Colors.white,
    onSurface: MannaColors.ink,
    onSurfaceVariant: MannaColors.muted,
    outlineVariant: MannaColors.line,
    secondaryContainer: MannaColors.mist,
    surfaceContainer: Colors.white,
    surfaceContainerHigh: Colors.white,
  );
  final button = RoundedRectangleBorder(borderRadius: BorderRadius.circular(12));
  return ThemeData(
    colorScheme: scheme,
    fontFamily: 'HankenGrotesk',
    splashFactory: NoSplash.splashFactory,
    scaffoldBackgroundColor: Colors.white,
    dividerTheme: const DividerThemeData(color: MannaColors.line, space: 1, thickness: 1),
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      titleTextStyle: serif(24, color: MannaColors.ink),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(minimumSize: const Size(64, 52), shape: button, textStyle: sans(17, strong: true)),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(minimumSize: const Size(64, 48), shape: button, textStyle: sans(16)),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: Colors.white,
      indicatorColor: MannaColors.mist,
      height: 68,
      labelTextStyle: WidgetStatePropertyAll(sans(13, color: MannaColors.ink)),
    ),
  );
}
