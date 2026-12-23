import 'package:shared_preferences/shared_preferences.dart';

import '../database/activity_log.dart';
import '../../features/backup/backup_service.dart';

/// پشتیبان‌گیری خودکار روزانه — بدون نیاز به سرویس پس‌زمینهٔ اضافه.
///
/// محدودیت واقعی اندروید: اپ نمی‌تواند در ساعت ۰۰:۰۰ گوشیِ خاموش یا در حالت
/// Doze اجرا شود. بنابراین به‌جای وعدهٔ غیرقابل‌اجرا، اولین باری که برنامه در هر
/// روز باز (یا از حالت پس‌زمینه برگردانده) شود، بکاپ همان روز ساخته می‌شود.
/// همیشه ۴ نسخهٔ آخر نگه داشته می‌شود و بقیه پاک می‌شوند.
class AutoBackup {
  AutoBackup._();

  static const String _lastKey = 'auto_backup_last_day';
  static const int keepCount = 4;

  static String _dayKey(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  /// اگر امروز بکاپ خودکار گرفته نشده باشد، یکی می‌سازد.
  /// خروجی: نام فایل ساخته‌شده یا null (وقتی کاری لازم نبود/شکست خورد).
  static Future<String?> runIfDue({bool force = false}) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final today = _dayKey(DateTime.now());
      final last = prefs.getString(_lastKey);
      if (!force && last == today) return null;

      final result = await BackupService.createBackup();
      if (!result.success) {
        await ActivityLog.add(
          entityType: 'backup',
          action: 'بکاپ خودکار ناموفق',
          note: result.error ?? 'خطای نامشخص',
        );
        return null;
      }
      await BackupService.pruneOld(keepCount);
      await prefs.setString(_lastKey, today);
      await ActivityLog.add(
        entityType: 'backup',
        action: 'بکاپ خودکار روزانه',
        after: result.fileName ?? '',
        note: 'نگهداری ${keepCount} نسخهٔ آخر',
      );
      return result.fileName;
    } catch (_) {
      return null;
    }
  }

  /// آخرین روزی که بکاپ خودکار گرفته شده (برای نمایش در صفحهٔ پشتیبان‌گیری)
  static Future<String?> lastRunDay() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString(_lastKey);
    } catch (_) {
      return null;
    }
  }
}
