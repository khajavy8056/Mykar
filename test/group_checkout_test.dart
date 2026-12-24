import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mykar/core/accounting/accounting_engine.dart';
import 'package:mykar/core/help/help_content.dart';
import 'package:mykar/features/attendance/group_checkout.dart';

Map<String, dynamic> _record({
  String id = 'a1',
  String checkIn = '08:00',
  String date = '2026-01-10T00:00:00.000',
  String? projectId = 'p1',
}) =>
    {
      'id': id,
      'employee_id': 'e1',
      'project_id': projectId,
      'date': date,
      'check_in': checkIn,
      'status': 'باز',
    };

void main() {
  group('checkoutFieldsFor — کارکرد و اضافه‌کاری', () {
    test('روز کامل ۸ ساعت: اضافه‌کاری صفر و کارکرد ۴۸۰ دقیقه', () {
      final f = checkoutFieldsFor(
        record: _record(checkIn: '08:00'),
        date: DateTime(2026, 1, 10),
        outHour: 16,
        outMinute: 0,
        breakMinutes: 0,
        dailyHours: 8,
        contractRate: 300000,
        updatedAt: DateTime(2026, 1, 10, 16),
      );
      expect(f['work_minutes'], 480);
      expect(f['overtime_minutes'], 0);
      expect(f['status'], 'بسته');
      expect(f['check_out'], '16:00');
      expect(f['date'], '2026-01-10T00:00:00.000');
    });

    test('بیش از ۸ ساعت: مازاد به اضافه‌کاری می‌رود', () {
      final f = checkoutFieldsFor(
        record: _record(checkIn: '08:00'),
        date: DateTime(2026, 1, 10),
        outHour: 17,
        outMinute: 30,
        breakMinutes: 30,
        dailyHours: 8,
        contractRate: 300000,
        updatedAt: DateTime(2026, 1, 10, 17),
      );
      // ۰۸:۰۰ تا ۱۷:۳۰ = ۵۷۰ دقیقه، منهای ۳۰ دقیقه استراحت = ۵۴۰ → ۴۸۰ کارکرد + ۶۰ اضافه‌کاری
      expect(f['work_minutes'], 480);
      expect(f['overtime_minutes'], 60);
      expect(f['break_minutes'], 30);
    });

    test('کارکرد کمتر از استاندارد: اضافه‌کاری صفر', () {
      final f = checkoutFieldsFor(
        record: _record(checkIn: '08:00'),
        date: DateTime(2026, 1, 10),
        outHour: 13,
        outMinute: 0,
        breakMinutes: 0,
        dailyHours: 8,
        contractRate: 300000,
        updatedAt: DateTime(2026, 1, 10, 13),
      );
      expect(f['work_minutes'], 300);
      expect(f['overtime_minutes'], 0);
    });

    test('استاندارد از dailyHours کارمند خوانده می‌شود', () {
      final f = checkoutFieldsFor(
        record: _record(checkIn: '08:00'),
        date: DateTime(2026, 1, 10),
        outHour: 16,
        outMinute: 0,
        breakMinutes: 0,
        dailyHours: 6,
        contractRate: 100000,
        updatedAt: DateTime(2026, 1, 10, 16),
      );
      expect(f['work_minutes'], 360);
      expect(f['overtime_minutes'], 120);
    });

    test('شیفت شبانه: خروج کوچک‌تر از ورود یعنی روز بعد', () {
      final f = checkoutFieldsFor(
        record: _record(checkIn: '20:00'),
        date: DateTime(2026, 1, 10),
        outHour: 4,
        outMinute: 0,
        breakMinutes: 0,
        dailyHours: 8,
        contractRate: 200000,
        updatedAt: DateTime(2026, 1, 11, 4),
      );
      expect(f['work_minutes'], 480);
      expect(f['overtime_minutes'], 0);
      expect(f['check_out'], '04:00');
    });

    test('ورود نامعتبر: کارکرد و اضافه‌کاری صفر (نه مقدار منفی)', () {
      final f = checkoutFieldsFor(
        record: _record(checkIn: ''),
        date: DateTime(2026, 1, 10),
        outHour: 17,
        outMinute: 0,
        breakMinutes: 0,
        dailyHours: 8,
        contractRate: 200000,
        updatedAt: DateTime(2026, 1, 10, 17),
      );
      expect(f['work_minutes'], 0);
      expect(f['overtime_minutes'], 0);
    });

    test('استراحت بیشتر از کارکرد: صفر می‌شود', () {
      final f = checkoutFieldsFor(
        record: _record(checkIn: '08:00'),
        date: DateTime(2026, 1, 10),
        outHour: 9,
        outMinute: 0,
        breakMinutes: 120,
        dailyHours: 8,
        contractRate: 200000,
        updatedAt: DateTime(2026, 1, 10, 9),
      );
      expect(f['work_minutes'], 0);
    });
  });

  group('checkoutFieldsFor — نرخ و مبلغ اختصاصی', () {
    test('بدون مبلغ اختصاصی: منبع قرارداد و نرخ قرارداد ذخیره می‌شود', () {
      final f = checkoutFieldsFor(
        record: _record(),
        date: DateTime(2026, 1, 10),
        outHour: 16,
        outMinute: 0,
        breakMinutes: 0,
        dailyHours: 8,
        contractRate: 350000,
        updatedAt: DateTime(2026, 1, 10, 16),
      );
      expect(f['shift_wage'], isNull);
      expect(f['shift_wage_source'], shiftWageSourceContract);
      expect(f['shift_base_rate'], 350000);
    });

    test('مبلغ اختصاصی حفظ می‌شود و منبع آن custom است', () {
      final f = checkoutFieldsFor(
        record: _record(),
        date: DateTime(2026, 1, 10),
        outHour: 16,
        outMinute: 0,
        breakMinutes: 0,
        dailyHours: 8,
        contractRate: 350000,
        customWage: 500000,
        updatedAt: DateTime(2026, 1, 10, 16),
      );
      expect(f['shift_wage'], 500000);
      expect(f['shift_wage_source'], shiftWageSourceCustom);
    });

    test('یادداشت و زمان به‌روزرسانی همان مقدار ورودی است', () {
      final f = checkoutFieldsFor(
        record: _record(),
        date: DateTime(2026, 1, 10),
        outHour: 16,
        outMinute: 0,
        breakMinutes: 0,
        dailyHours: 8,
        contractRate: 1000,
        note: 'خروج گروهی',
        updatedAt: DateTime(2026, 1, 10, 16, 45),
      );
      expect(f['note'], 'خروج گروهی');
      expect(f['updated_at'], DateTime(2026, 1, 10, 16, 45).toIso8601String());
    });

    test('تاریخ کارکرد غیر امروز در فیلد date همان روز ذخیره می‌شود', () {
      final f = checkoutFieldsFor(
        record: _record(),
        date: DateTime(2026, 3, 5),
        outHour: 16,
        outMinute: 0,
        breakMinutes: 0,
        dailyHours: 8,
        contractRate: 1000,
        updatedAt: DateTime(2026, 3, 5, 16),
      );
      expect(f['date'], '2026-03-05T00:00:00.000');
    });
  });

  group('مبلغ مشترک شیفت در ثبت گروهی', () {
    test('مبلغ مشترک برای روزمزد ذخیره می‌شود', () {
      expect(resolveGroupCustomWage(wageType: 'روزمزد', sharedWage: 600000), 600000);
    });

    test('خانهٔ خالی یعنی حفظ مبلغ اختصاصی قبلی یا قرارداد', () {
      expect(resolveGroupCustomWage(wageType: 'روزمزد', sharedWage: null, existingCustom: 450000), 450000);
      expect(resolveGroupCustomWage(wageType: 'روزمزد'), isNull);
      expect(resolveGroupCustomWage(wageType: 'روزمزد', sharedWage: 0, existingCustom: 0), isNull);
    });

    test('برای نیروی ساعتی هیچ مبلغ روزانه‌ای نوشته نمی‌شود', () {
      expect(resolveGroupCustomWage(wageType: 'ساعتی', sharedWage: 900000), isNull);
      expect(resolveGroupCustomWage(wageType: 'ساعتی', existingCustom: 500000), isNull);
    });

    test('مبلغ مشترک روی رکورد ذخیره‌شده و منبع «اختصاصی» اثر می‌گذارد', () {
      final shared = resolveGroupCustomWage(wageType: 'روزمزد', sharedWage: 700000);
      final f = checkoutFieldsFor(
        record: _record(checkIn: '08:00'),
        date: DateTime(2026, 1, 10),
        outHour: 16,
        outMinute: 0,
        breakMinutes: 0,
        dailyHours: 8,
        contractRate: 300000,
        customWage: shared,
        updatedAt: DateTime(2026, 1, 10, 16),
      );
      expect(f['shift_wage'], 700000);
      expect(f['shift_wage_source'], shiftWageSourceCustom);
      expect(f['shift_base_rate'], 300000, reason: 'نرخ قرارداد دست‌نخورده می‌ماند');
    });

    test('اگر بین انتخاب‌شده‌ها نیروی ساعتی باشد، هشدار داده می‌شود', () {
      final src = File('lib/features/attendance/group_checkout.dart').readAsStringSync();
      expect(src.contains('_hourlySelected'), isTrue);
      expect(src.contains('ساعتی — مبلغ مشترک روی این نفر اعمال نمی‌شود'), isTrue);
      final help = HelpBook.groupShiftWage.searchable;
      expect(help.contains('هشدار'), isTrue);
      expect(help.contains('ساعتی'), isTrue);
    });

    test('ثبت گروهی، مبلغ مشترک را به موتور می‌دهد و برای ساعتی رد می‌کند', () {
      final src = File('lib/features/attendance/group_checkout.dart').readAsStringSync();
      expect(src.contains('sharedWage'), isTrue);
      expect(src.contains('resolveGroupCustomWage('), isTrue);
      expect(src.contains('HelpBook.groupShiftWage'), isTrue);
    });
  });

  group('پیاده‌سازی صفحه‌ها', () {
    String read(String path) => File(path).readAsStringSync();

    test('حالت انتخاب با نگه‌داشتن طولانی در صفحهٔ حضور فعال می‌شود', () {
      final src = read('lib/features/attendance/attendance_screen.dart');
      expect(src.contains('onLongPress'), isTrue);
      expect(src.contains('showGroupCheckoutSheet'), isTrue);
      expect(src.contains('خروج همه'), isTrue);
      expect(src.contains('انتخاب همه'), isTrue);
    });

    test('خروج تکی در صفحهٔ حضور حذف نشده است', () {
      final src = read('lib/features/attendance/attendance_screen.dart');
      expect(src.contains('showCheckOutSheet('), isTrue);
      expect(src.contains("'ثبت خروج'"), isTrue);
    });

    test('کارت حاضرین داشبورد هم خروج گروهی دارد و هم خروج تکی', () {
      final src = read('lib/features/dashboard/dashboard_screen.dart');
      expect(src.contains('showGroupCheckoutSheet'), isTrue);
      expect(src.contains('onLongPress'), isTrue);
      expect(src.contains("'خروج'"), isTrue);
      expect(src.contains('HelpBook.groupCheckout'), isTrue);
    });

    test('ثبت گروهی از موتور نرخ و ابزارAttendanceTime استفاده می‌کند', () {
      final src = read('lib/features/attendance/group_checkout.dart');
      expect(src.contains('engine.rateAt'), isTrue);
      expect(src.contains('AttendanceTime.windowFor'), isTrue);
      expect(src.contains('shift_wage_source'), isTrue);
    });
  });

  group('راهنما', () {
    // نیم‌فاصله (ZWNJ) در متن‌های فارسی هست؛ برای مقایسه حذفش می‌کنیم
    String norm(String s) => s.replaceAll(String.fromCharCode(0x200C), '');

    test('راهنمای خروج گروهی وجود دارد و مرحله‌ها را توضیح می‌دهد', () {
      final h = HelpBook.groupCheckout;
      expect(h.title.isNotEmpty, isTrue);
      final text = norm(h.points.join(' '));
      expect(text.contains('نگه دارید'), isTrue, reason: 'مسیر فعال‌سازی حالت انتخاب باید توضیح داده شود');
      expect(text.contains('خروج همه'), isTrue, reason: 'دکمهٔ نهایی باید نام برده شود');
      expect(text.contains('خروج تکی'), isTrue, reason: 'باید روشن کند خروج تکی حذف نشده');
    });

    test('راهنمای بخش حضور به خروج گروهی اشاره می‌کند', () {
      final notes = norm(HelpBook.sections.firstWhere((s) => s.id == 'attendance').notes.join(' '));
      expect(notes.contains('نگه دارید'), isTrue);
      expect(notes.contains('خروج همه'), isTrue);
    });
  });
}
