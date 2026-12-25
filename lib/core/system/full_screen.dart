import 'dart:ui' show Color;

import 'package:flutter/services.dart';

/// حالت تمام‌صفحه (فول‌اسکرین) برنامه.
///
/// نوار وضعیت و ناوبری مخفی می‌شوند و با کشیدن از لبهٔ صفحه دوباره ظاهر
/// می‌شوند (`immersiveSticky`) — بیشترین فضای ممکن برای محتوا، بدون اینکه
/// کاربر گیر بیفتد. تنظیم جداگانه ندارد و همیشه فعال است.
class FullScreenMode {
  FullScreenMode._();

  static bool _enabled = false;

  static bool get enabled => _enabled;

  /// فعال‌سازی حالت تمام‌صفحه (بی‌خطر: روی دسکتاپ/تست هیچ خطایی نمی‌دهد)
  static Future<void> enable() async {
    try {
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
      _enabled = true;
    } catch (_) {
      _enabled = false;
    }
    try {
      SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
        statusBarColor: Color(0x00000000),
        statusBarIconBrightness: Brightness.light,
        systemNavigationBarColor: Color(0x00000000),
      ));
    } catch (_) {}
  }

  /// بازگرداندن نوارها (مثلاً برای فرم‌هایی که به کیبورد تمام‌عرض نیاز دارند)
  static Future<void> disable() async {
    try {
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
      _enabled = false;
    } catch (_) {}
  }
}
