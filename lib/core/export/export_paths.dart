import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// مسیر استاندارد فایل‌های خروجی برنامه.
///
/// قاعدهٔ ثابت: همهٔ خروجی‌ها داخل پوشهٔ خود برنامه و در زیرپوشهٔ «گزارش‌ها»
/// ذخیره می‌شوند تا کاربر همیشه بداند فایل کجاست:
/// ```
/// <پوشهٔ اسناد برنامه>/Mykar/گزارش‌ها/نام-فایل.xlsx
/// ```
/// (روی اندروید: `Android/data/<package>/files/... /app_flutter/Mykar/گزارش‌ها`)
class ExportPaths {
  ExportPaths._();

  /// نام پوشهٔ برنامه — همان نامی که در گوشی دیده می‌شود
  static const String appFolder = 'Mykar';

  /// زیرپوشهٔ خروجی‌های گزارشی
  static const String reportsFolder = 'گزارش‌ها';

  /// ساخت (و برگرداندن) پوشهٔ گزارش‌ها
  static Future<Directory> reportsDirectory() async {
    final base = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(base.path, appFolder, reportsFolder));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  /// نام یکتای فایل: اگر فایل هم‌نام بود، شمارهٔ بعدی اضافه می‌شود (بدون بازنویسی)
  static File uniqueFile(Directory dir, String baseName, String extension) {
    final safeBase = baseName.trim().isEmpty ? 'گزارش' : baseName.trim();
    var candidate = File(p.join(dir.path, '$safeBase$extension'));
    var counter = 2;
    while (candidate.existsSync()) {
      candidate = File(p.join(dir.path, '$safeBase ($counter)$extension'));
      counter++;
    }
    return candidate;
  }

  /// مسیر خوانا برای نمایش به کاربر (بدون مسیرهای فنی طولانی)
  static String displayPath(String fullPath) {
    final marker = p.join(appFolder, reportsFolder);
    final index = fullPath.indexOf(marker);
    if (index >= 0) return '…/${fullPath.substring(index)}';
    return fullPath;
  }

  /// اندازهٔ خوانا: «۲۳۴ کیلوبایت»
  static String sizeText(int bytes) {
    if (bytes < 1024) return '$bytes بایت';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(0)} کیلوبایت';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} مگابایت';
  }
}
