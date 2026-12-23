import 'dart:io';

import 'package:flutter/services.dart';

/// نتیجهٔ تلاش برای باز کردن نصب‌کنندهٔ اندروید
class InstallResult {
  /// آیا پنجرهٔ نصب باز شد
  final bool ok;

  /// کد وضعیت: started | permission_required | file_missing | uri_failed | no_installer | start_failed
  final String code;

  /// متن فنی (فقط برای لاگ/پشتیبانی، نه نمایش به کاربر)
  final String? detail;

  const InstallResult({required this.ok, required this.code, this.detail});

  bool get needsPermission => code == 'permission_required';

  /// پیام فارسی قابل نمایش
  String get userMessage {
    switch (code) {
      case 'started':
        return 'پنجرهٔ نصب باز شد — «نصب» را بزنید';
      case 'permission_required':
        return 'برای نصب، اجازهٔ «نصب برنامه‌های ناشناس» را برای «کار من» فعال کنید';
      case 'file_missing':
        return 'فایل نصب پیدا نشد؛ لطفاً دوباره دانلود کنید';
      case 'no_installer':
        return 'نصب‌کنندهٔ برنامه روی این گوشی پیدا نشد؛ فایل را از مسیر دانلود نصب کنید';
      case 'uri_failed':
        return 'آماده‌سازی فایل نصب انجام نشد؛ دوباره تلاش کنید';
      default:
        return 'باز کردن پنجرهٔ نصب انجام نشد؛ دوباره تلاش کنید';
    }
  }
}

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
  static Future<InstallResult> install(String path) async {
    if (!Platform.isAndroid) {
      return const InstallResult(ok: false, code: 'not_android');
    }
    try {
      final res = await _channel.invokeMethod('installApk', {'path': path});
      if (res is bool) {
        // سازگاری با نسخه‌های قدیمی کانال بومی
        return InstallResult(ok: res, code: res ? 'started' : 'start_failed');
      }
      if (res is Map) {
        final code = (res['code'] ?? '').toString();
        return InstallResult(
          ok: res['ok'] == true,
          code: code.isEmpty ? 'start_failed' : code,
          detail: res['detail']?.toString(),
        );
      }
      return const InstallResult(ok: false, code: 'start_failed');
    } on PlatformException catch (e) {
      return InstallResult(ok: false, code: 'start_failed', detail: '${e.code}: ${e.message}');
    } catch (e) {
      return InstallResult(ok: false, code: 'start_failed', detail: e.toString());
    }
  }
}
