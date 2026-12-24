import 'package:flutter_test/flutter_test.dart';
import 'package:mykar/core/accounting/accounting_engine.dart';
import 'package:mykar/core/utils/money_input.dart';

/// سناریوی کامل واقعی (لایهٔ چهارم تست):
/// پروژه با مبلغ قرارداد → دو نیرو با نرخ متفاوت در دو پروژه → چند روز کارکرد
/// → یک روز با دستمزد اختصاصی → تغییر نرخ قرارداد → بررسی همهٔ خروجی‌ها.
void main() {
  Map<String, dynamic> project(String id, String name, int contract) => {
        'id': id,
        'name': name,
        'contract_amount': contract,
        'contractAmount': contract,
        'status': 'فعال',
        'progress': 40,
        'created_at': '2026-01-01T00:00:00.000',
        'updated_at': '2026-01-01T00:00:00.000',
      };

  Map<String, dynamic> employee(String id, int rate, {String type = 'روزمزد'}) => {
        'id': id,
        'first_name': 'نیرو',
        'last_name': id,
        'wage_type': type,
        'wage_rate': rate,
        'daily_hours': 8,
        'status': 'فعال',
        'created_at': '2026-01-01T00:00:00.000',
        'updated_at': '2026-01-01T00:00:00.000',
      };

  Map<String, dynamic> contract(String emp, String prj, int rate, {String from = '2026-01-01'}) => {
        'id': 'c-$emp-$prj-$from',
        'employee_id': emp,
        'project_id': prj,
        'wage_type': 'روزمزد',
        'rate': rate,
        'daily_hours': 8,
        'overtime_rate': 0,
        'effective_from': from,
        'status': 'فعال',
        'created_at': '${from}T00:00:00.000',
      };

  Map<String, dynamic> shift(String id, String emp, String prj, String date,
          {int work = 480, int overtime = 0, int? custom}) =>
      {
        'id': id,
        'employee_id': emp,
        'project_id': prj,
        'date': '${date}T00:00:00.000',
        'check_in': '08:00',
        'check_out': '16:00',
        'work_minutes': work,
        'overtime_minutes': overtime,
        'type': 'حضور',
        'status': 'بسته',
        if (custom != null) 'shift_wage': custom,
        if (custom != null) 'shift_wage_source': shiftWageSourceCustom,
      };

  test('سناریوی کامل: دستمزد اختصاصی، تغییر نرخ و گزارش روزانه', () {
    final projects = [project('p1', 'پروژه الف', 50000000), project('p2', 'پروژه ب', 30000000)];
    final employees = [employee('e1', 1000000), employee('e2', 1200000)];

    // مرحلهٔ ۱: قراردادها (نرخ متفاوت هر نیرو در هر پروژه)
    final contracts = [
      contract('e1', 'p1', 1500000),
      contract('e1', 'p2', 1800000),
      contract('e2', 'p1', 1200000),
    ];

    // مرحلهٔ ۲: چند روز کارکرد؛ روز سوم کارکرد e1 در p1 با مبلغ اختصاصی ۲٬۰۰۰٬۰۰۰
    final attendance = [
      shift('a1', 'e1', 'p1', '2026-03-01'),
      shift('a2', 'e1', 'p1', '2026-03-02'),
      shift('a3', 'e1', 'p1', '2026-03-03', custom: parseMoney('۲٬۰۰۰٬۰۰۰')),
      shift('a4', 'e2', 'p1', '2026-03-03'),
      shift('a5', 'e1', 'p2', '2026-03-04'),
    ];

    final before = AccountingEngine(
      accounts: const [],
      transactions: const [],
      employees: employees,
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

    final e1Before = before.employeeAccount('e1');
    expect(e1Before.accrued, 1500000 + 1500000 + 2000000 + 1800000);
    expect(before.attendanceEarning(attendance[2]), 2000000);

    // مرحلهٔ ۳: تغییر نرخ قرارداد e1 در p1 از ۲۰۲۶-۰۳-۰۵ به ۲٬۵۰۰٬۰۰۰
    final contractsAfter = [
      contract('e1', 'p1', 1500000),
      contract('e1', 'p1', 2500000, from: '2026-03-05'),
      contract('e1', 'p2', 1800000),
      contract('e2', 'p1', 1200000),
    ];
    final attendanceAfter = [
      ...attendance,
      shift('a6', 'e1', 'p1', '2026-03-06'),
    ];
    final after = AccountingEngine(
      accounts: const [],
      transactions: const [],
      employees: employees,
      rates: const [],
      attendance: attendanceAfter,
      salaryPayments: const [],
      projects: projects,
      inventoryItems: const [],
      inventoryMovements: const [],
      tools: const [],
      toolEvents: const [],
      projectContracts: contractsAfter,
    );

    // ۱) شیفت اختصاصی همان مبلغ خودش را دارد
    expect(after.attendanceEarning(attendanceAfter[2]), 2000000);
    // ۲) روزهای قدیمی با نرخ قدیمی مانده‌اند
    expect(after.attendanceEarning(attendanceAfter[0]), 1500000);
    expect(after.attendanceEarning(attendanceAfter[1]), 1500000);
    // ۳) روز جدید، نرخ جدید
    expect(after.attendanceEarning(attendanceAfter[5]), 2500000);
    // ۴) پروژهٔ دیگر دست‌نخورده
    expect(after.attendanceEarning(attendanceAfter[4]), 1800000);
    // ۵) حساب نیرو = جمع روزها
    expect(after.employeeAccount('e1').accrued, e1Before.accrued + 2500000);
    // ۶) بقیهٔ نیروها دست‌نخورده
    expect(after.employeeAccount('e2').accrued, 1200000);

    // ۷) گزارش روزانه: یک ردیف برای هر روز، بدون ادغام
    final rows = after.projectDailyWork('p1');
    expect(rows.length, 5, reason: 'چهار شیفت e1 + یک شیفت e2 در p1');
    final customRow = rows.firstWhere((r) => r['attendance_id'] == 'a3');
    expect(customRow['earning'], 2000000);
    expect(customRow['source'], shiftWageSourceCustom);
    expect(customRow['is_custom'], isTrue);
    expect(customRow['contract_rate'], 1500000);
    final totalProject = rows.fold<int>(0, (s, r) => s + (r['earning'] as int));
    expect(totalProject, 1500000 + 1500000 + 2000000 + 1200000 + 2500000);

    // ۸) جمع گزارش = جمع حساب‌های نیروهای همان پروژه
    final employeesTotal = after.employeeAccount('e1').accrued + after.employeeAccount('e2').accrued;
    final allRows = after.dailyWorkRows();
    expect(allRows.fold<int>(0, (s, r) => s + (r['earning'] as int)), employeesTotal);

    // ۹) سود و زیان پروژه: دستمزد همان ردیف‌های روزانه
    final pnl = after.projectPnlBase(projects[0]);
    expect(pnl.laborCost, totalProject);
    expect(pnl.directCost, 0);
  });

  test('نرخ‌های یک نیرو در دو پروژه با هم قاطی نمی‌شوند', () {
    final engine = AccountingEngine(
      accounts: const [],
      transactions: const [],
      employees: [employee('e1', 900000)],
      rates: const [],
      attendance: [
        shift('x1', 'e1', 'p1', '2026-04-01'),
        shift('x2', 'e1', 'p2', '2026-04-01'),
      ],
      salaryPayments: const [],
      projects: [project('p1', 'الف', 10000000), project('p2', 'ب', 10000000)],
      inventoryItems: const [],
      inventoryMovements: const [],
      tools: const [],
      toolEvents: const [],
      projectContracts: [
        contract('e1', 'p1', 1100000),
        contract('e1', 'p2', 1400000),
      ],
    );
    expect(engine.attendanceEarning({'id': 'x1', 'employee_id': 'e1', 'project_id': 'p1', 'date': '2026-04-01T00:00:00.000', 'work_minutes': 480}),
        1100000);
    expect(engine.attendanceEarning({'id': 'x2', 'employee_id': 'e1', 'project_id': 'p2', 'date': '2026-04-01T00:00:00.000', 'work_minutes': 480}),
        1400000);
  });
}
