import 'package:flutter/material.dart';

class AppColors {
  AppColors._();
  static const Color teal = Color(0xFF1B9490);
  static const Color gold = Color(0xFFD4A027);
  static const Color black = Color(0xFF000000);
  static const Color danger = Color(0xFFB00000);
  static const Color fieldFill = Color(0xFFF4F5F6);
  static const Color border = Color(0xFFE0E3E5);
  static const Color mutedText = Color(0xFF6B7280);
}

ThemeData buildAppTheme() {
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(
      seedColor: AppColors.teal,
      primary: AppColors.teal,
      secondary: AppColors.gold,
    ),
    scaffoldBackgroundColor: Colors.white,
  );

  return base.copyWith(
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.black,
        foregroundColor: Colors.white,
        minimumSize: const Size.fromHeight(52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
        elevation: 3,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: AppColors.teal),
    ),
  );
}
