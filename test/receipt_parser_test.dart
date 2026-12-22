import 'package:flutter_test/flutter_test.dart';
import 'package:mykar/core/utils/receipt_parser.dart';

void main() {
  group('ParsedReceipt - تحلیل رسید بانکی', () {
    test('استخراج مبلغ، پیگیری و تاریخ از رسید فارسی', () {
      const text = '''
        بانک نمونه
        واریز به حساب
        مبلغ: 15,000,000 تومان
        تاریخ: 1405/09/28
        ساعت: 14:32
        شماره پیگیری: 87654321
        کارت مقصد: 6037-9977-1234-5678
      ''';
      final r = ReceiptParser.parse(text);
      expect(r.amount, 15000000);
      expect(r.trackingNumber, '87654321');
      expect(r.date, '1405/09/28');
      expect(r.time, '14:32');
      expect(r.destCard, isNotNull);
      expect(r.destCard!.endsWith('5678'), isTrue);
      expect(r.confidence, greaterThan(0));
    });

    test('تبدیل ارقام فارسی به لاتین در استخراج', () {
      const text = 'مبلغ: ۲,۵۰۰,۰۰۰ تومان\nشماره پیگیری: ۱۲۳۴۵۶۷۸\nتاریخ: ۱۴۰۵/۱۰/۰۵';
      final r = ReceiptParser.parse(text);
      expect(r.amount, 2500000);
      expect(r.trackingNumber, '12345678');
      expect(r.date, '1405/10/05');
    });

    test('تبدیل ریال به تومان', () {
      const text = 'برداشت\nمبلغ: 500000000 ریال\nشناسه تراکنش: 99887766';
      final r = ReceiptParser.parse(text);
      expect(r.amount, 50000000); // ۵۰۰ میلیون ریال = ۵۰ میلیون تومان
      expect(r.transactionType, 'پرداخت');
    });

    test('متن بدون اطلاعات — بدون حدس‌زدن', () {
      const text = 'سلام، این یک متن عادی است.';
      final r = ReceiptParser.parse(text);
      expect(r.amount, isNull);
      expect(r.warnings, isNotEmpty);
    });

    test('متن خالی', () {
      final r = ReceiptParser.parse('   ');
      expect(r.isEmpty, isTrue);
    });

    test('تفکیک کارت مبدأ و مقصد با برچسب', () {
      const text = '''
        انتقال کارت به کارت
        از کارت مبدأ: 6104-3375-1111-2222
        به کارت مقصد: 6037-9977-3333-4444
        مبلغ: 3,000,000 تومان
      ''';
      final r = ReceiptParser.parse(text);
      expect(r.sourceCard, '6104337511112222');
      expect(r.destCard, '6037997733334444');
      expect(r.transactionType, 'انتقال');
    });

    test('تشخیص نوع تراکنش دریافت/انتقال', () {
      expect(ReceiptParser.parse('واریز مبلغ 1,000,000 تومان').transactionType, 'دریافت');
      expect(ReceiptParser.parse('انتقال بین حساب‌ها مبلغ 2,000,000 تومان').transactionType, 'انتقال');
    });
  });

  group('AccountMatcher - تطبیق حساب با ۴ رقم پایانی', () {
    final accounts = [
      {'id': 'a1', 'card_number': '6037997712345678', 'account_number': '1234567890'},
      {'id': 'a2', 'card_number': '6104337512349999', 'account_number': '9876543210'},
    ];

    test('تطبیق بر اساس چهار رقم پایانی کارت', () {
      expect(AccountMatcher.matchByCard('6037997712345678', accounts), 'a1');
      expect(AccountMatcher.matchByCard('1111222233339999', accounts), 'a2');
    });

    test('عدم تطبیق کارت ناشناس', () {
      expect(AccountMatcher.matchByCard('1111222233334444', accounts), isNull);
    });

    test('تطبیق بر اساس شماره حساب', () {
      expect(AccountMatcher.matchByAccount('9876543210', accounts), 'a2');
      expect(AccountMatcher.matchByAccount('0000000000', accounts), isNull);
    });

    test('ورودی خالی', () {
      expect(AccountMatcher.matchByCard(null, accounts), isNull);
      expect(AccountMatcher.matchByAccount('', accounts), isNull);
    });
  });

  group('تنوع عناوین بانکی (رسیدهای مختلف)', () {
    test('شماره مرجع با عنوان «کد رهگیری»', () {
      final r = ReceiptParser.parse('مبلغ 1,500,000 تومان\nکد رهگیری 123456789\nبانک ملت');
      expect(r.referenceNumber, '123456789');
    });

    test('شناسه انتقال با عنوان «شماره تراکنش»', () {
      final r = ReceiptParser.parse('مبلغ 2,000,000 ریال\nشماره تراکنش 9876543210');
      expect(r.transactionId, '9876543210');
    });

    test('نام واریزکننده و دریافت‌کننده هر دو', () {
      final r = ReceiptParser.parse('نام واریزکننده: علی رضایی\nنام گیرنده: شرکت آبان\nمبلغ 500,000 تومان');
      expect(r.sourceName, contains('علی'));
      expect(r.destName, contains('آبان'));
    });

    test('رسید با فقط نام گیرنده', () {
      final r = ReceiptParser.parse('به نام شرکت پارس\nمبلغ 800,000 تومان\nشماره پیگیری 445566778');
      expect(r.destName, contains('پارس'));
      expect(r.sourceName, isNull);
    });

    test('وضعیت فیلدها برای نمایش با علامت تأیید', () {
      final r = ReceiptParser.parse('مبلغ 1,200,000 تومان\nتاریخ 1405/09/28\nشماره پیگیری 99887766');
      final status = r.fieldStatus;
      expect(status['مبلغ'], isTrue);
      expect(status['تاریخ'], isTrue);
      expect(status['شماره پیگیری'], isTrue);
      expect(status['بانک'], isFalse);
      expect(r.matchedFields, greaterThanOrEqualTo(3));
    });

    test('رسید بدون مبلغ نباید مبلغ حدس بزند', () {
      final r = ReceiptParser.parse('رسید ناموفق — شماره پیگیری 123456');
      expect(r.amount, isNull);
    });
  });
}
