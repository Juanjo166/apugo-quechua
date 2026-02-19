import 'package:flutter/material.dart';

class AppColors {
  static const Color primary = Color(0xFF58CC02);
  static const Color primaryDark = Color(0xFF2B7F00);
  static const Color success = Color(0xFF58CC02);
  static const Color successLight = Color(0xFFD7FFB8);
  static const Color error = Color(0xFFFF4B4B);
  static const Color errorLight = Color(0xFFFFDFE0);
  static const Color warning = Color(0xFFFFD700);
  static const Color warningLight = Color(0xFFFFF9E0);
  static const Color textPrimary = Color(0xFF4B4B4B);
  static const Color textSecondary = Colors.grey;
  static const Color background = Color(0xFFF7F7F7);
  static const Color cardBackground = Colors.white;
}

class AppTheme {
  static ThemeData get theme {
    return ThemeData(
      primaryColor: AppColors.primary,
      scaffoldBackgroundColor: Colors.white,
      fontFamily: 'Roboto',
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
      ),
    );
  }
}
