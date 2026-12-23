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

  group('رسید واقعی (مطابق اسکرین‌شات‌های کاربر)', () {
    test('شماره کارت هرگز مبلغ نمی‌شود؛ ریال به تومان تبدیل می‌شود', () {
      const text = """
امید کاری
مبلغ: 100,000,000 ریال
زمان : سه‌شنبه، 1 دی 1405 22:58
واریز به کارت : 6219 8619 1987 6543
شماره پیگیری : 949076
شماره مرجع : 635622949076
""";
      final r = ReceiptParser.parse(text);
      expect(r.amount, 10000000, reason: '۱۰۰ میلیون ریال = ۱۰ میلیون تومان');
      expect(r.amountUnit, 'ریال');
      expect(r.destCard, '6219861919876543');
      expect(r.trackingNumber, '949076');
      expect(r.referenceNumber, '635622949076');
      expect(r.date, '1405/10/01');
      expect(r.time, '22:58');
    });

    test('تاریخ با نام ماه فارسی و ارقام فارسی', () {
      final r = ReceiptParser.parse("زمان : یکشنبه، ۱۵ آذر ۱۴۰۵ ۱۵:۲۷\nانتقال دهنده : محمدصدیق خواجوی");
      expect(r.date, '1405/09/15');
      expect(r.time, '15:27');
      expect(r.sourceName, contains('محمدصدیق'));
    });

    test('مبلغ در خط «مبلغ» با دونقطه و واحد تومان', () {
      final r = ReceiptParser.parse("مبلغ : ۴۵۰,۰۰۰ تومان\nبه کارت : 6037 9977 1234 5678");
      expect(r.amount, 450000);
      expect(r.destCard, '6037997712345678');
    });

    test('رسید بدون شماره کارت هم تحلیل می‌شود', () {
      final r = ReceiptParser.parse("مبلغ: 2,500,000 تومان\nتاریخ: 1405/09/01\nشماره پیگیری: 12345678");
      expect(r.amount, 2500000);
      expect(r.destCard, isNull);
      expect(r.sourceCard, isNull);
    });

    test('شماره کارت ۱۶ رقمی پیوسته در متن مبلغ نمی‌شود', () {
      final r = ReceiptParser.parse("واریز به کارت 6219861919876543\nمبلغ 1,000,000 تومان");
      expect(r.amount, 1000000);
      expect(r.destCard, '6219861919876543');
    });

    test('مقدار شبیه شماره کارت هرگز مبلغ نمی‌شود', () {
      final r = ReceiptParser.parse("مبلغ: 6219861919876543\nحساب: 1234567890");
      expect(r.amount, isNull);
      expect(r.warnings, isNotEmpty);
    });

    test('برچسب‌های انگلیسی هم پشتیبانی می‌شوند', () {
      final r = ReceiptParser.parse("Amount: 1,200,000\nTracking Number: 445566778\nReference: 11223344");
      expect(r.amount, 1200000);
      expect(r.trackingNumber, '445566778');
      expect(r.referenceNumber, '11223344');
    });
  });

  group('رسید واقعی کاربر — ارقام فارسی با جداکننده «٬»', () {
    const sample1 = '''
‏امید کاری
مبلغ :۱۰۰٬۰۰۰٬۰۰۰ ریال
زمان : سه‌شنبه، ۱ دی ۱۴۰۵ ۲۲:۵۸
واریز به کارت : ‎۶۲۱۹  ۸۶۱۹  ۱۹۸۷  ۹۵۴۳
شماره پیگیری : ۹۴۹۰۷۶
شماره مرجع : ۶۳۵۶۲۲۹۴۹۰۷۶
''';

    test('مبلغ ۱۰۰٬۰۰۰٬۰۰۰ ریال = ۱۰٬۰۰۰٬۰۰۰ تومان (نه ۱۰ تومان)', () {
      final r = ReceiptParser.parse(sample1);
      expect(r.amount, 10000000);
      expect(r.amountUnit, 'ریال');
      expect(r.amountOriginal, 100000000);
      expect(r.amountText, '10,000,000 تومان');
    });

    test('تاریخ، ساعت، پیگیری، مرجع و کارت مقصد', () {
      final r = ReceiptParser.parse(sample1);
      expect(r.date, '1405/10/01');
      expect(r.time, '22:58');
      expect(r.trackingNumber, '949076');
      expect(r.referenceNumber, '635622949076');
      expect(r.destCard, '6219861919879543');
      expect(r.transactionType, contains('دریافت'));
    });

    const sample2 = '''
‏بلو
انتقال محمدصدیق خواجوی کارت به کارت
سپرده: ‎۶۲۱۹  ۸۶** **** ۹۵۴۳
مبلغ: ۶٬۲۸۰٬۰۰۰ ریال
تاریخ: ۱:۵۶ چهارشنبه، ۲ دی ۱۴۰۵
واریز به: ‎۶۰۳۷  ۶۹۱۵  ۶۸۳۹  ۴۱۵۹
به نام حسین کجینی
شماره پیگیری: ۱۷۴۱۷۸
شماره مرجع: ۷۹۷۸۳۸۷۳۰۱۰۶
''';

    test('کارت به کارت با کارت نیمه‌مخفی و نام‌های دو طرف', () {
      final r = ReceiptParser.parse(sample2);
      expect(r.amount, 628000);
      expect(r.date, '1405/10/02');
      expect(r.time, '01:56');
      expect(r.destCard, '6037691568394159');
      expect(r.sourceCard, isNotNull);
      expect(r.sourceCard!.endsWith('9543'), isTrue);
      expect(r.sourceName, contains('محمدصدیق'));
      expect(r.destName, contains('حسین'));
      expect(r.trackingNumber, '174178');
      expect(r.referenceNumber, '797838730106');
      expect(r.transactionType, contains('انتقال'));
      expect(r.bankName, contains('بلو'));
    });

    test('جداکننده فارسی در مبلغ تومانی هم درست خوانده می‌شود', () {
      final r = ReceiptParser.parse('مبلغ: ۲٬۵۰۰٬۰۰۰ تومان');
      expect(r.amount, 2500000);
      expect(r.amountUnit, 'تومان');
    });
  });
}
