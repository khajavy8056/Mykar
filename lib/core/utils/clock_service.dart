import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

/// ساعت قابل اعتماد برنامه
///
/// ۱) در صورت وجود اینترنت، ساعت از سرور جهانی گرفته می‌شود (هدر Date گوگل و
///    در صورت شکست، سرویس‌های زمان) تا ثبت ورود/خروج دقیق باشد.
/// ۲) در نبود اینترنت، ساعت گوشی استفاده می‌شود و آخرین اختلاف ذخیره‌شده هم
///    (اگر کمتر از ۷ روز پیش گرفته شده باشد) اعمال می‌شود.
///
/// برنامه کاملاً آفلاین کار می‌کند؛ این سرویس فقط دقت ساعت را بهتر می‌کند.
class ClockService {
  static const String _offsetKey = 'clock_offset_ms';
  static const String _syncedAtKey = 'clock_synced_at';

  static Duration _offset = Duration.zero;
  static DateTime? _lastSync;
  static String _source = 'ساعت گوشی';
  static bool _loaded = false;
  static bool _syncing = false;

  /// ساعت درست (به وقت محلی دستگاه)
  static DateTime now() => DateTime.now().toUtc().add(_offset).toLocal();

  /// تاریخ امروز به شکل ISO (بدون ساعت) — همان قالبی که در دیتابیس ذخیره می‌شود
  static String todayIso() => now().toIso8601String().substring(0, 10);

  /// منبع فعلی ساعت: «ساعت اینترنت» یا «ساعت گوشی»
  static String get source => _source;

  /// زمان آخرین همگام‌سازی موفق
  static DateTime? get lastSync => _lastSync;

  /// آیا اختلاف ذخیره‌شده کهنه است؟
  static bool get stale => _lastSync == null || DateTime.now().difference(_lastSync!).inDays >= 7;

  /// خواندن اختلاف ذخیره‌شده از حافظه (بدون نیاز به اینترنت)
  static Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final ms = prefs.getInt(_offsetKey);
      final syncedAt = prefs.getString(_syncedAtKey);
      if (ms != null) _offset = Duration(milliseconds: ms);
      if (syncedAt != null) _lastSync = DateTime.tryParse(syncedAt);
      if (_lastSync != null && _offset != Duration.zero) _source = 'ساعت اینترنت (ذخیره‌شده)';
    } catch (_) {
      // حافظه در دسترس نیست → ساعت گوشی
    }
  }

  /// همگام‌سازی با اینترنت. در صورت نبود اینترنت بی‌صدا شکست می‌خورد.
  static Future<bool> sync({bool force = false}) async {
    if (_syncing) return false;
    _syncing = true;
    try {
      await load();
      final deviceUtc = DateTime.now().toUtc();
      final serverUtc = await _fetchUtc(force: force);
      if (serverUtc == null) {
        _source = 'ساعت گوشی';
        return false;
      }
      final diff = serverUtc.difference(deviceUtc);
      // اختلاف غیرمنطقی (بیش از ۲ روز) نشانه خطای سرور است؛ نادیده گرفته می‌شود
      if (diff.abs() > const Duration(days: 2)) {
        _source = 'ساعت گوشی';
        return false;
      }
      _offset = diff;
      _lastSync = DateTime.now();
      _source = 'ساعت اینترنت';
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setInt(_offsetKey, _offset.inMilliseconds);
        await prefs.setString(_syncedAtKey, _lastSync!.toIso8601String());
      } catch (_) {}
      return true;
    } finally {
      _syncing = false;
    }
  }

  /// همگام‌سازی در پس‌زمینه — هرگز اجرای برنامه را معطل نمی‌کند
  static void syncInBackground() {
    unawaited(sync().catchError((_) => false));
  }

  /// اختلاف فعلی (برای نمایش در تنظیمات و تست)
  static Duration get offset => _offset;

  /// فقط برای تست
  static void debugSetOffset(Duration d, {DateTime? syncedAt}) {
    _offset = d;
    _lastSync = syncedAt;
  }

  static Future<DateTime?> _fetchUtc({bool force = false}) async {
    // ۱) هدر Date گوگل — سریع‌ترین و دقیق‌ترین مسیر
    try {
      final res = await http
          .head(Uri.parse('https://www.google.com/generate_204'))
          .timeout(const Duration(seconds: 6));
      final dateHeader = res.headers['date'];
      if (dateHeader != null) {
        final parsed = HttpDate.parse(dateHeader);
        return parsed.toUtc();
      }
    } catch (_) {}

    // ۲) سرویس زمان JSON (worldtimeapi)
    try {
      final res = await http
          .get(Uri.parse('https://worldtimeapi.org/api/ip'))
          .timeout(const Duration(seconds: 6));
      if (res.statusCode == 200) {
        final body = jsonDecode(res.body);
        if (body is Map && body['utc_datetime'] is String) {
          final parsed = DateTime.tryParse(body['utc_datetime'] as String);
          if (parsed != null) return parsed.toUtc();
        }
      }
    } catch (_) {}

    // ۳) سرویس زمان JSON (timeapi.io)
    try {
      final res = await http
          .get(Uri.parse('https://timeapi.io/api/Time/current/zone?timeZone=UTC'))
          .timeout(const Duration(seconds: 6));
      if (res.statusCode == 200) {
        final body = jsonDecode(res.body);
        if (body is Map && body['dateTime'] is String) {
          final parsed = DateTime.tryParse('${body['dateTime']}Z');
          if (parsed != null) return parsed.toUtc();
        }
      }
    } catch (_) {}

    return null;
  }
}
