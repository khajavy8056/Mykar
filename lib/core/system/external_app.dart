import 'package:flutter/services.dart';

/// باز کردن اپلیکیشن‌های بیرونی (تماس، ایمیل، تلگرام، مرورگر) از طریق کانال بومی.
/// بدون وابستگی اضافه و با پیام خطای قابل‌کنترل.
class ExternalApp {
  ExternalApp._();

  static const MethodChannel _channel = MethodChannel('com.mykar.app/native');

  /// خروجی: آیا اپ مناسب باز شد
  static Future<bool> open(String url) async {
    try {
      final ok = await _channel.invokeMethod<bool>('openUrl', {'url': url});
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> call(String phone) => open('tel:${phone.replaceAll(RegExp(r'[^0-9+]'), '')}');

  static Future<bool> email(String address, {String? subject}) {
    final s = subject == null ? '' : '?subject=${Uri.encodeComponent(subject)}';
    return open('mailto:$address$s');
  }

  static Future<bool> telegram(String username) => open('https://t.me/${username.replaceAll('@', '')}');

  static Future<bool> web(String url) => open(url);
}
