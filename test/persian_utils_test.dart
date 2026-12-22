import 'package:flutter_test/flutter_test.dart';
import 'package:mykar/core/utils/persian_utils.dart';

void main() {
  group('PersianUtils - اعداد فارسی', () {
    test('تبدیل ارقام لاتین به فارسی', () {
      expect(PersianUtils.toFa('1405/09/28'), '۱۴۰۵/۰۹/۲۸');
      expect(PersianUtils.toFaNum(1234), '۱۲۳۴');
    });

    test('قالب‌بندی مبلغ با جداکننده هزارگان فارسی', () {
      expect(PersianUtils.formatMoney(15000000), '۱۵,۰۰۰,۰۰۰');
      expect(PersianUtils.formatMoneyToman(2500000), '۲,۵۰۰,۰۰۰ تومان');
      expect(PersianUtils.formatMoney(0), '۰');
    });

    test('مبلغ منفی', () {
      expect(PersianUtils.formatMoney(-1500), '-۱,۵۰۰');
    });
  });

  group('PersianUtils - تاریخ شمسی', () {
    test('قالب‌بندی تاریخ شمسی', () {
      final d = DateTime(2026, 12, 19); // ۲۸ آذر ۱۴۰۵
      final formatted = PersianUtils.formatDate(d);
      expect(formatted.contains('/'), isTrue);
      expect(formatted, '۱۴۰۵/۰۹/۲۸');
    });

    test('تبدیل رفت و برگشت تاریخ شمسی', () {
      final parsed = PersianUtils.parseJalali('۱۴۰۵/۰۹/۲۸');
      expect(parsed.year, 2026);
      expect(parsed.month, 12);
      expect(parsed.day, 19);
    });

    test('تاریخ نامعتبر استثنا می‌دهد', () {
      expect(() => PersianUtils.parseJalali('نامعتبر'), throwsA(isA<FormatException>()));
    });

    test('درصد فارسی', () {
      expect(PersianUtils.percentText(75), '۷۵٪');
    });

    test('مدت زمان خوانا', () {
      expect(PersianUtils.durationText(const Duration(minutes: 90)), '۱ ساعت و ۳۰ دقیقه');
      expect(PersianUtils.durationText(const Duration(minutes: 45)), '۴۵ دقیقه');
      expect(PersianUtils.durationText(const Duration(hours: 3)), '۳ ساعت');
    });
  });
}
