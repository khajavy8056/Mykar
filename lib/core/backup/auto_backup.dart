import 'dart:io';

import 'package:shared_preferences/shared_preferences.dart';

import '../database/activity_log.dart';
import '../../features/backup/backup_service.dart';
import '../../features/backup/webdav_service.dart';
import '../../features/backup/webdav_settings.dart';

/// پشتیبان‌گیری خودکار روزانه — بدون نیاز به سرویس پس‌زمینهٔ اضافه.
///
/// محدودیت واقعی اندروید: اپ نمی‌تواند ساعت ۰۰:۰۰ و در حالت Doze اجرا شود.
/// بنابراین «بعد از نیمه‌شب، اولین فرصتی که برنامه باز شد» بکاپ همان روز ساخته
/// می‌شود (اجرای خودکار هنگام باز شدن/برگشت به برنامه).
///
/// قواعد پیش‌فرض محصول:
///  - پشتیبان‌گیری خودکار **روشن** است و مقصد پیش‌فرض «حافظهٔ گوشی» است.
///  - حداکثر **۷ نسخه** نگه داشته می‌شود و قدیمی‌ترین‌ها پاک می‌شوند.
///  - اگر مقصد «هاست (WebDAV)» باشد و آپلود خودکار روشن باشد، فایل تازه
///    بلافاصله به سرور هم فرستاده می‌شود.
class AutoBackup {
  AutoBackup._();

  static const String _lastKey = 'auto_backup_last_day';
  static const String _enabledKey = 'auto_backup_enabled';
  static const String _destKey = 'auto_backup_destination';
  static const String _drivePendingKey = 'drive_pending_upload';

  /// حداکثر نسخه‌های نگه‌داری‌شده (بیش از یک هفته نگه نمی‌داریم)
  static const int keepCount = 7;

  static const String destinationDevice = 'device';
  static const String destinationDrive = 'drive';
  static const String destinationWebDav = 'webdav';

  static String _dayKey(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  static Future<bool> isEnabled() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(_enabledKey) ?? true; // پیش‌فرض: روشن
    } catch (_) {
      return true;
    }
  }

  static Future<void> setEnabled(bool value) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_enabledKey, value);
    } catch (_) {}
  }

  static Future<String> destination() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString(_destKey) ?? destinationDevice;
    } catch (_) {
      return destinationDevice;
    }
  }

  static Future<void> setDestination(String value) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_destKey, value);
    } catch (_) {}
  }

  /// آیا نسخه‌ای ساخته شده که هنوز به Google Drive فرستاده نشده؟
  static Future<bool> hasPendingDriveUpload() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(_drivePendingKey) ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> markDriveUploaded() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_drivePendingKey, false);
    } catch (_) {}
  }

  /// اگر امروز بکاپ خودکار گرفته نشده باشد، یکی می‌سازد.
  /// خروجی: نام فایل ساخته‌شده یا null (وقتی کاری لازم نبود/شکست خورد).
  static Future<String?> runIfDue({bool force = false}) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final enabled = prefs.getBool(_enabledKey) ?? true;
      if (!enabled && !force) return null;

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
      // ۷ نسخهٔ آخر نگه داشته می‌شود؛ بقیه پاک می‌شوند
      await BackupService.pruneOld(keepCount);
      await prefs.setString(_lastKey, today);

      final dest = prefs.getString(_destKey) ?? destinationDevice;
      var remoteNote = 'فقط حافظهٔ گوشی';
      final localFile = result.path == null ? null : File(result.path!);

      if (dest == destinationWebDav) {
        final dav = await WebDavSettings.load();
        if (dav.isConfigured && dav.autoUpload && localFile != null && await localFile.exists()) {
          final service = WebDavService(
            baseUrl: dav.url,
            username: dav.username,
            password: dav.password,
            remoteDir: dav.dir,
          );
          final up = await service.upload(localFile);
          remoteNote = up.ok ? 'ارسال خودکار به هاست انجام شد' : 'ارسال به هاست ناموفق: ${up.message}';
        } else if (!dav.isConfigured) {
          remoteNote = 'هاست تنظیم نشده — فقط حافظهٔ گوشی';
        } else {
          remoteNote = 'آپلود خودکار هاست خاموش است — فقط حافظهٔ گوشی';
        }
      } else if (dest == destinationDrive) {
        await prefs.setBool(_drivePendingKey, true);
        remoteNote = 'آمادهٔ ارسال به Google Drive (از صفحهٔ پشتیبان‌گیری)';
      }

      await ActivityLog.add(
        entityType: 'backup',
        action: 'بکاپ خودکار روزانه',
        after: result.fileName ?? '',
        note: 'نگهداری $keepCount نسخهٔ آخر • $remoteNote',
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
