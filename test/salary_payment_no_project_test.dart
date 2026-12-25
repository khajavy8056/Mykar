import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mykar/core/accounting/accounting_engine.dart';

/// قانون ۱.۱۵.۳: حقوق مال **شخص** است؛ در فرم پرداخت حقوق پروژه انتخاب نمی‌شود.
/// هزینهٔ دستمزد هر شیفت همان لحظهٔ ثبت کارکرد روی همان پروژه می‌نشیند.
void main() {
  Map<String, dynamic> acc(String id) => {
        'id': id,
        'bank_name': 'بانک',
        'title': 'جاری',
        'initial_balance': 50000000,
        'created_at': '2026-01-01T00:00:00.000',
      };

  Map<String, dynamic> project(String id, String name) => {
        'id': id,
        'name': name,
        'contract_amount': 100000000,
        'progress': 20,
        'status': 'فعال',
        'client_name': 'کارفرما',
      };

  Map<String, dynamic> employee(String id, String name, int rate) => {
        'id': id,
        'first_name': name,
        'last_name': '',
        'wage_rate': rate,
        'wage_type': 'ساعتی',
        'status': 'فعال',
      };

  final attendance = <Map<String, dynamic>>[
    {
      'id': 'at1',
      'employee_id': 'e1',
      'project_id': 'p1',
      'date': '2026-06-01T00:00:00.000',
      'check_in': '08:00',
      'check_out': '16:00',
      'work_minutes': 480,
      'overtime_minutes': 0,
      'type': 'حضور',
    },
    {
      'id': 'at2',
      'employee_id': 'e1',
      'project_id': 'p2',
      'date': '2026-06-02T00:00:00.000',
      'check_in': '08:00',
      'check_out': '12:00',
      'work_minutes': 240,
      'overtime_minutes': 0,
      'type': 'حضور',
    },
  ];

  AccountingEngine build({List<Map<String, dynamic>> salaryPayments = const []}) => AccountingEngine(
        accounts: [acc('a1')],
        transactions: const [],
        employees: [employee('e1', 'علی', 200000)],
        rates: [
          {'id': 'r1', 'employee_id': 'e1', 'amount': 200000, 'wage_type': 'ساعتی', 'valid_from': '2026-01-01T00:00:00.000'},
        ],
        attendance: attendance,
        salaryPayments: salaryPayments,
        projects: [project('p1', 'پروژه یک'), project('p2', 'پروژه دو')],
        inventoryItems: const [],
        inventoryMovements: const [],
        tools: const [],
        toolEvents: const [],
      );

  group('هزینهٔ دستمزد همان لحظهٔ کارکرد، روی پروژهٔ همان شیفت', () {
    test('دستمزد هر پروژه از شیفت‌های خودش حساب می‌شود', () {
      final e = build();
      final p1 = e.projectPnlBase({'id': 'p1', 'name': 'پروژه یک', 'contract_amount': 100000000, 'progress': 20, 'status': 'فعال'});
      final p2 = e.projectPnlBase({'id': 'p2', 'name': 'پروژه دو', 'contract_amount': 100000000, 'progress': 20, 'status': 'فعال'});
      expect(p1.laborCost, 1600000, reason: '۸ ساعت × ۲۰۰٬۰۰۰');
      expect(p2.laborCost, 800000, reason: '۴ ساعت × ۲۰۰٬۰۰۰');
      expect(p1.cashOut, 0, reason: 'پرداخت حقوق نباید نقدینگی پروژه را کم کند');
    });
  });

  group('پرداخت حقوق بدون پروژه فقط بدهی شخص را تسویه می‌کند', () {
    final payment = <String, dynamic>{
      'id': 's1',
      'employee_id': 'e1',
      'amount': 2400000,
      'date': '2026-06-30T10:00:00.000',
      'account_id': 'a1',
      'method': 'واریز',
    };
    final cash = <String, dynamic>{
      'id': 'x1',
      'type': 'پرداخت',
      'amount': 2400000,
      'account_id': 'a1',
      'project_id': null,
      'employee_id': 'e1',
      'person_name': 'علی',
      'category': 'حقوق و دستمزد',
      'source': 'salary',
      'date': '2026-06-30T10:00:00.000',
      'title': 'پرداخت حقوق علی',
    };

    test('ماندهٔ کارمند صفر می‌شود و هیچ هزینهٔ جدیدی ساخته نمی‌شود', () {
      final before = build().employeeAccount('e1');
      expect(before.accrued, 2400000);
      expect(before.paid, 0);
      expect(before.balance, 2400000);

      final after = build(salaryPayments: [payment]).employeeAccount('e1');
      expect(after.paid, 2400000);
      expect(after.balance, 0);

      // سند نقدی همان پرداخت هم نباید دوباره هزینه یا دستمزد پروژه بسازد
      final withCash = AccountingEngine(
        accounts: [acc('a1')],
        transactions: [cash],
        employees: [employee('e1', 'علی', 200000)],
        rates: const [],
        attendance: attendance,
        salaryPayments: [payment],
        projects: [project('p1', 'پروژه یک'), project('p2', 'پروژه دو')],
        inventoryItems: const [],
        inventoryMovements: const [],
        tools: const [],
        toolEvents: const [],
      );
      final p1 = withCash.projectPnlBase({'id': 'p1', 'name': 'پروژه یک', 'contract_amount': 100000000, 'progress': 20, 'status': 'فعال'});
      expect(p1.laborCost, 1600000);
      expect(p1.directCost, 0);
      expect(p1.cashOut, 0);
      expect(withCash.employeeAccount('e1').balance, 0);
      expect(withCash.trialBalance().balanced, isTrue);
    });
  });

  group('فرم پرداخت حقوق دیگر پروژه نمی‌پرسد', () {
    final src = File('lib/features/employees/salary_payment_sheet.dart').readAsStringSync();

    test('هیچ انتخاب‌گر پروژه‌ای در فرم نیست', () {
      expect(src.contains('تخصیص این پرداخت به پروژه'), isFalse);
      expect(src.contains('SearchSelectField'), isFalse);
      expect(src.contains("query('projects'"), isFalse);
      expect(src.contains('String? projectId'), isFalse);
    });

    test('ثبت‌ها با project_id = null انجام می‌شود', () {
      expect("'project_id': null".allMatches(src).length, 2);
      expect(src.contains('projectId: null'), isTrue);
    });

    test('به کاربر توضیح داده می‌شود که هزینهٔ شیفت قبلاً روی پروژه ثبت شده', () {
      expect(src.contains('پروژه‌ای انتخاب نمی‌شود'), isTrue);
      expect(src.contains('همان زمان روی حساب پروژهٔ همان شیفت'), isTrue);
    });
  });
}
