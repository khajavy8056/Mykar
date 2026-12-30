import 'package:flutter_test/flutter_test.dart';
import 'package:mykar/core/accounting/accounting_engine.dart';
import 'package:mykar/core/notifications/notification_engine.dart';

/// تست قواعد دستمزد (ساعتی/روزمزد) و موتور اعلان‌ها

Map<String, dynamic> emp(String id, {String type = 'روزمزد', int rate = 1000000, int overtime = 0, int dailyHours = 8}) => {
      'id': id,
      'first_name': 'کارمند',
      'last_name': id,
      'wage_type': type,
      'wage_rate': rate,
      'overtime_rate': overtime,
      'daily_hours': dailyHours,
      'status': 'فعال',
    };

Map<String, dynamic> att(String id, String empId, {int work = 0, int overtime = 0, String? project, String status = 'بسته', String inTime = '08:00', String outTime = '16:00', String date = '2026-06-01T00:00:00.000'}) => {
      'id': id,
      'employee_id': empId,
      'project_id': project ?? 'p1',
      'date': date,
      'check_in': inTime,
      'check_out': outTime,
      'work_minutes': work,
      'overtime_minutes': overtime,
      'status': status,
      'type': 'حضور',
    };

AccountingEngine engine({
  List<Map<String, dynamic>> employees = const [],
  List<Map<String, dynamic>> attendance = const [],
  List<Map<String, dynamic>> projects = const [],
  List<Map<String, dynamic>> accounts = const [],
  List<Map<String, dynamic>> inventory = const [],
  List<Map<String, dynamic>> tools = const [],
  List<Map<String, dynamic>> transactions = const [],
}) =>
    AccountingEngine(
      accounts: accounts,
      transactions: transactions,
      employees: employees,
      rates: const [],
      attendance: attendance,
      salaryPayments: const [],
      projects: projects,
      inventoryItems: inventory,
      inventoryMovements: const [],
      tools: tools,
      toolEvents: const [],
    );

Map<String, dynamic> project(String id, {String status = 'فعال', String? end, int budget = 0}) => {
      'id': id,
      'name': 'پروژه $id',
      'contract_amount': 100000000,
      'progress': 10,
      'status': status,
      'budget_amount': budget,
      'expected_end_date': end,
    };

void main() {
  group('دستمزد روزمزد', () {
    test('۸ ساعت = یک روز کامل', () {
      final e = engine(employees: [emp('e1', rate: 1000000)], attendance: [att('a1', 'e1', work: 480)]);
      expect(e.attendanceEarning(e.attendance.first), 1000000);
    });

    test('۲ ساعت = یک‌چهارم دستمزد روزانه', () {
      final e = engine(employees: [emp('e1', rate: 1000000)], attendance: [att('a1', 'e1', work: 120)]);
      expect(e.attendanceEarning(e.attendance.first), 250000);
    });

    test('بیش از ۸ ساعت: یک روز + نرخ اضافه‌کاری ساعات مازاد', () {
      final e = engine(
        employees: [emp('e1', rate: 1000000, overtime: 150000)],
        attendance: [att('a1', 'e1', work: 600)], // ۱۰ ساعت
      );
      expect(e.attendanceEarning(e.attendance.first), 1000000 + 2 * 150000);
    });

    test('نرخ اضافه‌کاری تعیین نشده = ۱.۴ برابر نرخ ساعتی عادی', () {
      final e = engine(employees: [emp('e1', rate: 800000)], attendance: [att('a1', 'e1', work: 540)]);
      final breakdown = e.earningBreakdown(e.attendance.first);
      expect(breakdown['overtime_minutes'], 60);
      expect(breakdown['overtime_pay'], 140000); // 800000/8*1.4
      expect(breakdown['exact_amount'], 940000);
      // ۹۴۰٬۰۰۰ به نزدیک‌ترین ۵۰ هزار تومان گرد می‌شود
      expect(breakdown['amount'], 950000);
      expect(breakdown['rounding_adjustment'], 10000);
    });

    test('کارکرد کمتر از ۸ ساعت با نرخ اضافه‌کاری، اضافه‌کاری نمی‌سازد', () {
      final e = engine(employees: [emp('e1', rate: 1000000, overtime: 200000)], attendance: [att('a1', 'e1', work: 300)]);
      final b = e.earningBreakdown(e.attendance.first);
      expect(b['overtime_minutes'], 0);
      // ۶۲۵٬۰۰۰ (نیمهٔ دقیق) به سمت بالا گرد می‌شود
      expect(b['amount'], 650000);
      expect(b['exact_amount'], 625000);
    });
  });

  group('دستمزد ساعتی', () {
    test('نرخ ساعتی × ساعات واقعی', () {
      final e = engine(employees: [emp('e1', type: 'ساعتی', rate: 125000)], attendance: [att('a1', 'e1', work: 360)]);
      expect(e.attendanceEarning(e.attendance.first), 6 * 125000);
    });

    test('کارکرد در دو پروژه، هزینه هر پروژه جدا محاسبه می‌شود', () {
      final e = engine(
        employees: [emp('e1', type: 'ساعتی', rate: 100000)],
        projects: [project('p1'), project('p2')],
        attendance: [att('a1', 'e1', work: 240, project: 'p1'), att('a2', 'e1', work: 480, project: 'p2')],
      );
      final pnl1 = e.projectPnlBase(e.projects.firstWhere((p) => p['id'] == 'p1'));
      final pnl2 = e.projectPnlBase(e.projects.firstWhere((p) => p['id'] == 'p2'));
      expect(pnl1.laborCost, 4 * 100000);
      expect(pnl2.laborCost, 8 * 100000);
    });
  });

  group('موتور اعلان — حضور و غیاب', () {
    test('رکورد باز امروز، اعلان «ثبت خروج» می‌سازد', () {
      final now = DateTime.now();
      final e = engine(
        employees: [emp('e1', type: 'ساعتی', rate: 100000)],
        attendance: [att('a1', 'e1', work: 0, status: 'باز', inTime: '08:00', date: '${now.toIso8601String().substring(0, 10)}T00:00:00.000')],
      );
      final list = NotificationEngine.compute(
        accounting: e,
        cheques: const [],
        notificationsHistory: const [],
        settings: const {},
        nowInput: now,
      );
      expect(list.any((n) => n.ruleKey == 'ATT_OPEN'), isTrue);
    });

    test('کارکرد بیش از ۱۶ ساعت، هشدار می‌دهد', () {
      final e = engine(employees: [emp('e1')], attendance: [att('a1', 'e1', work: 1000)]);
      final list = NotificationEngine.compute(accounting: e, cheques: const [], notificationsHistory: const [], settings: const {});
      expect(list.any((n) => n.ruleKey == 'ATT_LONG'), isTrue);
    });

    test('رکورد بسته و سالم اعلان حضور نمی‌سازد', () {
      final e = engine(employees: [emp('e1')], attendance: [att('a1', 'e1', work: 480)]);
      final list = NotificationEngine.compute(accounting: e, cheques: const [], notificationsHistory: const [], settings: const {});
      expect(list.any((n) => n.ruleKey == 'ATT_OPEN'), isFalse);
    });
  });

  group('موتور اعلان — چک', () {
    Map<String, dynamic> cheque(String id, {String direction = 'صادره', int amount = 1000000, required String due, String status = 'در جریان'}) => {
          'id': id,
          'direction': direction,
          'cheque_number': id,
          'amount': amount,
          'due_date': due,
          'status': status,
        };

    test('چک با سررسید سه روز آینده هشدار می‌دهد', () {
      final now = DateTime(2026, 6, 1);
      final due = DateTime(2026, 6, 4).toIso8601String();
      final list = NotificationEngine.compute(
        accounting: engine(),
        cheques: [cheque('c1', due: due)],
        notificationsHistory: const [],
        settings: const {},
        nowInput: now,
      );
      final n = list.firstWhere((x) => x.ruleKey == 'CHEQUE_DUE');
      expect(n.severity, NotificationSeverity.warning);
    });

    test('چک سررسید گذشته، فوری است', () {
      final now = DateTime(2026, 6, 10);
      final due = DateTime(2026, 6, 1).toIso8601String();
      final list = NotificationEngine.compute(
        accounting: engine(),
        cheques: [cheque('c2', due: due)],
        notificationsHistory: const [],
        settings: const {},
        nowInput: now,
      );
      final n = list.firstWhere((x) => x.ruleKey == 'CHEQUE_OVERDUE');
      expect(n.severity, NotificationSeverity.critical);
    });

    test('چک وصول‌شده اعلان نمی‌سازد', () {
      final now = DateTime(2026, 6, 1);
      final list = NotificationEngine.compute(
        accounting: engine(),
        cheques: [cheque('c3', due: DateTime(2026, 6, 2).toIso8601String(), status: 'وصول‌شده')],
        notificationsHistory: const [],
        settings: const {},
        nowInput: now,
      );
      expect(list.any((x) => x.ruleKey.contains('CHEQUE')), isFalse);
    });

    test('کمبود موجودی برای چک صادره، هشدار فوری می‌دهد', () {
      final now = DateTime(2026, 6, 1);
      final e = engine(accounts: [
        {'id': 'a1', 'bank_name': 'بانک', 'title': 'جاری', 'initial_balance': 500000, 'created_at': '2026-01-01T00:00:00.000'}
      ]);
      final list = NotificationEngine.compute(
        accounting: e,
        cheques: [cheque('c4', amount: 2000000, due: DateTime(2026, 6, 3).toIso8601String())],
        notificationsHistory: const [],
        settings: const {},
        nowInput: now,
      );
      expect(list.any((x) => x.ruleKey == 'CHEQUE_NO_FUNDS'), isTrue);
    });

    test('تکرار اعلان با snooze سرکوب می‌شود', () {
      final now = DateTime(2026, 6, 1);
      final list = NotificationEngine.compute(
        accounting: engine(),
        cheques: [cheque('c5', due: DateTime(2026, 6, 3).toIso8601String())],
        notificationsHistory: [
          {
            'dedupe_key': 'CHEQUE_DUE:c5',
            'resolved_at': null,
            'snoozed_until': DateTime(2026, 6, 2).toIso8601String(),
          }
        ],
        settings: const {},
        nowInput: now,
      );
      expect(list.any((x) => x.dedupeKey == 'CHEQUE_DUE:c5'), isFalse);
    });

    test('دسته غیرفعال در تنظیمات نادیده گرفته می‌شود', () {
      final now = DateTime(2026, 6, 1);
      final list = NotificationEngine.compute(
        accounting: engine(),
        cheques: [cheque('c6', due: DateTime(2026, 6, 3).toIso8601String())],
        notificationsHistory: const [],
        settings: const {'notif_cat_finance': '0'},
        nowInput: now,
      );
      expect(list.any((x) => x.category == NotificationCategory.finance), isFalse);
    });
  });

  group('موتور اعلان — پروژه، انبار و ابزار', () {
    test('تأخیر پروژه شناسایی می‌شود', () {
      final now = DateTime(2026, 6, 10);
      final e = engine(projects: [project('p1', end: DateTime(2026, 6, 1).toIso8601String())]);
      final list = NotificationEngine.compute(accounting: e, cheques: const [], notificationsHistory: const [], settings: const {}, nowInput: now);
      expect(list.any((n) => n.ruleKey == 'PROJ_OVERDUE'), isTrue);
    });

    test('کمبود موجودی انبار شناسایی می‌شود', () {
      final e = engine(inventory: [
        {'id': 'i1', 'name': 'لوله', 'stock': 1, 'min_stock': 5, 'unit': 'متر', 'purchase_price': 1000}
      ]);
      final list = NotificationEngine.compute(accounting: e, cheques: const [], notificationsHistory: const [], settings: const {});
      expect(list.any((n) => n.ruleKey == 'INV_LOW'), isTrue);
    });

    test('ابزار باقی‌مانده در پروژه تکمیل‌شده هشدار می‌دهد', () {
      final e = engine(
        projects: [project('p1', status: 'تکمیل‌شده')],
        tools: [
          {'id': 't1', 'name': 'دریل', 'current_project_id': 'p1', 'health_status': 'سالم', 'location_type': 'پروژه'}
        ],
      );
      final list = NotificationEngine.compute(accounting: e, cheques: const [], notificationsHistory: const [], settings: const {});
      expect(list.any((n) => n.ruleKey == 'TOOL_IN_DONE'), isTrue);
    });
  });
}
