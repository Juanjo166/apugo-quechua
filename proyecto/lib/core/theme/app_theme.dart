import 'package:flutter/material.dart';

class AppColors {
  // Colores primarios (iguales en ambos modos)
  static const Color primary = Color(0xFF58CC02);
  static const Color primaryDark = Color(0xFF2B7F00);
  static const Color success = Color(0xFF58CC02);
  static const Color error = Color(0xFFFF4B4B);
  static const Color warning = Color(0xFFFFD700);
  static const Color info = Color(0xFF1CB0F6);

  // Colores modo claro
  static const Color lightBackground = Color(0xFFF7F7F7);
  static const Color lightSurface = Colors.white;
  static const Color lightCard = Colors.white;
  static const Color lightTextPrimary = Color(0xFF4B4B4B);
  static const Color lightTextSecondary = Color(0xFF777777);
  static const Color lightBorder = Color(0xFFE0E0E0);
  static const Color lightNavBar = Colors.white;
  static const Color lightSidebar = Color(0xFFF5F5F5);

  // Colores modo oscuro
  static const Color darkBackground = Color(0xFF131F24);
  static const Color darkSurface = Color(0xFF1A2C34);
  static const Color darkCard = Color(0xFF1A2C34);
  static const Color darkTextPrimary = Color(0xFFFFFFFF);
  static const Color darkTextSecondary = Color(0xFFB0B0B0);
  static const Color darkBorder = Color(0xFF2D4A54);
  static const Color darkNavBar = Color(0xFF1A2C34);
  static const Color darkSidebar = Color(0xFF1A2C34);

  // Legacy - para compatibilidad
  static const Color successLight = Color(0xFFD7FFB8);
  static const Color errorLight = Color(0xFFFFDFE0);
  static const Color warningLight = Color(0xFFFFF9E0);
  static const Color textPrimary = Color(0xFF4B4B4B);
  static const Color textSecondary = Colors.grey;
  static const Color background = Color(0xFFF7F7F7);
  static const Color cardBackground = Colors.white;
}

class AppTheme {
  // Tema claro
  static ThemeData get lightTheme {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      primaryColor: AppColors.primary,
      scaffoldBackgroundColor: AppColors.lightBackground,
      fontFamily: 'Roboto',
      colorScheme: const ColorScheme.light(
        primary: AppColors.primary,
        secondary: AppColors.primaryDark,
        surface: AppColors.lightSurface,
        error: AppColors.error,
      ),
      cardTheme: CardThemeData(
        color: AppColors.lightCard,
        elevation: 2,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.lightSurface,
        foregroundColor: AppColors.lightTextPrimary,
        elevation: 0,
      ),
      bottomNavigationBarTheme: const BottomNavigationBarThemeData(
        backgroundColor: AppColors.lightNavBar,
        selectedItemColor: AppColors.primary,
        unselectedItemColor: AppColors.lightTextSecondary,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          elevation: 0,
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
      ),
      textTheme: const TextTheme(
        headlineLarge: TextStyle(color: AppColors.lightTextPrimary),
        headlineMedium: TextStyle(color: AppColors.lightTextPrimary),
        bodyLarge: TextStyle(color: AppColors.lightTextPrimary),
        bodyMedium: TextStyle(color: AppColors.lightTextSecondary),
      ),
      dividerColor: AppColors.lightBorder,
      iconTheme: const IconThemeData(color: AppColors.lightTextPrimary),
    );
  }

  // Tema oscuro
  static ThemeData get darkTheme {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      primaryColor: AppColors.primary,
      scaffoldBackgroundColor: AppColors.darkBackground,
      fontFamily: 'Roboto',
      colorScheme: const ColorScheme.dark(
        primary: AppColors.primary,
        secondary: AppColors.primaryDark,
        surface: AppColors.darkSurface,
        error: AppColors.error,
      ),
      cardTheme: CardThemeData(
        color: AppColors.darkCard,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: AppColors.darkBorder.withValues(alpha: 0.3)),
        ),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.darkSurface,
        foregroundColor: AppColors.darkTextPrimary,
        elevation: 0,
      ),
      bottomNavigationBarTheme: const BottomNavigationBarThemeData(
        backgroundColor: AppColors.darkNavBar,
        selectedItemColor: AppColors.primary,
        unselectedItemColor: AppColors.darkTextSecondary,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          elevation: 0,
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
      ),
      textTheme: const TextTheme(
        headlineLarge: TextStyle(color: AppColors.darkTextPrimary),
        headlineMedium: TextStyle(color: AppColors.darkTextPrimary),
        bodyLarge: TextStyle(color: AppColors.darkTextPrimary),
        bodyMedium: TextStyle(color: AppColors.darkTextSecondary),
      ),
      dividerColor: AppColors.darkBorder,
      iconTheme: const IconThemeData(color: AppColors.darkTextPrimary),
    );
  }

  // Legacy - para compatibilidad
  static ThemeData get theme => lightTheme;
}

/// Extension para acceder fácilmente a colores temáticos
extension ThemeColors on BuildContext {
  bool get isDark => Theme.of(this).brightness == Brightness.dark;
  Color get scaffoldBg =>
      isDark ? AppColors.darkBackground : AppColors.lightBackground;
  Color get surfaceColor =>
      isDark ? AppColors.darkSurface : AppColors.lightSurface;
  Color get cardColor => isDark ? AppColors.darkCard : AppColors.lightCard;
  Color get textPrimary =>
      isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
  Color get textSecondary =>
      isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
  Color get borderColor =>
      isDark ? AppColors.darkBorder : AppColors.lightBorder;
  Color get fieldColor =>
      isDark ? Colors.white.withValues(alpha: 0.08) : Colors.grey.shade100;
  Color get subtleBg =>
      isDark ? Colors.white.withValues(alpha: 0.05) : Colors.grey.shade50;
  Color get dividerClr => isDark
      ? AppColors.darkBorder.withValues(alpha: 0.5)
      : Colors.grey.shade200;
  Color get iconDefault =>
      isDark ? AppColors.darkTextSecondary : Colors.grey.shade600;
  Color get sheetBg => isDark ? AppColors.darkSurface : Colors.white;
  Color get handleColor =>
      isDark ? Colors.white.withValues(alpha: 0.3) : Colors.grey.shade300;
}
