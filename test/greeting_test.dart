import 'package:flutter_test/flutter_test.dart';
import 'package:mykar/core/utils/greeting.dart';

void main() {
  group('سلام بر اساس ساعت روز', () {
    test('صبح: ۵ تا ۱۱', () {
      for (var h = 5; h < 12; h++) {
        expect(Greeting.forHour(h), 'صبح بخیر', reason: 'ساعت $h');
      }
    });

    test('ظهر: ۱۲ تا ۱۵', () {
      for (var h = 12; h < 16; h++) {
        expect(Greeting.forHour(h), 'ظهر بخیر', reason: 'ساعت $h');
      }
    });

    test('عصر: ۱۶ تا ۱۸', () {
      for (var h = 16; h < 19; h++) {
        expect(Greeting.forHour(h), 'عصر بخیر', reason: 'ساعت $h');
      }
    });

    test('شب: ۱۹ تا ۲۲', () {
      for (var h = 19; h < 23; h++) {
        expect(Greeting.forHour(h), 'شب بخیر', reason: 'ساعت $h');
      }
    });

    test('نیمه‌شب تا ۴: شب آرام', () {
      for (final h in [23, 0, 1, 2, 3, 4]) {
        expect(Greeting.forHour(h), 'شب آرام', reason: 'ساعت $h');
      }
    });

    test('با نام و بدون نام', () {
      final morning = DateTime(2026, 1, 1, 8);
      expect(Greeting.line(morning, 'رضایی'), 'صبح بخیر، رضایی عزیز');
      expect(Greeting.line(morning, '  '), 'صبح بخیر، دوست عزیز');
      expect(Greeting.line(morning, null), 'صبح بخیر، دوست عزیز');
      expect(Greeting.line(DateTime(2026, 1, 1, 20), 'علی'), 'شب بخیر، علی عزیز');
    });

    test('آیکون برای هر بازه تعریف شده است', () {
      for (var h = 0; h < 24; h++) {
        expect(Greeting.iconForHour(h), isNotNull);
      }
    });
  });
}
