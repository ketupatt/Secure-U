import 'package:flutter/material.dart';

class AppColors {
  AppColors._();

  // Main SecureU brand colours (kept for existing feature screens).
  static const Color teal = Color(0xFF159B99);
  static const Color darkGreen = Color(0xFF004D49);
  static const Color gold = Color(0xFFDCA322);
  static const Color navy = Color(0xFF202B2A);

  // Modern SecureU dashboard palette.
  static const Color dashboardPrimary = Color(0xFF14786D);
  static const Color dashboardPrimaryDark = Color(0xFF103F3A);
  static const Color dashboardCanvas = Color(0xFFF4F7F6);
  static const Color dashboardSurface = Color(0xFFFFFFFF);
  static const Color dashboardInk = Color(0xFF183B37);
  static const Color dashboardMuted = Color(0xFF71817D);
  static const Color dashboardBorder = Color(0xFFE4ECE9);
  static const Color dashboardMint = Color(0xFFE8F4F1);
  static const Color dashboardGold = Color(0xFFE5B64D);
  static const Color dashboardGoldLight = Color(0xFFFFF6E1);

  // Additional colours for Person 1 screens
  static const Color black = Color(0xFF000000);
  static const Color danger = Color(0xFFB00000);
  static const Color fieldFill = Color(0xFFF4F5F6);
  static const Color border = Color(0xFFE0E3E5);
  static const Color mutedText = Color(0xFF6B7280);

  // Profile and report form (new design)
  static const Color formTeal = Color(0xFF35736E);
  static const Color pageGrey = Color(0xFFF5F5F5);
  static const Color cardBorder = Color(0xFFEAECEE);
  static const Color inputBorder = Color(0xFFC3C8D0);
  static const Color ink = Color(0xFF111827);

  // Background colours
  static const Color background = Color(0xFFFFFFFF);
  static const Color lightTeal = Color(0xFFD7F0EE);
  static const Color lightGold = Color(0xFFFFE9BB);

  // Emergency colours
  static const Color sosRed = Color(0xFFA60000);
  static const Color sosDarkRed = Color(0xFF650000);
  static const Color callButton = Color(0xFF303030);

  // Report status colours
  static const Color submitted = Color(0xFF2196F3);
  static const Color underReview = Color(0xFFFF9800);
  static const Color inProgress = Color(0xFF9C27B0);
  static const Color resolved = Color(0xFF4CAF50);
  static const Color closed = Color(0xFF757575);
}

// Shared SecureU theme
ThemeData buildAppTheme() {
  final base = ThemeData(
    useMaterial3: true,
    fontFamily: 'Inter',
    colorScheme: ColorScheme.fromSeed(
      seedColor: AppColors.dashboardPrimary,
      primary: AppColors.dashboardPrimary,
      secondary: AppColors.dashboardGold,
      surface: AppColors.dashboardSurface,
    ),
    scaffoldBackgroundColor: AppColors.dashboardCanvas,
  );

  return base.copyWith(
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.dashboardPrimary,
        foregroundColor: Colors.white,
        minimumSize: const Size.fromHeight(52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        textStyle: const TextStyle(
          fontFamily: 'Inter',
          fontWeight: FontWeight.w700,
          fontSize: 15,
        ),
        elevation: 4,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: AppColors.teal),
    ),

    datePickerTheme: const DatePickerThemeData(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      headerBackgroundColor: Colors.white,
    ),
    timePickerTheme: const TimePickerThemeData(backgroundColor: Colors.white),
  );
}
