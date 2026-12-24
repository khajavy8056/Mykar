import 'dart:io';

import 'package:path/path.dart' as p;

import '../database/app_database.dart';

/// پاک‌سازی امن بقایای «دادهٔ نمایشی» از دیتابیس واقعی.
///
/// چرا لازم شد؟ در نسخه‌های قبل، دادهٔ نمایشی با پیشوند `demo-` داخل همان
/// دیتابیس واقعی ساخته می‌شد؛ اگر کاربر آن را می‌ساخت و بعد فراموش می‌کرد،
/// اعداد ساختگی با اطلاعات واقعی قاطی می‌شدند. از این نسخه، دمو در فایل
/// مستقل `mykar-demo.db` زندگی می‌کند و این پاک‌سازی فقط یک‌بار (و کاملاً
/// محافظه‌کارانه) بقایای نسخه‌های قبلی را از دیتابیس واقعی برمی‌دارد.
///
/// قواعد ایمنی:
///  ۱) پیش از هر حذفی، یک کپی کامل از فایل دیتابیس واقعی گرفته می‌شود.
///  ۲) فقط رکوردهایی حذف می‌شوند که شناسهٔ آن‌ها با `demo-` شروع می‌شود
///     (شناسه‌های واقعی با `uid()` ساخته می‌شوند و هرگز `demo-` ندارند).
///  ۳) جدول‌های وابسته (اعلان/تاریخچه/پرداخت‌ها/...) فقط با ارجاع به همان
///     شناسه‌های دمو پاک می‌شوند، نه بر اساس نام.
///  ۴) هیچ رکوردی بدون اثبات تعلق به دمو حذف نمی‌شود.
///  ۵) نتیجه در تنظیمات ثبت می‌شود تا هر بار اجرا نشود.
class DemoCleanup {
  DemoCleanup._();

  static const String prefix = DemoDataPrefix.value;
  static const String _flagKey = 'demo_cleanup_v181';

  /// جدول‌هایی که شناسه‌شان پیشوند دمو دارد
  static const List<String> ownedTables = [
    'employee_adjustments',
    'payroll_snapshots',
    'salary_payments',
    'salary_periods',
    'attendance',
    'tool_events',
    'tool_stock',
    'tools',
    'inventory_movements',
    'inventory_items',
    'cheques',
    'tasks',
    'documents',
    'transactions',
    'employee_rates',
    'project_contracts',
    'project_assignments',
    'activity_log',
    'employees',
    'projects',
    'accounts',
  ];

  /// شمارش رکوردهای دمو در دیتابیس فعلی (بدون حذف)
  static Future<Map<String, int>> count() async {
    final out = <String, int>{};
    for (final table in ownedTables) {
      try {
        final rows = await AppDatabase.rawQuery(
          'SELECT COUNT(*) AS c FROM $table WHERE id LIKE ?',
          [DemoCleanup.prefixPattern],
        );
        final c = (rows.isEmpty ? 0 : (rows.first['c'] as int?)) ?? 0;
        if (c > 0) out[table] = c;
      } catch (_) {
        // جدولی ممکن است در نسخه‌های قدیمی نباشد — نه خطاست، نه دلیلی برای توقف
      }
    }
    // اعلان‌ها و تاریخچه با ستون ارجاع شناسایی می‌شوند
    try {
      final rows = await AppDatabase.rawQuery(
        'SELECT COUNT(*) AS c FROM notifications WHERE entity_id LIKE ?',
        [DemoCleanup.prefixPattern],
      );
      final c = (rows.isEmpty ? 0 : (rows.first['c'] as int?)) ?? 0;
      if (c > 0) out['notifications'] = c;
    } catch (_) {}
    return out;
  }

  /// درصد/الگوی LIKE برای پیشوند دمو
  static String get prefixPattern => '$prefix%';

  /// اجرای یک‌بارهٔ پاک‌سازی (در راه‌اندازی برنامه صدا زده می‌شود)
  static Future<DemoCleanupResult> runOnce() async {
    final done = await AppDatabase.getSetting(_flagKey);
    if (done == '1') return const DemoCleanupResult(skipped: true);
    // در حالت پیش‌نمایش هرگز به فایل واقعی دست نمی‌زنیم
    if (AppDatabase.isDemoMode) return const DemoCleanupResult(skipped: true);
    return run(force: true);
  }

  /// پاک‌سازی با گزارش کامل
  static Future<DemoCleanupResult> run({bool force = false}) async {
    if (AppDatabase.isDemoMode) {
      return const DemoCleanupResult(skipped: true, message: 'در حالت پیش‌نمایش پاک‌سازی انجام نمی‌شود');
    }
    final report = await count();
    final total = report.values.fold<int>(0, (a, b) => a + b);
    if (total == 0) {
      await AppDatabase.setSetting(_flagKey, '1');
      return const DemoCleanupResult(removed: 0);
    }

    // ۱) نسخهٔ اضطراری پیش از هر تغییری
    String? safetyPath;
    try {
      final realPath = await AppDatabase.realDatabasePath;
      final file = File(realPath);
      if (await file.exists()) {
        final stamp = DateTime.now().millisecondsSinceEpoch;
        final backup = p.join(p.dirname(realPath), 'mykar.db.before-demo-cleanup-$stamp');
        await file.copy(backup);
        safetyPath = backup;
      }
    } catch (e) {
      // اگر نتوانستیم نسخهٔ اضطراری بگیریم، حذف انجام نمی‌شود
      return DemoCleanupResult(removed: 0, error: 'تهیهٔ نسخهٔ اضطراری ناموفق بود: $e');
    }

    var removed = 0;
    final failures = <String>[];
    try {
      // ۲) جدول‌های وابسته با ارجاع (قبل از والدها)
      for (final spec in dependentDeletes) {
        try {
          final n = await AppDatabase.rawDelete(spec.sql, List<String>.filled(spec.args, prefixPattern));
          removed += n;
        } catch (e) {
          failures.add('${spec.name}: $e');
        }
      }
      // ۳) جدول‌های اصلی با شناسهٔ دمو
      for (final table in ownedTables) {
        try {
          final n = await AppDatabase.delete(table, where: 'id LIKE ?', whereArgs: [prefixPattern]);
          removed += n;
        } catch (e) {
          failures.add('$table: $e');
        }
      }
    } catch (e) {
      return DemoCleanupResult(removed: removed, error: '$e', safetyPath: safetyPath);
    }

    final after = await count();
    final remaining = after.values.fold<int>(0, (a, b) => a + b);
    if (failures.isEmpty && remaining == 0) {
      await AppDatabase.setSetting(_flagKey, '1');
    }
    final summary = report.entries.map((e) => '${e.key}: ${e.value}').join(' | ');
    return DemoCleanupResult(
      removed: removed,
      remaining: remaining,
      details: summary,
      failures: failures,
      safetyPath: safetyPath,
    );
  }

  /// حذف‌های وابسته — فقط با ارجاع به شناسه/پروژه/کارمند دمو
  static const List<({String name, String sql, int args})> dependentDeletes = [
    (name: 'notifications', sql: 'DELETE FROM notifications WHERE entity_id LIKE ?', args: 1),
    (
      name: 'activity_log',
      sql: 'DELETE FROM activity_log WHERE entity_id LIKE ? OR project_id LIKE ? OR employee_id LIKE ?',
      args: 3,
    ),
    (name: 'audit_log', sql: 'DELETE FROM audit_log WHERE entity_id LIKE ?', args: 1),
    (name: 'image_cache', sql: 'DELETE FROM image_cache WHERE id LIKE ?', args: 1),
  ];
}

/// پیشوند شناسهٔ دادهٔ نمایشی (هم‌نام با DemoData برای سازگاری)
class DemoDataPrefix {
  static const String value = 'demo-';
}

class DemoCleanupResult {
  final int removed;
  final int remaining;
  final String? details;
  final String? error;
  final String? safetyPath;
  final List<String> failures;
  final bool skipped;
  final String? message;

  const DemoCleanupResult({
    this.removed = 0,
    this.remaining = 0,
    this.details,
    this.error,
    this.safetyPath,
    this.failures = const [],
    this.skipped = false,
    this.message,
  });

  bool get ok => error == null && failures.isEmpty && remaining == 0;

  String get report {
    if (skipped) return message ?? 'پاک‌سازی لازم نبود';
    if (error != null) return 'خطا: $error';
    if (removed == 0) return 'هیچ دادهٔ نمایشی در دیتابیس واقعی نبود';
    return 'پاک‌سازی نمایشی: $removed رکورد حذف شد'
        '${remaining > 0 ? ' — $remaining رکورد باقی ماند' : ''}'
        '${safetyPath != null ? '\nنسخهٔ اضطراری: ${p.basename(safetyPath!)}' : ''}';
  }
}
