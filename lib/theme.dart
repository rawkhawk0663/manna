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

/// Farben, die sich mit hell und dunkel ändern.
extension MannaContext on BuildContext {
  ColorScheme get _c => Theme.of(this).colorScheme;
  Color get petrol => _c.primary;
  Color get onPetrol => _c.onPrimary;
  Color get ink => _c.onSurface;
  Color get muted => _c.onSurfaceVariant;
  Color get mist => _c.secondaryContainer;
}

ThemeData mannaTheme({bool dark = false}) {
  final paper = dark ? const Color(0xFF0B2127) : Colors.white;
  final raised = dark ? const Color(0xFF12303A) : Colors.white;
  final ink = dark ? const Color(0xFFEDF4F3) : MannaColors.ink;
  final line = dark ? const Color(0x2BEDF4F3) : MannaColors.line;
  final scheme = ColorScheme.fromSeed(
    seedColor: MannaColors.petrol,
    brightness: dark ? Brightness.dark : Brightness.light,
  ).copyWith(
    primary: dark ? const Color(0xFF9AD5D6) : MannaColors.petrol,
    onPrimary: dark ? const Color(0xFF06262E) : Colors.white,
    surface: paper,
    onSurface: ink,
    onSurfaceVariant: dark ? const Color(0xFFA9BFC2) : MannaColors.muted,
    outlineVariant: line,
    secondaryContainer: dark ? const Color(0xFF17363F) : MannaColors.mist,
    surfaceContainerLow: raised,
    surfaceContainer: paper,
    surfaceContainerHigh: raised,
  );
  final button = RoundedRectangleBorder(borderRadius: BorderRadius.circular(12));
  return ThemeData(
    colorScheme: scheme,
    fontFamily: 'HankenGrotesk',
    splashFactory: NoSplash.splashFactory,
    scaffoldBackgroundColor: paper,
    dividerTheme: DividerThemeData(color: line, space: 1, thickness: 1),
    appBarTheme: AppBarTheme(
      backgroundColor: paper,
      surfaceTintColor: Colors.transparent,
      titleTextStyle: serif(24, color: ink),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(minimumSize: const Size(64, 52), shape: button, textStyle: sans(17, strong: true)),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(minimumSize: const Size(64, 48), shape: button, textStyle: sans(16)),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: paper,
      indicatorColor: scheme.secondaryContainer,
      height: 68,
      labelTextStyle: WidgetStatePropertyAll(sans(13, color: ink)),
    ),
  );
}
