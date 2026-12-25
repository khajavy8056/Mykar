import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mykar/core/help/help_content.dart';
import 'package:mykar/core/utils/attendance_time.dart';
import 'package:mykar/core/utils/persian_utils.dart';

String _read(String p) => File(p).readAsStringSync();

Map<String, dynamic> _record({required String date, required String checkIn}) =>
    {'id': 'att-1', 'date': date, 'check_in': checkIn, 'employee_id': 'emp-1', 'project_id': 'prj-1'};

void main() {
  group('پنجرهٔ شیفت با تاریخ قابل تغییر هنگام خروج', () {
    test('همان روز: در ۰۸:۰۰ و خروج ۱۷:۰۰ = ۹ ساعت', () {
      final w = AttendanceTime.windowFor(_record(date: '2026-01-10', checkIn: '08:00'), outHour: 17, outMinute: 0);
      expect(w.minutes, 9 * 60);
      expect(w.start.day, 10);
      expect(w.end.day, 10);
    });

    test('استراحت از کارکرد کم می‌شود', () {
      final w = AttendanceTime.windowFor(
        _record(date: '2026-01-10', checkIn: '08:00'),
        outHour: 17,
        outMinute: 0,
        breakMinutes: 60,
      );
      expect(w.minutes, 8 * 60);
    });

    test('تاریخ اصلاح‌شده هنگام خروج: کارکرد از همان روز حساب می‌شود (نه از امروز)', () {
      // رکورد مال امروز است ولی کاربر هنگام خروج تاریخ را به دیروز تغییر می‌دهد
      final record = _record(date: '2026-01-10', checkIn: '08:00');
      final override = DateTime(2026, 1, 9);
      final w = AttendanceTime.windowFor(record, outHour: 17, outMinute: 0, dateOverride: override);
      expect(w.minutes, 9 * 60, reason: 'نباید اختلاف چندروزه (۳۳ ساعت) حساب شود');
      expect(w.start, DateTime(2026, 1, 9, 8, 0));
      expect(w.end, DateTime(2026, 1, 9, 17, 0));
    });

    test('ورود گذشته + خروج همان روز بعد: فقط مدت شیفت، نه مدت انتظار', () {
      final record = _record(date: '2026-01-01', checkIn: '08:00');
      final w = AttendanceTime.windowFor(record, outHour: 17, outMinute: 30, dateOverride: DateTime(2026, 1, 3));
      expect(w.minutes, 9 * 60 + 30);
      expect(w.end.day, 3);
    });

    test('شیفت شبانه: در ۲۰:۰۰ و خروج ۰۴:۰۰ = ۸ ساعت روز بعد', () {
      final w = AttendanceTime.windowFor(_record(date: '2026-02-01', checkIn: '20:00'), outHour: 4, outMinute: 0);
      expect(w.minutes, 8 * 60);
      expect(w.end.day, 2, reason: 'خروج باید روز بعد باشد');
    });

    test('خروج قبل از ورود در همان روز: یک روز کامل بعد حساب می‌شود', () {
      final w = AttendanceTime.windowFor(_record(date: '2026-02-01', checkIn: '09:00'), outHour: 8, outMinute: 0);
      expect(w.minutes, 23 * 60);
    });

    test('ساعت ورود نامعتبر: کارکرد صفر و بدون خطا', () {
      final w = AttendanceTime.windowFor(_record(date: '2026-02-01', checkIn: '---'), outHour: 17, outMinute: 0);
      expect(w.minutes, 0);
    });

    test('استراحت بیشتر از کارکرد: کارکرد منفی نمی‌شود', () {
      final w = AttendanceTime.windowFor(_record(date: '2026-02-01', checkIn: '08:00'), outHour: 9, outMinute: 0, breakMinutes: 120);
      expect(w.minutes, 0);
    });

    test('تاریخ رکورد به‌صورت متن فارسی/با ارقام فارسی هم خوانده می‌شود', () {
      final w = AttendanceTime.windowFor(_record(date: '۲۰۲۶-۰۱-۱۰', checkIn: '۰۸:۰۰'), outHour: 17, outMinute: 0);
      expect(w.minutes, 9 * 60);
    });
  });

  group('فرم ثبت خروج: تاریخ واقعاً ذخیره می‌شود', () {
    final src = _read('lib/features/attendance/attendance_screen.dart');

    test('فیلد تاریخ در شیت ثبت خروج وجود دارد (تایپ + میان‌بر)', () {
      expect(src.contains('تاریخ کارکرد همین شیفت'), isTrue);
      expect(src.contains('_dateChip('), isTrue);
      expect(src.contains('_applyTypedDate'), isTrue);
    });

    test('تاریخ انتخابی هنگام ذخیره در رکورد حضور نوشته می‌شود', () {
      expect(src.contains("'date': '\${_dateIso}T00:00:00.000'"), isTrue,
          reason: 'ذخیرهٔ خروج باید تاریخ شیفت را با همان قالب ورود به‌روز کند');
      expect(src.contains('final dateChanged'), isTrue, reason: 'تغییر تاریخ باید در تاریخچه ثبت شود');
    });

    test('چند شیفت در یک روز مجاز است — چک تکراری روز/پروژه حذف شده', () {
      expect(src.contains('رکورد دیگری ثبت شده است'), isFalse,
          reason: 'بعد از خروج، ثبت شیفت دوم همان روز باید آزاد باشد');
      expect(src.contains('جلوگیری از دو رکورد برای یک نیرو در یک روز و یک پروژه'), isFalse);
      expect(src.contains("'break_started_at': null"), isTrue,
          reason: 'هنگام خروج، استراحت در جریان باید بسته شود');
    });

    test('قالب تاریخ ذخیره‌شده با رکورد ورود یکسان است', () {
      // هم ورود و هم خروج «YYYY-MM-DDT00:00:00.000» می‌نویسند
      final count = 'T00:00:00.000'.allMatches(src).length;
      expect(count, greaterThanOrEqualTo(3));
    });

    test('کارکرد و پیش‌نمایش دستمزد از همان تاریخ انتخابی محاسبه می‌شوند', () {
      expect(src.contains('dateOverride: _date'), isTrue);
      expect(src.contains("..['date'] = _dateIso"), isTrue);
      expect(src.contains('dailyHoursOf(emp, date: _date'), isTrue);
    });

    test('تاریخ نامعتبر جلوی ذخیره را می‌گیرد', () {
      expect(src.contains("if (_dateInvalid)"), isTrue);
      expect(src.contains('تاریخ نامعتبر است'), isTrue);
    });

    test('فرم ورود هم همچنان تاریخ دارد (رفتار قبلی حفظ شده)', () {
      final checkIn = src.substring(src.indexOf('class _CheckInScreen'));
      expect(checkIn.contains('تاریخ شمسی (برای ثبت کارهای گذشته)'), isTrue);
      expect(checkIn.contains('_dateChip('), isTrue);
    });

    test('راهنمای تاریخ، تغییر آن هنگام خروج را توضیح می‌دهد', () {
      final text = HelpBook.attendanceDate.searchable;
      expect(text.contains('خروج') || text.contains('ثبت خروج'), isTrue);
    });
  });

  group('اعتبارسنجی تاریخ شمسی', () {
    test('تاریخ‌های درست پذیرفته می‌شوند', () {
      expect(PersianUtils.isValidJalali('۱۴۰۵/۱۰/۰۲'), isTrue);
      expect(PersianUtils.isValidJalali('1405/10/2'), isTrue);
      expect(PersianUtils.isValidJalali('۱۴۰۵-۱۰-۰۲'), isTrue);
    });

    test('تاریخ‌های نامعتبر رد می‌شوند (بی‌صدا تبدیل نمی‌شوند)', () {
      expect(PersianUtils.isValidJalali(''), isFalse);
      expect(PersianUtils.isValidJalali('abc'), isFalse);
      expect(PersianUtils.isValidJalali('۱۴۰۵/۱۰'), isFalse);
      expect(PersianUtils.isValidJalali('۱۴۰۵/۱۳/۰۱'), isFalse, reason: 'ماه ۱۳ وجود ندارد');
      expect(PersianUtils.isValidJalali('۱۴۰۵/۱۰/۳۲'), isFalse, reason: 'روز ۳۲ وجود ندارد');
    });
  });
}
