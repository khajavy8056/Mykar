import 'package:flutter_test/flutter_test.dart';
import 'package:mykar/core/accounting/accounting_engine.dart';
import 'package:mykar/core/accounting/payroll_service.dart';

AccountingEngine engineWith(List<Map<String, dynamic>> contracts, List<Map<String, dynamic>> attendance, {List<Map<String, dynamic>> rates = const []}) =>
    AccountingEngine(
      accounts: const [],
      transactions: const [],
      employees: const [
        {'id': 'e1', 'first_name': 'علی', 'last_name': 'محمدی', 'wage_type': 'روزمزد', 'wage_rate': 1000000, 'daily_hours': 8},
      ],
      rates: rates,
      attendance: attendance,
      salaryPayments: const [],
      projects: const [
        {'id': 'p1', 'name': 'پروژه یک'},
        {'id': 'p2', 'name': 'پروژه دو'},
      ],
      inventoryItems: const [],
      inventoryMovements: const [],
      tools: const [],
      toolEvents: const [],
      projectContracts: contracts,
    );

Map<String, dynamic> att(String id, String date, {String project = 'p1', int work = 480, int ot = 0}) => {
      'id': id,
      'employee_id': 'e1',
      'project_id': project,
      'date': date,
      'check_in': '08:00',
      'check_out': '16:00',
      'work_minutes': work,
      'overtime_minutes': ot,
      'type': 'حضور',
      'status': 'بسته',
    };

void main() {
  test('تجمیع حقوق به تفکیک پروژه و با نرخ معتبر همان روز', () {
    final contracts = [
      {'employee_id': 'e1', 'project_id': 'p1', 'wage_type': 'روزمزد', 'rate': 1000000, 'effective_from': '2026-01-01', 'status': 'فعال'},
      {'employee_id': 'e1', 'project_id': 'p2', 'wage_type': 'روزمزد', 'rate': 1500000, 'effective_from': '2026-01-01', 'status': 'فعال'},
    ];
    final attendance = [
      att('a1', '2026-02-02'),
      att('a2', '2026-02-03'),
      att('a3', '2026-02-04', project: 'p2'),
    ];
    final engine = engineWith(contracts, attendance);
    final lines = PayrollService.aggregate(attendance, engine, DateTime(2026, 2, 1), DateTime(2026, 2, 28));

    expect(lines.length, 2);
    final p1 = lines.firstWhere((l) => l.projectId == 'p1');
    final p2 = lines.firstWhere((l) => l.projectId == 'p2');
    expect(p1.days, 2);
    expect(p1.amount, 2000000);
    expect(p2.days, 1);
    expect(p2.amount, 1500000);
  });

  test('بازهٔ تاریخ، رکوردهای بیرون را حذف می‌کند', () {
    final contracts = [
      {'employee_id': 'e1', 'project_id': 'p1', 'wage_type': 'روزمزد', 'rate': 1000000, 'effective_from': '2026-01-01', 'status': 'فعال'},
    ];
    final attendance = [
      att('a1', '2026-01-10'),
      att('a2', '2026-02-10'),
      att('a3', '2026-03-10'),
    ];
    final engine = engineWith(contracts, attendance);
    final lines = PayrollService.aggregate(attendance, engine, DateTime(2026, 2, 1), DateTime(2026, 2, 28));
    expect(lines.single.days, 1);
    expect(lines.single.amount, 1000000);
  });

  test('رکورد غیبت در محاسبهٔ حقوق نمی‌آید', () {
    final contracts = [
      {'employee_id': 'e1', 'project_id': 'p1', 'wage_type': 'روزمزد', 'rate': 1000000, 'effective_from': '2026-01-01', 'status': 'فعال'},
    ];
    final absent = {...att('a1', '2026-02-02'), 'type': 'غیبت'};
    final engine = engineWith(contracts, [absent]);
    final lines = PayrollService.aggregate([absent], engine, DateTime(2026, 2, 1), DateTime(2026, 2, 28));
    expect(lines, isEmpty);
  });

  test('افزایش دستمزد، مبلغ دورهٔ گذشته را عوض نمی‌کند', () {
    final base = [
      {'employee_id': 'e1', 'project_id': 'p1', 'wage_type': 'روزمزد', 'rate': 1000000, 'effective_from': '2026-01-01', 'status': 'فعال'},
    ];
    final attendance = [att('a1', '2026-02-02'), att('a2', '2026-02-03')];
    final before = PayrollService.aggregate(attendance, engineWith(base, attendance), DateTime(2026, 2, 1), DateTime(2026, 2, 28));
    final after = PayrollService.aggregate(
      attendance,
      engineWith([
        ...base,
        {'employee_id': 'e1', 'project_id': 'p1', 'wage_type': 'روزمزد', 'rate': 3000000, 'effective_from': '2026-03-01', 'status': 'فعال'},
      ], attendance),
      DateTime(2026, 2, 1),
      DateTime(2026, 2, 28),
    );
    expect(after.single.amount, before.single.amount);
  });

  test('اضافه‌کاری در تجمیع حقوق لحاظ می‌شود', () {
    final contracts = [
      {'employee_id': 'e1', 'project_id': 'p1', 'wage_type': 'روزمزد', 'rate': 1200000, 'effective_from': '2026-01-01', 'status': 'فعال', 'overtime_rate': 210000},
    ];
    final attendance = [att('a1', '2026-02-02', work: 480, ot: 60)];
    final engine = engineWith(contracts, attendance);
    final line = PayrollService.aggregate(attendance, engine, DateTime(2026, 2, 1), DateTime(2026, 2, 28)).single;
    // مبلغ دقیق ۱٬۴۱۰٬۰۰۰ است و در تجمیع حقوق به ۱٬۴۰۰٬۰۰۰ گرد می‌شود
    expect(line.amount, 1400000);
    expect(line.overtimeMinutes, 60);
    expect(line.minutes, 540);
  });
}
