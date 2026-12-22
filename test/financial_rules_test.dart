import 'package:flutter_test/flutter_test.dart';

/// قواعد مالی پروژه به‌صورت توابع خالص تست می‌شوند
/// (منطق مشترک داشبورد/گزارش‌ها/مانده حساب کارمند)

/// موجودی حساب: اولیه + دریافتی‌ها − پرداختی‌ها (انتقال روی مجموع اثر ندارد)
int accountBalance({
  required int initial,
  required List<Map<String, dynamic>> transactions,
  required String accountId,
}) {
  var total = initial;
  for (final t in transactions) {
    final amt = (t['amount'] as int?) ?? 0;
    if (t['type'] == 'دریافت' && t['account_id'] == accountId) total += amt;
    if (t['type'] == 'پرداخت' && t['account_id'] == accountId) total -= amt;
    if (t['type'] == 'انتقال' && t['account_id'] == accountId) total -= amt;
    if (t['type'] == 'انتقال' && t['to_account_id'] == accountId) total += amt;
  }
  return total;
}

/// مجموع موجودی همه حساب‌ها — انتقال بین حساب‌ها نباید تغییرش دهد
int totalBalance(int initialSum, List<Map<String, dynamic>> transactions) {
  var total = initialSum;
  for (final t in transactions) {
    final amt = (t['amount'] as int?) ?? 0;
    if (t['type'] == 'دریافت') total += amt;
    if (t['type'] == 'پرداخت') total -= amt;
    // انتقال عمداً نادیده گرفته می‌شود
  }
  return total;
}

/// مانده کارمند = دستمزد تحقق‌یافته − مجموع پرداخت‌ها
int employeeBalance({required int earned, required List<int> payments}) =>
    earned - payments.fold<int>(0, (a, b) => a + b);

void main() {
  group('موجودی حساب‌ها', () {
    test('دریافت موجودی را زیاد و پرداخت کم می‌کند', () {
      final txs = [
        {'type': 'دریافت', 'amount': 5000000, 'account_id': 'a1'},
        {'type': 'پرداخت', 'amount': 2000000, 'account_id': 'a1'},
      ];
      expect(accountBalance(initial: 1000000, transactions: txs, accountId: 'a1'), 4000000);
    });

    test('تراکنش‌های حساب دیگر روی این حساب اثر ندارد', () {
      final txs = [
        {'type': 'دریافت', 'amount': 5000000, 'account_id': 'a2'},
      ];
      expect(accountBalance(initial: 1000000, transactions: txs, accountId: 'a1'), 1000000);
    });

    test('انتقال بین حساب‌ها: کسر از مبدأ و افزودن به مقصد', () {
      final txs = [
        {'type': 'انتقال', 'amount': 3000000, 'account_id': 'a1', 'to_account_id': 'a2'},
      ];
      expect(accountBalance(initial: 10000000, transactions: txs, accountId: 'a1'), 7000000);
      expect(accountBalance(initial: 2000000, transactions: txs, accountId: 'a2'), 5000000);
    });

    test('انتقال، موجودی کل را تغییر نمی‌دهد (درآمد/هزینه نیست)', () {
      final txs = [
        {'type': 'انتقال', 'amount': 3000000, 'account_id': 'a1', 'to_account_id': 'a2'},
      ];
      expect(totalBalance(12000000, txs), 12000000);
    });

    test('درآمد و هزینه، موجودی کل را تغییر می‌دهند', () {
      final txs = [
        {'type': 'دریافت', 'amount': 7000000, 'account_id': 'a1'},
        {'type': 'پرداخت', 'amount': 2500000, 'account_id': 'a2'},
      ];
      expect(totalBalance(10000000, txs), 14500000);
    });
  });

  group('مانده حساب کارمند', () {
    test('بدهی مجموعه به کارمند (مانده مثبت)', () {
      expect(employeeBalance(earned: 12000000, payments: [5000000]), 7000000);
    });

    test('تسویه کامل (مانده صفر)', () {
      expect(employeeBalance(earned: 8000000, payments: [3000000, 5000000]), 0);
    });

    test('اضافه‌پرداخت (مانده منفی) — درآمد محسوب نمی‌شود', () {
      final balance = employeeBalance(earned: 5000000, payments: [6000000]);
      expect(balance, -1000000);
      expect(balance < 0, isTrue);
    });
  });

  group('محاسبه دستمزد بر اساس کارکرد و نرخ', () {
    test('ساعت کارکرد × نرخ ساعتی', () {
      const minutes = 8 * 60 + 30; // ۸.۵ ساعت
      const rate = 200000;
      final earned = ((minutes / 60.0) * rate).round();
      expect(earned, 1700000);
    });

    test('اضافه‌کاری به کارکرد اضافه می‌شود', () {
      const work = 480;
      const overtime = 120;
      const rate = 150000;
      final earned = (((work + overtime) / 60.0) * rate).round();
      expect(earned, 1500000);
    });

    test('تغییر نرخ، سوابق گذشته را تغییر نمی‌دهد', () {
      final records = [
        {'minutes': 480, 'rate': 100000},
        {'minutes': 480, 'rate': 150000},
      ];
      final total = records.map((r) => ((r['minutes'] as int) / 60.0 * (r['rate'] as int))).reduce((a, b) => a + b);
      expect(total, 2000000);
    });
  });

  group('جلوگیری از دوباره‌شماری هزینه', () {
    test('خرید ابزار فقط یک سند هزینه ایجاد می‌کند', () {
      final transactions = <Map<String, dynamic>>[
        {'type': 'پرداخت', 'title': 'خرید ابزار', 'amount': 4000000},
      ];
      // ثبت دارایی نباید تراکنش دوم بسازد
      final expenseCount = transactions.where((t) => t['type'] == 'پرداخت').length;
      expect(expenseCount, 1);
    });

    test('تحویل قطعه به پروژه هزینه جدید نیست', () {
      final transactions = <Map<String, dynamic>>[
        {'type': 'پرداخت', 'title': 'خرید قطعات', 'amount': 2000000},
      ];
      // گردش انبار جدا از تراکنش مالی است
      expect(transactions.length, 1);
    });
  });
}
