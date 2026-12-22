import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/database/app_database.dart';
import '../../core/accounting/accounting_repository.dart';
import '../../core/providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/persian_utils.dart';
import '../../core/utils/receipt_parser.dart';
import '../../core/widgets/common_widgets.dart';

/// فرم دو مرحله‌ای ثبت دریافت/پرداخت + پیست رسید بانکی
class TransactionFormScreen extends ConsumerStatefulWidget {
  final String type; // دریافت | پرداخت
  final String? projectId;
  final String? presetAmount;
  final String? category;
  const TransactionFormScreen({super.key, required this.type, this.projectId, this.presetAmount, this.category});

  @override
  ConsumerState<TransactionFormScreen> createState() => _TransactionFormScreenState();
}

class _TransactionFormScreenState extends ConsumerState<TransactionFormScreen> {
  int _step = 0;
  final _amount = TextEditingController();
  final _title = TextEditingController();
  final _person = TextEditingController();
  final _tracking = TextEditingController();
  final _desc = TextEditingController();
  final _date = TextEditingController(text: PersianUtils.todayJalali());
  String? _category;
  String? _projectId;
  String? _accountId;
  String _method = 'واریز';
  ParsedReceipt? _parsed;
  String? _receiptRaw;
  bool _saving = false;
  bool _duplicateWarning = false;

  final List<String> _incomeCats = ['دریافت از کارفرما', 'پیش‌پرداخت', 'دریافت مرحله‌ای', 'تسویه نهایی', 'سایر درآمدها'];
  final List<String> _expenseCats = ['حقوق و دستمزد', 'خرید ابزار', 'خرید قطعات', 'حمل‌ونقل', 'تعمیرات', 'هزینه اداری', 'هزینه پروژه', 'سایر هزینه‌ها'];

  bool get _isIncome => widget.type == 'دریافت';

  @override
  void initState() {
    super.initState();
    _projectId = widget.projectId;
    _category = widget.category ?? (_isIncome ? _incomeCats.first : _expenseCats.first);
    if (widget.presetAmount != null) _amount.text = widget.presetAmount!;
    _title.text = _isIncome ? 'دریافت وجه' : 'پرداخت هزینه';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('ثبت ${widget.type}'), bottom: PreferredSize(preferredSize: const Size.fromHeight(4), child: LinearProgressIndicator(value: (_step + 1) / 2, minHeight: 4))),
      body: Stepper(
        currentStep: _step,
        onStepContinue: () {
          if (_step == 0) {
            if ((int.tryParse(_amount.text.replaceAll(RegExp(r'\D'), '')) ?? 0) <= 0) {
              showAppSnack(context, 'مبلغ را وارد کنید', isError: true);
              return;
            }
            setState(() => _step = 1);
            _checkDuplicate();
          } else {
            _save();
          }
        },
        onStepCancel: () => setState(() => _step = _step > 0 ? _step - 1 : 0),
        controlsBuilder: (context, details) => Padding(
          padding: const EdgeInsets.only(top: 16),
          child: Row(children: [
            Expanded(
              child: SizedBox(
                height: 50,
                child: ElevatedButton(
                  onPressed: _saving ? null : details.onStepContinue,
                  child: _saving ? const CircularProgressIndicator(color: Colors.white) : Text(_step == 0 ? 'مرحله بعد' : 'ثبت نهایی'),
                ),
              ),
            ),
            const SizedBox(width: 10),
            if (_step > 0) TextButton(onPressed: details.onStepCancel, child: const Text('بازگشت')),
          ]),
        ),
        steps: [
          Step(
            title: const Text('اطلاعات اصلی'),
            isActive: _step >= 0,
            content: Column(children: [
              _ReceiptPasteCard(onPaste: _pasteFromClipboard, onManualParse: _openManualParse),
              const SizedBox(height: 12),
              TextField(
                controller: _amount,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(labelText: 'مبلغ (تومان) *', prefixIcon: const Icon(Icons.payments_outlined), helperText: _amount.text.isEmpty ? null : PersianUtils.formatMoneyToman(int.tryParse(_amount.text.replaceAll(RegExp(r'\D'), '')) ?? 0)),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: _category,
                decoration: const InputDecoration(labelText: 'نوع ${"هزینه/درآمد"}'),
                items: (_isIncome ? _incomeCats : _expenseCats).map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
                onChanged: (v) => setState(() => _category = v),
              ),
              const SizedBox(height: 12),
              Consumer(builder: (c, ref, _) {
                final projects = ref.watch(projectsProvider);
                return projects.when(
                  data: (list) => DropdownButtonFormField<String>(
                    value: _projectId,
                    decoration: const InputDecoration(labelText: 'پروژه مرتبط'),
                    items: [
                      const DropdownMenuItem(value: null, child: Text('بدون پروژه')),
                      ...list.map((p) => DropdownMenuItem(value: p['id'] as String, child: Text(p['name'] as String))),
                    ],
                    onChanged: (v) => setState(() => _projectId = v),
                  ),
                  loading: () => const LinearProgressIndicator(),
                  error: (_, __) => const SizedBox.shrink(),
                );
              }),
              const SizedBox(height: 12),
              TextField(controller: _title, decoration: const InputDecoration(labelText: 'عنوان تراکنش')),
            ]),
          ),
          Step(
            title: const Text('اطلاعات بیشتر'),
            isActive: _step >= 1,
            content: Column(children: [
              if (_duplicateWarning)
                Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: AppColors.warning.withOpacity(0.12), borderRadius: BorderRadius.circular(12), border: Border.all(color: AppColors.warning.withOpacity(0.3))),
                  child: Row(children: [
                    const Icon(Icons.warning_amber, color: AppColors.warning),
                    const SizedBox(width: 8),
                    const Expanded(child: Text('تراکنش مشابهی قبلاً ثبت شده است — بررسی کنید', style: TextStyle(fontSize: 12))),
                  ]),
                ),
              Consumer(builder: (c, ref, _) {
                final accounts = ref.watch(accountsProvider);
                return accounts.when(
                  data: (list) => DropdownButtonFormField<String>(
                    value: _accountId,
                    decoration: InputDecoration(labelText: _isIncome ? 'حساب مقصد *' : 'حساب پرداخت‌کننده *'),
                    items: list.map((a) => DropdownMenuItem(value: a['id'] as String, child: Text('${a['bank_name']} — ${a['title']}${(a['last4'] as String?)?.isNotEmpty == true ? ' (${a['last4']})' : ''}'))).toList(),
                    onChanged: (v) => setState(() => _accountId = v),
                  ),
                  loading: () => const LinearProgressIndicator(),
                  error: (_, __) => const SizedBox.shrink(),
                );
              }),
              const SizedBox(height: 12),
              TextField(controller: _person, decoration: InputDecoration(labelText: _isIncome ? 'نام پرداخت‌کننده' : 'دریافت‌کننده / فروشنده')),
              const SizedBox(height: 12),
              TextField(controller: _tracking, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'شماره پیگیری')),
              const SizedBox(height: 12),
              TextField(controller: _date, decoration: const InputDecoration(labelText: 'تاریخ (شمسی)', prefixIcon: Icon(Icons.calendar_today))),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: _method,
                decoration: const InputDecoration(labelText: 'روش پرداخت'),
                items: ['واریز', 'کارت به کارت', 'نقدی', 'چک', 'پایا', 'ساتنا'].map((m) => DropdownMenuItem(value: m, child: Text(m))).toList(),
                onChanged: (v) => setState(() => _method = v ?? _method),
              ),
              const SizedBox(height: 12),
              TextField(controller: _desc, maxLines: 2, decoration: const InputDecoration(labelText: 'توضیحات')),
              const SizedBox(height: 16),
              GlassCard(
                gradient: _isIncome ? AppColors.successGradient : AppColors.dangerGradient,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('خلاصه تراکنش', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  Text('${widget.type}: ${PersianUtils.formatMoneyToman(int.tryParse(_amount.text.replaceAll(RegExp(r'\D'), '')) ?? 0)}', style: const TextStyle(color: Colors.white)),
                  Text('دسته: $_category', style: const TextStyle(color: Colors.white70, fontSize: 12)),
                  if (_parsed?.trackingNumber != null) Text('پیگیری: ${PersianUtils.toFa(_parsed!.trackingNumber!)}', style: const TextStyle(color: Colors.white70, fontSize: 12)),
                ]),
              ),
            ]),
          ),
        ],
      ),
    );
  }

  Future<void> _pasteFromClipboard() async {
    try {
      final data = await Clipboard.getData(Clipboard.kTextPlain);
      final text = data?.text ?? '';
      if (text.trim().isEmpty) {
        if (mounted) showAppSnack(context, 'کلیپ‌بورد خالی است', isError: true);
        return;
      }
      _applyParsed(text);
    } catch (e) {
      if (mounted) showAppSnack(context, 'خطا در خواندن کلیپ‌بورد: $e', isError: true);
    }
  }

  void _openManualParse() {
    final ctrl = TextEditingController();
    showDialog(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('متن رسید را وارد کنید'),
        content: TextField(controller: ctrl, maxLines: 6, decoration: const InputDecoration(hintText: 'متن رسید بانکی را اینجا بچسبانید...')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('انصراف')),
          ElevatedButton(onPressed: () { final t = ctrl.text; Navigator.pop(c); _applyParsed(t); }, child: const Text('تحلیل')),
        ],
      ),
    );
  }

  void _applyParsed(String text) {
    final r = ReceiptParser.parse(text);
    setState(() {
      _parsed = r;
      _receiptRaw = text;
      if (r.amount != null) _amount.text = r.amount.toString();
      if (r.trackingNumber != null) _tracking.text = r.trackingNumber!;
      if (r.date != null) _date.text = r.date!;
      if (r.description != null) _desc.text = r.description!;
      if (_isIncome && r.sourceName != null) _person.text = r.sourceName!;
      if (!_isIncome && r.destName != null) _person.text = r.destName!;
    });
    // تشخیص خودکار حساب
    _autoMatchAccount(r);
    if (mounted) {
      showModalBottomSheet(
        context: context,
        showDragHandle: true,
        builder: (c) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('نتیجه تحلیل رسید', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              const SizedBox(height: 12),
              _parsedRow('مبلغ', r.amount != null ? PersianUtils.formatMoneyToman(r.amount!) : 'شناسایی نشد'),
              _parsedRow('تاریخ', r.date ?? 'شناسایی نشد'),
              _parsedRow('ساعت', r.time ?? '-'),
              _parsedRow('پیگیری', r.trackingNumber != null ? PersianUtils.toFa(r.trackingNumber!) : 'شناسایی نشد'),
              _parsedRow('بانک', r.bankName ?? '-'),
              _parsedRow('نوع', r.transactionType ?? '-'),
              if (r.sourceCard != null) _parsedRow('کارت مبدأ', '•••• ${r.sourceCard!.substring(r.sourceCard!.length - 4)}'),
              if (r.destCard != null) _parsedRow('کارت مقصد', '•••• ${r.destCard!.substring(r.destCard!.length - 4)}'),
              const SizedBox(height: 8),
              LinearProgressIndicator(value: r.confidence.clamp(0, 1), minHeight: 6, backgroundColor: Colors.grey.shade200),
              Text('اطمینان تحلیل: ${PersianUtils.percentText(r.confidence * 100)}', style: const TextStyle(fontSize: 11)),
              if (r.warnings.isNotEmpty) ...[
                const SizedBox(height: 8),
                ...r.warnings.map((w) => Text('• $w', style: const TextStyle(fontSize: 11, color: AppColors.warning))),
              ],
              const SizedBox(height: 12),
              SizedBox(width: double.infinity, height: 46, child: ElevatedButton(onPressed: () => Navigator.pop(c), child: const Text('تأیید و ادامه ویرایش'))),
            ]),
          ),
        ),
      );
    }
  }

  Widget _parsedRow(String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text(label, style: TextStyle(fontSize: 12, color: Colors.grey.shade600)), Text(value, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600))]),
      );

  Future<void> _autoMatchAccount(ParsedReceipt r) async {
    final accounts = await AppDatabase.query('accounts');
    String? matched;
    if (_isIncome) {
      matched = AccountMatcher.matchByCard(r.destCard, accounts) ?? AccountMatcher.matchByAccount(r.destAccount, accounts);
      if (matched == null && r.sourceCard != null) matched = null; // مبدأ مال دیگری است
    } else {
      matched = AccountMatcher.matchByCard(r.sourceCard, accounts) ?? AccountMatcher.matchByAccount(r.sourceAccount, accounts);
    }
    if (matched != null && mounted) setState(() => _accountId = matched);
  }

  Future<void> _checkDuplicate() async {
    final amount = int.tryParse(_amount.text.replaceAll(RegExp(r'\D'), '')) ?? 0;
    if (amount <= 0) return;
    final rows = await AppDatabase.query('transactions', where: 'amount = ?', whereArgs: [amount], limit: 5);
    var dup = false;
    for (final row in rows) {
      final sameTracking = _tracking.text.isNotEmpty && row['tracking_number'] == _tracking.text;
      final sameDate = (row['date'] as String?)?.substring(0, 10) == DateTime.now().toIso8601String().substring(0, 10);
      if (sameTracking || sameDate) dup = true;
    }
    if (mounted) setState(() => _duplicateWarning = dup);
  }

  Future<void> _save() async {
    final amount = int.tryParse(_amount.text.replaceAll(RegExp(r'\D'), '')) ?? 0;
    if (amount <= 0) {
      showAppSnack(context, 'مبلغ نامعتبر است', isError: true);
      return;
    }
    if (_accountId == null) {
      showAppSnack(context, 'حساب را انتخاب کنید', isError: true);
      return;
    }
    if (_duplicateWarning) {
      final ok = await showConfirmDialog(context, 'تراکنش تکراری؟', 'تراکنش مشابهی ثبت شده است. آیا مطمئنید که این تراکنش جدید است؟');
      if (!ok) return;
    }
    setState(() => _saving = true);
    try {
      DateTime parsedDate;
      try {
        parsedDate = PersianUtils.parseJalali(_date.text);
      } catch (_) {
        parsedDate = DateTime.now();
      }
      final now = DateTime.now().toIso8601String();
      await AppDatabase.insert('transactions', {
        'id': uid('tx'),
        'type': widget.type,
        'title': _title.text.trim().isEmpty ? widget.type : _title.text.trim(),
        'amount': amount,
        'date': parsedDate.toIso8601String(),
        'time': PersianUtils.formatTime(DateTime.now()),
        'account_id': _accountId,
        'to_account_id': null,
        'project_id': _projectId,
        'person_name': _person.text.trim(),
        'category': _category,
        'method': _method,
        'tracking_number': _tracking.text.trim(),
        'reference_number': _parsed?.referenceNumber,
        'description': _desc.text.trim(),
        'receipt_text': _receiptRaw,
        'receipt_path': null,
        'is_duplicate_check': _duplicateWarning ? 1 : 0,
        'created_at': now,
        'updated_at': now,
      });
      await AppDatabase.logAudit('transaction', null, 'create', '${widget.type} ${amount}');
      ref.invalidate(transactionsProvider);
      ref.invalidate(accountingProvider);
      ref.invalidate(incomeExpenseProvider);
      ref.invalidate(totalBalanceProvider);
      ref.invalidate(dashboardStatsProvider);
      if (mounted) {
        showAppSnack(context, 'تراکنش ثبت شد');
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) showAppSnack(context, 'خطا در ثبت: $e', isError: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
}

class _ReceiptPasteCard extends StatelessWidget {
  final VoidCallback onPaste;
  final VoidCallback onManualParse;
  const _ReceiptPasteCard({required this.onPaste, required this.onManualParse});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: [AppColors.primary.withOpacity(0.9), AppColors.secondary.withOpacity(0.85)], begin: Alignment.topRight, end: Alignment.bottomLeft),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [BoxShadow(color: AppColors.primary.withOpacity(0.3), blurRadius: 16, offset: const Offset(0, 6))],
      ),
      child: Column(children: [
        Row(children: [
          Container(padding: const EdgeInsets.all(10), decoration: BoxDecoration(color: Colors.white.withOpacity(0.2), borderRadius: BorderRadius.circular(14)), child: const Icon(Icons.content_paste, color: Colors.white)),
          const SizedBox(width: 12),
          const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('پیست متن رسید بانکی', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15)),
            Text('متن رسید را کپی کنید و اینجا بچسبانید', style: TextStyle(color: Colors.white70, fontSize: 11)),
          ])),
        ]),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(
            child: SizedBox(
              height: 44,
              child: ElevatedButton.icon(
                onPressed: onPaste,
                style: ElevatedButton.styleFrom(backgroundColor: Colors.white, foregroundColor: AppColors.primary),
                icon: const Icon(Icons.content_paste_go, size: 18),
                label: const Text('Paste'),
              ),
            ),
          ),
          const SizedBox(width: 8),
          IconButton(onPressed: onManualParse, style: IconButton.styleFrom(backgroundColor: Colors.white.withOpacity(0.2)), icon: const Icon(Icons.keyboard, color: Colors.white)),
        ]),
      ]),
    );
  }
}

/// صفحه اختصاصی پیست رسید
class ReceiptPasteScreen extends StatelessWidget {
  const ReceiptPasteScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('ورود سریع از رسید بانکی')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        GlassCard(
          gradient: AppColors.primaryGradient,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Row(children: [
              Icon(Icons.account_balance, color: Colors.white, size: 28),
              SizedBox(width: 10),
              Text('پیست متن رسید بانکی', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
            ]),
            const SizedBox(height: 8),
            const Text('وارد اپلیکیشن بانک شوید، متن رسید تراکنش را کپی کنید و به اینجا برگردید.', style: TextStyle(color: Colors.white70, fontSize: 12)),
            const SizedBox(height: 14),
            SizedBox(width: double.infinity, height: 46, child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(backgroundColor: Colors.white, foregroundColor: AppColors.primary),
              onPressed: () async {
                final data = await Clipboard.getData(Clipboard.kTextPlain);
                if (data == null || (data.text ?? '').trim().isEmpty) {
                  if (context.mounted) showAppSnack(context, 'کلیپ‌بورد خالی است', isError: true);
                  return;
                }
                if (context.mounted) _showParsed(context, data.text!);
              },
              icon: const Icon(Icons.content_paste_go),
              label: const Text('Paste'),
            )),
          ]),
        ),
        const SizedBox(height: 16),
        const Text('یا متن را دستی وارد کنید', style: TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        _ManualTextCard(),
        const SizedBox(height: 16),
        GlassCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [const Icon(Icons.info_outline, size: 18, color: AppColors.secondary), const SizedBox(width: 6), const Text('راهنما', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13))]),
          const SizedBox(height: 8),
          const Text('این قابلیت کاملاً آفلاین کار می‌کند. مبلغ، تاریخ، شماره پیگیری و چهار رقم پایانی کارت از متن استخراج می‌شود و حساب‌های ثبت‌شده به‌صورت خودکار پیشنهاد می‌شوند. ثبت نهایی فقط با تأیید شما انجام می‌شود.', style: TextStyle(fontSize: 12)),
        ])),
      ]),
    );
  }

  static void _showParsed(BuildContext context, String text) {
    final r = ReceiptParser.parse(text);
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('نتیجه استخراج', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            const SizedBox(height: 10),
            Text('مبلغ: ${r.amount != null ? PersianUtils.formatMoneyToman(r.amount!) : "شناسایی نشد"}'),
            Text('تاریخ: ${r.date ?? "-"}   ساعت: ${r.time ?? "-"}'),
            Text('پیگیری: ${r.trackingNumber != null ? PersianUtils.toFa(r.trackingNumber!) : "-"}'),
            Text('بانک: ${r.bankName ?? "-"}'),
            Text('اطمینان: ${PersianUtils.percentText(r.confidence * 100)}'),
            const SizedBox(height: 12),
            SizedBox(width: double.infinity, height: 46, child: ElevatedButton(
              onPressed: () {
                Navigator.pop(c);
                Navigator.push(context, MaterialPageRoute(builder: (_) => TransactionFormScreen(type: r.transactionType == 'پرداخت' ? 'پرداخت' : 'دریافت', presetAmount: r.amount?.toString(), category: r.description)));
              },
              child: const Text('ثبت تراکنش با این اطلاعات'),
            )),
          ]),
        ),
      ),
    );
  }
}

class _ManualTextCard extends StatefulWidget {
  @override
  State<_ManualTextCard> createState() => _ManualTextCardState();
}

class _ManualTextCardState extends State<_ManualTextCard> {
  final _ctrl = TextEditingController();
  @override
  Widget build(BuildContext context) {
    return GlassCard(child: Column(children: [
      TextField(controller: _ctrl, maxLines: 4, decoration: const InputDecoration(hintText: 'مثال:\nمبلغ: 15,000,000 تومان\nتاریخ: 1405/09/28\nشماره پیگیری: 87654321')),
      const SizedBox(height: 10),
      SizedBox(width: double.infinity, height: 44, child: ElevatedButton(onPressed: () => ReceiptPasteScreen._showParsed(context, _ctrl.text), child: const Text('تحلیل متن'))),
    ]));
  }
}
