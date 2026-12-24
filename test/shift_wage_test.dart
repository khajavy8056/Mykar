import 'package:flutter_test/flutter_test.dart';
import 'package:mykar/core/accounting/accounting_engine.dart';

/// دستمزد اختصاصی «همین شیفت».
///
/// قاعدهٔ محصول: مبلغی که هنگام ثبت خروج برای یک روز تعیین می‌شود فقط روی همان
/// رکورد حضور اثر دارد؛ نه نرخ قرارداد، نه روزهای دیگر و نه پروژه‌های دیگر.
AccountingEngine engineWith({
  List<Map<String, dynamic>> contracts = const [],
  List<Map<String, dynamic>> attendance = const [],
  List<Map<String, dynamic>> employees = const [],
}) =>
    AccountingEngine(
      accounts: const [],
      transactions: const [],
      employees: employees.isEmpty
          ? [
              {'id': 'e1', 'first_name': 'علی', 'last_name': 'محمدی', 'wage_type': 'روزمزد', 'wage_rate': 1000000, 'daily_hours': 8},
            ]
          : employees,
      rates: const [],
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

Map<String, dynamic> contract(String project, int rate, {String from = '2026-01-01', String type = 'روزمزد', int ot = 0}) => {
      'employee_id': 'e1',
      'project_id': project,
      'wage_type': type,
      'rate': rate,
      'daily_hours': 8,
      'overtime_rate': ot,
      'effective_from': from,
      'status': 'فعال',
    };

Map<String, dynamic> shift(
  String id,
  String date, {
  int work = 480,
  int overtime = 0,
  String project = 'p1',
  int? shiftWage,
  String? source,
  int baseRate = 0,
}) =>
    {
      'id': id,
      'employee_id': 'e1',
      'project_id': project,
      'date': date,
      'check_in': '08:00',
      'check_out': '16:00',
      'work_minutes': work,
      'overtime_minutes': overtime,
      'type': 'حضور',
      'status': 'بسته',
      if (shiftWage != null) 'shift_wage': shiftWage,
      if (source != null) 'shift_wage_source': source,
      'shift_base_rate': baseRate,
    };

void main() {
  group('دستمزد پیش‌فرض از قرارداد همان روز', () {
    final e = engineWith(contracts: [contract('p1', 1500000)]);

    test('شیفت کامل روزمزد = نرخ قرارداد', () {
      final d = e.earningDetail(shift('a1', '2026-03-10'));
      expect(d.amount, 1500000);
      expect(d.baseRate, 1500000);
      expect(d.isCustom, isFalse);
      expect(d.source, shiftWageSourceContract);
    });

    test('نیم‌روز = نصف نرخ قرارداد', () {
      final d = e.earningDetail(shift('a2', '2026-03-10', work: 240));
      expect(d.amount, 750000);
    });
  });

  group('دستمزد اختصاصی همان شیفت', () {
    final contracts = [contract('p1', 1500000), contract('p2', 1500000)];
    final attendance = [
      shift('d1', '2026-03-09', shiftWage: 2000000, source: shiftWageSourceCustom, baseRate: 1500000),
      shift('d2', '2026-03-10'),
      shift('d3', '2026-03-11'),
      shift('d4', '2026-03-12', project: 'p2'),
    ];
    final e = engineWith(contracts: contracts, attendance: attendance);

    test('شیفت اختصاصی مبلغ خودش را می‌دهد', () {
      final d = e.earningDetail(attendance[0]);
      expect(d.amount, 2000000);
      expect(d.isCustom, isTrue);
      expect(d.baseRate, 2000000);
      expect(d.contractRate, 1500000, reason: 'نرخ قرارداد باید جداگانه خوانده شود');
    });

    test('روزهای دیگر همان پروژه دست نمی‌خورند', () {
      expect(e.attendanceEarning(attendance[1]), 1500000);
      expect(e.attendanceEarning(attendance[2]), 1500000);
    });

    test('پروژهٔ دیگر همان نیرو دست نمی‌خورد', () {
      expect(e.attendanceEarning(attendance[3]), 1500000);
    });

    test('نرخ قرارداد بعد از تغییر هم روی شیفت اختصاصی اثر ندارد', () {
      final changed = engineWith(
        contracts: [
          contract('p1', 1500000),
          contract('p1', 3000000, from: '2026-03-11'),
        ],
        attendance: attendance,
      );
      expect(changed.attendanceEarning(attendance[0]), 2000000, reason: 'شیفت اختصاصی ثابت است');
      expect(changed.attendanceEarning(attendance[1]), 1500000, reason: 'روز قبل از تغییر، نرخ قبلی');
      expect(changed.attendanceEarning(attendance[2]), 3000000, reason: 'روز بعد از تغییر، نرخ جدید');
    });

    test('کاهش مبلغ هم مجاز است', () {
      final low = shift('d5', '2026-03-13', shiftWage: 500000, source: shiftWageSourceCustom);
      expect(e.attendanceEarning(low), 500000);
    });

    test('مبلغ اختصاصی صفر یا منفی = همان نرخ قرارداد', () {
      expect(e.attendanceEarning(shift('d6', '2026-03-14', shiftWage: 0)), 1500000);
      expect(e.attendanceEarning(shift('d7', '2026-03-14', shiftWage: -5)), 1500000);
    });
  });

  group('اضافه‌کاری با مبلغ اختصاصی', () {
    final e = engineWith(contracts: [contract('p1', 1500000, ot: 300000)]);

    test('اضافه‌کاری روی مبلغ اختصاصی اضافه می‌شود (یک‌بار)', () {
      // ۲ ساعت اضافه‌کاری با نرخ ساعتی ۳۰۰٬۰۰۰
      final d = e.earningDetail(shift('d1', '2026-03-10', overtime: 120, shiftWage: 2000000, source: shiftWageSourceCustom));
      expect(d.overtimeMinutes, 120);
      expect(d.overtimePay, 600000);
      expect(d.amount, 2600000);
      expect(d.baseAmount, 2000000);
    });

    test('جمع دستمزد همهٔ شیفت‌ها = مجموع مقدار هر روز', () {
      final attendance = [
        shift('d1', '2026-03-10', overtime: 120, shiftWage: 2000000, source: shiftWageSourceCustom),
        shift('d2', '2026-03-11'),
      ];
      final e2 = engineWith(contracts: [contract('p1', 1500000, ot: 300000)], attendance: attendance);
      final sum = attendance.fold<int>(0, (s, a) => s + e2.attendanceEarning(a));
      expect(sum, 2600000 + 1500000);
    });
  });

  group('نیروی ساعتی بدون تغییر', () {
    final e = engineWith(
      employees: [
        {'id': 'e1', 'first_name': 'س', 'last_name': 'س', 'wage_type': 'ساعتی', 'wage_rate': 100000, 'daily_hours': 8},
      ],
      contracts: [contract('p1', 100000, type: 'ساعتی')],
    );

    test('دستمزد = نرخ ساعتی × ساعت کارکرد', () {
      final d = e.earningDetail(shift('h1', '2026-03-10', work: 480));
      expect(d.wageType, 'ساعتی');
      expect(d.amount, 800000);
    });

    test('مبلغ اختصاصی برای نیروی ساعتی در فرم پیشنهاد نمی‌شود', () {
      // در UI فقط روزمزد فیلد مبلغ اختصاصی دارد؛ در موتور هم منطق ساعتی ثابت است
      final d = e.earningDetail(shift('h2', '2026-03-10', work: 480, shiftWage: 500000));
      expect(d.wageType, 'ساعتی');
      expect(d.amount, 4000000); // ۵۰۰٬۰۰۰ × ۸ ساعت — نرخ همان شیفت، بدون تغییر منطق
    });
  });

  group('سازگاری با رکوردهای قدیمی (بدون ستون شیفت)', () {
    test('رکورد قدیمی هیچ ستون شیفتی ندارد و مثل قبل محاسبه می‌شود', () {
      final e = engineWith(contracts: [contract('p1', 1200000)]);
      final old = {
        'id': 'old1',
        'employee_id': 'e1',
        'project_id': 'p1',
        'date': '2026-02-01',
        'work_minutes': 480,
        'overtime_minutes': 0,
        'type': 'حضور',
        'status': 'بسته',
      };
      expect(e.attendanceEarning(old), 1200000);
      expect(e.earningDetail(old).isCustom, isFalse);
    });

    test('shift_wage متنی فارسی هم خوانده می‌شود', () {
      final e = engineWith(contracts: [contract('p1', 1500000)]);
      final weird = shift('w1', '2026-03-10')..['shift_wage'] = '۲٬۰۰۰٬۰۰۰';
      expect(e.attendanceEarning(weird), 2000000);
    });
  });

  group('حساب کارمند با شیفت اختصاصی', () {
    test('مبلغ اختصاصی دقیقاً یک‌بار در حساب کارمند می‌آید', () {
      final attendance = [
        shift('s1', '2026-03-10', shiftWage: 2000000, source: shiftWageSourceCustom),
        shift('s2', '2026-03-11'),
      ];
      final e = engineWith(contracts: [contract('p1', 1500000)], attendance: attendance);
      final acc = e.employeeAccount('e1');
      expect(acc.accrued, 3500000);
      expect(acc.balance, 3500000);
    });

    test('گزارش پروژه همان مبلغ روزانه را نشان می‌دهد', () {
      final attendance = [
        shift('s1', '2026-03-10', shiftWage: 2000000, source: shiftWageSourceCustom),
        shift('s2', '2026-03-11'),
      ];
      final e = engineWith(contracts: [contract('p1', 1500000)], attendance: attendance);
      final rows = e.projectDailyWork('p1');
      final total = rows.fold<int>(0, (s, r) => s + ((r['earning'] as int?) ?? 0));
      expect(total, 3500000);
      expect(rows.any((r) => r['source'] == shiftWageSourceCustom), isTrue);
    });
  });
}
