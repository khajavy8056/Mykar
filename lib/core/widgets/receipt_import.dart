import '../utils/error_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_colors.dart';
import '../utils/receipt_parser.dart';
import 'common_widgets.dart';

/// نتیجه ورود رسید
class ReceiptImportResult {
  final ParsedReceipt? parsed;
  final String? rawText;

  /// برای سازگاری با نسخه‌های قبلی (امکان ضمیمه تصویر حذف شده است)
  final String? imagePath;
  const ReceiptImportResult({this.parsed, this.rawText, this.imagePath});
}

/// نوار ابزار عمومی رسید — متن‌محور
/// دو روش: چسباندن مستقیم از کلیپ‌بورد، یا تایپ/ویرایش دستی متن رسید.
/// تصویر و دوربین حذف شده‌اند و تمام تمرکز روی خواندن دقیق متن است.
class ReceiptImportBar extends StatelessWidget {
  final ValueChanged<ReceiptImportResult> onImported;
  final String title;
  const ReceiptImportBar({super.key, required this.onImported, this.title = 'خواندن متن رسید'});

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    return GlassCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(gradient: AppColors.primaryGradient, borderRadius: BorderRadius.circular(12)),
            child: const Icon(Icons.receipt_long, color: Colors.white, size: 18),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
              Text('متن رسید بانک را کپی کنید و بچسبانید — مبلغ، تاریخ، پیگیری، کارت‌ها خودکار پر می‌شوند',
                  style: TextStyle(fontSize: 10, color: AppColors.textMuted(brightness))),
            ]),
          ),
        ]),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          height: 46,
          child: ElevatedButton.icon(
            onPressed: () => _fromClipboard(context),
            icon: const Icon(Icons.content_paste_go, size: 19),
            label: const Text('چسباندن متن رسید'),
          ),
        ),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(
            child: OutlinedButton.icon(
              onPressed: () => _manual(context),
              icon: const Icon(Icons.keyboard_alt_outlined, size: 17),
              label: const Text('ورود دستی متن', style: TextStyle(fontSize: 11)),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: OutlinedButton.icon(
              onPressed: () => _sampleHelp(context),
              icon: const Icon(Icons.help_outline, size: 17),
              label: const Text('راهنما', style: TextStyle(fontSize: 11)),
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
        if (context.mounted) showAppSnack(context, 'کلیپ‌بورد خالی است — ابتدا متن رسید را کپی کنید', isError: true);
        return;
      }
      if (context.mounted) await _preview(context, rawText: text);
    } catch (e) {
      if (context.mounted) showAppSnack(context, friendlyError(e, action: 'خواندن کلیپ‌بورد'), isError: true);
    }
  }

  Future<void> _manual(BuildContext context) => _preview(context, rawText: '');

  Future<void> _sampleHelp(BuildContext context) async {
    await showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
          child: Column(mainAxisAlignment: MainAxisAlignment.start, crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('چه متنی خوانده می‌شود؟', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.primary.withOpacity(0.06),
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Text(
                'مبلغ : ۱۰۰٬۰۰۰٬۰۰۰ ریال\n'
                'زمان : سه‌شنبه، ۱ دی ۱۴۰۵ ۲۲:۵۸\n'
                'واریز به کارت : ۶۲۱۹ ۸۶۱۹ ۱۹۸۷ ۹۵۴۳\n'
                'شماره پیگیری : ۹۴۹۰۷۶\n'
                'شماره مرجع : ۶۳۵۶۲۲۹۴۹۰۷۶',
                style: TextStyle(fontSize: 12, height: 1.9),
                textDirection: TextDirection.rtl,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'هر خطی که «برچسب + دونقطه + مقدار» داشته باشد خوانده می‌شود؛ لازم نیست ترتیب خاصی رعایت شود. '
              'مبلغ از تومان/ریال تشخیص داده می‌شود، تاریخ شمسی با نام ماه (۱ دی ۱۴۰۵) هم پشتیبانی می‌شود و شماره کارت هرگز مبلغ محسوب نمی‌شود.',
              style: TextStyle(fontSize: 11, color: AppColors.textSecondary(Theme.of(c).brightness), height: 1.7),
            ),
          ]),
        ),
      ),
    );
  }

  /// پیش‌نمایش: وضعیت هر فیلد با علامت سبز/خنثی + متن قابل ویرایش
  Future<void> _preview(BuildContext context, {String? rawText}) async {
    var currentText = rawText ?? '';
    var currentParsed = ReceiptParser.parse(currentText);
    final textCtrl = TextEditingController(text: currentText);

    final result = await showModalBottomSheet<ReceiptImportResult>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (c) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(c).viewInsets.bottom),
        child: StatefulBuilder(builder: (c, setState) {
          final brightness = Theme.of(c).brightness;
          return SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('پیش‌نمایش اطلاعات رسید', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                const SizedBox(height: 4),
                Text('فیلدهای دارای علامت سبز از متن رسید خوانده شده‌اند؛ بقیه را خودتان تکمیل کنید.',
                    style: TextStyle(fontSize: 10, color: AppColors.textMuted(brightness))),
                const SizedBox(height: 10),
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
                  maxLines: 7,
                  textDirection: TextDirection.rtl,
                  decoration: const InputDecoration(
                    labelText: 'متن رسید',
                    hintText: 'مبلغ : …\nتاریخ : …\nشماره پیگیری : …',
                    alignLabelWithHint: true,
                  ),
                  onChanged: (v) => setState(() {
                    currentText = v;
                    currentParsed = ReceiptParser.parse(v);
                  }),
                ),
                if (currentParsed.warnings.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Row(children: [
                    const Icon(Icons.info_outline, size: 14, color: AppColors.warning),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(currentParsed.warnings.first,
                          style: TextStyle(fontSize: 10, color: AppColors.textMuted(brightness))),
                    ),
                  ]),
                ],
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: ElevatedButton.icon(
                    onPressed: () {
                      if (currentText.trim().isEmpty) {
                        showAppSnack(c, 'متنی برای اعمال وجود ندارد', isError: true);
                        return;
                      }
                      Navigator.pop(c, ReceiptImportResult(parsed: currentParsed, rawText: currentText));
                    },
                    icon: const Icon(Icons.check),
                    label: const Text('اعمال در فرم'),
                  ),
                ),
              ]),
            ),
          );
        }),
      ),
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
        return r.sourceCard != null ? _maskCard(r.sourceCard!) : (r.sourceAccount ?? '—');
      case 'کارت/حساب مقصد':
        return r.destCard != null ? _maskCard(r.destCard!) : (r.destAccount ?? '—');
      default:
        return '—';
    }
  }

  String _maskCard(String card) {
    if (card.length < 8) return card;
    return '${card.substring(0, 4)} •••• •••• ${card.substring(card.length - 4)}';
  }
}

/// نگه‌دارندهٔ رسید یک فرم — متن خام و مسیر تصویر
///
/// همهٔ مسیرهایی که پول جابه‌جا می‌کنند (دریافت، هزینه، انتقال، واریز حقوق،
/// خرید ابزار، خرید کالا، تعمیر و وصول چک) از همین کلاس استفاده می‌کنند تا
/// رسید به یک شکل ذخیره و نمایش داده شود.
class ReceiptCapture {
  String? rawText;
  String? imagePath;
  ParsedReceipt? parsed;

  bool get hasReceipt => (rawText ?? '').trim().isNotEmpty || (imagePath ?? '').isNotEmpty;

  /// خلاصهٔ یک‌خطی برای نمایش در فرم
  String get summary {
    if (!hasReceipt) return 'رسیدی پیوست نشده';
    final t = (rawText ?? '').trim().replaceAll(RegExp(r'\s+'), ' ');
    return t.isEmpty ? 'تصویر رسید پیوست شده' : t;
  }

  void apply(ReceiptImportResult res) {
    final text = (res.rawText ?? '').trim();
    if (text.isNotEmpty) rawText = text;
    if ((res.imagePath ?? '').isNotEmpty) imagePath = res.imagePath;
    if (res.parsed != null) parsed = res.parsed;
  }

  void clear() {
    rawText = null;
    imagePath = null;
    parsed = null;
  }

  /// ستون‌های آماده برای درج در `transactions` یا `salary_payments`
  Map<String, dynamic> get columns => {
        'receipt_text': rawText,
        'receipt_path': imagePath,
      };
}
