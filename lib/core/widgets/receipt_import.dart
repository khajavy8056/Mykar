import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../theme/app_colors.dart';
import '../utils/ocr_service.dart';
import '../utils/receipt_parser.dart';
import 'common_widgets.dart';

/// نتیجه ورود رسید (متن، تصویر یا هر دو)
class ReceiptImportResult {
  final ParsedReceipt? parsed;
  final String? imagePath;
  final String? rawText;
  const ReceiptImportResult({this.parsed, this.imagePath, this.rawText});
}

/// نوار ابزار عمومی رسید — در هر فرم مالی قابل استفاده است.
/// سه روش ورودی:
///  ۱) چسباندن متن از کلیپ‌بورد  ۲) انتخاب تصویر از گالری  ۳) عکس‌برداری با دوربین
/// تصویرها با موتور OCR روی گوشی به متن تبدیل می‌شوند، سپس متن با موتور برچسب‌محور تحلیل می‌شود.
class ReceiptImportBar extends StatelessWidget {
  final ValueChanged<ReceiptImportResult> onImported;
  final String title;
  const ReceiptImportBar({super.key, required this.onImported, this.title = 'خواندن رسید'});

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(gradient: AppColors.primaryGradient, borderRadius: BorderRadius.circular(12)),
            child: const Icon(Icons.document_scanner, color: Colors.white, size: 18),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
              Text('متن رسید را بچسبانید یا از تصویر رسید (کاغذی، ATM، POS) بخوانید',
                  style: TextStyle(fontSize: 10, color: Colors.grey.shade600)),
            ]),
          ),
        ]),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(
            child: _MethodButton(
              icon: Icons.content_paste_go,
              label: 'چسباندن',
              hint: 'کلیپ‌بورد',
              onTap: () => _fromClipboard(context),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _MethodButton(
              icon: Icons.photo_library_outlined,
              label: 'گالری',
              hint: 'انتخاب عکس',
              onTap: () => _fromImage(context, ImageSource.gallery),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _MethodButton(
              icon: Icons.photo_camera_outlined,
              label: 'دوربین',
              hint: 'عکس رسید',
              highlighted: true,
              onTap: () => _fromImage(context, ImageSource.camera),
            ),
          ),
        ]),
      ]),
    );
  }

  Future<void> _fromClipboard(BuildContext context) async {
    try {
      final data = await Clipboard.getData(Clipboard.kTextPlain);
      final text = data?.text ?? '';
      if (text.trim().isEmpty) {
        if (context.mounted) showAppSnack(context, 'کلیپ‌بورد خالی است', isError: true);
        return;
      }
      if (context.mounted) await _preview(context, rawText: text, parsed: ReceiptParser.parse(text));
    } catch (e) {
      if (context.mounted) showAppSnack(context, 'خطا در خواندن کلیپ‌بورد: $e', isError: true);
    }
  }

  Future<void> _fromImage(BuildContext context, ImageSource source) async {
    try {
      final picker = ImagePicker();
      final shot = await picker.pickImage(source: source, imageQuality: 92, maxWidth: 2400);
      if (shot == null) return;
      final dir = await getApplicationDocumentsDirectory();
      final receipts = Directory(p.join(dir.path, 'documents', 'receipts'));
      if (!await receipts.exists()) await receipts.create(recursive: true);
      final target = p.join(
          receipts.path, 'receipt_${DateTime.now().millisecondsSinceEpoch}${p.extension(shot.path)}');
      await File(shot.path).copy(target);
      if (!context.mounted) return;

      // خواندن متن از تصویر (آفلاین روی گوشی)
      final ocr = await _runOcr(context, target);
      if (!context.mounted) return;
      if (!ocr.ok) {
        showAppSnack(context, ocr.error ?? 'خواندن تصویر انجام نشد', isError: true);
      }
      final parsed = ocr.text.trim().isEmpty ? null : ReceiptParser.parse(ocr.text);
      await _preview(
        context,
        rawText: ocr.text,
        imagePath: target,
        parsed: parsed,
        ocrFailed: !ocr.ok,
      );
    } catch (e) {
      if (context.mounted) showAppSnack(context, 'خطا در دریافت تصویر: $e', isError: true);
    }
  }

  /// اجرای OCR با نمایش وضعیت پیشرفت
  Future<OcrResult> _runOcr(BuildContext context, String path) async {
    final overlay = showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (c) => const Dialog(
        child: Padding(
          padding: EdgeInsets.all(20),
          child: Row(children: [
            SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5)),
            SizedBox(width: 14),
            Expanded(child: Text('در حال خواندن متن رسید…', style: TextStyle(fontSize: 13))),
          ]),
        ),
      ),
    );
    final result = await OcrService.extractFromImage(path);
    if (context.mounted) Navigator.of(context, rootNavigator: true).pop();
    await overlay;
    return result;
  }

  /// پیش‌نمایش: وضعیت هر فیلد با علامت سبز/خنثی + امکان تکمیل دستی متن
  Future<void> _preview(
    BuildContext context, {
    String? rawText,
    String? imagePath,
    ParsedReceipt? parsed,
    bool ocrFailed = false,
  }) async {
    var currentText = rawText ?? '';
    var currentParsed = parsed ?? ReceiptParser.parse(currentText);
    final textCtrl = TextEditingController(text: currentText);

    final result = await showModalBottomSheet<ReceiptImportResult>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (c) => StatefulBuilder(builder: (c, setState) {
        return Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.of(c).viewInsets.bottom),
          child: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('پیش‌نمایش اطلاعات رسید', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                const SizedBox(height: 4),
                Text('فیلدهای دارای علامت سبز از رسید خوانده شده‌اند؛ بقیه را خودتان تکمیل کنید.',
                    style: TextStyle(fontSize: 10, color: Colors.grey.shade600)),
                if (imagePath != null) ...[
                  const SizedBox(height: 10),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: Container(
                      color: Colors.black12,
                      child: AspectRatio(
                        aspectRatio: 16 / 9,
                        child: Image.file(
                          File(imagePath),
                          fit: BoxFit.contain,
                          errorBuilder: (c, e, s) => const Center(
                            child: Text('پیش‌نمایش تصویر ممکن نیست', style: TextStyle(fontSize: 11)),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: () async {
                        final ocr = await _runOcr(context, imagePath);
                        setState(() {
                          if (ocr.ok) {
                            currentText = ocr.text;
                            textCtrl.text = ocr.text;
                            currentParsed = ReceiptParser.parse(ocr.text);
                          } else {
                            showAppSnack(context, ocr.error ?? 'خواندن انجام نشد', isError: true);
                          }
                        });
                      },
                      icon: const Icon(Icons.refresh, size: 16),
                      label: const Text('بازخوانی تصویر', style: TextStyle(fontSize: 11)),
                    ),
                  ),
                ],
                if (ocrFailed)
                  Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.warning.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Text(
                      'خواندن خودکار تصویر موفق نبود. می‌توانید متن رسید را در کادر پایین بچسبانید یا تایپ کنید؛ تصویر هم به تراکنش ضمیمه می‌شود.',
                      style: TextStyle(fontSize: 11),
                    ),
                  ),
                const SizedBox(height: 8),
                ...currentParsed.fieldStatus.entries.map((e) => Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Row(children: [
                        Icon(e.value ? Icons.check_circle : Icons.radio_button_unchecked,
                            size: 16, color: e.value ? AppColors.success : Colors.grey.shade400),
                        const SizedBox(width: 6),
                        Expanded(child: Text(e.key, style: const TextStyle(fontSize: 11))),
                        Flexible(
                          child: Text(
                            _valueFor(currentParsed, e.key),
                            textAlign: TextAlign.left,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: e.value ? null : Colors.grey.shade500,
                            ),
                          ),
                        ),
                      ]),
                    )),
                const SizedBox(height: 10),
                TextField(
                  controller: textCtrl,
                  maxLines: 5,
                  decoration: const InputDecoration(
                    labelText: 'متن رسید (در صورت نیاز تکمیل/اصلاح کنید)',
                    hintText: 'مبلغ، تاریخ، شماره پیگیری…',
                  ),
                  onChanged: (v) => setState(() {
                    currentText = v;
                    currentParsed = ReceiptParser.parse(v);
                  }),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: ElevatedButton.icon(
                    onPressed: () => Navigator.pop(
                      c,
                      ReceiptImportResult(parsed: currentParsed, imagePath: imagePath, rawText: currentText),
                    ),
                    icon: const Icon(Icons.check),
                    label: const Text('اعمال در فرم'),
                  ),
                ),
              ]),
            ),
          ),
        );
      }),
    );

    if (result != null) onImported(result);
  }

  String _valueFor(ParsedReceipt r, String field) {
    switch (field) {
      case 'مبلغ':
        return r.amountText;
      case 'تاریخ':
        return r.date ?? '—';
      case 'ساعت':
        return r.time ?? '—';
      case 'شماره پیگیری':
        return r.trackingNumber ?? '—';
      case 'شماره مرجع':
        return r.referenceNumber ?? '—';
      case 'شناسه تراکنش':
        return r.transactionId ?? '—';
      case 'نوع تراکنش':
        return r.transactionType ?? '—';
      case 'بانک':
        return r.bankName ?? '—';
      case 'واریزکننده':
        return r.sourceName ?? '—';
      case 'دریافت‌کننده':
        return r.destName ?? '—';
      case 'کارت/حساب مبدأ':
        return r.sourceCard != null
            ? _maskCard(r.sourceCard!)
            : (r.sourceAccount ?? '—');
      case 'کارت/حساب مقصد':
        return r.destCard != null
            ? _maskCard(r.destCard!)
            : (r.destAccount ?? '—');
      default:
        return '—';
    }
  }

  String _maskCard(String card) {
    if (card.length < 8) return card;
    return '${card.substring(0, 4)} •••• •••• ${card.substring(card.length - 4)}';
  }
}

/// دکمه روش ورودی با آیکون و برچسب واضح
class _MethodButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final String hint;
  final VoidCallback onTap;
  final bool highlighted;
  const _MethodButton({
    required this.icon,
    required this.label,
    required this.hint,
    required this.onTap,
    this.highlighted = false,
  });

  @override
  Widget build(BuildContext context) {
    final color = highlighted ? Colors.white : AppColors.primary;
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
        decoration: BoxDecoration(
          gradient: highlighted ? AppColors.primaryGradient : null,
          color: highlighted ? null : AppColors.primary.withOpacity(0.06),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.primary.withOpacity(highlighted ? 0 : 0.18)),
          boxShadow: highlighted
              ? [BoxShadow(color: AppColors.primary.withOpacity(0.28), blurRadius: 12, offset: const Offset(0, 5))]
              : null,
        ),
        child: Column(children: [
          Icon(icon, size: 20, color: color),
          const SizedBox(height: 4),
          Text(label, style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: color)),
          Text(hint,
              style: TextStyle(
                  fontSize: 9, color: highlighted ? Colors.white70 : Colors.grey.shade600)),
        ]),
      ),
    );
  }
}
