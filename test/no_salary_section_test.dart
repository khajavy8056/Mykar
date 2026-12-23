import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String read(String p) => File(p).readAsStringSync();

List<File> libDartFiles() => Directory('lib')
    .listSync(recursive: true)
    .whereType<File>()
    .where((f) => f.path.endsWith('.dart'))
    .toList();

void main() {
  group('بخش «حقوق» دیگر وجود ندارد', () {
    test('صفحهٔ حقوق و دوره‌های حقوق حذف شده‌اند', () {
      expect(File('lib/features/attendance/salary_screen.dart').existsSync(), isFalse);
      expect(File('lib/features/attendance/salary_periods_screen.dart').existsSync(), isFalse);
    });

    test('هیچ ارجاعی به صفحهٔ حقوق/دوره‌های حقوق در کد نیست', () {
      final offenders = <String>[];
      for (final f in libDartFiles()) {
        final src = f.readAsStringSync();
        for (final needle in const ['SalaryScreen', 'SalaryPeriodsScreen', 'salary_periods_screen', 'attendance/salary_screen.dart']) {
          if (src.contains(needle)) offenders.add('${f.path} → $needle');
        }
      }
      expect(offenders, isEmpty, reason: offenders.join('\n'));
    });

    test('میان‌بر «حقوق» از صفحهٔ اصلی حذف شده', () {
      final dash = read('lib/features/dashboard/dashboard_screen.dart');
      expect(dash.contains("label: 'حقوق'"), isFalse);
      expect(dash.contains('SalaryScreen'), isFalse);
    });

    test('فرم واریز از پروفایل کارمند باز می‌شود، نه از منوی مستقل', () {
      final emp = read('lib/features/employees/employees_screen.dart');
      expect(emp.contains('showSalaryPaymentSheet'), isTrue);
      expect(emp.contains('salary_payment_sheet.dart'), isTrue);
      expect(File('lib/features/employees/salary_payment_sheet.dart').existsSync(), isTrue);
    });
  });

  group('«قطعی کردن» حذف شده — هر روز همان لحظه قطعی است', () {
    test('هیچ دکمه/متن «ثبت قطعی» یا «دورهٔ حقوق» در رابط کاربری نیست', () {
      final offenders = <String>[];
      for (final f in libDartFiles()) {
        if (f.path.endsWith('payroll_service.dart')) continue; // منطق قدیمی، بدون رابط کاربری
        final src = f.readAsStringSync();
        for (final needle in const ['محاسبه و ثبت قطعی', 'بستن دورهٔ حقوق', 'دوره حقوق', 'PayrollService.close']) {
          if (src.contains(needle)) offenders.add('${f.path} → $needle');
        }
      }
      expect(offenders, isEmpty, reason: offenders.join('\n'));
    });

    test('صفحهٔ دستمزد فقط تاریخچهٔ نرخ است و تبی برای محاسبات قطعی ندارد', () {
      final src = read('lib/features/reports/payroll_report_screen.dart');
      expect(src.contains('محاسبات قطعی'), isFalse);
      expect(src.contains('TabBar('), isFalse);
      expect(src.contains('تاریخچهٔ دستمزد'), isTrue);
      expect(src.contains('MoneyScope'), isTrue);
      expect(src.contains('MoneyVisibilityButton'), isTrue);
    });

    test('پروفایل کارمند به «تاریخچهٔ دستمزد» وصل است، نه محاسبات قطعی', () {
      final src = read('lib/features/employees/employee_profile.dart');
      expect(src.contains('محاسبات قطعی'), isFalse);
      expect(src.contains('تاریخچهٔ دستمزد'), isTrue);
    });

    test('تاریخ اعتبار تغییر نرخ به گذشته برنمی‌گردد', () {
      final src = read('lib/features/projects/projects_screen.dart');
      expect(src.contains('WageRules.effectiveFrom'), isTrue);
      expect(src.contains('WageRules.wasClamped'), isTrue);
      expect(src.contains('WageRules.clampMessage'), isTrue);
    });
  });

  group('واریزی‌ها: تاریخ + دقیقهٔ واریز و دقیقهٔ ثبت', () {
    final sheet = read('lib/features/employees/salary_payment_sheet.dart');

    test('فرم واریز، ساعت و دقیقهٔ واریز را جدا می‌پرسد', () {
      expect(sheet.contains('showTimePicker'), isTrue);
      expect(sheet.contains('ساعت و دقیقهٔ واریز'), isTrue);
      expect(sheet.contains('ثبت این رکورد'), isTrue);
    });

    test('هر دو زمان در دیتابیس ذخیره می‌شوند', () {
      expect(sheet.contains("'time': PersianUtils.formatClock(depositTime)"), isTrue);
      expect(sheet.contains("'created_at': createdIso"), isTrue);
    });

    test('پروفایل هر دو زمان را جدا نشان می‌دهد', () {
      final profile = read('lib/features/employees/employee_profile.dart');
      expect(profile.contains("DetailLine(label: 'ساعت واریز'"), isTrue);
      expect(profile.contains("DetailLine(label: 'ثبت رکورد'"), isTrue);
      expect(profile.contains('ساعت واریز'), isTrue);
      expect(profile.contains('ثبت '), isTrue);
    });

    test('فرم واریز دیگر «دورهٔ حقوق» ندارد', () {
      expect(sheet.contains('دوره حقوق'), isFalse);
      expect(sheet.contains('period_id'), isTrue, reason: 'ستون برای سازگاری دادهٔ قدیمی باقی می‌ماند ولی همیشه خالی است');
      expect(sheet.contains("'period_id': null"), isTrue);
    });
  });

  group('مبالغ در پروفایل کارمند ستاره و قابل نمایان‌شدن هستند', () {
    test('پروفایل از MoneyText/MoneyValue استفاده می‌کند', () {
      final src = read('lib/features/employees/employee_profile.dart');
      expect(src.contains('MoneyText('), isTrue);
      expect(src.contains('MoneyValue('), isTrue);
      // هیچ مبلغ خامی بدون پوشش چشم نباید نمایش داده شود (به‌جز متن‌های غیرمالی)
      expect(RegExp(r'PersianUtils\.formatMoney\(').hasMatch(src.replaceAll(RegExp(r'//.*'), '')), isFalse);
    });

    test('صفحهٔ کارمند دکمهٔ چشم دارد', () {
      final src = read('lib/features/employees/employees_screen.dart');
      expect(src.contains('MoneyVisibilityButton'), isTrue);
      expect(src.contains('MoneyScope'), isTrue);
    });
  });
}
