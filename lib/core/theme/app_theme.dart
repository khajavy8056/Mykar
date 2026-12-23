import 'package:flutter/material.dart';
import 'app_colors.dart';

/// تم یکپارچه روشن/تاریک با فونت وزیرمتن (باندل‌شده — کاملاً آفلاین)
class AppTheme {
  static const String fontFamily = 'Vazirmatn';

  static TextTheme _textTheme(Color body, Color heading) => TextTheme(
        displayLarge: TextStyle(fontFamily: fontFamily, color: heading, fontWeight: FontWeight.bold),
        headlineSmall: TextStyle(fontFamily: fontFamily, color: heading, fontWeight: FontWeight.bold, fontSize: 20),
        titleLarge: TextStyle(fontFamily: fontFamily, color: heading, fontWeight: FontWeight.bold, fontSize: 18),
        titleMedium: TextStyle(fontFamily: fontFamily, color: heading, fontWeight: FontWeight.w600, fontSize: 15),
        bodyLarge: TextStyle(fontFamily: fontFamily, color: body, fontSize: 14),
        bodyMedium: TextStyle(fontFamily: fontFamily, color: body, fontSize: 13),
        bodySmall: TextStyle(fontFamily: fontFamily, color: body, fontSize: 11),
        labelLarge: const TextStyle(fontFamily: fontFamily, fontWeight: FontWeight.w600, fontSize: 13),
      );

  static InputDecorationTheme _inputTheme(bool dark) => InputDecorationTheme(
        filled: true,
        fillColor: dark ? AppColors.surfaceMuted(Brightness.dark) : AppColors.surfaceSoft(Brightness.light),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: AppColors.borderSoft(dark ? Brightness.dark : Brightness.light))),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: AppColors.borderSoft(dark ? Brightness.dark : Brightness.light))),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: AppColors.primaryLight, width: 1.6)),
        errorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: AppColors.danger)),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        labelStyle: TextStyle(fontFamily: fontFamily, fontSize: 12, color: dark ? Colors.white70 : const Color(0xFF334155)),
        hintStyle: TextStyle(fontFamily: fontFamily, fontSize: 12, color: dark ? Colors.white38 : const Color(0xFF94A3B8)),
      );

  static ThemeData get light => ThemeData(
        useMaterial3: true,
        brightness: Brightness.light,
        fontFamily: fontFamily,
        colorScheme: ColorScheme.fromSeed(
          seedColor: AppColors.primary,
          primary: AppColors.primary,
          secondary: AppColors.secondary,
          tertiary: AppColors.accent,
          error: AppColors.danger,
          surface: AppColors.bgLight,
        ),
        scaffoldBackgroundColor: AppColors.bgLight,
        textTheme: _textTheme(const Color(0xFF1E293B), const Color(0xFF0F172A)),
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.transparent,
          elevation: 0,
          centerTitle: true,
          foregroundColor: AppColors.primary,
          titleTextStyle: TextStyle(fontFamily: fontFamily, color: AppColors.primary, fontSize: 17, fontWeight: FontWeight.bold),
        ),
        cardTheme: CardTheme(
          elevation: 0,
          color: AppColors.cardLight,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        ),
        inputDecorationTheme: _inputTheme(false),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            textStyle: const TextStyle(fontFamily: fontFamily, fontWeight: FontWeight.bold, fontSize: 14),
          ),
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
            elevation: 3,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            textStyle: const TextStyle(fontFamily: fontFamily, fontWeight: FontWeight.bold, fontSize: 14),
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            foregroundColor: AppColors.primary,
            side: BorderSide(color: AppColors.primary.withOpacity(0.3)),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            textStyle: const TextStyle(fontFamily: fontFamily, fontWeight: FontWeight.w600, fontSize: 13),
          ),
        ),
        chipTheme: ChipThemeData(
          backgroundColor: AppColors.surfaceMuted(Brightness.light),
          selectedColor: AppColors.primary.withOpacity(0.14),
          labelStyle: const TextStyle(fontFamily: fontFamily, fontSize: 12, color: Color(0xFF1E293B)),
          side: BorderSide(color: AppColors.borderSoft(Brightness.light)),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        ),
        dividerTheme: DividerThemeData(thickness: 0.6, space: 1, color: AppColors.borderSoft(Brightness.light)),
        floatingActionButtonTheme: const FloatingActionButtonThemeData(
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
        ),
        snackBarTheme: SnackBarThemeData(
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          contentTextStyle: const TextStyle(fontFamily: fontFamily, fontSize: 12),
        ),
        dialogTheme: DialogTheme(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22))),
        bottomSheetTheme: const BottomSheetThemeData(
          backgroundColor: Color(0xFFFBFCFE),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
        ),
        progressIndicatorTheme: const ProgressIndicatorThemeData(color: AppColors.secondary),
      );

  static ThemeData get dark => ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        fontFamily: fontFamily,
        colorScheme: ColorScheme.fromSeed(
          seedColor: AppColors.primary,
          brightness: Brightness.dark,
          primary: AppColors.primaryLight,
          secondary: AppColors.secondary,
          tertiary: AppColors.accent,
          error: AppColors.danger,
          surface: AppColors.bgDark,
        ),
        scaffoldBackgroundColor: AppColors.bgDark,
        textTheme: _textTheme(const Color(0xFFCBD8EA), const Color(0xFFF8FAFC)),
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.transparent,
          elevation: 0,
          centerTitle: true,
          foregroundColor: Colors.white,
          titleTextStyle: TextStyle(fontFamily: fontFamily, color: Colors.white, fontSize: 17, fontWeight: FontWeight.bold),
        ),
        cardTheme: CardTheme(
          elevation: 0,
          color: AppColors.cardDark,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        ),
        inputDecorationTheme: _inputTheme(true),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.secondary,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            textStyle: const TextStyle(fontFamily: fontFamily, fontWeight: FontWeight.bold, fontSize: 14),
          ),
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.secondary,
            foregroundColor: Colors.white,
            elevation: 2,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            textStyle: const TextStyle(fontFamily: fontFamily, fontWeight: FontWeight.bold, fontSize: 14),
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            foregroundColor: Colors.white,
            side: BorderSide(color: Colors.white.withOpacity(0.25)),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            textStyle: const TextStyle(fontFamily: fontFamily, fontWeight: FontWeight.w600, fontSize: 13),
          ),
        ),
        chipTheme: ChipThemeData(
          backgroundColor: AppColors.cardDark,
          selectedColor: AppColors.secondary.withOpacity(0.2),
          labelStyle: const TextStyle(fontFamily: fontFamily, fontSize: 12, color: Colors.white),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        ),
        dialogTheme: DialogTheme(backgroundColor: AppColors.cardDark, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22))),
        bottomSheetTheme: const BottomSheetThemeData(
          backgroundColor: AppColors.cardDark,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
        ),
        snackBarTheme: SnackBarThemeData(
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          contentTextStyle: const TextStyle(fontFamily: fontFamily, fontSize: 12),
        ),
        progressIndicatorTheme: const ProgressIndicatorThemeData(color: AppColors.secondary),
      );
}
