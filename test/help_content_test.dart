import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mykar/core/help/help_content.dart';

String _read(String path) => File(path).readAsStringSync();

void main() {
  group('محتوای راهنما', () {
    test('شناسهٔ بخش‌ها یکتاست و همه دسته دارند', () {
      final ids = HelpBook.sections.map((s) => s.id).toList();
      expect(ids.toSet().length, ids.length, reason: 'شناسهٔ تکراری در راهنماها');
      for (final s in HelpBook.sections) {
        expect(s.title.trim().isNotEmpty, isTrue);
        expect(s.category.trim().isNotEmpty, isTrue, reason: '${s.id} دسته ندارد');
        expect(s.purpose.trim().length, greaterThan(20), reason: '${s.id} توضیح کوتاه/خالی دارد');
        expect(s.notes, isNotEmpty, reason: '${s.id} نکتهٔ مهم ندارد');
      }
    });

    test('همهٔ بخش‌های خواسته‌شده راهنمای کلی دارند', () {
      const required = {
        'dashboard',
        'projects',
        'contracts',
        'employees',
        'attendance',
        'wages',
        'finance',
        'accounts',
        'income_expense',
        'transfer',
        'tools',
        'warehouse',
        'tasks',
        'documents',
        'reports',
        'backup',
        'settings',
      };
      final have = HelpBook.sections.map((s) => s.id).toSet();
      expect(required.difference(have), isEmpty, reason: 'این بخش‌ها راهنما ندارند');
    });

    test('جستجو بر اساس کلمهٔ کلیدی و متن کار می‌کند', () {
      expect(HelpBook.searchSections('دستمزد شیفت').map((s) => s.id), contains('attendance'));
      expect(HelpBook.searchSections('انبار').map((s) => s.id), contains('warehouse'));
      expect(HelpBook.searchSections('پشتیبان').map((s) => s.id), contains('backup'));
      expect(HelpBook.searchSections('عبارت‌کاملاًنامربوط'), isEmpty);
      expect(HelpBook.searchSections('').length, HelpBook.sections.length);
    });

    test('هر بخشی که دکمهٔ «رفتن به این بخش» دارد، شناسهٔ صفحهٔ معتبر دارد', () {
      const routes = {
        'projects',
        'employees',
        'attendance',
        'wages',
        'accounting',
        'accounts',
        'transactions',
        'tools',
        'warehouse',
        'tasks',
        'documents',
        'reports',
        'payroll_report',
        'backup',
        'settings',
      };
      for (final s in HelpBook.sections) {
        if (s.routeId != null) expect(routes, contains(s.routeId), reason: '${s.id} مسیر نامعتبر دارد');
      }
    });

    test('راهنمای دستمزد شیفت، تفاوت با تغییر نرخ قرارداد را روشن می‌گوید', () {
      final text = HelpBook.shiftWage.searchable;
      expect(text.contains('همین یک شیفت') || text.contains('فقط برای همین شیفت'), isTrue);
      expect(text.contains('نرخ قرارداد'), isTrue);
      expect(HelpBook.contractRate.searchable.contains('تاریخ اعتبار'), isTrue);
      expect(HelpBook.contractRate.searchable.contains('گذشته'), isTrue);
    });

    test('توضیحات با منطق واقعی موتور هم‌خوان‌اند', () {
      // نرخ اضافه‌کاری پیش‌فرض ۱٫۴ برابر نرخ ساعتی
      expect(HelpBook.overtimeRate.searchable.contains('۱٫۴'), isTrue);
      // ساعات استاندارد روزانه پیش‌فرض ۸
      expect(HelpBook.dailyHours.searchable.contains('۸'), isTrue);
      // انتقال بین حساب‌ها درآمد/هزینه نیست
      expect(HelpBook.transferBetweenAccounts.searchable.contains('درآمد یا هزینه نیست'), isTrue);
      // خرید ابزار هزینهٔ فوری نیست
      expect(HelpBook.toolPrice.searchable.contains('هزینهٔ فوری نیست'), isTrue);
      // پرداخت حقوق هزینهٔ جدید نمی‌سازد
      expect(HelpBook.salaryPayment.searchable.contains('هزینهٔ جدید نمی‌سازد'), isTrue);
      // بازیابی با رمز و بکاپ اضطراری
      expect(HelpBook.restoreBackup.searchable.contains('اضطراری'), isTrue);
      // دمو: بکاپ مسدود
      expect(HelpBook.restoreBackup.searchable.contains('دمو'), isTrue);
      // پیش‌پرداخت تراکنش نمی‌سازد
      expect(HelpBook.advanceAmount.searchable.contains('ثبت دریافتی'), isTrue);
      // مبلغ قرارداد روی موجودی اثر ندارد
      expect(HelpBook.contractAmount.searchable.contains('اثری ندارد'), isTrue);
    });

    test('راهنما قابلیت‌های حذف‌شده را به‌عنوان قابلیت موجود معرفی نمی‌کند', () {
      for (final s in HelpBook.sections) {
        final t = s.searchable;
        if (t.contains('قطعی')) {
          expect(t.contains('وجود ندارد'), isTrue, reason: '${s.id}: «قطعی» باید صریحاً حذف‌شده اعلام شود');
        }
        if (t.contains('دورهٔ حقوق')) {
          expect(t.contains('وجود ندارد'), isTrue, reason: '${s.id}: «دورهٔ حقوق» باید حذف‌شده اعلام شود');
        }
      }
    });

    test('هیچ متن خالی/تکراری در نکته‌ها نیست', () {
      final seen = <String>{};
      for (final s in HelpBook.sections) {
        for (final n in [...s.abilities, ...s.steps, ...s.notes]) {
          expect(n.trim().isNotEmpty, isTrue);
          expect(seen.add(n), isTrue, reason: 'نکتهٔ تکراری: $n');
        }
      }
    });
  });

  group('پوشش راهنما در صفحات (بررسی سیستماتیک کد)', () {
    const pagesWithSectionHelp = {
      'lib/features/dashboard/dashboard_screen.dart': 'dashboard',
      'lib/features/projects/projects_screen.dart': 'projects',
      'lib/features/employees/employees_screen.dart': 'employees',
      'lib/features/attendance/attendance_screen.dart': 'attendance',
      'lib/features/accounting/accounting_screen.dart': 'finance',
      'lib/features/finance/accounts_screen.dart': 'accounts',
      'lib/features/finance/transactions_screen.dart': 'income_expense',
      'lib/features/finance/cheques_screen.dart': null,
      'lib/features/finance/finance_screen.dart': 'finance',
      'lib/features/tools/tools_screen.dart': 'tools',
      'lib/features/warehouse/warehouse_screen.dart': 'warehouse',
      'lib/features/tasks/tasks_screen.dart': 'tasks',
      'lib/features/documents/documents_screen.dart': 'documents',
      'lib/features/reports/reports_screen.dart': 'reports',
      'lib/features/backup/backup_screen.dart': 'backup',
      'lib/features/settings/settings_screen.dart': 'settings',
    };

    test('همهٔ بخش‌های اصلی دکمهٔ راهنمای بخش دارند', () {
      final missing = <String>[];
      pagesWithSectionHelp.forEach((path, id) {
        final src = _read(path);
        if (!src.contains('SectionHelpButton')) missing.add(path);
        if (id != null && !src.contains("'$id'") && !src.contains('HelpBook.')) missing.add('$path ($id)');
      });
      expect(missing, isEmpty, reason: 'این صفحات راهنمای بخش ندارند:\n${missing.join('\n')}');
    });

    test('فیلدهای مالی حساس راهنمای اختصاصی دارند', () {
      const expected = <String, List<String>>{
        'lib/features/projects/projects_screen.dart': [
          'HelpBook.contractAmount',
          'HelpBook.advanceAmount',
          'HelpBook.contractRate',
          'HelpBook.wageType',
          'HelpBook.effectiveFrom',
        ],
        'lib/features/attendance/attendance_screen.dart': [
          'HelpBook.shiftWage',
          'HelpBook.checkOutTime',
          'HelpBook.attendanceDate',
        ],
        'lib/features/finance/transaction_form_screen.dart': [
          'HelpBook.transactionAmount',
          'HelpBook.transactionAccount',
        ],
        'lib/features/finance/accounts_screen.dart': ['HelpBook.initialBalance'],
        'lib/features/finance/cheques_screen.dart': ['HelpBook.chequeAmount', 'HelpBook.chequeDueDate'],
        'lib/features/employees/employees_screen.dart': [
          'HelpBook.wageType',
          'HelpBook.contractRate',
          'HelpBook.overtimeRate',
          'HelpBook.dailyHours',
        ],
        'lib/features/employees/salary_payment_sheet.dart': ['HelpBook.salaryPayment'],
        'lib/core/widgets/employee_adjustment.dart': ['HelpBook.adjustmentAmount'],
        'lib/features/tools/tools_screen.dart': ['HelpBook.toolPrice'],
        'lib/features/warehouse/warehouse_screen.dart': [
          'HelpBook.warehousePurchase',
          'HelpBook.warehouseMinStock',
        ],
      };
      final missing = <String>[];
      expected.forEach((path, topics) {
        final src = _read(path);
        for (final t in topics) {
          if (!src.contains(t)) missing.add('$path → $t');
        }
      });
      expect(missing, isEmpty, reason: 'این فیلدها راهنما ندارند:\n${missing.join('\n')}');
    });

    test('نشانگر راهنما فقط Tooltip نیست و با لمس باز می‌شود', () {
      final src = _read('lib/core/help/help_widgets.dart');
      expect(src.contains('onTap: _open'), isTrue);
      expect(src.contains('showHelpPopup'), isTrue);
      // بستن با لمس بیرون
      expect(src.contains('barrierDismissible => true'), isTrue);
      // بستن با بازگشت
      expect(src.contains('PopupRoute'), isTrue);
    });

    test('مرکز راهنما جستجو، دسته‌بندی و لینک رفتن به بخش دارد', () {
      final src = _read('lib/features/help/help_screen.dart');
      expect(src.contains('جستجو در راهنما'), isTrue);
      expect(src.contains('HelpBook.categories'), isTrue);
      expect(src.contains('رفتن به این بخش'), isTrue);
      expect(src.contains('راهنمای گام‌به‌گام'), isTrue);
    });
  });

  group('انتشار', () {
    test('متن ریلیز از یک فایل واحد خوانده می‌شود و به‌روز است', () {
      final notes = File('docs/RELEASE_NOTES.md');
      expect(notes.existsSync(), isTrue);
      final body = notes.readAsStringSync();
      expect(body.contains('mykar-universal-release.apk'), isTrue);
      expect(body.contains('۱.۱۵.۱۰'), isTrue);
      expect(body.contains('نسخهٔ ۱.۱۵.۱۰'), isTrue);
      expect(File('docs/CHANGELOG.md').readAsStringSync().contains('۱.۱۰.۱'), isTrue);
      final workflow = _read('.github/workflows/build-apk.yml');
      expect(workflow.contains('body_path: docs/RELEASE_NOTES.md'), isTrue);
    });
  });
}
