import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String read(String path) => File(path).readAsStringSync();

void main() {
  group('استاندارد پیام‌ها (بدون خطای خام)', () {
    final files = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))
        .where((f) => !f.path.endsWith('error_text.dart'));

    const rawException = r'$e';
    test(r'هیچ متن قابل‌نمایشی خطای خام $e ندارد', () {
      final offenders = <String>[];
      for (final f in files) {
        for (final line in f.readAsLinesSync()) {
          final l = line.trim();
          if (l.startsWith('//')) continue;
          if (!l.contains(rawException)) continue;
          final showsToUser = l.contains('showAppSnack') ||
              l.contains('Text(') ||
              RegExp(r'_error\s*=').hasMatch(l) ||
              l.contains('message:');
          if (showsToUser) offenders.add('${f.path}: $l');
        }
      }
      expect(offenders, isEmpty, reason: 'این خطوط خطای فنی خام را به کاربر نشان می‌دهند:\n${offenders.join('\n')}');
    });

    test('هر پیام خطای سرویس از friendlyError عبور می‌کند', () {
      final src = read('lib/core/utils/error_text.dart');
      expect(src.contains('String friendlyError('), isTrue);
      // هیچ متن کاربری نباید «Exception» یا «SQFlite» داشته باشد
      for (final f in files) {
        final t = f.readAsStringSync();
        expect(t.contains("'Exception"), isFalse, reason: '${f.path} متن استثنا را خام نمایش می‌دهد');
      }
    });

    test('پیام‌های خطا راهکار دارند', () {
      final src = read('lib/core/utils/error_text.dart');
      expect(src.contains('دوباره تلاش'), isTrue);
      expect(src.contains('فضای ذخیره'), isTrue);
      expect(src.contains('اتصال اینترنت'), isTrue);
    });
  });

  group('راهنمای درون‌برنامه‌ای', () {
    test('فرم تراکنش: فیلد اجباری، نمونهٔ ورود و راهنمای ارتباط شخص/پروژه', () {
      final src = read('lib/features/finance/transaction_form_screen.dart');
      expect(src.contains('*'), isTrue);
      expect(src.contains('helperText'), isTrue);
      expect(src.contains('مثال'), isTrue);
      expect(src.contains('پروژه'), isTrue);
      expect(src.contains('شخص مرتبط با این هزینه'), isTrue);
    });

    test('فرم حضور: راهنمای ورود/خروج و پیامد ویرایش', () {
      final src = read('lib/features/attendance/attendance_screen.dart');
      expect(src.contains('helperText') || src.contains('راهنما'), isTrue);
      expect(src.contains('خروج'), isTrue);
    });

    test('پرداخت حقوق: مانده، پیامد پرداخت و «بدون پروژه» توضیح داده شده', () {
      final src = read('lib/features/employees/salary_payment_sheet.dart');
      expect(src.contains('مانده فعلی'), isTrue);
      expect(src.contains('هزینهٔ جدید ایجاد نمی‌کند') || src.contains('هزینه جدید ایجاد نمی‌کند'), isTrue);
      // ۱.۱۵.۳: پروژه انتخاب نمی‌شود و همین در فرم توضیح داده شده است
      expect(src.contains('پروژه‌ای انتخاب نمی‌شود'), isTrue);
      expect(src.contains('تخصیص این پرداخت به پروژه'), isFalse);
      expect(src.contains('helperText'), isTrue);
    });

    test('بکاپ: توضیح نسخهٔ دیتابیس و بازگردانی', () {
      final src = read('lib/features/backup/backup_screen.dart');
      expect(src.contains('بکاپ'), isTrue);
      expect(src.contains('بازیابی') || src.contains('بازگردان'), isTrue);
    });
  });

  group('صداهای اختصاصی', () {
    test('شش فایل صوتی با فرمت WAV و حجم بهینه وجود دارد', () {
      const names = ['checkin', 'checkout', 'income', 'expense', 'salary', 'success'];
      for (final n in names) {
        final f = File('android/app/src/main/res/raw/snd_$n.wav');
        expect(f.existsSync(), isTrue, reason: 'snd_$n.wav موجود نیست');
        final bytes = f.readAsBytesSync();
        expect(bytes.length, greaterThan(10000), reason: 'snd_$n.wav بسیار کوچک است');
        expect(bytes.length, lessThan(120 * 1024), reason: 'snd_$n.wav برای باندل بزرگ است');
        // هدر RIFF/WAVE
        expect(String.fromCharCodes(bytes.sublist(0, 4)), 'RIFF');
        expect(String.fromCharCodes(bytes.sublist(8, 12)), 'WAVE');
      }
    });

    test('صدای هر رویداد فقط بعد از موفقیت واقعی پخش می‌شود', () {
      final attendance = read('lib/features/attendance/attendance_screen.dart');
      final transaction = read('lib/features/finance/transaction_form_screen.dart');
      final salary = read('lib/features/employees/salary_payment_sheet.dart');

      // صدا بعد از insert/update و پیش از snack موفقیت
      expect(attendance.indexOf('AppSounds.play(AppSound.checkin)'), greaterThan(attendance.indexOf("insert('attendance'")));
      expect(attendance.indexOf('AppSounds.play(AppSound.checkout)'), greaterThan(attendance.indexOf("'check_out'")));
      expect(transaction.indexOf('AppSounds.play('), greaterThan(transaction.indexOf("insert('transactions'")));
      expect(salary.indexOf('AppSounds.play(AppSound.salary)'), greaterThan(salary.indexOf("insert('salary_payments'")));

      // صدا هرگز در مسیر خطا پخش نمی‌شود
      for (final t in [attendance, transaction, salary]) {
        final errIdx = t.indexOf('catch (e)');
        if (errIdx > 0) {
          expect(t.substring(errIdx).contains('AppSounds.play'), isFalse,
              reason: 'در مسیر catch صدا نباید پخش شود');
        }
      }
    });

    test('کانال صدا در کد اندروید کامل است و صدا همیشه پخش می‌شود', () {
      final native = read('android/app/src/main/kotlin/com/mykar/app/MainActivity.kt');
      expect(native.contains('SoundPool'), isTrue);
      expect(native.contains('"playSound"'), isTrue);
      expect(native.contains('"stopSounds"'), isTrue);
      // در حالت بی‌صدا به‌جای قطع صدا، ویبره زده می‌شود
      expect(native.contains('RINGER_MODE'), isTrue);
      expect(native.contains('vibrateFor'), isTrue);

      final sounds = read('lib/core/settings/app_sounds.dart');
      // بخش تنظیمات صدا حذف شده است: هیچ کلید خاموش‌کردنی وجود ندارد
      for (final k in ['sound_enabled', 'sound_volume', 'sound_muted']) {
        expect(sounds.contains(k), isFalse, reason: 'کلید $k نباید وجود داشته باشد');
      }
      final main = read('lib/main.dart');
      expect(main.contains('AppSounds.load()'), isTrue);
    });
  });
}
