import 'package:sqflite/sqflite.dart';

import '../database/app_database.dart';

/// خواندن/نوشتن تنظیمات برنامه روی جدول `settings` (با کش حافظه‌ای)
class AppSettings {
  AppSettings._();

  static const String ownerName = 'owner_name';
  static const String companyName = 'company_name';
  static const String ownerPhoto = 'owner_photo';
  static const String currency = 'currency'; // تومان / ریال
  static const String workHours = 'work_hours';
  static const String overtimeRateDefault = 'overtime_rate_default';
  static const String onboardingDone = 'onboarding_done';
  static const String smsEnabled = 'sms_enabled';
  static const String smsReminder = 'sms_reminder';

  static final Map<String, String> _cache = {};

  static Future<void> load({bool force = false}) async {
    if (_cache.isNotEmpty && !force) return;
    try {
      final rows = await AppDatabase.query('settings');
      _cache
        ..clear()
        ..addAll({
          for (final r in rows) (r['key'] ?? '').toString(): (r['value'] ?? '').toString(),
        });
    } catch (_) {}
  }

  static String? get(String key) => _cache[key];

  static String getOr(String key, String fallback) {
    final v = _cache[key];
    return (v == null || v.isEmpty) ? fallback : v;
  }

  static int getInt(String key, int fallback) => int.tryParse(_cache[key] ?? '') ?? fallback;

  static bool getBool(String key, {bool fallback = false}) {
    final v = _cache[key];
    if (v == null || v.isEmpty) return fallback;
    return v == '1' || v == 'true';
  }

  static Future<void> set(String key, String value) async {
    _cache[key] = value;
    try {
      final db = await AppDatabase.database;
      await db.insert('settings', {'key': key, 'value': value}, conflictAlgorithm: ConflictAlgorithm.replace);
    } catch (_) {}
  }

  static Future<void> setBool(String key, bool value) => set(key, value ? '1' : '0');

  static bool get onboardingCompleted => getBool(onboardingDone);

  static String get displayName {
    final owner = getOr(ownerName, '');
    if (owner.isNotEmpty) return owner;
    return getOr(companyName, '');
  }

  static String get currencySymbol => getOr(currency, 'تومان');
}
