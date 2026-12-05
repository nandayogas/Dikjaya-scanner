import 'package:flutter/material.dart';

class Dk {
  static const bg = Color(0xFF111215);
  static const surface = Color(0xFF1A1C21);
  static const surface2 = Color(0xFF23262D);
  static const maroon = Color(0xFF8C1D3F);
  static const pink = Color(0xFFF2A7BC);
  static const text = Color(0xFFECEDEF);
  static const muted = Color(0xFF8D929C);
  static const ok = Color(0xFF58C58A);
  static const warn = Color(0xFFE8B04B);
  static const err = Color(0xFFE5566D);
}

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: Dk.maroon,
    brightness: Brightness.dark,
  ).copyWith(
    primary: Dk.pink,
    onPrimary: const Color(0xFF3A0A1B),
    secondary: Dk.maroon,
    surface: Dk.surface,
    onSurface: Dk.text,
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: Dk.bg,
    appBarTheme: const AppBarTheme(
      backgroundColor: Dk.bg,
      foregroundColor: Dk.text,
      elevation: 0,
      centerTitle: false,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: Dk.maroon,
        foregroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: Dk.pink,
        side: const BorderSide(color: Dk.maroon),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
  );
}
