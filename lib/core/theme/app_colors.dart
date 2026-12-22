import 'package:flutter/material.dart';

/// سیستم رنگ یکپارچه اپ — آبی عمیق + فیروزه‌ای + کهربایی محدود
class AppColors {
  // رنگ‌های اصلی
  static const Color primary = Color(0xFF0B3D66);
  static const Color primaryDark = Color(0xFF082C4C);
  static const Color primaryLight = Color(0xFF1565A0);
  static const Color secondary = Color(0xFF0E9B8B);
  static const Color accent = Color(0xFFF59E0B);
  static const Color success = Color(0xFF16A34A);
  static const Color warning = Color(0xFFF59E0B);
  static const Color danger = Color(0xFFDC2626);
  static const Color info = Color(0xFF2563EB);

  // پس‌زمینه‌ها
  /// متن ثانویه — روشن/تاریک ایمن (به‌جای Colors.grey ثابت)
  static Color textSecondary(Brightness b) => b == Brightness.dark ? const Color(0xFFA9B8C9) : const Color(0xFF566577);

  /// متن کم‌رنگ — راهنما و زیرنویس
  static Color textMuted(Brightness b) => b == Brightness.dark ? const Color(0xFF7F92A6) : const Color(0xFF77869A);

  /// متن روی سطوح گرادیانی (هدر/کارت رنگی)
  static const Color onGradient = Colors.white;
  static const Color onGradientMuted = Color(0xB3FFFFFF);

  static const Color bgLight = Color(0xFFF6F8FB);
  static const Color bgDark = Color(0xFF0F1E33);
  static const Color cardLight = Color(0xFFFFFFFF);
  static const Color cardDark = Color(0xFF1A2E4A);

  // گرادیان هدر
  static const LinearGradient headerGradient = LinearGradient(
    begin: Alignment.topRight,
    end: Alignment.bottomLeft,
    colors: [Color(0xFF0B3D66), Color(0xFF0E7C86), Color(0xFF0E9B8B)],
  );

  static const LinearGradient balanceGradient = LinearGradient(
    begin: Alignment.topRight,
    end: Alignment.bottomLeft,
    colors: [Color(0xFF0B3D66), Color(0xFF0E9B8B)],
  );

  static const LinearGradient greenGradient = LinearGradient(
    begin: Alignment.topRight,
    end: Alignment.bottomLeft,
    colors: [Color(0xFF16A34A), Color(0xFF22C55E)],
  );

  static const LinearGradient blueGradient = LinearGradient(
    begin: Alignment.topRight,
    end: Alignment.bottomLeft,
    colors: [Color(0xFF2563EB), Color(0xFF0EA5E9)],
  );

  static const LinearGradient purpleGradient = LinearGradient(
    begin: Alignment.topRight,
    end: Alignment.bottomLeft,
    colors: [Color(0xFF7C3AED), Color(0xFFA78BFA)],
  );

  static const LinearGradient orangeGradient = LinearGradient(
    begin: Alignment.topRight,
    end: Alignment.bottomLeft,
    colors: [Color(0xFFF59E0B), Color(0xFFFBBF24)],
  );

  static const LinearGradient primaryGradient = LinearGradient(
    begin: Alignment.topRight,
    end: Alignment.bottomLeft,
    colors: [Color(0xFF0B3D66), Color(0xFF0E9B8B)],
  );

  static const LinearGradient successGradient = LinearGradient(
    begin: Alignment.topRight,
    end: Alignment.bottomLeft,
    colors: [Color(0xFF15803D), Color(0xFF22C55E)],
  );

  static const LinearGradient dangerGradient = LinearGradient(
    begin: Alignment.topRight,
    end: Alignment.bottomLeft,
    colors: [Color(0xFFB91C1C), Color(0xFFEF4444)],
  );

  // رنگ هر ماژول
  static const Color moduleProjects = Color(0xFF2563EB);
  static const Color moduleFinance = Color(0xFF0E9B8B);
  static const Color moduleEmployees = Color(0xFF7C3AED);
  static const Color moduleTools = Color(0xFFF59E0B);
  static const Color moduleWarehouse = Color(0xFF16A34A);
  static const Color moduleReports = Color(0xFF0B3D66);

  static Color statusColor(String status) {
    switch (status) {
      case 'فعال':
      case 'تکمیل‌شده':
      case 'سالم':
      case 'موجود':
        return success;
      case 'در حال انجام':
      case 'در حال تعمیر':
      case 'نیازمند تعمیر':
        return warning;
      case 'متوقف':
      case 'خراب':
      case 'مفقود':
        return danger;
      default:
        return primaryLight;
    }
  }
}
