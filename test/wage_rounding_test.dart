import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mykar/core/accounting/accounting_engine.dart';
import 'package:mykar/core/accounting/wage_rounding.dart';

AccountingEngine engineWith({
  int rate = 1500000,
  String type = 'روزمزد',
  int overtimeRate = 0,
  List<Map<String, dynamic>> attendance = const [],
}) =>
    AccountingEngine(
      accounts: const [],
      transactions: const [],
      employees: [
        {
          'id': 'e1',
          'first_name': 'علی',
          'last_name': 'رضایی',
          'wage_type': type,
          'wage_rate': rate,
          'overtime_rate': overtimeRate,
          'daily_hours': 8,
        },
      ],
      rates: const [],
      attendance: attendance,
      salaryPayments: const [],
      projects: const [
        {'id': 'p1', 'name': 'پروژه یک'},
      ],
      inventoryItems: const [],
      inventoryMovements: const [],
      tools: const [],
      toolEvents: const [],
    );

Map<String, dynamic> att(String id, {int work = 480, int overtime = 0}) => {
      'id': id,
      'employee_id': 'e1',
      'project_id': 'p1',
      'date': '2026-05-10T00:00:00.000',
      'check_in': '08:00',
      'check_out': '16:00',
      'work_minutes': work,
      'overtime_minutes': overtime,
      'break_minutes': 0,
      'type': 'حضور',
      'status': 'بسته',
    };

void main() {
  group('قاعدهٔ گرد کردن', () {
    test('گام گرد کردن ۵۰ هزار تومان است', () {
      expect(WageRounding.step, 50000);
      expect(WageRounding.stepLabel, contains('۵۰'));
    });

    test('مبلغ ریز به نزدیک‌ترین مضرب ۵۰ هزار تومان می‌رود', () {
      expect(WageRounding.round(1235000), 1250000);
      expect(WageRounding.round(1210000), 1200000);
      expect(WageRounding.round(1249000), 1250000);
      expect(WageRounding.round(1251000), 1250000);
    });

    test('نیمهٔ دقیق به سمت بالا گرد می‌شود (به نفع کارمند)', () {
      expect(WageRounding.round(1225000), 1250000);
      expect(WageRounding.round(25000), 50000);
      expect(WageRounding.round(75000), 100000);
    });

    test('مبلغ‌های از قبل گردشده دست‌نخورده می‌مانند', () {
      for (final v in [0, 50000, 1500000, 2350000]) {
        expect(WageRounding.round(v), v, reason: 'مبلغ $v نباید تغییر کند');
      }
      expect(WageRounding.isRounded(1500000), isTrue);
      expect(WageRounding.isRounded(1235000), isFalse);
    });

    test('مبالغ منفی (اضافه‌پرداخت) با همان قاعده و قرینه رفتار می‌کنند', () {
      expect(WageRounding.round(-1235000), -1250000);
      expect(WageRounding.round(-1210000), -1200000);
    });

    test('اختلاف گرد کردن و متن نمایش آن', () {
      expect(WageRounding.adjustment(1235000), 15000);
      expect(WageRounding.adjustment(1210000), -10000);
      expect(WageRounding.adjustment(1200000), 0);
      expect(WageRounding.adjustmentLabel(1235000), contains('+'));
      expect(WageRounding.adjustmentLabel(1235000), contains('۱۵'));
      expect(WageRounding.adjustmentLabel(1235000), contains('تومان'));
      expect(WageRounding.adjustmentLabel(1210000), contains('−'));
      expect(WageRounding.adjustmentLabel(1200000), contains('بدون تغییر'));
    });
  });

  group('گرد کردن دستمزد در موتور حسابداری', () {
    test('دستمزد روز کامل با نرخ ریز، گرد می‌شود', () {
      final e = engineWith(rate: 1235000, attendance: [att('a1')]);
      final d = e.earningDetail(e.attendance.first);
      expect(d.amount, 1250000);
      expect(d.exactAmount, 1235000);
      expect(d.roundingAdjustment, 15000);
    });

    test('دستمزد ساعتی هم گرد می‌شود', () {
      final e = engineWith(
        rate: 205000,
        type: 'ساعتی',
        attendance: [att('a1', work: 360)], // ۶ ساعت × ۲۰۵٬۰۰۰ = ۱٬۲۳۰٬۰۰۰
      );
      expect(e.attendanceEarning(e.attendance.first), 1250000);
      expect(e.earningDetail(e.attendance.first).exactAmount, 1230000);
    });

    test('مبلغ نهایی هر شیفت همیشه مضرب ۵۰ هزار تومان است', () {
      final e = engineWith(
        rate: 1475000,
        overtimeRate: 265000,
        attendance: [
          att('a1'),
          att('a2', work: 300),
          att('a3', overtime: 90),
        ],
      );
      for (final a in e.attendance) {
        final amount = e.attendanceEarning(a);
        expect(amount % WageRounding.step, 0, reason: 'دستمزد ${a['id']} باید گرد باشد');
      }
    });

    test('جمع کارکرد کارمند از مبلغ‌های گردشده ساخته می‌شود', () {
      final e = engineWith(
        rate: 1235000,
        attendance: [att('a1'), att('a2'), att('a3')],
      );
      final acc = e.employeeAccount('e1');
      expect(acc.accrued, 3 * 1250000);
      expect(acc.balance % WageRounding.step, 0);
    });

    test('محاسبهٔ دقیق پیش از گرد کردن همچنان در گزارش روزانه هست', () {
      final e = engineWith(rate: 1235000, attendance: [att('a1')]);
      final row = e.dailyWorkRows().first;
      expect(row['earning'], 1250000);
      final breakdown = e.earningBreakdown(e.attendance.first);
      expect(breakdown['exact_amount'], 1235000);
      expect(breakdown['rounding_adjustment'], 15000);
    });

    test('گرد کردن روی تراکنش‌های مالی اثر ندارد', () {
      final e = AccountingEngine(
        accounts: const [
          {'id': 'a1', 'title': 'صندوق', 'initial_balance': 0},
        ],
        transactions: const [
          {'id': 't1', 'type': 'دریافت', 'amount': 1234567, 'account_id': 'a1', 'date': '2026-05-10T00:00:00.000'},
        ],
        employees: const [],
        rates: const [],
        attendance: const [],
        salaryPayments: const [],
        projects: const [],
        inventoryItems: const [],
        inventoryMovements: const [],
        tools: const [],
        toolEvents: const [],
      );
      expect(e.accountBalances()['a1'], 1234567);
      expect(WageRounding.isRounded(1234567), isFalse);
    });
  });

  group('فرم واریز حقوق', () {
    final src = File('lib/features/employees/salary_payment_sheet.dart').readAsStringSync();

    test('رسید بانکی در فرم واریز حقوق هست', () {
      expect(src.contains('ReceiptImportBar'), isTrue);
      expect(src.contains('AccountMatcher.matchByCard'), isTrue);
    });

    test('متن رسید در رکورد پرداخت و تراکنش ذخیره می‌شود', () {
      expect(src.contains("'receipt_text': receiptRaw"), isTrue);
      expect(src.contains("'receipt_path': receiptPath"), isTrue);
    });

    test('مبلغ واریز گرد می‌شود و پیش‌فرض آن هم گرد است', () {
      expect(src.contains('WageRounding.round(balance)'), isTrue);
      expect(src.contains('WageRounding.round(typed)'), isTrue);
      expect(src.contains('_roundedHint'), isTrue);
    });

    test('ستون‌های رسید در دیتابیس و مایگریشن وجود دارند', () {
      final db = File('lib/core/database/app_database.dart').readAsStringSync();
      expect(db.contains("['salary_payments', 'receipt_text', 'TEXT']"), isTrue);
      expect(db.contains("if (oldVersion < 10)"), isTrue);
    });
  });
}
