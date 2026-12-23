import 'package:flutter_test/flutter_test.dart';
import 'package:mykar/core/media/stock_image_service.dart';

void main() {
  group('انتخاب عبارت جستجوی تصویر', () {
    test('ابزارهای پرکاربرد حوزه تاسیسات', () {
      expect(StockImageService.queryFor('دریل شارژی بوش'), 'power drill');
      expect(StockImageService.queryFor('دستگاه جوش اینورتر'), 'welding machine');
      expect(StockImageService.queryFor('انبردست'), 'pliers');
      expect(StockImageService.queryFor('سیم جوش ۲.۵'), 'welding wire');
      expect(StockImageService.queryFor('پنل خورشیدی ۵۵۰ وات'), 'solar panel');
      expect(StockImageService.queryFor('اینورتر ۵ کیلووات'), 'solar inverter');
      expect(StockImageService.queryFor('کابلشو'), 'cable lug');
      expect(StockImageService.queryFor('کلید مینیاتوری'), 'circuit breaker');
    });

    test('واژه بلندتر اولویت دارد (دستگاه جوش بر جوش)', () {
      expect(StockImageService.queryFor('جوش'), 'welding');
      expect(StockImageService.queryFor('دستگاه جوش'), 'welding machine');
    });

    test('استفاده از دسته‌بندی وقتی نام شناخته‌شده نیست', () {
      expect(StockImageService.queryFor('قطعه شماره ۱۲', category: 'پنل خورشیدی'), 'solar panel');
    });

    test('نام لاتین همان‌طور استفاده می‌شود', () {
      expect(StockImageService.queryFor('Hilti TE 60'), 'Hilti TE 60');
    });

    test('نام فارسی ناشناخته به خودش برمی‌گردد', () {
      expect(StockImageService.queryFor('دستگاه برش پلاسما'), 'دستگاه برش پلاسما');
    });

    test('نام خالی عبارت عمومی می‌دهد', () {
      expect(StockImageService.queryFor(''), 'construction tools');
      expect(StockImageService.queryFor('', kind: 'قطعه'), 'electrical parts');
    });

    test('نرمال‌سازی ی/ک عربی و نیم‌فاصله', () {
      expect(StockImageService.normalize('پيچ‌گوشتي'), 'پیچ گوشتی');
      expect(StockImageService.queryFor('پیچ گوشتی'), 'screwdriver');
    });
  });
}
