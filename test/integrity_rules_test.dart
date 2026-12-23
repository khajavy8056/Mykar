import 'package:flutter_test/flutter_test.dart';
import 'package:mykar/core/utils/integrity_rules.dart';

void main() {
  group('اعتبارسنجی مبلغ', () {
    test('صفر و منفی رد می‌شوند', () {
      expect(IntegrityRules.validateAmount(0), isNotNull);
      expect(IntegrityRules.validateAmount(-1), isNotNull);
    });

    test('مبلغ بسیار بزرگ رد می‌شود', () {
      expect(IntegrityRules.validateAmount(IntegrityRules.maxAmount + 1), isNotNull);
      expect(IntegrityRules.validateAmount(IntegrityRules.maxAmount), isNull);
    });

    test('ارقام فارسی و جداکننده‌ها درست خوانده می‌شوند', () {
      expect(IntegrityRules.parseAmount('۱٬۲۵۰٬۰۰۰'), 1250000);
      expect(IntegrityRules.parseAmount('2,500,000 تومان'), 2500000);
      expect(IntegrityRules.parseAmount(''), 0);
      expect(IntegrityRules.parseAmount('abc'), 0);
    });

    test('عدد بسیار طولانی سرریز نمی‌کند', () {
      final v = IntegrityRules.parseAmount('9' * 20);
      expect(v, greaterThan(IntegrityRules.maxAmount));
      expect(IntegrityRules.validateAmount(v), isNotNull);
    });
  });

  group('تشخیص تراکنش تکراری', () {
    test('هم‌مبلغ، هم‌عنوان و هم‌روز = تکراری', () {
      expect(
        IntegrityRules.looksDuplicate(
          amount: 1000, title: 'خرید کابل', date: '2026-12-01',
          existingAmount: 1000, existingTitle: 'خرید کابل', existingDate: '2026-12-01T10:00:00',
        ),
        isTrue,
      );
    });

    test('مبلغ یا روز متفاوت = تکراری نیست', () {
      expect(
        IntegrityRules.looksDuplicate(
          amount: 2000, title: 'خرید کابل', date: '2026-12-01',
          existingAmount: 1000, existingTitle: 'خرید کابل', existingDate: '2026-12-01',
        ),
        isFalse,
      );
      expect(
        IntegrityRules.looksDuplicate(
          amount: 1000, title: 'خرید کابل', date: '2026-12-02',
          existingAmount: 1000, existingTitle: 'خرید کابل', existingDate: '2026-12-01',
        ),
        isFalse,
      );
    });

    test('بدون رکورد قبلی، تکراری نیست', () {
      expect(
        IntegrityRules.looksDuplicate(amount: 1, title: 'x', date: '2026-01-01', existingAmount: null, existingTitle: null, existingDate: null),
        isFalse,
      );
    });
  });

  group('زمان', () {
    test('ساعت نامعتبر رد و ساعت درست اصلاح می‌شود', () {
      expect(IntegrityRules.parseTime('08:30'), (8, 30));
      expect(IntegrityRules.parseTime('24:00'), isNull);
      expect(IntegrityRules.parseTime('08:70'), isNull);
      expect(IntegrityRules.parseTime(null), isNull);
      expect(IntegrityRules.normalizeTime(25, 70), '01:10');
      expect(IntegrityRules.normalizeTime(7, 5), '07:05');
    });

    test('کارکرد نامعقول رد می‌شود (شامل روز بعد/بیش از ۲۴ ساعت)', () {
      expect(IntegrityRules.isPlausibleWorkMinutes(0), isFalse);
      expect(IntegrityRules.isPlausibleWorkMinutes(480), isTrue);
      expect(IntegrityRules.isPlausibleWorkMinutes(24 * 60), isTrue);
      expect(IntegrityRules.isPlausibleWorkMinutes(24 * 60 + 1), isFalse);
    });
  });

  group('پرداخت حقوق', () {
    test('پرداخت بیش از مانده بدون تأیید مازاد رد می‌شود', () {
      expect(IntegrityRules.validateSalaryPayment(5000, 3000), isNotNull);
      expect(IntegrityRules.validateSalaryPayment(5000, 3000, allowAdvance: true), isNull);
    });

    test('پرداخت در حد مانده مجاز است', () {
      expect(IntegrityRules.validateSalaryPayment(3000, 3000), isNull);
    });
  });
}
