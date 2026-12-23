import 'dart:io';

import 'package:flutter/services.dart';

/// نصب APK داخل خود برنامه (بدون خروج از اپ)
///
/// از کانال بومی `com.mykar.app/native` استفاده می‌کند:
///  - installApk          → باز کردن پنجره نصب اندروید با FileProvider
///  - canInstallPackages  → آیا اجازه «نصب از منابع ناشناس» داده شده است
///  - openInstallSettings → رفتن به صفحه اجازه نصب
class ApkInstaller {
  ApkInstaller._();

  static const MethodChannel _channel = MethodChannel('com.mykar.app/native');

  static Future<bool> canInstall() async {
    if (!Platform.isAndroid) return false;
    try {
      final ok = await _channel.invokeMethod<bool>('canInstallPackages');
      return ok ?? true;
    } catch (_) {
      return true;
    }
  }

  static Future<void> openSettings() async {
    if (!Platform.isAndroid) return;
    try {
      await _channel.invokeMethod('openInstallSettings');
    } catch (_) {}
  }

  /// باز کردن نصب‌کننده اندروید برای فایل دانلودشده
  static Future<({bool ok, String? error})> install(String path) async {
    if (!Platform.isAndroid) return (ok: false, error: 'این قابلیت فقط روی اندروید است');
    try {
      final ok = await _channel.invokeMethod<bool>('installApk', {'path': path});
      return (ok: ok ?? false, error: ok == true ? null : 'نصب‌کننده باز نشد');
    } catch (e) {
      return (ok: false, error: e.toString());
    }
  }
}
