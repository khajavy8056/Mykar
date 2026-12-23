import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mykar/core/utils/integrity_rules.dart';
import 'package:mykar/core/utils/money_input.dart';

TextEditingValue _v(String t) => TextEditingValue(text: t, selection: TextSelection.collapsed(offset: t.length));

void main() {
  group('گروه‌بندی سه‌رقمی', () {
    test('سه رقم سه رقم جدا می‌شود', () {
      expect(MoneyInputFormatter.group('1000'), '1٬000');
      expect(MoneyInputFormatter.group('1250000'), '1٬250٬000');
      expect(MoneyInputFormatter.group('999'), '999');
      expect(MoneyInputFormatter.group('12345'), '12٬345');
    });

    test('ارقام فارسی و عربی حفظ و گروه‌بندی می‌شوند', () {
      expect(MoneyInputFormatter.group('۱۲۵۰۰۰۰'), '۱٬۲۵۰٬۰۰۰');
      expect(MoneyInputFormatter.group('١٢٥٠'), '١٬٢٥٠');
    });

    test('کاراکترهای غیررقمی حذف می‌شوند', () {
      expect(MoneyInputFormatter.group('1,250,000 تومان'), '1٬250٬000');
      expect(MoneyInputFormatter.group('abc'), '');
      expect(MoneyInputFormatter.group('   '), '');
    });

    test('صفرهای ابتدایی حذف می‌شوند', () {
      expect(MoneyInputFormatter.group('0001250'), '1٬250');
      expect(MoneyInputFormatter.group('0'), '0');
    });

    test('ورودی خالی خروجی خالی می‌دهد', () {
      expect(MoneyInputFormatter.group(''), '');
    });
  });

  group('فرمت‌کننده هنگام تایپ', () {
    const f = MoneyInputFormatter();

    test('تایپ رقم‌به‌رقم به مبلغ گروه‌بندی‌شده تبدیل می‌شود', () {
      var value = _v('');
      // تایپ ۸ رقم: 1,2,5,0,0,0,0,0 → ۱۲٬۵۰۰٬۰۰۰
      for (final ch in ['1', '2', '5', '0', '0', '0', '0', '0']) {
        value = f.formatEditUpdate(value, _v(value.text + ch));
      }
      expect(value.text, '12٬500٬000');
      expect(value.selection.baseOffset, value.text.length);
    });

    test('حذف رقم، جداکننده‌ها بازچینش می‌شوند', () {
      final formatted = f.formatEditUpdate(_v('1٬250٬000'), _v('12500'));
      expect(formatted.text, '12٬500');
    });

    test('مکان‌نما همیشه در انتها است', () {
      final r = f.formatEditUpdate(_v('1٬2'), _v('1٬23'));
      expect(r.selection.baseOffset, r.text.length);
    });
  });

  group('سازگاری با تجزیه‌کنندهٔ مبلغ', () {
    test('متن گروه‌بندی‌شده درست ذخیره می‌شود', () {
      expect(IntegrityRules.parseAmount(MoneyInputFormatter.group('1250000')), 1250000);
      expect(IntegrityRules.parseAmount(MoneyInputFormatter.group('۱۲۵۰۰۰۰')), 1250000);
      expect(IntegrityRules.parseAmount(''), 0);
    });

    test('مقدار اولیهٔ فیلد گروه‌بندی می‌شود', () {
      expect(moneyFieldText(1500000), '1٬500٬000');
      expect(moneyFieldText('1250000'), '1٬250٬000');
      expect(moneyFieldText(null), '');
      expect(moneyFieldText(''), '');
    });
  });

  group('پوشش همهٔ فیلدهای مبلغ در برنامه', () {
    test('حداقل ۲۰ فیلد مبلغ از فرمت‌کننده استفاده می‌کنند', () {
      var count = 0;
      for (final f in Directory('lib').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'))) {
        count += 'MoneyInputFormatter()'.allMatches(f.readAsStringSync()).length;
      }
      expect(count, greaterThanOrEqualTo(20), reason: 'بررسی کنید همهٔ فیلدهای مبلغ فرمت‌کننده دارند');
    });

    test('فیلدهایی که مبلغ نیستند فرمت‌کننده ندارند (کد ملی/کارت/تعداد)', () {
      final checks = {
        'lib/features/employees/employees_screen.dart': "labelText: 'کد ملی'",
        'lib/features/warehouse/warehouse_screen.dart': "labelText: 'تعداد *'",
        'lib/features/finance/accounts_screen.dart': "labelText: 'شماره کارت'",
      };
      checks.forEach((path, needle) {
        final src = File(path).readAsStringSync();
        expect(src.contains(needle), isTrue);
        // خط حاوی این فیلد نباید فرمت‌کنندهٔ مبلغ داشته باشد
        final line = src.split('\n').firstWhere((l) => l.contains(needle));
        expect(line.contains('MoneyInputFormatter'), isFalse, reason: '$path → $needle نباید گروه‌بندی مبلغ بگیرد');
      });
    });
  });
}
