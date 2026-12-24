import '../../core/utils/error_text.dart';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:encrypt/encrypt.dart' as enc;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart' show ConflictAlgorithm;

import '../../core/database/app_database.dart';

/// نتایج پشتیبان‌گیری
class BackupResult {
  final bool success;
  final String? path;
  final String? fileName;
  final int sizeBytes;
  final String? checksum;
  final String? error;
  BackupResult({required this.success, this.path, this.fileName, this.sizeBytes = 0, this.checksum, this.error});
}

class BackupService {
  static Future<Directory> _backupDir() async {
    final dir = await getApplicationDocumentsDirectory();
    final b = Directory(p.join(dir.path, 'backups'));
    if (!await b.exists()) await b.create(recursive: true);
    return b;
  }

  /// پشتیبان کامل: دیتابیس + پوشه اسناد و تصاویر
  static Future<BackupResult> createBackup({String? password, bool encrypt = true}) async {
    try {
      // دادهٔ نمایشی هرگز بکاپ گرفته نمی‌شود (وگرنه می‌تواند به دیتابیس واقعی برگردد)
      if (AppDatabase.isDemoMode) {
        return BackupResult(success: false, error: 'در حالت پیش‌نمایش پشتیبان‌گیری انجام نمی‌شود — ابتدا از پیش‌نمایش خارج شوید');
      }
      final dbPath = await AppDatabase.databasePath;
      // اطمینان از نوشته شدن WAL — این PRAGMA خروجی دارد و باید با rawQuery اجرا شود
      // (اجرای آن با execute باعث خطای پشتیبان‌گیری می‌شد)
      try {
        final db = await AppDatabase.database;
        await db.rawQuery('PRAGMA wal_checkpoint(FULL)');
      } catch (_) {
        // در صورت پشتیبانی نشدن WAL، ادامه می‌دهیم
      }

      final archive = Archive();
      final dbFile = File(dbPath);
      if (await dbFile.exists()) {
        archive.addFile(ArchiveFile('data/mykar.db', dbFile.lengthSync(), dbFile.readAsBytesSync()));
      }

      final dir = await getApplicationDocumentsDirectory();
      final docsDir = Directory(p.join(dir.path, 'documents'));
      if (await docsDir.exists()) {
        await for (final entity in docsDir.list(recursive: true)) {
          if (entity is File) {
            final rel = p.relative(entity.path, from: docsDir.path);
            archive.addFile(ArchiveFile('documents/$rel', entity.lengthSync(), entity.readAsBytesSync()));
          }
        }
      }

      // متادیتا
      final meta = jsonEncode({
        'app': 'Mykar',
        'version': 1,
        'dbVersion': AppDatabase.dbVersion,
        'createdAt': DateTime.now().toIso8601String(),
        'encrypted': encrypt,
      });
      final metaBytes = utf8.encode(meta);
      archive.addFile(ArchiveFile('meta.json', metaBytes.length, metaBytes));

      final zipped = ZipEncoder().encode(archive);
      if (zipped == null) return BackupResult(success: false, error: 'خطا در ساخت آرشیو');
      Uint8List outBytes = Uint8List.fromList(zipped);
      final checksum = sha256.convert(outBytes).toString();

      if (encrypt) {
        final pass = (password == null || password.isEmpty) ? 'mykar-default-key' : password;
        final key = enc.Key(_keyBytes(pass));
        final iv = enc.IV.fromSecureRandom(16);
        final encrypter = enc.Encrypter(enc.AES(key, mode: enc.AESMode.cbc));
        final encrypted = encrypter.encryptBytes(outBytes, iv: iv);
        final payload = Uint8List.fromList([...iv.bytes, ...encrypted.bytes]);
        outBytes = payload;
      }

      final stamp = DateTime.now().toIso8601String().replaceAll(':', '-').split('.').first;
      final fileName = 'mykar_backup_$stamp.${encrypt ? "mkb" : "zip"}';
      final target = p.join((await _backupDir()).path, fileName);
      final f = File(target);
      await f.writeAsBytes(outBytes);

      // متادیتای پشتیبان در تنظیمات
      await _setSetting('last_backup_at', DateTime.now().toIso8601String());
      await _setSetting('last_backup_path', target);
      await _setSetting('last_backup_size', '${outBytes.length}');
      await _setSetting('last_backup_checksum', checksum);
      await _setSetting('last_backup_status', 'موفق');

      await AppDatabase.logAudit('backup', null, 'create', fileName);
      return BackupResult(success: true, path: target, fileName: fileName, sizeBytes: outBytes.length, checksum: checksum);
    } catch (e) {
      await _setSetting('last_backup_status', friendlyError(e, action: 'تهیهٔ بکاپ'));
      return BackupResult(success: false, error: e.toString());
    }
  }

  /// کلید ۳۲ بایتی AES-256 از عبارت بازیابی
  static Uint8List _keyBytes(String password) {
    var seed = password.isEmpty ? 'mykar-default-key' : password;
    final buf = StringBuffer();
    while (utf8.encode(buf.toString()).length < 32) {
      buf.write(seed);
    }
    return Uint8List.fromList(utf8.encode(buf.toString()).sublist(0, 32));
  }

  /// افزودن فایل بکاپ از حافظه گوشی به پوشه نسخه‌ها (برای بازیابی فایل دریافتی)
  static Future<String> importFile(String fileName, List<int> bytes) async {
    final dir = await _backupDir();
    final raw = fileName.split(RegExp(r"[/\\]")).last.trim();
    var safe = raw.replaceAll(RegExp(r"[^\w\u0600-\u06FF.\-]+"), '_');
    if (safe.isEmpty) safe = 'imported_backup';
    if (!safe.endsWith('.mkb') && !safe.endsWith('.zip')) safe = '$safe.mkb';
    final target = p.join(dir.path, safe);
    await File(target).writeAsBytes(bytes, flush: true);
    await AppDatabase.logAudit('backup', null, 'import', safe);
    return target;
  }

  /// لیست پشتیبان‌های موجود
  static Future<List<Map<String, dynamic>>> listBackups() async {
    final dir = await _backupDir();
    final files = dir.listSync().whereType<File>().where((f) => f.path.endsWith('.mkb') || f.path.endsWith('.zip')).toList();
    final list = <Map<String, dynamic>>[];
    for (final f in files) {
      final stat = f.statSync();
      list.add({'path': f.path, 'name': p.basename(f.path), 'size': stat.size, 'modified': stat.modified.toIso8601String()});
    }
    list.sort((a, b) => (b['modified'] as String).compareTo(a['modified'] as String));
    return list;
  }

  /// بررسی سلامت فایل پشتیبان
  static Future<({bool ok, String message, String? meta})> validateBackup(String path, {String? password}) async {
    try {
      final file = File(path);
      if (!await file.exists()) return (ok: false, message: 'فایل موجود نیست', meta: null);
      var bytes = await file.readAsBytes();
      if (path.endsWith('.mkb')) {
        if (bytes.length < 17) return (ok: false, message: 'فایل خراب است', meta: null);
        final pass = (password == null || password.isEmpty) ? 'mykar-default-key' : password;
        final key = enc.Key(_keyBytes(pass));
        final iv = enc.IV(bytes.sublist(0, 16));
        final encrypter = enc.Encrypter(enc.AES(key, mode: enc.AESMode.cbc));
        try {
          final decrypted = encrypter.decryptBytes(enc.Encrypted(bytes.sublist(16)), iv: iv);
          bytes = Uint8List.fromList(decrypted);
        } catch (_) {
          return (ok: false, message: 'رمز بازیابی نادرست است', meta: null);
        }
      }
      final archive = ZipDecoder().decodeBytes(bytes);
      final metaFile = archive.files.where((f) => f.name == 'meta.json').toList();
      final hasDb = archive.files.any((f) => f.name == 'data/mykar.db');
      final meta = metaFile.isNotEmpty ? utf8.decode(metaFile.first.content as List<int>) : null;
      if (!hasDb) return (ok: false, message: 'فایل دیتابیس در آرشیو یافت نشد', meta: meta);
      return (ok: true, message: 'فایل سالم است', meta: meta);
    } catch (e) {
      return (ok: false, message: friendlyError(e, action: 'بررسی'), meta: null);
    }
  }

  /// بازیابی اتمیک: ابتدا نسخه اضطراری از وضعیت فعلی، سپس جایگزینی
  /// آیا دیتابیسی که در این آرشیو هست، «نمایشی» است؟
  /// نشانه‌ها: نام فایل/فایل آرشیو دمو، یا تمام پروژه‌های آن با شناسهٔ demo شروع شود.
  static bool looksLikeDemoDatabase(List<int> dbBytes, {String? fileName}) {
    final name = (fileName ?? '').toLowerCase();
    if (name.contains('demo')) return true;
    final text = String.fromCharCodes(dbBytes.take(300000));
    final demoProjects = RegExp(r'demo-prj-').allMatches(text).length;
    final realProjects = RegExp(r'prj-1\d{9,}').allMatches(text).length;
    // اگر نشانهٔ دمو دیده شود و نشانهٔ دادهٔ واقعی نباشد → نسخهٔ نمایشی است
    return demoProjects > 0 && realProjects == 0;
  }

  static Future<BackupResult> restore(String path, {String? password}) async {
    try {
      // در حالت پیش‌نمایش هرگز دیتابیس واقعی بازنویسی نمی‌شود
      if (AppDatabase.isDemoMode) {
        return BackupResult(success: false, error: 'در حالت پیش‌نمایش بازیابی انجام نمی‌شود — ابتدا از پیش‌نمایش خارج شوید');
      }
      final check = await validateBackup(path, password: password);
      if (!check.ok) return BackupResult(success: false, error: check.message);

      // نسخه اضطراری از وضعیت فعلی
      final safety = await createBackup(encrypt: false);
      if (!safety.success) return BackupResult(success: false, error: 'تهیه نسخه اضطراری ناموفق بود: ${safety.error}');

      var bytes = await File(path).readAsBytes();
      if (path.endsWith('.mkb')) {
        final pass = (password == null || password.isEmpty) ? 'mykar-default-key' : password;
        final key = enc.Key(_keyBytes(pass));
        final iv = enc.IV(bytes.sublist(0, 16));
        final encrypter = enc.Encrypter(enc.AES(key, mode: enc.AESMode.cbc));
        bytes = Uint8List.fromList(encrypter.decryptBytes(enc.Encrypted(bytes.sublist(16)), iv: iv));
      }
      final archive = ZipDecoder().decodeBytes(bytes);
      final dbEntry = archive.files.firstWhere((f) => f.name == 'data/mykar.db');
      // محافظ حیاتی: فایل نمایشی هرگز روی اطلاعات واقعی بازیابی نمی‌شود
      final dbBytes = List<int>.from(dbEntry.content as List<int>);
      if (looksLikeDemoDatabase(dbBytes, fileName: p.basename(path))) {
        return BackupResult(
          success: false,
          error: 'این فایل، «نسخهٔ نمایشی» است و روی اطلاعات واقعی بازیابی نمی‌شود. '
              'برای دیدن نمونه، از بخش پیش‌نمایش استفاده کنید که دیتابیس جداگانه دارد.',
        );
      }

      // نوشتن در فایل موقت، سپس جابه‌جایی اتمیک
      final dbPath = await AppDatabase.databasePath;
      final tmp = File('$dbPath.restore_tmp');
      await tmp.writeAsBytes(dbBytes);

      await AppDatabase.close();
      final current = File(dbPath);
      final old = File('$dbPath.old');
      if (await old.exists()) await old.delete();
      if (await current.exists()) await current.rename(old.path);
      await tmp.rename(dbPath);

      // بازگرداندن اسناد
      final dir = await getApplicationDocumentsDirectory();
      final docsDir = Directory(p.join(dir.path, 'documents'));
      if (!await docsDir.exists()) await docsDir.create(recursive: true);
      for (final f in archive.files) {
        if (f.name.startsWith('documents/')) {
          final rel = f.name.replaceFirst('documents/', '');
          final target = File(p.join(docsDir.path, rel));
          await target.parent.create(recursive: true);
          await target.writeAsBytes(f.content as List<int>);
        }
      }

      final reopened = await AppDatabase.database; // بازگشایی
      // بررسی سلامت فایل بازیابی‌شده
      String integrity = 'ok';
      try {
        final rows = await reopened.rawQuery('PRAGMA integrity_check');
        integrity = rows.isEmpty ? 'unknown' : '${rows.first.values.first}';
      } catch (_) {
        integrity = 'unknown';
      }
      if (integrity != 'ok' && integrity != 'unknown' && integrity.isNotEmpty && !integrity.contains('ok')) {
        return BackupResult(success: false, error: 'فایل بازیابی‌شده سالم نیست: $integrity');
      }
      final counts = await verifyCounts();
      await _setSetting('last_restore_at', DateTime.now().toIso8601String());
      await AppDatabase.logAudit('backup', null, 'restore', p.basename(path));
      return BackupResult(success: true, path: dbPath, sizeBytes: await File(dbPath).length(), checksum: counts);
    } catch (e) {
      return BackupResult(success: false, error: e.toString());
    }
  }

  static Future<String> verifyCounts() async {
    final projects = await AppDatabase.query('projects');
    final employees = await AppDatabase.query('employees');
    final txs = await AppDatabase.query('transactions');
    final docs = await AppDatabase.query('documents');
    return 'پروژه‌ها: ${projects.length} | کارکنان: ${employees.length} | تراکنش‌ها: ${txs.length} | اسناد: ${docs.length}';
  }

  static Future<void> _setSetting(String key, String value) async {
    final db = await AppDatabase.database;
    await db.insert('settings', {'key': key, 'value': value}, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  /// مسیر پوشهٔ پشتیبان‌های محلی (برای نمایش در تنظیمات)
  static Future<String> directoryPath() async {
    try {
      return (await _backupDir()).path;
    } catch (_) {
      return '';
    }
  }

  static Future<String?> getSetting(String key) async {
    final rows = await AppDatabase.query('settings', where: 'key = ?', whereArgs: [key]);
    return rows.isEmpty ? null : rows.first['value'] as String?;
  }

  /// حذف پشتیبان‌های قدیمی بیش از تعداد نگهداری
  static Future<int> pruneOld(int keep) async {
    final list = await listBackups();
    var removed = 0;
    for (var i = keep; i < list.length; i++) {
      try {
        await File(list[i]['path'] as String).delete();
        removed++;
      } catch (_) {}
    }
    return removed;
  }
}
