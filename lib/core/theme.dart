
import 'package:flutter/material.dart';

class WeRideColors {
  static const Color background = Color(0xFFF7F6FC);
  static const Color lavender = Color(0xFFE9E2FA);
  static const Color primary = Color(0xFF7C3AED);
  static const Color primaryLight = Color(0xFFA78BFA);

  static const Color surface = Color(0xFFFFFFFF);
  static const Color textPrimary = Color(0xFF17151D);
  static const Color textSecondary = Color(0xFF777482);

  static const Color border = Color(0xFFE8E5EF);
  static const Color success = Color(0xFF26966C);
  static const Color error = Color(0xFFD94355);
}

class WeRideTheme {
  static ThemeData get lightTheme {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,

      scaffoldBackgroundColor: WeRideColors.background,

      colorScheme: ColorScheme.fromSeed(
        seedColor: WeRideColors.primary,
        brightness: Brightness.light,
        surface: WeRideColors.surface,
      ),

      appBarTheme: const AppBarTheme(
        backgroundColor: WeRideColors.background,
        foregroundColor: WeRideColors.textPrimary,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: WeRideColors.textPrimary,
          fontSize: 21,
          fontWeight: FontWeight.w700,
        ),
      ),

      textTheme: const TextTheme(
        headlineLarge: TextStyle(
          fontSize: 30,
          fontWeight: FontWeight.bold,
          color: WeRideColors.textPrimary,
        ),
        headlineMedium: TextStyle(
          fontSize: 24,
          fontWeight: FontWeight.bold,
          color: WeRideColors.textPrimary,
        ),
        titleLarge: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w600,
          color: WeRideColors.textPrimary,
        ),
        bodyLarge: TextStyle(
          fontSize: 16,
          color: WeRideColors.textPrimary,
        ),
        bodyMedium: TextStyle(
          fontSize: 14,
          color: WeRideColors.textSecondary,
        ),
      ),

      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: WeRideColors.surface,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 16,
        ),
        hintStyle: const TextStyle(
          color: WeRideColors.textSecondary,
          fontSize: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(
            color: WeRideColors.border,
          ),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(
            color: WeRideColors.border,
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(
            color: WeRideColors.primary,
            width: 1.5,
          ),
        ),
      ),

      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: WeRideColors.primary,
          foregroundColor: Colors.white,
          elevation: 0,
          minimumSize: const Size(double.infinity, 52),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),

      cardTheme: CardThemeData(
        color: WeRideColors.surface,
        elevation: 1,
        shadowColor: Colors.black.withValues(alpha: 0.04),
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(
            color: WeRideColors.border,
          ),
        ),
      ),

      dividerTheme: const DividerThemeData(
        color: WeRideColors.border,
      ),
    );
  }
}
