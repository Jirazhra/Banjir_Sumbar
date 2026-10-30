import 'package:flutter/material.dart';

abstract final class AppTheme {
  static const primary = Color(0xFF1976D2);
  static const background = Color(0xFFF2F7FC);
  static const surface = Colors.white;
  static const textPrimary = Color(0xFF17212B);
  static const textSecondary = Color(0xFF526273);

  static ThemeData get light => ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: primary, primary: primary),
        scaffoldBackgroundColor: background,
        textTheme: const TextTheme(
          headlineMedium: TextStyle(color: textPrimary, fontWeight: FontWeight.w700),
          titleLarge: TextStyle(color: textPrimary, fontWeight: FontWeight.w700),
          bodyLarge: TextStyle(color: textPrimary),
          bodyMedium: TextStyle(color: textSecondary),
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            foregroundColor: Colors.white,
            backgroundColor: primary,
            minimumSize: const Size(48, 54),
            textStyle: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(48, 54),
            foregroundColor: textPrimary,
            side: const BorderSide(color: Color(0xFFD3DCE5)),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          ),
        ),
      );

  static ThemeData get dark => ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        colorScheme: ColorScheme.fromSeed(seedColor: primary, brightness: Brightness.dark),
        scaffoldBackgroundColor: const Color(0xFF111A22),
        appBarTheme: const AppBarTheme(backgroundColor: primary, foregroundColor: Colors.white),
        textTheme: const TextTheme(
          headlineMedium: TextStyle(fontWeight: FontWeight.w700),
          titleLarge: TextStyle(fontWeight: FontWeight.w700),
          bodyLarge: TextStyle(color: Color(0xFFEAF0F6)),
          bodyMedium: TextStyle(color: Color(0xFFB7C3CF)),
        ),
      );
}
