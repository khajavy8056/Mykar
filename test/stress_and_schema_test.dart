import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mykar/core/accounting/accounting_engine.dart';

/// ساخت یک موتور بزرگ برای سنجش پایداری محاسبات (بدون دیتابیس)
AccountingEngine bigEngine({int employees = 50, int days = 400, int transactions = 3000}) {
  final emps = List.generate(
    employees,
    (i) => {
      'id': 'e$i',
      'first_name': 'کارمند',
      'last_name': '$i',
      'wage_type': i % 5 == 0 ? 'ساعتی' : 'روزمزد',
      'wage_rate': i % 5 == 0 ? 150000 : 1000000 + i * 1000,
      'daily_hours': 8,
      'overtime_rate': 200000,
    },
  );
  final projects = List.generate(8, (i) => {'id': 'p$i', 'name': 'پروژه $i', 'contract_amount': 1000000000, 'progress': 40, 'status': 'فعال'});
  final contracts = <Map<String, dynamic>>[];
  for (final e in emps) {
    for (final p in projects.take(3)) {
      contracts.add({
        'employee_id': e['id'],
        'project_id': p['id'],
        'wage_type': e['wage_type'],
        'rate': (e['wage_rate'] as int) + 50000,
        'daily_hours': 8,
        'overtime_rate': 200000,
        'effective_from': '2025-01-01',
        'status': 'فعال',
      });
    }
  }
  final attendance = <Map<String, dynamic>>[];
  for (var d = 0; d < days; d++) {
    for (var i = 0; i < employees; i++) {
      if ((d + i) % 3 == 0) continue;
      attendance.add({
        'id': 'a${d}_$i',
        'employee_id': 'e$i',
        'project_id': 'p${(d + i) % 3}',
        'date': DateTime(2025, 1, 1).add(Duration(days: d)).toIso8601String().substring(0, 10),
        'check_in': '07:30',
        'check_out': '16:30',
        'break_minutes': 30,
        'work_minutes': 480 + (i % 4) * 15,
        'overtime_minutes': i % 3 == 0 ? 60 : 0,
        'type': 'حضور',
        'status': 'بسته',
      });
    }
  }
  final txs = <Map<String, dynamic>>[];
  for (var i = 0; i < transactions; i++) {
    txs.add({
      'id': 't$i',
      'type': i.isEven ? 'دریافت' : 'پرداخت',
      'title': 'سند $i',
      'amount': 1000000 + i * 137,
      'date': DateTime(2025, 1, 1).add(Duration(days: i % 300)).toIso8601String(),
      'project_id': 'p${i % 8}',
      'category': i.isEven ? 'دریافت مرحله‌ای' : 'خرید قطعات',
    });
  }
  return AccountingEngine(
    accounts: const [
      {'id': 'acc1', 'bank_name': 'بانک', 'title': 'جاری', 'initial_balance': 500000000, 'created_at': '2025-01-01'},
    ],
    transactions: txs,
    employees: emps,
    rates: const [],
    attendance: attendance,
    salaryPayments: const [],
    projects: projects,
    inventoryItems: const [],
    inventoryMovements: const [],
    tools: const [],
    toolEvents: const [],
    projectContracts: contracts,
  );
}

void main() {
  test('پایداری و سرعت محاسبات با دادهٔ بزرگ', () {
    final sw = Stopwatch()..start();
    final engine = bigEngine();
    sw.stop();
    expect(sw.elapsedMilliseconds, lessThan(4000), reason: 'ساخت موتور با ${engine.attendance.length} رکورد حضور باید سریع باشد');

    final t1 = Stopwatch()..start();
    final journal = engine.journal;
    t1.stop();
    expect(journal, isNotEmpty);
    expect(t1.elapsedMilliseconds, lessThan(4000), reason: 'ساخت دفتر دوطرفه نباید کند باشد');

    final t2 = Stopwatch()..start();
    var total = 0;
    for (var i = 0; i < 20; i++) {
      total += engine.employeeAccount('e$i').balance;
    }
    t2.stop();
    expect(total, isNotNull);
    expect(engine.attendance.length, greaterThan(1000));
    expect(t2.elapsedMilliseconds, lessThan(5000), reason: 'کارت حساب ۲۰ کارمند باید سریع باشد');

    final t3 = Stopwatch()..start();
    final pnl = engine.projectPnlBase(engine.projects.first);
    t3.stop();
    expect(pnl.recognizedRevenue, greaterThan(0));
    expect(t3.elapsedMilliseconds, lessThan(2000));
  });

  test('تراز دفتر با دادهٔ بزرگ برابر است (بدون سند ناقص)', () {
    final engine = bigEngine(employees: 20, days: 120, transactions: 500);
    final tb = engine.trialBalance();
    expect(tb.difference.abs(), lessThanOrEqualTo(1), reason: 'جمع بدهکار و بستانکار باید برابر باشد');
  });

  group('قرارداد اسکیمای دیتابیس (نسخه ۱۰)', () {
    final src = File('lib/core/database/app_database.dart').readAsStringSync();

    test('نسخهٔ دیتابیس ۱۰ است', () {
      expect(src.contains('static const int dbVersion = 10;'), isTrue);
    });

    test('مایگریشن v10 ستون رسید واریز حقوق را اضافه می‌کند', () {
      expect(src.contains('if (oldVersion < 10)'), isTrue);
      expect(src.contains("_addColumnIfMissing(db, 'salary_payments', 'receipt_text', 'TEXT')"), isTrue);
    });

    test('مایگریشن v9 ستون استراحت را اضافه می‌کند', () {
      expect(src.contains('if (oldVersion < 9)'), isTrue);
      expect(src.contains("_addColumnIfMissing(db, 'attendance', 'break_started_at', 'TEXT')"), isTrue);
      expect(src.contains("['attendance', 'break_started_at', 'TEXT']"), isTrue);
    });

    test('مایگریشن v8 فقط ستون اضافه می‌کند (بدون حذف/بازسازی جدول)', () {
      expect(src.contains('if (oldVersion < 8)'), isTrue);
      expect(src.contains("_addColumnIfMissing(db, 'attendance', 'shift_wage', 'INTEGER')"), isTrue);
      expect(src.contains("_addColumnIfMissing(db, 'attendance', 'shift_wage_source'"), isTrue);
      expect(src.contains("_addColumnIfMissing(db, 'attendance', 'shift_base_rate'"), isTrue);
    });

    test('ستون‌های شیفت در CREATE TABLE و ترمیم ساختار هم هستند', () {
      expect(src.contains('shift_wage INTEGER'), isTrue);
      expect(src.contains("['attendance', 'shift_wage', 'INTEGER']"), isTrue);
      expect(src.contains("['attendance', 'shift_base_rate', 'INTEGER NOT NULL DEFAULT 0']"), isTrue);
    });

    test('هیچ DROP TABLE یا بازسازی مخرب دیتابیس وجود ندارد', () {
      expect(src.contains('DROP TABLE'), isFalse);
      expect(src.contains('deleteDatabase(path)'), isFalse, reason: 'فایل دیتابیس واقعی هرگز حذف نمی‌شود');
    });

    test('ستون‌های جدید مقدار پیش‌فرض دارند تا رکوردهای قدیمی سالم بمانند', () {
      expect(src.contains("shift_wage_source TEXT NOT NULL DEFAULT 'قرارداد'"), isTrue);
      expect(src.contains('shift_base_rate INTEGER NOT NULL DEFAULT 0'), isTrue);
    });

    test('جداول کلیدی وجود دارند', () {
      for (final t in ['project_contracts', 'activity_log', 'payroll_snapshots', 'attendance', 'transactions', 'salary_payments']) {
        expect(src.contains(t), isTrue, reason: 'جدول $t در ساختار دیتابیس نیست');
      }
    });

    test('مایگریشن افزایشی v7 شامل ستون پروژه و جدول snapshot است', () {
      expect(src.contains('if (oldVersion < 7)'), isTrue);
      expect(src.contains("_addColumnIfMissing(db, 'salary_payments', 'project_id', 'TEXT')"), isTrue);
      expect(src.contains('CREATE TABLE IF NOT EXISTS payroll_snapshots'), isTrue);
    });

    test('ترمیم ساختار شامل ستون پروژهٔ پرداخت حقوق است', () {
      expect(src.contains("['salary_payments', 'project_id', 'TEXT']"), isTrue);
    });
  });
}
