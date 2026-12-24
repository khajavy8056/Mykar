import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mykar/core/utils/money_input.dart';

/// تست «مبلغ‌خوانی» — ستون فقرات همهٔ فیلدهای مالی.
///
/// ریشهٔ باگ «مبلغ قرارداد بعد از ویرایش صفر می‌شود»: فرم با
/// `int.tryParse(text.replaceAll(',', ''))` می‌خواند، در حالی که فرمتر
/// جداکنندهٔ «٬» می‌گذاشت و ارقام فارسی را هم به لاتین تبدیل نمی‌کرد؛
/// در نتیجه هر مبلغی (حتی ۱۵۰۰۰۰۰ لاتین) صفر ذخیره می‌شد.
void main() {
  group('تبدیل ارقام', () {
    test('ارقام فارسی', () {
      expect(parseMoneyOrNull('۱۲۳۴۵۶'), 123456);
      expect(parseMoneyOrNull('۱۵۰۰۰۰۰'), 1500000);
    });

    test('ارقام عربی', () {
      expect(parseMoneyOrNull('١٢٣٤٥٦'), 123456);
      expect(parseMoneyOrNull('٩٩٠٠٠'), 99000);
    });

    test('ارقام لاتین', () {
      expect(parseMoneyOrNull('123456'), 123456);
    });

    test('ترکیب فارسی و لاتین', () {
      expect(parseMoneyOrNull('۱۲3۴5۶'), 123456);
    });
  });

  group('جداکننده‌ها', () {
    test('جداکنندهٔ فارسی «٬» — همان چیزی که فرمتر می‌گذارد', () {
      expect(parseMoneyOrNull('۱٬۵۰۰٬۰۰۰'), 1500000);
      expect(parseMoneyOrNull('1٬500٬000'), 1500000);
    });

    test('کامای لاتین و نقطهٔ جداکننده', () {
      expect(parseMoneyOrNull('1,500,000'), 1500000);
      expect(parseMoneyOrNull('1.500.000'), 1500000);
    });

    test('فاصله و کاراکترهای اضافی', () {
      expect(parseMoneyOrNull(' ۱ ۵۰۰ ۰۰۰ '), 1500000);
      expect(parseMoneyOrNull('مبلغ: ۲٬۵۰۰٬۰۰۰ تومان'), 2500000);
    });

    test('علامت ریال/تومان در انتها', () {
      expect(parseMoneyOrNull('۴۵۰۰۰۰۰ ریال'), 4500000);
    });
  });

  group('مقادیر مرزی', () {
    test('صفر', () {
      expect(parseMoneyOrNull('0'), 0);
      expect(parseMoneyOrNull('۰'), 0);
    });

    test('خالی و نامعتبر → null (نه صفر پنهان)', () {
      expect(parseMoneyOrNull(''), isNull);
      expect(parseMoneyOrNull('   '), isNull);
      expect(parseMoneyOrNull(null), isNull);
      expect(parseMoneyOrNull('abc'), isNull);
      expect(parseMoneyOrNull('تومان'), isNull);
    });

    test('از kMaxMoney بزرگ‌تر → نامعتبر (جلوگیری از سرریز)', () {
      expect(parseMoneyOrNull('$kMaxMoney'), kMaxMoney);
      expect(parseMoneyOrNull('${kMaxMoney + 1}'), isNull);
      expect(parseMoneyOrNull('999999999999999999'), isNull); // ۱۸ رقم
    });

    test('عدد منفی نامعتبر است (مبلغ مالی منفی نداریم)', () {
      expect(parseMoneyOrNull('-1500'), isNull);
    });

    test('int و double هم پذیرفته می‌شوند', () {
      expect(parseMoneyOrNull(1500000), 1500000);
      expect(parseMoneyOrNull(1500000.0), 1500000);
      expect(parseMoneyOrNull(1500000.7), 1500001);
      expect(parseMoneyOrNull(double.infinity), isNull);
    });

    test('parseMoney با پیش‌فرض دلخواه', () {
      expect(parseMoney(''), 0);
      expect(parseMoney('نامعتبر', fallback: 7), 7);
    });
  });

  group('رفت‌و‌برگشت با فرمتر (باگ اصلی پروژه)', () {
    test('تایپ لاتین: فرمتر جداکننده می‌گذارد و مقدار باید سالم خوانده شود', () {
      final formatted = MoneyInputFormatter.group('1500000');
      expect(formatted.contains(MoneyInputFormatter.separator), isTrue);
      expect(parseMoneyOrNull(formatted), 1500000);
    });

    test('تایپ فارسی: فرمتر ارقام فارسی را نگه می‌دارد و مقدار باید سالم خوانده شود', () {
      final formatted = MoneyInputFormatter.group('۱۵۰۰۰۰۰');
      expect(formatted.contains(MoneyInputFormatter.separator), isTrue);
      expect(parseMoneyOrNull(formatted), 1500000);
    });

    test('پنج بار ذخیره و بازخوانی، مقدار را تغییر نمی‌دهد', () {
      var stored = 1500000;
      for (var i = 0; i < 5; i++) {
        final field = moneyFieldText(stored);
        final parsed = parseMoney(field);
        expect(parsed, stored);
        stored = parsed;
      }
    });

    test('مبلغ صفر در فیلد «۰» نمایش داده می‌شود و ویرایش آن صفر می‌ماند', () {
      expect(moneyFieldText(0), '0');
      expect(parseMoney(moneyFieldText(0)), 0);
      expect(moneyFieldText(null), '');
      expect(parseMoney(moneyFieldText(null)), 0);
    });

    test('مبلغ‌های بزرگ تا سقف مجاز سالم می‌مانند', () {
      for (final v in [1, 999, 1000, 999999999, 1234567890123, kMaxMoney]) {
        expect(parseMoney(moneyFieldText(v)), v, reason: 'مبلغ $v');
      }
    });

    test('مبلغ null/رشته خالی در فیلد → خالی، بدون خطا', () {
      expect(moneyFieldText(null), '');
      expect(moneyFieldText(''), '');
      expect(moneyFieldText('  '), '');
    });

    test('پیام خطای ورودی نامعتبر', () {
      expect(moneyInputError(''), isNull);
      expect(moneyInputError('۱۵۰۰۰۰۰'), isNull);
      expect(moneyInputError('۱۵۰abc'), isNull); // ارقام معتبر دارد
      expect(moneyInputError('تومان'), isNotNull);
    });

    test('digitsToAscii برای شماره کارت', () {
      expect(digitsToAscii('۶۱۰۴-۳۳۷۵-۱۱۱۱'), '610433751111');
      expect(digitsToAscii('6104 3375 1111'), '610433751111');
    });
  });

  group('فرمتر ورودی', () {
    test('فقط رقم می‌پذیرد و جداکننده اضافه می‌کند', () {
      const f = MoneyInputFormatter();
      final out = f.formatEditUpdate(
        TextEditingValue.empty,
        const TextEditingValue(text: '۱۲۳۴۵۶۷', selection: TextSelection.collapsed(offset: 7)),
      );
      expect(parseMoneyOrNull(out.text), 1234567);
      expect(out.selection.baseOffset, out.text.length);
    });

    test('حروف حذف می‌شوند', () {
      final out = const MoneyInputFormatter().formatEditUpdate(
        TextEditingValue.empty,
        const TextEditingValue(text: '1a2b3', selection: TextSelection.collapsed(offset: 5)),
      );
      expect(parseMoney(out.text), 123);
    });

    test('صفرهای ابتدایی حذف می‌شوند', () {
      expect(MoneyInputFormatter.group('000123'), '123');
      expect(MoneyInputFormatter.group('0'), '0');
    });
  });
}
