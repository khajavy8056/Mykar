import 'package:flutter_test/flutter_test.dart';
import 'package:mykar/core/sms/bank_sms_parser.dart';

void main() {
  group('تبدیل و پاک‌سازی', () {
    test('ارقام فارسی و عربی به لاتین', () {
      expect(BankSmsParser.normalizeDigits('۱۲۳۴۵۶۷۸۹۰'), '1234567890');
      expect(BankSmsParser.normalizeDigits('٤٥٦'), '456');
    });

    test('مبلغ با جداکننده‌های مختلف', () {
      expect(BankSmsParser.parseAmount('1,250,000'), 1250000);
      expect(BankSmsParser.parseAmount('۱٬۲۵۰٬۰۰۰'), 1250000);
      expect(BankSmsParser.parseAmount('250000'), 250000);
      expect(BankSmsParser.parseAmount(''), isNull);
      expect(BankSmsParser.parseAmount('0'), isNull);
    });
  });

  group('پیامک واریز', () {
    test('واریز با مبلغ و مانده', () {
      final p = BankSmsParser.parse(
        'مبلغ 25,000,000 ریال به حساب شما واریز شد. مانده: 143,500,000 ریال. کارت 6104******1234',
        sender: '+9821',
      );
      expect(p, isNotNull);
      expect(p!.direction, 'دریافت');
      expect(p.amount, 25000000);
      expect(p.balanceAfter, 143500000);
      expect(p.cardTail, '1234');
    });

    test('واریز با ارقام فارسی', () {
      final p = BankSmsParser.parse('واریز ۲٬۵۰۰٬۰۰۰ تومان به حساب ۱۲۳۴۵۶۷۸۹۰');
      expect(p, isNotNull);
      expect(p!.direction, 'دریافت');
      expect(p.amount, 2500000);
      expect(p.cardTail, '7890');
    });

    test('واریز ساتنا با عبارت «به حساب شما»', () {
      final p = BankSmsParser.parse('انتقال ساتنا: مبلغ 90,000,000 ریال به حساب شما واریز شد. موجودی: 210,000,000');
      expect(p!.direction, 'دریافت');
      expect(p.amount, 90000000);
      expect(p.balanceAfter, 210000000);
    });
  });

  group('پیامک برداشت', () {
    test('برداشت از خودپرداز', () {
      final p = BankSmsParser.parse('برداشت 2,000,000 ریال از حساب 1234. مانده 8,400,000 ریال');
      expect(p!.direction, 'پرداخت');
      expect(p.amount, 2000000);
      expect(p.balanceAfter, 8400000);
      expect(p.cardTail, '1234');
    });

    test('خرید با کارت', () {
      final p = BankSmsParser.parse('خرید مبلغ 1,850,000 ریال کارت 6104******5678 پذیرنده فروشگاه ابزار');
      expect(p!.direction, 'پرداخت');
      expect(p.amount, 1850000);
      expect(p.cardTail, '5678');
      expect(p.category, 'خرید');
    });

    test('پرداخت قسط', () {
      final p = BankSmsParser.parse('پرداخت قسط وام به مبلغ 12,300,000 ریال انجام شد. مانده: 55,000,000 ریال');
      expect(p!.direction, 'پرداخت');
      expect(p.amount, 12300000);
      expect(p.category, 'اقساط و وام');
    });

    test('کارت به کارت انجام‌شده = برداشت', () {
      final p = BankSmsParser.parse('انتقال کارت به کارت مبلغ 5,000,000 ریال از حساب شما انجام شد');
      expect(p!.direction, 'پرداخت');
      expect(p.amount, 5000000);
    });
  });

  group('پیامک‌هایی که نباید تراکنش حساب شوند', () {
    test('رمز پویا', () {
      expect(BankSmsParser.parse('رمز پویا: 583921 مبلغ 1,000,000 ریال'), isNull);
    });

    test('کد تأیید خرید اینترنتی', () {
      expect(BankSmsParser.parse('کد تأیید شما برای خرید 250,000 ریال: 123456'), isNull);
    });

    test('تبلیغات بانک', () {
      expect(BankSmsParser.parse('تخفیف ویژه وام با مبلغ 50,000,000 ریال؛ همین حالا واریز کنید'), isNull);
    });

    test('پیامک بدون مبلغ', () {
      expect(BankSmsParser.parse('موجودی حساب شما به‌روز شد'), isNull);
    });

    test('پیامک بدون ارقام', () {
      expect(BankSmsParser.parse('برداشت وجه از حساب انجام شد'), isNull);
    });

    test('متن خالی', () {
      expect(BankSmsParser.parse(''), isNull);
    });
  });

  group('تطبیق چهار رقم کارت', () {
    test('الگوی ستاره‌دار', () {
      final p = BankSmsParser.parse('واریز 100,000 تومان به کارت ****4321');
      expect(p!.cardTail, '4321');
    });

    test('حساب با شماره بلند', () {
      final p = BankSmsParser.parse('برداشت 300,000 ریال از حساب 0102030405');
      expect(p!.cardTail, '0405');
    });

    test('بدون شماره کارت', () {
      final p = BankSmsParser.parse('مبلغ 700,000 ریال واریز شد');
      expect(p!.cardTail, isNull);
    });
  });

  group('دسته‌بندی خودکار', () {
    test('قبض برق', () {
      final p = BankSmsParser.parse('پرداخت قبض برق به مبلغ 480,000 ریال انجام شد');
      expect(p!.category, 'قبوض');
    });

    test('شارژ اعتبار', () {
      final p = BankSmsParser.parse('خرید شارژ اعتبار به مبلغ 200,000 ریال');
      expect(p!.category, 'شارژ و اعتبار');
    });

    test('واریز بدون دسته مشخص', () {
      final p = BankSmsParser.parse('مبلغ 3,000,000 ریال واریز شد به حساب شما');
      expect(p!.category, 'دریافت وجه');
    });
  });

  group('نرمال‌سازی نوشتار', () {
    test('ی/ک عربی و نیم‌فاصله', () {
      final p = BankSmsParser.parse('مبلغ ۲٬۰۰۰٬۰۰۰ ريال به حساب شما واريز شد');
      expect(p, isNotNull);
      expect(p!.direction, 'دریافت');
    });
  });
}
