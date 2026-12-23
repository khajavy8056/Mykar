import 'package:flutter_test/flutter_test.dart';
import 'package:mykar/core/utils/persian_utils.dart';

void main() {
  group('تبدیل و پارس ساعت (رفع باگ ۱۳ ساعت)', () {
    test('ارقام فارسی ساعت درست به دقیقه تبدیل می‌شوند', () {
      // اگر این مورد خراب شود، «در حال کار» به‌جای چند دقیقه، ساعت‌های گذشته از نیمه‌شب را نشان می‌دهد
      expect(PersianUtils.parseMinutes('۱۳:۲۸'), 13 * 60 + 28);
      expect(PersianUtils.parseMinutes('۰۷:۴۰'), 7 * 60 + 40);
      expect(PersianUtils.parseMinutes('۰۰:۰۵'), 5);
    });

    test('ارقام لاتین و فاصله اضافه هم پشتیبانی می‌شوند', () {
      expect(PersianUtils.parseMinutes('07:40'), 460);
      expect(PersianUtils.parseMinutes(' 13:28 '), 13 * 60 + 28);
      expect(PersianUtils.parseMinutes('٠٨:١٥'), 8 * 60 + 15); // ارقام عربی
    });

    test('ورودی نامعتبر null یا صفر برمی‌گرداند، نه زمان ساختگی', () {
      expect(PersianUtils.parseMinutes(null), isNull);
      expect(PersianUtils.parseMinutes(''), isNull);
      expect(PersianUtils.parseMinutes('---'), isNull);
    });

    test('ساعت ISO کامل هم خوانده می‌شود', () {
      expect(PersianUtils.parseMinutes('2026-12-22T13:28:00.000'), 13 * 60 + 28);
    });

    test('ذخیره ساعت به قالب ماشینی لاتین است', () {
      final raw = PersianUtils.formatTimeRaw(DateTime(2000, 1, 1, 7, 40));
      expect(raw, '07:40');
      expect(PersianUtils.parseMinutes(raw), 460);
    });

    test('نمایش ساعت برای کاربر فارسی است', () {
      expect(PersianUtils.timeText('13:28'), PersianUtils.toFa('13:28'));
      expect(PersianUtils.timeText('۱۳:۲۸'), PersianUtils.toFa('13:28'));
      expect(PersianUtils.timeText(null), '-');
    });

    test('تبدیل ارقام فارسی و عربی به لاتین', () {
      expect(PersianUtils.toEnDigits('۱۲۳۴۵۶۷۸۹۰'), '1234567890');
      expect(PersianUtils.toEnDigits('١٢٣'), '123');
    });

    test('مدت کارکرد با ساعت فارسی محاسبه می‌شود', () {
      final inMin = PersianUtils.parseMinutes('۱۳:۲۸')!;
      final outMin = PersianUtils.parseMinutes('۱۵:۰۰')!;
      expect(outMin - inMin, 92); // نه ۸۰۰ و نه ۱۳ ساعت
    });
  });
}
