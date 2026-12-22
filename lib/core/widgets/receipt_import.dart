import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../theme/app_colors.dart';
import '../utils/receipt_parser.dart';
import 'common_widgets.dart';

/// نتیجه ورود رسید (متن، تصویر یا هر دو)
class ReceiptImportResult {
  final ParsedReceipt? parsed;
  final String? imagePath;
  final String? rawText;
  const ReceiptImportResult({this.parsed, this.imagePath, this.rawText});
}

/// نوار ابزار عمومی رسید — در هر فرم مالی قابل استفاده است
/// سه روش: چسباندن متن، انتخاب تصویر از گالری، اسکن با دوربین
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
              Text('متن رسید را بچسبانید یا تصویر رسید بانکی/ATM/POS را بگیرید',
                  style: TextStyle(fontSize: 10, color: Colors.grey.shade600)),
            ]),
          ),
        ]),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(
            child: OutlinedButton.icon(
              onPressed: () => _fromClipboard(context),
              icon: const Icon(Icons.content_paste, size: 16),
              label: const Text('چسباندن متن', style: TextStyle(fontSize: 11)),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: OutlinedButton.icon(
              onPressed: () => _fromImage(context, ImageSource.gallery),
              icon: const Icon(Icons.photo_library_outlined, size: 16),
              label: const Text('گالری', style: TextStyle(fontSize: 11)),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: ElevatedButton.icon(
              onPressed: () => _fromImage(context, ImageSource.camera),
              icon: const Icon(Icons.photo_camera_outlined, size: 16),
              label: const Text('دوربین', style: TextStyle(fontSize: 11)),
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
      final shot = await picker.pickImage(source: source, imageQuality: 85, maxWidth: 2000);
      if (shot == null) return;
      final dir = await getApplicationDocumentsDirectory();
      final receipts = Directory(p.join(dir.path, 'documents', 'receipts'));
      if (!await receipts.exists()) await receipts.create(recursive: true);
      final target = p.join(receipts.path, 'receipt_${DateTime.now().millisecondsSinceEpoch}${p.extension(shot.path)}');
      await File(shot.path).copy(target);
      if (!context.mounted) return;
      await _preview(context, imagePath: target, parsed: null);
    } catch (e) {
      if (context.mounted) showAppSnack(context, 'خطا در دریافت تصویر: $e', isError: true);
    }
  }

  /// پیش‌نمایش: وضعیت هر فیلد با علامت سبز/خنثی + امکان تکمیل دستی متن
  Future<void> _preview(BuildContext context, {String? rawText, String? imagePath, ParsedReceipt? parsed}) async {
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
                Text('فیلدهایی که علامت سبز دارند از رسید شناسایی شده‌اند؛ بقیه را خودتان تکمیل کنید.',
                    style: TextStyle(fontSize: 10, color: Colors.grey.shade600)),
                if (imagePath != null) ...[
                  const SizedBox(height: 10),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: Image.file(File(imagePath), height: 150, width: double.infinity, fit: BoxFit.cover),
                  ),
                ],
                const SizedBox(height: 10),
                ...currentParsed.fieldStatus.entries.map((e) => Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Row(children: [
                        Icon(e.value ? Icons.check_circle : Icons.radio_button_unchecked,
                            size: 16, color: e.value ? AppColors.success : Colors.grey.shade400),
                        const SizedBox(width: 6),
                        Expanded(child: Text(e.key, style: const TextStyle(fontSize: 11))),
                        Text(_valueFor(currentParsed, e.key), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
                      ]),
                    )),
                const SizedBox(height: 10),
                TextField(
                  controller: textCtrl,
                  maxLines: 4,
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
        return r.amount == null ? '—' : '${_money(r.amount!)} تومان';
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
        return r.sourceCard != null ? '•••• ${r.sourceCard!.substring(r.sourceCard!.length - 4)}' : (r.sourceAccount ?? '—');
      case 'کارت/حساب مقصد':
        return r.destCard != null ? '•••• ${r.destCard!.substring(r.destCard!.length - 4)}' : (r.destAccount ?? '—');
      default:
        return '—';
    }
  }

  String _money(int v) {
    final s = v.toString();
    final b = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
      b.write(s[i]);
    }
    return b.toString();
  }
}
