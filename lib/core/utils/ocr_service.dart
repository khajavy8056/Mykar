import 'package:tesseract_ocr/ocr_engine_config.dart';
import 'package:tesseract_ocr/tesseract_ocr.dart';

/// خواندن متن از تصویر رسید — کاملاً آفلاین روی گوشی (Tesseract 4 + مدل فارسی)
/// مدل `fas.traineddata` در assets باندل شده و در اولین اجرا روی دستگاه کپی می‌شود.
class OcrResult {
  final bool ok;
  final String text;
  final String? error;
  final String language;
  const OcrResult({required this.ok, required this.text, this.error, this.language = 'fas'});
}

class OcrService {
  static bool _warmedUp = false;

  /// اجرای OCR: ابتدا فارسی، در صورت خطا/نتیجه خالی، انگلیسی
  static Future<OcrResult> extractFromImage(String path) async {
    String? lastError;
    for (final lang in const ['fas', 'eng']) {
      try {
        final text = await TesseractOcr.extractText(
          path,
          config: OCRConfig(
            language: lang,
            engine: OCREngine.tesseract,
            options: const {
              'tessedit_pageseg_mode': PageSegmentationMode.auto,
              'preserve_interword_spaces': '1',
            },
          ),
        );
        _warmedUp = true;
        if (text.trim().isNotEmpty) {
          return OcrResult(ok: true, text: _cleanup(text), language: lang);
        }
        lastError = 'متنی در تصویر پیدا نشد';
      } catch (e) {
        lastError = e.toString();
      }
    }
    return OcrResult(
      ok: false,
      text: '',
      error: 'خواندن تصویر انجام نشد: ${lastError ?? 'خطای نامشخص'}',
    );
  }

  static bool get isWarm => _warmedUp;

  /// پاک‌سازی خروجی OCR: حذف نویز، یکسان‌سازی فاصله‌ها، حفظ ساختار خط برای تحلیل برچسب
  static String _cleanup(String raw) {
    final lines = raw
        .split('\n')
        .map((l) => l.replaceAll(RegExp(r'[|_~`^]'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim())
        .where((l) => l.isNotEmpty)
        .toList();
    // حذف خطوطی که فقط یک کاراکتر بی‌معنی دارند
    return lines.where((l) => l.replaceAll(RegExp(r'[^\w\u0600-\u06FF]'), '').length >= 2).join('\n');
  }
}
