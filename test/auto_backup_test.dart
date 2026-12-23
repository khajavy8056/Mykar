import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mykar/core/backup/auto_backup.dart';
import 'package:mykar/features/backup/webdav_settings.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('پیش‌فرض‌های پشتیبان خودکار', () {
    test('روشن است و مقصد پیش‌فرض حافظهٔ گوشی است', () async {
      expect(await AutoBackup.isEnabled(), isTrue);
      expect(await AutoBackup.destination(), AutoBackup.destinationDevice);
    });

    test('حداکثر ۷ نسخه نگه داشته می‌شود', () {
      expect(AutoBackup.keepCount, 7);
    });

    test('مقصدها با کلیدهای پایدار ذخیره می‌شوند', () async {
      await AutoBackup.setDestination(AutoBackup.destinationDrive);
      expect(await AutoBackup.destination(), AutoBackup.destinationDrive);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('auto_backup_destination'), 'drive');
    });

    test('خاموش/روشن کردن روی کلید درست اثر می‌گذارد', () async {
      await AutoBackup.setEnabled(false);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool('auto_backup_enabled'), isFalse);
      expect(await AutoBackup.isEnabled(), isFalse);
      await AutoBackup.setEnabled(true);
      expect(await AutoBackup.isEnabled(), isTrue);
    });

    test('پرچم انتظار آپلود درایو درست مدیریت می‌شود', () async {
      SharedPreferences.setMockInitialValues({'drive_pending_upload': true});
      expect(await AutoBackup.hasPendingDriveUpload(), isTrue);
      await AutoBackup.markDriveUploaded();
      expect(await AutoBackup.hasPendingDriveUpload(), isFalse);
    });

    test('روز آخرین بکاپ از کلید auto_backup_last_day خوانده می‌شود', () async {
      SharedPreferences.setMockInitialValues({'auto_backup_last_day': '2026-12-21'});
      expect(await AutoBackup.lastRunDay(), '2026-12-21');
    });

    test('وقتی خاموش است و force هم نیست، کاری نمی‌کند', () async {
      SharedPreferences.setMockInitialValues({'auto_backup_enabled': false});
      expect(await AutoBackup.runIfDue(), isNull);
    });

    test('اگر امروز بکاپ گرفته شده باشد، دوباره ساخته نمی‌شود', () async {
      final now = DateTime.now();
      final today = '${now.year.toString().padLeft(4, '0')}-'
          '${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
      SharedPreferences.setMockInitialValues({'auto_backup_last_day': today, 'auto_backup_enabled': true});
      expect(await AutoBackup.runIfDue(), isNull);
    });
  });

  group('تنظیمات هاست (WebDAV)', () {
    test('ذخیره و بازخوانی کامل', () async {
      const s = WebDavSettings(
        url: 'https://host.example.com/dav',
        username: 'mykar',
        password: 'p@ss',
        dir: 'backups',
        autoUpload: true,
      );
      await s.save();
      final loaded = await WebDavSettings.load();
      expect(loaded.url, s.url);
      expect(loaded.username, s.username);
      expect(loaded.password, s.password);
      expect(loaded.dir, 'backups');
      expect(loaded.autoUpload, isTrue);
      expect(loaded.isConfigured, isTrue);
    });

    test('پیش‌فرض‌ها: خالی، پوشه mykar و آپلود خودکار خاموش', () async {
      final d = await WebDavSettings.load();
      expect(d.url, '');
      expect(d.dir, 'mykar');
      expect(d.autoUpload, isFalse);
      expect(d.isConfigured, isFalse);
    });

    test('copyWith آپلود خودکار را حفظ/تغییر می‌دهد', () {
      const a = WebDavSettings(url: 'https://h/dav', autoUpload: true);
      expect(a.copyWith(dir: 'x').autoUpload, isTrue);
      expect(a.copyWith(autoUpload: false).autoUpload, isFalse);
    });
  });

  group('اتصال رابط کاربری به منطق', () {
    test('صفحهٔ پشتیبان‌گیری از تنظیمات ذخیره‌شده استفاده می‌کند و ۴ نسخه نمی‌گوید', () {
      final src = File('lib/features/backup/backup_screen.dart').readAsStringSync();
      expect(src, contains('AutoBackup.setDestination'));
      expect(src, contains('AutoBackup.setEnabled'));
      expect(src, contains('WebDavSettings'));
      expect(src, contains('markDriveUploaded'));
      expect(src, contains('۷ نسخه'));
      expect(src.contains('۴ نسخه'), isFalse);
      // راهنماها باید داخل همین صفحه بیایند
      expect(src, contains('driveGuide'));
      expect(src, contains('hostGuide'));
      expect(src, contains('autoGuide'));
    });

    test('راهنمای گام‌به‌گام برای هر دو مقصد وجود دارد', () {
      final src = File('lib/features/backup/backup_guides.dart').readAsStringSync();
      expect(src, contains('driveGuide'));
      expect(src, contains('hostGuide'));
      expect(src, contains('Google Drive'));
      expect(src, contains('WebDAV'));
      // زبان ساده: شمارهٔ گام‌ها حداقل ۵ مورد برای هر راهنما
      expect(RegExp('GuideStep\\(').allMatches(src).length, greaterThanOrEqualTo(18));
    });

    test('راهنمای خودکارسازی، گرفتن آدرس/رمز و API را بدون اصطلاح پیچیده توضیح می‌دهد', () {
      final src = File('lib/features/backup/backup_guides.dart').readAsStringSync();
      expect(src, contains('autoGuide'));
      // مفاهیم کلیدی که کاربر خواسته
      for (final k in const ['API', 'WebDAV', 'OAuth', 'cPanel', 'Nextcloud', 'آپلود خودکار', 'معافیت از بهینه‌سازی باتری']) {
        expect(src.contains(k), isTrue, reason: 'راهنمای API باید «$k» را توضیح دهد');
      }
      // مرحله‌به‌مرحله بودن راهنمای API
      final auto = src.substring(src.indexOf('const BackupGuide autoGuide'));
      expect(RegExp('GuideStep\\(').allMatches(auto).length, greaterThanOrEqualTo(6));
    });
  });
}
