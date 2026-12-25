import 'dart:io';

import 'package:flutter/services.dart';

/// نتیجهٔ تلاش برای باز کردن فایل با برنامهٔ مناسب گوشی
class FileOpenResult {
  /// آیا برنامهٔ مقصد باز شد
  final bool ok;

  /// کد وضعیت: chooser | share_sheet | started | no_viewer | file_missing |
  /// uri_failed | start_failed | not_android
  final String code;

  /// متن فنی (فقط برای لاگ)
  final String? detail;

  const FileOpenResult({required this.ok, required this.code, this.detail});

  /// پیام فارسی قابل نمایش به کاربر
  String get userMessage {
    switch (code) {
      case 'started':
        return 'فایل را با برنامهٔ انتخاب‌شده باز کنید';
      case 'chooser':
        return 'برنامهٔ موردنظر را از فهرست انتخاب کنید';
      case 'share_sheet':
        return 'برنامه‌ای مخصوص باز کردن این فایل نصب نیست — فهرست برنامه‌ها باز شد؛ یکی را انتخاب کنید';
      case 'no_viewer':
        return 'برنامه‌ای برای باز کردن این نوع فایل روی گوشی نصب نیست — از «اشتراک‌گذاری» استفاده کنید';
      case 'file_missing':
        return 'فایل پیدا نشد؛ دوباره خروجی بگیرید';
      case 'not_android':
        return 'باز کردن فایل فقط روی اندروید پشتیبانی می‌شود — از «اشتراک‌گذاری» استفاده کنید';
      default:
        return 'باز کردن فایل انجام نشد — از «اشتراک‌گذاری» استفاده کنید';
    }
  }
}

/// باز کردن فایل ذخیره‌شده (PDF / اکسل) با برنامهٔ نصب‌شده روی گوشی.
///
/// از کانال بومی `com.mykar.app/native` استفاده می‌کند و فایل را با
/// `FileProvider` به برنامهٔ مقصد می‌دهد؛ هیچ اجازهٔ اضافه‌ای لازم نیست.
class FileOpener {
  FileOpener._();

  static const MethodChannel _channel = MethodChannel('com.mykar.app/native');

  static Future<FileOpenResult> open(String path, {String mime = '*/*'}) =>
      _invoke('openFile', {'path': path, 'mime': mime});

  /// باز کردن فایلی که در پوشهٔ دانلود گوشی ذخیره شده است (content:// یا file://)
  static Future<FileOpenResult> openUri(String uri, {String mime = '*/*'}) =>
      _invoke('openUri', {'uri': uri, 'mime': mime});

  static Future<FileOpenResult> _invoke(String method, Map<String, dynamic> args) async {
    if (!Platform.isAndroid) {
      return const FileOpenResult(ok: false, code: 'not_android');
    }
    try {
      final res = await _channel.invokeMethod(method, args);
      if (res is Map) {
        final code = (res['code'] ?? '').toString();
        return FileOpenResult(
          ok: res['ok'] == true,
          code: code.isEmpty ? 'start_failed' : code,
          detail: res['detail']?.toString(),
        );
      }
      final ok = res == true;
      return FileOpenResult(ok: ok, code: ok ? 'started' : 'start_failed');
    } on PlatformException catch (e) {
      return FileOpenResult(ok: false, code: 'start_failed', detail: '${e.code}: ${e.message}');
    } catch (e) {
      return FileOpenResult(ok: false, code: 'start_failed', detail: e.toString());
    }
  }
}
