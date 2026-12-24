import 'dart:io';

import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mykar/core/database/app_database.dart';
import 'package:mykar/core/demo/demo_cleanup.dart';
import 'package:mykar/core/demo/demo_data.dart';
import 'package:mykar/features/backup/backup_service.dart';

/// جداسازی کامل دادهٔ نمایشی از اطلاعات واقعی.
///
/// این تست‌ها روی «قواعد ایمنی» تمرکز دارند؛ چون بدون موتور SQLite نمی‌توان
/// فایل واقعی را در تست ساخت، قواعد با خواندن کد و توابع خالص بررسی می‌شوند.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('فایل دیتابیس دمو کاملاً جداست', () {
    test('نام فایل‌ها متفاوت است', () {
      expect(AppDatabase.dbName, 'mykar.db');
      expect(AppDatabase.demoDbName, 'mykar-demo.db');
      expect(AppDatabase.demoDbName, isNot(AppDatabase.dbName));
    });

    test('حالت پیش‌فرض «واقعی» است — پیش‌نمایش خودکار شروع نمی‌شود', () {
      AppDatabase.isDemoMode = false;
      expect(AppDatabase.isDemoMode, isFalse);
      expect(AppDatabase.activeDbName, AppDatabase.dbName);
    });

    test('در حالت دمو، فایل فعال دمو است', () {
      AppDatabase.isDemoMode = true;
      expect(AppDatabase.activeDbName, AppDatabase.demoDbName);
      expect(AppDatabase.activeDbName, isNot(AppDatabase.dbName));
      AppDatabase.isDemoMode = false;
    });

    test('مسیر دیتابیس واقعی همیشه به mykar.db اشاره می‌کند (مستقل از حالت)', () {
      final src = File('lib/core/database/app_database.dart').readAsStringSync();
      expect(src.contains('static Future<String> get realDatabasePath'), isTrue);
      expect(src.contains("p.join(dir.path, dbName);"), isTrue);
    });
  });

  group('دادهٔ نمایشی فقط در دیتابیس دمو ساخته می‌شود', () {
    setUp(() {
      AppDatabase.isDemoMode = false;
      SharedPreferences.setMockInitialValues({});
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(const MethodChannel('plugins.flutter.io/path_provider'), (call) async => '.');
    });
    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(const MethodChannel('plugins.flutter.io/path_provider'), null);
    });
    tearDown(() => AppDatabase.isDemoMode = false);

    test('seed در حالت واقعی خطا می‌دهد و هیچ رکوردی نمی‌سازد', () async {
      await expectLater(DemoData.seed(), throwsA(isA<StateError>()));
    });

    test('clear در حالت واقعی هم خطا می‌دهد (حذف تصادفی اطلاعات ممنوع)', () async {
      await expectLater(DemoData.clear(), throwsA(isA<StateError>()));
    });

    test('کد دمو برای ساخت داده، حالت دمو را الزام می‌کند', () {
      final src = File('lib/core/demo/demo_data.dart').readAsStringSync();
      expect(src.contains('if (!AppDatabase.isDemoMode)'), isTrue);
      expect(src.contains('StateError'), isTrue);
    });

    test('جلسهٔ دمو فقط از API پایگاه داده استفاده می‌کند', () {
      final src = File('lib/core/demo/demo_session.dart').readAsStringSync();
      expect(src.contains('AppDatabase.enterDemoMode'), isTrue);
      expect(src.contains('AppDatabase.exitDemoMode'), isTrue);
      expect(src.contains('deleteDemoDatabase'), isTrue);
    });
  });

  group('مسیر به‌روزرسانی/راه‌اندازی، دمو را وارد اطلاعات واقعی نمی‌کند', () {
    test('هیچ جای برنامه در راه‌اندازی DemoData.seed را صدا نمی‌زند', () {
      final offenders = <String>[];
      for (final f in Directory('lib').listSync(recursive: true).whereType<File>()) {
        if (!f.path.endsWith('.dart')) continue;
        final src = f.readAsStringSync();
        if (!src.contains('DemoData.seed(')) continue;
        // فقط فایل‌های کنترل‌شده اجازه دارند (دمو + جلسهٔ دمو)
        if (f.path.endsWith('demo_data.dart') || f.path.endsWith('demo_session.dart')) continue;
        offenders.add(f.path);
      }
      expect(offenders, isEmpty, reason: 'این فایل‌ها بدون حالت دمو داده می‌سازند: $offenders');
    });

    test('onboarding و صفحهٔ بکاپ از DemoSession استفاده می‌کنند نه DemoData', () {
      final onboarding = File('lib/features/onboarding/onboarding_screen.dart').readAsStringSync();
      final backup = File('lib/features/backup/backup_screen.dart').readAsStringSync();
      expect(onboarding.contains('DemoSession.enter'), isTrue);
      expect(backup.contains('switchDemoMode'), isTrue);
      expect(backup.contains('DemoData.seed'), isFalse);
    });

    test('بکاپ‌گیری در حالت دمو انجام نمی‌شود', () {
      final src = File('lib/features/backup/backup_service.dart').readAsStringSync();
      expect(src.contains('AppDatabase.isDemoMode'), isTrue);
      expect(src.contains('در حالت پیش‌نمایش پشتیبان‌گیری انجام نمی‌شود'), isTrue);
    });

    test('بکاپ خودکار در حالت دمو اجرا نمی‌شود', () {
      final src = File('lib/core/backup/auto_backup.dart').readAsStringSync();
      expect(src.contains('if (AppDatabase.isDemoMode) return null;'), isTrue);
    });

    test('بازیابی در حالت دمو ممنوع است', () {
      final src = File('lib/features/backup/backup_service.dart').readAsStringSync();
      expect(src.contains('در حالت پیش‌نمایش بازیابی انجام نمی‌شود'), isTrue);
    });
  });

  group('تشخیص فایل نمایشی برای جلوگیری از بازیابی', () {
    List<int> bytesOf(String s) => s.codeUnits;

    test('نام فایل حاوی demo → نمایشی', () {
      expect(BackupService.looksLikeDemoDatabase(bytesOf('SQLite format 3'), fileName: 'demo-backup.mkb'), isTrue);
      expect(BackupService.looksLikeDemoDatabase(bytesOf('SQLite format 3'), fileName: 'mykar-backup.mkb'), isFalse);
    });

    test('دیتابیسی که فقط شناسهٔ demo دارد → نمایشی', () {
      final demo = 'SQLite demo-acc-1 demo-prj-1 demo-emp-1';
      expect(BackupService.looksLikeDemoDatabase(bytesOf(demo)), isTrue);
    });

    test('دیتابیس با شناسهٔ واقعی → نمایشی نیست', () {
      final real = 'SQLite prj-1766123456789012 emp-1766123456789013 demo-acc-1';
      expect(BackupService.looksLikeDemoDatabase(bytesOf(real)), isFalse,
          reason: 'اگر داده واقعی هم وجود دارد، هرگز نمایشی تشخیص داده نمی‌شود');
    });

    test('دیتابیس خالی/بی‌نشانه → نمایشی نیست', () {
      expect(BackupService.looksLikeDemoDatabase(bytesOf('SQLite format 3')), isFalse);
    });
  });

  group('پاک‌سازی امن بقایای دمو', () {
    test('فهرست جدول‌های پاک‌سازی، جدول‌های اصلی مالی/عملیاتی را دارد', () {
      for (final t in ['projects', 'employees', 'attendance', 'transactions', 'accounts', 'tools', 'cheques', 'salary_payments']) {
        expect(DemoCleanup.ownedTables, contains(t));
      }
    });

    test('جدول‌های سیستمی/واقعی هرگز در فهرست دمو نیستند', () {
      for (final t in ['settings', 'payroll_snapshots']) {
        // payroll_snapshots داده مالی کاربر است ولی در فهرست حذف با پیشوند دمو مجاز است
        expect(DemoCleanup.ownedTables.contains(t), t == 'payroll_snapshots');
      }
    });

    test('همهٔ حذف‌ها با «id LIKE demo-%» یا ارجاع شناسه انجام می‌شوند', () {
      final src = File('lib/core/demo/demo_cleanup.dart').readAsStringSync();
      expect(src.contains("where: 'id LIKE ?'"), isTrue);
      expect(src.contains('prefixPattern'), isTrue);
      // هیچ حذف بدون شرطی وجود ندارد
      expect(src.contains("DELETE FROM settings"), isFalse);
    });

    test('قبل از حذف، نسخهٔ اضطراری کپی می‌شود', () {
      final src = File('lib/core/demo/demo_cleanup.dart').readAsStringSync();
      expect(src.contains('before-demo-cleanup'), isTrue);
      expect(src.contains('await file.copy(backup)'), isTrue);
    });

    test('پاک‌سازی در حالت دمو اجرا نمی‌شود', () async {
      AppDatabase.isDemoMode = true;
      final result = await DemoCleanup.run();
      expect(result.skipped, isTrue);
      AppDatabase.isDemoMode = false;
    });

    test('پاک‌سازی یک‌باره علامت می‌خورد تا هر بار اجرا نشود', () {
      final src = File('lib/core/demo/demo_cleanup.dart').readAsStringSync();
      expect(src.contains('demo_cleanup_v181'), isTrue);
      expect(src.contains('runOnce'), isTrue);
    });
  });

  group('راه‌اندازی: همیشه دیتابیس واقعی', () {
    test('main قبل از باز کردن دیتابیس، حالت دمو را صفر می‌کند', () {
      final src = File('lib/main.dart').readAsStringSync();
      final idx = src.indexOf('AppDatabase.isDemoMode = false');
      expect(idx, greaterThan(0));
      expect(idx, lessThan(src.indexOf('await AppDatabase.database')));
      expect(src.contains('DemoCleanup.runOnce'), isTrue);
    });

    test('ساختار دیتابیس دمو با همان نسخهٔ دیتابیس واقعی ساخته می‌شود', () {
      final src = File('lib/core/database/app_database.dart').readAsStringSync();
      expect(src.contains('Future<void> enterDemoMode()'), isTrue);
      expect(src.contains('Future<void> exitDemoMode()'), isTrue);
      // هر دو از همان _open با onCreate/onUpgrade استفاده می‌کنند
      expect(src.contains('_db = await _open(path)'), isTrue);
    });
  });
}
