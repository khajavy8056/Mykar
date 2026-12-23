import 'package:flutter_test/flutter_test.dart';
import 'package:mykar/core/accounting/wage_rules.dart';

void main() {
  final now = DateTime(2026, 12, 22, 10, 30);

  group('قاعدهٔ تغییر نرخ دستمزد', () {
    test('تاریخ امروز پذیرفته می‌شود', () {
      final from = WageRules.effectiveFrom(DateTime(2026, 12, 22), now: now);
      expect(WageRules.dayKey(from), '2026-12-22');
      expect(WageRules.wasClamped(DateTime(2026, 12, 22), now: now), isFalse);
    });

    test('تاریخ آینده دست‌نخورده می‌ماند', () {
      final from = WageRules.effectiveFrom(DateTime(2027, 1, 5), now: now);
      expect(WageRules.dayKey(from), '2027-01-05');
      expect(WageRules.wasClamped(DateTime(2027, 1, 5), now: now), isFalse);
    });

    test('تاریخ گذشته به امروز اصلاح می‌شود (گذشته بازمحاسبه نمی‌شود)', () {
      final requested = DateTime(2026, 6, 1);
      expect(WageRules.wasClamped(requested, now: now), isTrue);
      final from = WageRules.effectiveFrom(requested, now: now);
      expect(WageRules.dayKey(from), '2026-12-22');
    });

    test('ساعتِ تاریخ، اثر ندارد و فقط روز مقایسه می‌شود', () {
      final from = WageRules.effectiveFrom(DateTime(2026, 12, 22, 23, 59), now: now);
      expect(WageRules.dayKey(from), '2026-12-22');
    });

    test('پیام فارسی برای کاربر وجود دارد', () {
      expect(WageRules.clampMessage.contains('گذشته'), isTrue);
      expect(WageRules.clampMessage.contains('امروز'), isTrue);
    });
  });
}
