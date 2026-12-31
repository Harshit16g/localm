import 'package:flutter/material.dart';
import '../app_theme.dart';
import '../app_tokens.dart';

/// Unified Material 3 theme definitions powered by [AppColors] tokens.
class AppThemeData {
  static ThemeData getTheme(AppTheme theme) {
    switch (theme) {
      case AppTheme.light:
        return _lightTheme;
      case AppTheme.dark:
        return _darkTheme;
      case AppTheme.halloween:
        return _halloweenTheme;
      case AppTheme.christmas:
        return _christmasTheme;
      case AppTheme.summer:
        return _summerTheme;
      case AppTheme.winter:
        return _winterTheme;
    }
  }

  static ThemeData get darkTheme => _darkTheme;
  static ThemeData get lightTheme => _lightTheme;

  static final ThemeData _darkTheme = ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    scaffoldBackgroundColor: AppColors.bgCanvas,
    colorScheme: const ColorScheme.dark(
      primary: AppColors.emerald,
      onPrimary: Color(0xFF042F2E),
      secondary: AppColors.amber,
      onSecondary: Color(0xFF1F1603),
      surface: AppColors.bgSurface,
      onSurface: AppColors.textPrimary,
      onSurfaceVariant: AppColors.textMuted,
      surfaceContainerHighest: AppColors.bgElevated,
      outline: AppColors.borderStrong,
      outlineVariant: AppColors.borderSubtle,
      error: AppColors.error,
      onError: Colors.white,
    ),
    dividerColor: AppColors.borderSubtle,
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.bgCanvas,
      foregroundColor: AppColors.textPrimary,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
        fontFamily: 'Outfit',
        fontSize: 20,
        fontWeight: FontWeight.w700,
        color: AppColors.textPrimary,
      ),
    ),
    cardTheme: CardThemeData(
      color: AppColors.bgSurface,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        side: const BorderSide(color: AppColors.borderSubtle),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.bgElevated,
      hintStyle: const TextStyle(color: AppColors.textMuted, fontSize: 14),
      labelStyle: const TextStyle(color: AppColors.textSecondary, fontSize: 14),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        borderSide: const BorderSide(color: AppColors.borderSubtle),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        borderSide: const BorderSide(color: AppColors.borderSubtle),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        borderSide: const BorderSide(color: AppColors.emerald, width: 1.8),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        borderSide: const BorderSide(color: AppColors.error),
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.emerald,
        foregroundColor: const Color(0xFF042F2E),
        minimumSize: const Size.fromHeight(AppSizes.touchTarget),
        elevation: 0,
        textStyle: const TextStyle(
          fontFamily: 'Outfit',
          fontSize: 15,
          fontWeight: FontWeight.w700,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.textPrimary,
        minimumSize: const Size(0, AppSizes.touchTarget),
        side: const BorderSide(color: AppColors.borderStrong),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
      ),
    ),
    bottomNavigationBarTheme: const BottomNavigationBarThemeData(
      backgroundColor: AppColors.bgSurface,
      selectedItemColor: AppColors.emerald,
      unselectedItemColor: AppColors.textMuted,
      type: BottomNavigationBarType.fixed,
      elevation: 0,
      selectedLabelStyle: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
      unselectedLabelStyle: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w500),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: AppColors.bgOverlay,
      contentTextStyle: const TextStyle(color: AppColors.textPrimary, fontSize: 13.5),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        side: const BorderSide(color: AppColors.borderStrong),
      ),
    ),
    tabBarTheme: const TabBarThemeData(
      indicatorColor: AppColors.emerald,
      labelColor: AppColors.textPrimary,
      unselectedLabelColor: AppColors.textMuted,
      dividerColor: AppColors.borderSubtle,
      labelStyle: TextStyle(fontFamily: 'Outfit', fontSize: 14, fontWeight: FontWeight.w700),
      unselectedLabelStyle: TextStyle(fontFamily: 'Outfit', fontSize: 14, fontWeight: FontWeight.w500),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: AppColors.bgElevated,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.xl),
        side: const BorderSide(color: AppColors.borderSubtle),
      ),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: AppColors.bgSurface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
      ),
    ),
  );

  static final ThemeData _lightTheme = ThemeData(
    useMaterial3: true,
    brightness: Brightness.light,
    scaffoldBackgroundColor: AppColors.lightBg,
    colorScheme: const ColorScheme.light(
      primary: AppColors.emeraldStrong,
      onPrimary: Colors.white,
      secondary: Color(0xFFA16207),
      onSecondary: Colors.white,
      surface: AppColors.lightCard,
      onSurface: AppColors.lightTextPrimary,
      onSurfaceVariant: AppColors.lightTextMuted,
      outline: AppColors.lightBorder,
      error: Color(0xFFDC2626),
      onError: Colors.white,
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.lightBg,
      foregroundColor: AppColors.lightTextPrimary,
      elevation: 0,
      scrolledUnderElevation: 0,
    ),
  );

  static final ThemeData _halloweenTheme = _darkTheme.copyWith(
    colorScheme: _darkTheme.colorScheme.copyWith(
      primary: const Color(0xFFF97316),
      secondary: const Color(0xFFA855F7),
    ),
  );

  static final ThemeData _christmasTheme = _lightTheme.copyWith(
    colorScheme: _lightTheme.colorScheme.copyWith(
      primary: const Color(0xFFDC2626),
      secondary: AppColors.emeraldStrong,
    ),
  );

  static final ThemeData _summerTheme = _lightTheme.copyWith(
    scaffoldBackgroundColor: const Color(0xFFFFFBEB),
    colorScheme: _lightTheme.colorScheme.copyWith(
      primary: const Color(0xFFD97706),
      secondary: const Color(0xFF0891B2),
    ),
  );

  static final ThemeData _winterTheme = _lightTheme.copyWith(
    scaffoldBackgroundColor: const Color(0xFFF0F9FF),
    colorScheme: _lightTheme.colorScheme.copyWith(
      primary: const Color(0xFF0284C7),
      secondary: const Color(0xFF4F46E5),
    ),
  );
}
