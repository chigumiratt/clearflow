import 'package:flutter/material.dart';

/// ClearFlow brand colours.
class Brand {
  static const teal = Color(0xFF103D46);
  static const emerald = Color(0xFF159B88);
  static const cloud = Color(0xFFF4F7FA);
  static const midnight = Color(0xFF172B4D);
  static const danger = Color(0xFFC0392B);
  static const warning = Color(0xFFD68910);
  static const info = Color(0xFF2F6FB0);
  static const purple = Color(0xFF6B4FA0);

  static const darkBg = Color(0xFF0A141C);
  static const darkSurface = Color(0xFF112029);
}

ThemeData buildTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final scheme = ColorScheme.fromSeed(seedColor: Brand.teal, brightness: brightness).copyWith(
    primary: dark ? Brand.emerald : Brand.teal,
    onPrimary: Colors.white,
    secondary: Brand.emerald,
    surface: dark ? Brand.darkSurface : Colors.white,
    onSurface: dark ? const Color(0xFFE4ECF1) : Brand.midnight,
    error: Brand.danger,
  );
  final border = dark ? Colors.white12 : const Color(0xFFE1E7ED);

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: dark ? Brand.darkBg : Brand.cloud,
    appBarTheme: AppBarTheme(
      backgroundColor: dark ? Brand.darkSurface : Brand.teal,
      foregroundColor: Colors.white,
      elevation: 0,
      scrolledUnderElevation: 0,
      titleTextStyle: const TextStyle(fontSize: 19, fontWeight: FontWeight.w600, color: Colors.white),
    ),
    tabBarTheme: const TabBarThemeData(
      labelColor: Colors.white,
      unselectedLabelColor: Colors.white70,
      indicatorColor: Brand.emerald,
      dividerColor: Colors.transparent,
      indicatorSize: TabBarIndicatorSize.label,
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      margin: EdgeInsets.zero,
      color: scheme.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: border)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: dark ? const Color(0xFF162833) : Colors.white,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: border)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: border)),
      focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Brand.emerald, width: 2)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: Brand.emerald,
        foregroundColor: Colors.white,
        minimumSize: const Size(64, 50),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
      ),
    ),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: Brand.emerald,
      foregroundColor: Colors.white,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: dark ? Brand.darkSurface : Colors.white,
      indicatorColor: Brand.emerald.withValues(alpha: 0.18),
    ),
    dividerTheme: DividerThemeData(color: border, space: 1),
  );
}
