import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../database/app_database.dart';

/// نتیجهٔ ذخیرهٔ یک فایل خروجی: نسخهٔ داخل برنامه + نسخهٔ مرتب‌شده در پوشهٔ دانلود
class SavedExport {
  /// فایل همیشه‌موجود داخل پوشهٔ خود برنامه (برای اشتراک‌گذاری مطمئن)
  final File localFile;

  /// فایل داخل پوشهٔ دانلود گوشی (اگر ذخیره شده باشد)
  final File? downloadsFile;

  /// مسیر خوانا در گوشی: `Download/Mykar/<پروژه>/<نام فایل>`
  final String? downloadsPath;

  /// شناسهٔ content:// فایل ذخیره‌شده در پوشهٔ دانلود (برای باز کردن مطمئن)
  final String? uri;

  /// اگر ذخیره در دانلود انجام نشد، دلیل فنی/کاربری
  final String? failureCode;

  const SavedExport({
    required this.localFile,
    this.downloadsFile,
    this.downloadsPath,
    this.uri,
    this.failureCode,
  });

  bool get inDownloads => uri != null && downloadsPath != null;

  /// متنی که در پیام پایان خروجی نمایش داده می‌شود
  String get displayPath => downloadsPath ?? ExportPaths.displayPath(localFile.path);

  /// توضیح کوتاه دربارهٔ محل ذخیره
  String get note => inDownloads
      ? 'فایل در پوشهٔ «دانلود» گوشی، داخل پوشهٔ همین پروژه ذخیره شد.'
      : 'فایل داخل پوشهٔ خود برنامه ذخیره شد (ساخت پوشهٔ دانلود انجام نشد).';
}

/// مسیر استاندارد فایل‌های خروجی برنامه.
///
/// دو نسخه ساخته می‌شود:
///  ۱) نسخهٔ داخلی برنامه (همیشه): `<اسناد برنامه>/Mykar/گزارش‌ها/<فایل>`
///  ۲) نسخهٔ مرتب در گوشی: `Download/Mykar/<نام پروژه>/<فایل>` — تا کاربر
///     فایل‌ها را در فایل‌منیجر گوشی و کنار بقیهٔ دانلودها ببیند.
class ExportPaths {
  ExportPaths._();

  static const MethodChannel _native = MethodChannel('com.mykar.app/native');

  /// نام پوشهٔ برنامه — همان نامی که در گوشی دیده می‌شود
  static const String appFolder = 'Mykar';

  /// زیرپوشهٔ خروجی‌های گزارشی (داخل برنامه)
  static const String reportsFolder = 'گزارش‌ها';

  /// نام پوشهٔ عمومی در گوشی (داخل Download)
  static const String downloadsRoot = 'Download/Mykar';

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

  /// نام پوشهٔ امن برای گوشی (کاراکترهای غیرمجاز حذف، طول محدود)
  static String sanitizeFolder(String? raw) {
    final base = (raw ?? '').trim();
    if (base.isEmpty) return reportsFolder;
    var cleaned = base
        .replaceAll(RegExp(r'[\\/:*?"<>|]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    while (cleaned.startsWith('.')) {
      cleaned = cleaned.substring(1).trim();
    }
    if (cleaned.isEmpty) return reportsFolder;
    return cleaned.length > 60 ? cleaned.substring(0, 60).trim() : cleaned;
  }

  /// نام پوشهٔ پروژه برای مرتب‌سازی فایل‌ها؛ اگر پروژه‌ای انتخاب نشده باشد
  /// از پوشهٔ «گزارش‌ها» استفاده می‌شود.
  static Future<String> folderForProject(String? projectId) async {
    if (projectId == null || projectId.isEmpty) return reportsFolder;
    try {
      final rows = await AppDatabase.query('projects', where: 'id = ?', whereArgs: [projectId]);
      final name = rows.isEmpty ? '' : ((rows.first['name'] as String?) ?? '').trim();
      return sanitizeFolder(name);
    } catch (_) {
      return reportsFolder;
    }
  }

  /// مسیر خوانا در گوشی برای نمایش به کاربر
  static String downloadsDisplayPath(String folder, String fileName) =>
      '$downloadsRoot/${sanitizeFolder(folder)}/$fileName';

  /// کپی فایل در پوشهٔ دانلود گوشی، داخل پوشهٔ پروژه.
  ///
  /// روی اندروید ۱۰+ با MediaStore انجام می‌شود (بدون اجازهٔ اضافه)؛ روی
  /// نسخه‌های قدیمی‌تر اگر اجازهٔ حافظه نباشد، همان فایل داخلی برمی‌گردد و
  /// دلیلش در [SavedExport.failureCode] می‌آید. هیچ‌وقت استثنا پرتاب نمی‌کند.
  static Future<SavedExport> publishToDownloads(
    File file, {
    required String folder,
    required String mime,
  }) async {
    final safeFolder = sanitizeFolder(folder);
    try {
      final res = await _native.invokeMethod('saveToDownloads', {
        'path': file.path,
        'sub': safeFolder,
        'name': p.basename(file.path),
        'mime': mime,
      });
      if (res is Map && res['ok'] == true) {
        final uri = res['uri']?.toString();
        final path = res['path']?.toString() ?? downloadsDisplayPath(safeFolder, p.basename(file.path));
        return SavedExport(
          localFile: file,
          downloadsPath: path,
          uri: (uri == null || uri.isEmpty) ? null : uri,
        );
      }
      final code = res is Map ? (res['code']?.toString() ?? 'save_failed') : 'save_failed';
      return SavedExport(localFile: file, failureCode: code);
    } on MissingPluginException {
      return SavedExport(localFile: file, failureCode: 'not_android');
    } catch (_) {
      return SavedExport(localFile: file, failureCode: 'save_failed');
    }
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
