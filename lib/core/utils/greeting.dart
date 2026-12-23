import 'package:flutter/material.dart';

/// پیام خوش‌آمد متناسب با ساعت روز (برای کارت بالای داشبورد)
class Greeting {
  Greeting._();

  static String forHour(int hour) {
    if (hour >= 5 && hour < 12) return 'صبح بخیر';
    if (hour >= 12 && hour < 16) return 'ظهر بخیر';
    if (hour >= 16 && hour < 19) return 'عصر بخیر';
    if (hour >= 19 && hour < 23) return 'شب بخیر';
    return 'شب آرام';
  }

  static String forTime(DateTime t) => forHour(t.hour);

  static IconData iconForHour(int hour) {
    if (hour >= 5 && hour < 12) return Icons.wb_sunny_rounded;
    if (hour >= 12 && hour < 16) return Icons.light_mode_rounded;
    if (hour >= 16 && hour < 19) return Icons.wb_twilight_rounded;
    return Icons.nightlight_round;
  }

  /// «صبح بخیر، آقای رضایی عزیز» — اگر نامی ثبت نشده باشد «دوست عزیز»
  static String line(DateTime t, String? name) {
    final g = forTime(t);
    final n = (name ?? '').trim();
    if (n.isEmpty) return '$g، دوست عزیز';
    return '$g، $n عزیز';
  }
}
