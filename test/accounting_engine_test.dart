import 'package:flutter_test/flutter_test.dart';
import 'package:mykar/core/accounting/accounting_engine.dart';

/// سناریوهای حسابداری: تفکیک پروژه‌ها، مانده کارمند، انتقال، تناقض‌ها

Map<String, dynamic> acc(String id, {int initial = 0, String title = 'حساب'}) => {
      'id': id,
      'bank_name': 'بانک',
      'title': title,
      'initial_balance': initial,
      'created_at': '2026-01-01T00:00:00.000',
    };

Map<String, dynamic> tx(String id, String type, int amount,
        {String account = 'a1', String? to, String? project, String? category, String? employee, String? source, String? tracking, String date = '2026-06-01T10:00:00.000', String title = 'تراکنش'}) =>
    {
      'id': id,
      'type': type,
      'amount': amount,
      'account_id': account,
      'to_account_id': to,
      'project_id': project,
      'category': category,
      'employee_id': employee,
      'source': source,
      'tracking_number': tracking,
      'date': date,
      'title': title,
    };

Map<String, dynamic> emp(String id, String name, int rate) => {
      'id': id,
      'first_name': name,
      'last_name': '',
      'wage_rate': rate,
      'wage_type': 'ساعتی',
      'status': 'فعال',
    };

Map<String, dynamic> rate(String id, String empId, int amount, String from, {String? to}) =>
    {'id': id, 'employee_id': empId, 'amount': amount, 'wage_type': 'ساعتی', 'valid_from': from, 'valid_to': to};

Map<String, dynamic> att(String id, String empId, int minutes,
        {String? project, String date = '2026-06-01T00:00:00.000', String? inTime = '08:00', String? outTime = '16:00', String type = 'حضور'}) =>
    {
      'id': id,
      'employee_id': empId,
      'project_id': project,
      'date': date,
      'check_in': inTime,
      'check_out': outTime,
      'work_minutes': minutes,
      'overtime_minutes': 0,
      'type': type,
    };

Map<String, dynamic> project(String id, String name, int contract, {int progress = 0, String status = 'فعال'}) => {
      'id': id,
      'name': name,
      'contract_amount': contract,
      'progress': progress,
      'status': status,
      'client_name': 'کارفرما',
    };

AccountingEngine engine({
  List<Map<String, dynamic>> accounts = const [],
  List<Map<String, dynamic>> transactions = const [],
  List<Map<String, dynamic>> employees = const [],
  List<Map<String, dynamic>> rates = const [],
  List<Map<String, dynamic>> attendance = const [],
  List<Map<String, dynamic>> salaryPayments = const [],
  List<Map<String, dynamic>> projects = const [],
  List<Map<String, dynamic>> inventoryItems = const [],
  List<Map<String, dynamic>> inventoryMovements = const [],
  List<Map<String, dynamic>> tools = const [],
}) =>
    AccountingEngine(
      accounts: accounts,
      transactions: transactions,
      employees: employees,
      rates: rates,
      attendance: attendance,
      salaryPayments: salaryPayments,
      projects: projects,
      inventoryItems: inventoryItems,
      inventoryMovements: inventoryMovements,
      tools: tools,
      toolEvents: const [],
    );

void main() {
  group('توازن دفتر (Double-Entry)', () {
    test('هر سناریوی ترکیبی باید تراز باشد: بدهکار == بستانکار', () {
      final e = engine(
        accounts: [acc('a1', initial: 10000000), acc('a2', initial: 0)],
        projects: [project('p1', 'پروژه الف', 100000000, progress: 40)],
        employees: [emp('e1', 'علی', 200000)],
        rates: [rate('r1', 'e1', 200000, '2026-01-01T00:00:00.000')],
        attendance: [att('t1', 'e1', 480, project: 'p1')],
        transactions: [
          tx('x1', 'دریافت', 30000000, account: 'a1', project: 'p1', category: 'دریافت مرحله‌ای'),
          tx('x2', 'پرداخت', 5000000, account: 'a1', project: 'p1', category: 'حمل‌ونقل'),
          tx('x3', 'انتقال', 2000000, account: 'a1', to: 'a2'),
          tx('x4', 'پرداخت', 1600000, account: 'a1', employee: 'e1', source: 'salary', category: 'حقوق و دستمزد'),
        ],
        salaryPayments: [
          {'id': 's1', 'employee_id': 'e1', 'amount': 1600000, 'date': '2026-06-01T10:00:00.000', 'account_id': 'a1', 'method': 'واریز'},
        ],
      );
      final tb = e.trialBalance();
      expect(tb.balanced, isTrue, reason: 'تفاوت: ${tb.difference}');
      expect(tb.totalDebit, greaterThan(0));
      final summary = e.summary();
      expect(summary.balanceCheck, 0, reason: 'دارایی‌ها باید برابر بدهی + سرمایه باشد');
    });

    test('سرمایه اولیه حساب‌ها در دفتر ثبت می‌شود', () {
      final e = engine(accounts: [acc('a1', initial: 5000000)]);
      final ledger = e.accountLedger('1001-a1');
      expect(ledger.opening, 5000000);
      expect(ledger.closing, 5000000);
    });
  });

  group('انتقال بین حساب‌ها', () {
    test('انتقال فقط موجودی دو حساب را جابه‌جا می‌کند و درآمد/هزینه نیست', () {
      final e = engine(
        accounts: [acc('a1', initial: 10000000), acc('a2')],
        transactions: [tx('x1', 'انتقال', 3000000, account: 'a1', to: 'a2')],
      );
      final balances = e.accountBalances();
      expect(balances['a1'], 7000000);
      expect(balances['a2'], 3000000);
      final summary = e.summary();
      expect(summary.revenue, 0);
      expect(summary.expenses, 0);
    });

    test('انتقال به همان حساب به‌عنوان خطا گزارش می‌شود', () {
      final e = engine(
        accounts: [acc('a1', initial: 1000000)],
        transactions: [tx('x1', 'انتقال', 500000, account: 'a1', to: 'a1')],
      );
      final findings = e.audit();
      expect(findings.any((f) => f.code == 'TR_SELF'), isTrue);
    });

    test('انتقال بدون مقصد خطا است', () {
      final e = engine(
        accounts: [acc('a1', initial: 1000000)],
        transactions: [tx('x1', 'انتقال', 500000, account: 'a1')],
      );
      expect(e.audit().any((f) => f.code == 'TR_NO_DEST'), isTrue);
    });
  });

  group('تفکیک سود و زیان پروژه‌ها', () {
    test('هر پروژه هزینه و درآمد خودش را دارد و با دیگری مخلوط نمی‌شود', () {
      final e = engine(
        accounts: [acc('a1', initial: 100000000)],
        projects: [
          project('p1', 'پروژه یک', 100000000, progress: 50),
          project('p2', 'پروژه دو', 40000000, progress: 100, status: 'تکمیل‌شده'),
        ],
        transactions: [
          tx('x1', 'دریافت', 30000000, project: 'p1'),
          tx('x2', 'پرداخت', 10000000, project: 'p1', category: 'حمل‌ونقل'),
          tx('x3', 'دریافت', 40000000, project: 'p2'),
          tx('x4', 'پرداخت', 15000000, project: 'p2', category: 'هزینه پروژه'),
        ],
      );
      final list = e.allProjectPnl();
      final p1 = list.firstWhere((p) => p.projectId == 'p1');
      final p2 = list.firstWhere((p) => p.projectId == 'p2');

      expect(p1.recognizedRevenue, 50000000); // ۵۰٪ × ۱۰۰ میلیون
      expect(p1.totalCost, 10000000);
      expect(p1.profit, 40000000);
      expect(p1.cashIn, 30000000);
      expect(p1.receivable, 20000000);

      expect(p2.recognizedRevenue, 40000000); // تکمیل‌شده = کل قرارداد
      expect(p2.totalCost, 15000000);
      expect(p2.profit, 25000000);
      expect(p2.receivable, 0);
    });

    test('پروژه بدون قرارداد با هزینه، هشدار می‌دهد', () {
      final e = engine(
        accounts: [acc('a1', initial: 5000000)],
        projects: [project('p1', 'بدون قرارداد', 0, progress: 10)],
        transactions: [tx('x1', 'پرداخت', 1000000, project: 'p1', category: 'هزینه پروژه')],
      );
      expect(e.audit().any((f) => f.code == 'NO_CONTRACT'), isTrue);
    });

    test('دریافت بیش از قرارداد هشدار می‌دهد', () {
      final e = engine(
        accounts: [acc('a1')],
        projects: [project('p1', 'پروژه', 10000000, progress: 100, status: 'تکمیل‌شده')],
        transactions: [
          tx('x1', 'دریافت', 12000000, project: 'p1'),
        ],
      );
      expect(e.audit().any((f) => f.code == 'OVER_RECEIPT'), isTrue);
      final p = e.allProjectPnl().first;
      expect(p.receivable, -2000000); // پیش‌دریافت
    });

    test('پروژه تکمیل‌شده با مانده مالی، اطلاع‌رسانی می‌شود', () {
      final e = engine(
        accounts: [acc('a1')],
        projects: [project('p1', 'پروژه', 10000000, progress: 100, status: 'تکمیل‌شده')],
        transactions: [tx('x1', 'دریافت', 6000000, project: 'p1')],
      );
      expect(e.audit().any((f) => f.code == 'DONE_NOT_SETTLED'), isTrue);
    });
  });

  group('کارت حساب کارمند', () {
    test('دستمزد تحقق‌یافته = ساعت × نرخ، مانده = تحقق − پرداخت', () {
      final e = engine(
        accounts: [acc('a1', initial: 10000000)],
        employees: [emp('e1', 'رضا', 200000)],
        rates: [rate('r1', 'e1', 200000, '2026-01-01T00:00:00.000')],
        attendance: [att('t1', 'e1', 480)],
        salaryPayments: [
          {'id': 's1', 'employee_id': 'e1', 'amount': 500000, 'date': '2026-06-02T10:00:00.000', 'account_id': 'a1', 'method': 'واریز'},
        ],
      );
      final acc1 = e.employeeAccount('e1');
      expect(acc1.accrued, 1600000); // ۸ ساعت × ۲۰۰٬۰۰۰
      expect(acc1.paid, 500000);
      expect(acc1.balance, 1100000);
      expect(acc1.hasAdvance, isFalse);
    });

    test('تغییر نرخ، سوابق گذشته را تغییر نمی‌دهد', () {
      final e = engine(
        employees: [emp('e1', 'رضا', 150000)],
        rates: [
          rate('r1', 'e1', 100000, '2026-01-01T00:00:00.000', to: '2026-06-01T00:00:00.000'),
          rate('r2', 'e1', 200000, '2026-06-01T00:00:00.000'),
        ],
        attendance: [
          att('t1', 'e1', 480, date: '2026-05-01T00:00:00.000'), // نرخ قدیمی
          att('t2', 'e1', 480, date: '2026-07-01T00:00:00.000'), // نرخ جدید
        ],
      );
      final acc1 = e.employeeAccount('e1');
      expect(acc1.accrued, 800000 + 1600000);
    });

    test('اضافه‌پرداخت، طلب مجموعه است و درآمد نیست', () {
      final e = engine(
        accounts: [acc('a1', initial: 5000000)],
        employees: [emp('e1', 'رضا', 200000)],
        rates: [rate('r1', 'e1', 200000, '2026-01-01T00:00:00.000')],
        attendance: [att('t1', 'e1', 120)], // ۲ ساعت → ۴۰۰٬۰۰۰
        salaryPayments: [
          {'id': 's1', 'employee_id': 'e1', 'amount': 700000, 'date': '2026-06-02T10:00:00.000', 'account_id': 'a1', 'method': 'واریز'},
        ],
      );
      final acc1 = e.employeeAccount('e1');
      expect(acc1.balance, -300000);
      expect(acc1.hasAdvance, isTrue);
      final summary = e.summary();
      expect(summary.revenue, 0); // اضافه‌پرداخت درآمد نیست
      expect(e.audit().any((f) => f.code == 'ADVANCE'), isTrue);
    });

    test('پرداخت حقوق بدون کارکرد هشدار می‌دهد', () {
      final e = engine(
        accounts: [acc('a1', initial: 1000000)],
        employees: [emp('e1', 'رضا', 200000)],
        salaryPayments: [
          {'id': 's1', 'employee_id': 'e1', 'amount': 500000, 'date': '2026-06-02T10:00:00.000', 'account_id': 'a1', 'method': 'واریز'},
        ],
      );
      expect(e.audit().any((f) => f.code == 'PAY_NO_WORK'), isTrue);
    });

    test('پرداخت حقوق هزینه جدید نمی‌سازد (تسویه بدهی است)', () {
      final e = engine(
        accounts: [acc('a1', initial: 10000000)],
        employees: [emp('e1', 'رضا', 200000)],
        rates: [rate('r1', 'e1', 200000, '2026-01-01T00:00:00.000')],
        attendance: [att('t1', 'e1', 480)],
        transactions: [
          tx('x1', 'پرداخت', 1600000, employee: 'e1', source: 'salary', category: 'حقوق و دستمزد'),
        ],
        salaryPayments: [
          {'id': 's1', 'employee_id': 'e1', 'amount': 1600000, 'date': '2026-06-01T10:00:00.000', 'account_id': 'a1', 'method': 'واریز'},
        ],
      );
      final s = e.summary();
      // فقط دستمزد تعهدی ۱٬۶۰۰٬۰۰۰ هزینه است، نه پرداخت نقدی
      expect(s.expenses, 1600000);
      expect(e.employeeAccount('e1').balance, 0);
      expect(e.accountBalances()['a1'], 10000000 - 1600000);
    });
  });

  group('دارایی‌ها: خرید ابزار و انبار', () {
    test('خرید ابزار دارایی است نه هزینه', () {
      final e = engine(
        accounts: [acc('a1', initial: 10000000)],
        transactions: [
          tx('x1', 'پرداخت', 3000000, category: 'خرید ابزار', source: 'tool_purchase'),
        ],
      );
      final s = e.summary();
      expect(s.expenses, 0);
      expect(s.toolsValue, 3000000);
      expect(s.cashAndBank, 7000000);
    });

    test('خرید قطعه دارایی است و مصرف آن هزینه می‌شود', () {
      final e = engine(
        accounts: [acc('a1', initial: 10000000)],
        projects: [project('p1', 'پروژه', 50000000, progress: 20)],
        transactions: [
          tx('x1', 'پرداخت', 2000000, category: 'خرید قطعات', source: 'inventory_purchase'),
        ],
        inventoryItems: [
          {'id': 'i1', 'name': 'لوله', 'purchase_price': 100000, 'stock': 20, 'project_stock': 0, 'unit': 'متر'},
        ],
        inventoryMovements: [
          {'id': 'm1', 'item_id': 'i1', 'movement_type': 'تحویل به پروژه', 'quantity': 5, 'project_id': 'p1', 'date': '2026-06-05T00:00:00.000'},
        ],
      );
      final s = e.summary();
      expect(s.inventoryValue, 2000000 - 500000);
      final p = e.allProjectPnl().first;
      expect(p.materialCost, 500000);
    });

    test('مصرف بیش از خرید، اختلاف انبار را گزارش می‌کند', () {
      final e = engine(
        accounts: [acc('a1', initial: 1000000)],
        inventoryItems: [
          {'id': 'i1', 'name': 'شیر', 'purchase_price': 50000, 'stock': 2, 'project_stock': 0, 'unit': 'عدد'},
        ],
        inventoryMovements: [
          {'id': 'm1', 'item_id': 'i1', 'movement_type': 'مصرف', 'quantity': 4, 'project_id': null, 'date': '2026-06-05T00:00:00.000'},
        ],
      );
      expect(e.audit().any((f) => f.code == 'INV_DIFF'), isTrue);
    });
  });

  group('تشخیص تناقض‌ها', () {
    test('تراکنش بدون حساب خطا است', () {
      final e = engine(transactions: [tx('x1', 'دریافت', 1000000, account: '')]);
      expect(e.audit().any((f) => f.code == 'NO_ACCOUNT'), isTrue);
    });

    test('تراکنش تکراری با شماره پیگیری یکسان تشخیص داده می‌شود', () {
      final e = engine(
        accounts: [acc('a1', initial: 10000000)],
        transactions: [
          tx('x1', 'دریافت', 5000000, tracking: '12345'),
          tx('x2', 'دریافت', 5000000, tracking: '12345'),
        ],
      );
      expect(e.audit().any((f) => f.code == 'DUP'), isTrue);
    });

    test('هم‌پوشانی بازه کارکرد در یک روز', () {
      final e = engine(
        employees: [emp('e1', 'علی', 100000)],
        rates: [rate('r1', 'e1', 100000, '2026-01-01T00:00:00.000')],
        attendance: [
          att('t1', 'e1', 480, inTime: '08:00', outTime: '16:00'),
          att('t2', 'e1', 240, inTime: '15:00', outTime: '19:00'),
        ],
      );
      expect(e.audit().any((f) => f.code == 'OVERLAP'), isTrue);
    });

    test('کارکرد بیش از ۱۶ ساعت در روز هشدار می‌دهد', () {
      final e = engine(
        employees: [emp('e1', 'علی', 100000)],
        rates: [rate('r1', 'e1', 100000, '2026-01-01T00:00:00.000')],
        attendance: [att('t1', 'e1', 1020)], // ۱۷ ساعت
      );
      expect(e.audit().any((f) => f.code == 'LONG_DAY'), isTrue);
    });

    test('هم‌پوشانی نرخ‌ها تشخیص داده می‌شود', () {
      final e = engine(
        employees: [emp('e1', 'علی', 100000)],
        rates: [
          rate('r1', 'e1', 100000, '2026-01-01T00:00:00.000'),
          rate('r2', 'e1', 150000, '2026-05-01T00:00:00.000'),
        ],
      );
      expect(e.audit().any((f) => f.code == 'RATE_OVERLAP'), isTrue);
    });

    test('کارکرد بدون نرخ هشدار می‌دهد', () {
      final e = engine(
        employees: [emp('e1', 'علی', 0)],
        attendance: [att('t1', 'e1', 480)],
      );
      expect(e.audit().any((f) => f.code == 'ZERO_RATE'), isTrue);
    });

    test('موجودی منفی حساب هشدار می‌دهد', () {
      final e = engine(
        accounts: [acc('a1', initial: 1000000)],
        transactions: [tx('x1', 'پرداخت', 3000000)],
      );
      expect(e.audit().any((f) => f.code == 'CASH_NEG'), isTrue);
    });

    test('تراکنش بدون دسته‌بندی اطلاع‌رسانی می‌شود', () {
      final e = engine(
        accounts: [acc('a1', initial: 1000000)],
        transactions: [tx('x1', 'پرداخت', 100000)],
      );
      expect(e.audit().any((f) => f.code == 'NO_CAT'), isTrue);
    });

    test('ابزار بدون سند خرید اطلاع‌رسانی می‌شود', () {
      final e = engine(
        tools: [
          {'id': 't1', 'name': 'دریل', 'purchase_price': 2000000, 'health_status': 'سالم', 'location_type': 'انبار'},
        ],
      );
      expect(e.audit().any((f) => f.code == 'TOOL_NO_DOC'), isTrue);
    });

    test('داده سالم، هیچ خطایی تولید نمی‌کند', () {
      final e = engine(
        accounts: [acc('a1', initial: 5000000)],
        projects: [project('p1', 'پروژه', 10000000, progress: 30)],
        employees: [emp('e1', 'علی', 100000)],
        rates: [rate('r1', 'e1', 100000, '2026-01-01T00:00:00.000')],
        attendance: [att('t1', 'e1', 480, project: 'p1')],
        transactions: [
          tx('x1', 'دریافت', 3000000, project: 'p1', category: 'دریافت مرحله‌ای'),
        ],
      );
      final errors = e.audit().where((f) => f.severity == 'error').toList();
      expect(errors, isEmpty, reason: errors.map((e) => e.title).join(', '));
    });
  });
}
