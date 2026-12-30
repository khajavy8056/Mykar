import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mykar/core/widgets/receipt_import.dart';
import 'package:mykar/core/utils/receipt_parser.dart';

/// رسید بانکی باید از هر مسیری که پول جابه‌جا می‌کند در دسترس باشد.
/// این تست مسیرها را قفل می‌کند تا در تغییرات بعدی حذف نشوند.
void main() {
  String read(String path) => File(path).readAsStringSync();

  group('مسیرهای پول، همه رسید دارند', () {
    const paths = {
      'فرم دریافت/هزینه (مالی)': 'lib/features/finance/transaction_form_screen.dart',
      'واریز حقوق کارمند': 'lib/features/employees/salary_payment_sheet.dart',
      'انتقال بین حساب‌ها': 'lib/features/finance/transactions_screen.dart',
      'وصول چک': 'lib/features/finance/cheques_screen.dart',
      'خرید و تعمیر ابزار': 'lib/features/tools/tools_screen.dart',
      'خرید کالای انبار': 'lib/features/warehouse/warehouse_screen.dart',
    };

    for (final entry in paths.entries) {
      test('${entry.key} — کادر رسید دارد', () {
        final src = read(entry.value);
        expect(src.contains('ReceiptImportBar'), isTrue, reason: '${entry.key} باید ReceiptImportBar داشته باشد');
      });
    }
  });

  group('ذخیرهٔ رسید در همهٔ سندهای پولی', () {
    test('فرم دریافت/هزینه متن و مسیر رسید را ذخیره می‌کند', () {
      final src = read('lib/features/finance/transaction_form_screen.dart');
      expect(src.contains("'receipt_text': _receiptRaw"), isTrue);
      expect(src.contains("'receipt_path': _receiptPath"), isTrue);
    });

    test('واریز حقوق رسید را در پرداخت و تراکنش می‌نویسد', () {
      final src = read('lib/features/employees/salary_payment_sheet.dart');
      expect(RegExp(r"'receipt_text': receiptRaw").allMatches(src).length, greaterThanOrEqualTo(2));
    });

    test('انتقال، خرید ابزار، تعمیر و خرید کالا ستون‌های رسید را می‌نویسند', () {
      expect(read('lib/features/finance/transactions_screen.dart').contains('_receipt.columns'), isTrue);
      final tools = read('lib/features/tools/tools_screen.dart');
      expect(tools.contains('_purchaseReceipt.columns'), isTrue);
      expect(tools.contains('_receipt.columns'), isTrue);
      expect(read('lib/features/warehouse/warehouse_screen.dart').contains('receipt.columns'), isTrue);
    });

    test('وصول چک رسید را به تراکنش وصول می‌دهد', () {
      final src = read('lib/features/finance/cheques_screen.dart');
      expect(src.contains("'receipt_text': receipt?.rawText"), isTrue);
    });

    test('پیامک بانکی خودش رسید تراکنش است', () {
      final src = read('lib/core/sms/bank_sms_service.dart');
      expect(src.contains("'receipt_text': parsed.body"), isTrue);
    });

    test('رسید را می‌توان به تراکنش ثبت‌شده هم اضافه کرد', () {
      final src = read('lib/features/finance/transactions_screen.dart');
      expect(src.contains('افزودن رسید به این تراکنش'), isTrue);
      expect(src.contains("AppDatabase.update('transactions', capture.columns"), isTrue);
    });
  });

  group('ReceiptCapture', () {
    test('متن رسید ثبت می‌شود و خلاصهٔ آن ساخته می‌شود', () {
      final capture = ReceiptCapture()
        ..apply(const ReceiptImportResult(
          rawText: 'مبلغ : ۱٬۲۳۵٬۰۰۰ ریال\nشماره پیگیری : ۹۴۹۰۷۶',
        ));
      expect(capture.hasReceipt, isTrue);
      expect(capture.rawText, contains('۹۴۹۰۷۶'));
      expect(capture.summary, contains('مبلغ'));
      expect(capture.columns['receipt_text'], capture.rawText);
    });

    test('بدون رسید، ستون‌ها خالی می‌مانند', () {
      final capture = ReceiptCapture();
      expect(capture.hasReceipt, isFalse);
      expect(capture.columns['receipt_text'], isNull);
      expect(capture.columns['receipt_path'], isNull);
      expect(capture.summary, contains('پیوست نشده'));
    });

    test('رسید قابل پاک‌شدن است', () {
      final capture = ReceiptCapture()..apply(const ReceiptImportResult(rawText: 'متن رسید'));
      expect(capture.hasReceipt, isTrue);
      capture.clear();
      expect(capture.hasReceipt, isFalse);
    });

    test('رسید تحلیل‌شده نگه داشته می‌شود', () {
      final parsed = ReceiptParser.parse('مبلغ : ۲۵۰٬۰۰۰ تومان\nشماره پیگیری : ۱۲۳۴');
      final capture = ReceiptCapture()..apply(ReceiptImportResult(parsed: parsed, rawText: 'متن'));
      expect(capture.parsed, isNotNull);
      expect(capture.parsed!.amount, 250000);
    });
  });
}
