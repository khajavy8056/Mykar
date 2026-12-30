import 'package:flutter_test/flutter_test.dart';
import 'package:mykar/core/accounting/accounting_engine.dart';

AccountingEngine engineWith({
  List<Map<String, dynamic>> contracts = const [],
  List<Map<String, dynamic>> rates = const [],
  List<Map<String, dynamic>> attendance = const [],
}) =>
    AccountingEngine(
      accounts: const [],
      transactions: const [],
      employees: [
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

Map<String, dynamic> att(String id, String date, {int work = 480, String project = 'p1', int overtime = 0}) => {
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
    };

void main() {
  group('دستمزد مستقل هر پروژه', () {
    final contracts = [
      {'employee_id': 'e1', 'project_id': 'p1', 'wage_type': 'روزمزد', 'rate': 1000000, 'effective_from': '2026-01-01', 'status': 'فعال'},
      {'employee_id': 'e1', 'project_id': 'p2', 'wage_type': 'روزمزد', 'rate': 1500000, 'effective_from': '2026-01-01', 'status': 'فعال'},
    ];

    test('نرخ هر پروژه جداگانه خوانده می‌شود', () {
      final e = engineWith(contracts: contracts);
      expect(e.rateAt('e1', DateTime(2026, 3, 1), projectId: 'p1'), 1000000);
      expect(e.rateAt('e1', DateTime(2026, 3, 1), projectId: 'p2'), 1500000);
    });

    test('بدون پروژه، نرخ کارمند مبنا است', () {
      final e = engineWith(contracts: contracts);
      expect(e.rateAt('e1', DateTime(2026, 3, 1)), 1000000);
    });

    test('دستمزد کارکرد از قرارداد همان پروژه محاسبه می‌شود', () {
      final e = engineWith(contracts: contracts);
      expect(e.attendanceEarning(att('a1', '2026-03-01', project: 'p1')), 1000000);
      expect(e.attendanceEarning(att('a2', '2026-03-01', project: 'p2')), 1500000);
    });

    test('نوع دستمزد ساعتی از قرارداد همان پروژه', () {
      final e = engineWith(contracts: [
        {'employee_id': 'e1', 'project_id': 'p2', 'wage_type': 'ساعتی', 'rate': 200000, 'effective_from': '2026-01-01', 'status': 'فعال'},
      ]);
      expect(e.wageTypeAt('e1', DateTime(2026, 3, 1), projectId: 'p2'), 'ساعتی');
      // ۸ ساعت × ۲۰۰ هزار = ۱٬۶۰۰٬۰۰۰
      expect(e.attendanceEarning(att('a3', '2026-03-01', project: 'p2')), 1600000);
    });
  });

  group('تغییر دستمزد، گذشته را تغییر نمی‌دهد', () {
    test('رکورد قدیمی با نرخ قدیم و رکورد جدید با نرخ جدید', () {
      final e = engineWith(contracts: [
        {'employee_id': 'e1', 'project_id': 'p1', 'wage_type': 'روزمزد', 'rate': 1000000, 'effective_from': '2026-01-01', 'status': 'فعال'},
        {'employee_id': 'e1', 'project_id': 'p1', 'wage_type': 'روزمزد', 'rate': 2000000, 'effective_from': '2026-04-01', 'status': 'فعال'},
      ]);
      final before = e.attendanceEarning(att('a1', '2026-03-15'));
      final after = e.attendanceEarning(att('a2', '2026-04-02'));
      expect(before, 1000000);
      expect(after, 2000000);
      // محاسبهٔ رکورد قدیمی بعد از ثبت قرارداد جدید هم همان می‌ماند
      expect(e.attendanceEarning(att('a1', '2026-03-15')), 1000000);
    });

    test('قرارداد با تاریخ اعتبار آینده، کارکرد امروز را عوض نمی‌کند', () {
      final e = engineWith(contracts: [
        {'employee_id': 'e1', 'project_id': 'p1', 'wage_type': 'روزمزد', 'rate': 3000000, 'effective_from': '2030-01-01', 'status': 'فعال'},
      ], rates: [
        {'employee_id': 'e1', 'amount': 1000000, 'wage_type': 'روزمزد', 'valid_from': '2025-01-01', 'valid_to': null, 'project_id': null},
      ]);
      expect(e.attendanceEarning(att('a1', '2026-03-01')), 1000000);
    });

    test('اضافه‌کاری با نرخ قرارداد همان پروژه', () {
      final e = engineWith(contracts: [
        {'employee_id': 'e1', 'project_id': 'p1', 'wage_type': 'روزمزد', 'rate': 1200000, 'effective_from': '2026-01-01', 'status': 'فعال', 'overtime_rate': 210000, 'daily_hours': 8},
      ]);
      // ۹ ساعت کار: ۱ روز کامل + ۱ ساعت اضافه‌کاری × ۲۱۰٬۰۰۰ = ۱٬۴۱۰٬۰۰۰
      // مبلغ شیفت به نزدیک‌ترین ۵۰ هزار تومان گرد می‌شود ⇒ ۱٬۴۰۰٬۰۰۰
      expect(e.attendanceEarning(att('a1', '2026-03-01', work: 540)), 1400000);
    });
  });

  test('تاریخچهٔ قراردادها به ترتیب تاریخ برمی‌گردد', () {
    final e = engineWith(contracts: [
      {'employee_id': 'e1', 'project_id': 'p1', 'wage_type': 'روزمزد', 'rate': 2000000, 'effective_from': '2026-04-01', 'status': 'فعال'},
      {'employee_id': 'e1', 'project_id': 'p1', 'wage_type': 'روزمزد', 'rate': 1000000, 'effective_from': '2026-01-01', 'status': 'فعال'},
    ]);
    final list = e.contractsOf('e1', projectId: 'p1');
    expect(list.length, 2);
    expect(list.first['rate'], 1000000);
    expect(list.last['rate'], 2000000);
  });
}
