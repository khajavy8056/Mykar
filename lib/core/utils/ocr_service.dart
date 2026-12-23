import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

/// خواندن متن از تصویر رسید — کاملاً روی گوشی (ML Kit، آفلاین)
/// ابتدا مدل فارسی/عربی (Arabic script) و در صورت نتیجه کم، مدل لاتین هم امتحان می‌شود.
class OcrResult {
  final bool ok;
  final String text;
  final String? error;
  final int blockCount;
  const OcrResult({required this.ok, required this.text, this.error, this.blockCount = 0});
}

class OcrService {
  static Future<OcrResult> extractFromImage(String path) async {
    TextRecognizer? recognizer;
    try {
      final input = InputImage.fromFilePath(path);

      // تلاش اول: فارسی/عربی
      recognizer = TextRecognizer(script: TextRecognitionScript.arabic);
      final arabic = await recognizer.processImage(input);
      var text = arabic.text;
      var blocks = arabic.blocks.length;
      await recognizer.close();
      recognizer = null;

      // تلاش دوم برای اعداد/کلمات لاتین اگر متن کم بود
      if (text.replaceAll(RegExp(r'\s'), '').length < 12) {
        recognizer = TextRecognizer(script: TextRecognitionScript.latin);
        final latin = await recognizer.processImage(input);
        final latinText = latin.text;
        await recognizer.close();
        recognizer = null;
        if (latinText.trim().isNotEmpty) {
          text = '${arabic.text}\n$latinText'.trim();
          blocks += latin.blocks.length;
        }
      }

      if (text.trim().isEmpty) {
        return const OcrResult(ok: false, text: '', error: 'متنی در تصویر پیدا نشد — تصویر واضح‌تری بگیرید');
      }
      return OcrResult(ok: true, text: text, blockCount: blocks);
    } catch (e) {
      return OcrResult(ok: false, text: '', error: 'خطا در خواندن تصویر: $e');
    } finally {
      try {
        await recognizer?.close();
      } catch (_) {}
    }
  }
}
