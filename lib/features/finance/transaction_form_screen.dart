import '../../core/utils/money_input.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/database/activity_log.dart';
import '../../core/database/app_database.dart';
import '../../core/help/help_content.dart';
import '../../core/help/help_widgets.dart';
import '../../core/accounting/accounting_repository.dart';
import '../../core/providers.dart';
import '../../core/settings/app_sounds.dart';
import '../../core/settings/money_visibility.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/integrity_rules.dart';
import '../../core/utils/persian_utils.dart';
import '../../core/utils/receipt_parser.dart';
import '../../core/widgets/common_widgets.dart';
import '../../core/widgets/search_select.dart';
import '../../core/widgets/receipt_import.dart';

/// فرم دو مرحله‌ای ثبت دریافت/پرداخت + پیست رسید بانکی
class TransactionFormScreen extends ConsumerStatefulWidget {
  final String type; // دریافت | پرداخت
  final String? projectId;
  final String? presetAmount;
  final String? category;

  /// اگر از داخل پروفایل کارمند باز شود، همان کارمند از پیش انتخاب است
  final String? employeeId;
  final String? personName;

  const TransactionFormScreen({
    super.key,
    required this.type,
    this.projectId,
    this.presetAmount,
    this.category,
    this.employeeId,
    this.personName,
  });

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
  String? _employeeId;
  String _method = 'واریز';
  ParsedReceipt? _parsed;
  String? _receiptRaw;
  String? _receiptPath;
  String? _typeHint;
  bool _saving = false;
  bool _duplicateWarning = false;

  final List<String> _incomeCats = ['دریافت از کارفرما', 'پیش‌پرداخت', 'دریافت مرحله‌ای', 'تسویه نهایی', 'سایر درآمدها'];
  final List<String> _expenseCats = ['حقوق و دستمزد', 'خرید ابزار', 'خرید قطعات', 'حمل‌ونقل', 'تعمیرات', 'هزینه اداری', 'هزینه پروژه', 'سایر هزینه‌ها'];

  bool get _isIncome => widget.type == 'دریافت';

  @override
  void initState() {
    super.initState();
    _projectId = widget.projectId;
    _employeeId = widget.employeeId;
    if (widget.personName != null && widget.personName!.trim().isNotEmpty) {
      _person.text = widget.personName!.trim();
    }
    _category = widget.category ?? (_isIncome ? _incomeCats.first : _expenseCats.first);
    if (widget.presetAmount != null) _amount.text = widget.presetAmount!;
    _title.text = _isIncome ? 'دریافت وجه' : 'پرداخت هزینه';
  }

  @override
  Widget build(BuildContext context) {
    return MoneyScope(child: Scaffold(
      appBar: AppBar(
        title: Text('ثبت ${widget.type}'),
        actions: const [SectionHelpButton(sectionId: 'income_expense'), MoneyVisibilityButton()],
        bottom: PreferredSize(preferredSize: const Size.fromHeight(4), child: LinearProgressIndicator(value: (_step + 1) / 2, minHeight: 4)),
      ),
      body: Stepper(
        currentStep: _step,
        onStepContinue: () {
          if (_step == 0) {
            if ((parseMoney(_amount.text)) <= 0) {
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
              ReceiptImportBar(onImported: _applyImport),
              const SizedBox(height: 12),
              TextField(
                controller: _amount,
                keyboardType: TextInputType.number, inputFormatters: [MoneyInputFormatter()],
                decoration: InputDecoration(
                  labelText: 'مبلغ (تومان) *',
                  prefixIcon: const Icon(Icons.payments_outlined),
                  suffixIcon: const FieldHelpIcon(content: HelpBook.transactionAmount),
                  helperText: _amount.text.isEmpty ? null : PersianUtils.formatMoneyToman(parseMoney(_amount.text)),
                ),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: _category,
                decoration: const InputDecoration(labelText: 'نوع ${"هزینه/درآمد"}'),
                items: (_isIncome ? _incomeCats : _expenseCats).map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
                onChanged: (v) => setState(() {
                  _category = v;
                  // حقوق، هزینهٔ پروژه نیست — پروژهٔ مرتبط پاک می‌شود
                  if (v == 'حقوق و دستمزد') _projectId = null;
                }),
              ),
              const SizedBox(height: 12),
              if (_category == 'حقوق و دستمزد')
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Icon(Icons.info_outline, size: 14, color: AppColors.info),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'پرداخت حقوق به پروژه نسبت داده نمی‌شود؛ دستمزد هر شیفت همان زمان در حساب و کتاب پروژهٔ خودش ثبت شده است.',
                      style: TextStyle(fontSize: 10, height: 1.6, color: AppColors.textMuted(Theme.of(context).brightness)),
                    ),
                  ),
                ])
              else
              Consumer(builder: (c, ref, _) {
                final projects = ref.watch(projectsProvider);
                return projects.when(
                  data: (list) => SearchSelectField(
                    label: 'پروژه مرتبط',
                    icon: Icons.apartment,
                    value: _projectId,
                    allowNone: true,
                    noneLabel: 'بدون پروژه',
                    searchHint: 'نام پروژه را تایپ کنید…',
                    options: searchOptionsFromRows(
                      list,
                      label: (p) => (p['name'] ?? '').toString(),
                      subtitle: (p) => (p['client_name'] ?? '').toString(),
                      keywords: (p) => '${p['code'] ?? ''} ${p['city'] ?? ''}',
                      dimmed: (p) => p['status'] != null && p['status'] != 'فعال',
                    ),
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
                  data: (list) => Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        value: _accountId,
                        isExpanded: true,
                        decoration: InputDecoration(labelText: _isIncome ? 'حساب مقصد *' : 'حساب پرداخت‌کننده *'),
                        items: list.map((a) => DropdownMenuItem(value: a['id'] as String, child: Text('${a['bank_name']} — ${a['title']}${(a['last4'] as String?)?.isNotEmpty == true ? ' (${a['last4']})' : ''}'))).toList(),
                        onChanged: (v) => setState(() => _accountId = v),
                      ),
                    ),
                    const Padding(padding: EdgeInsets.only(bottom: 6), child: FieldHelpIcon(content: HelpBook.transactionAccount)),
                  ]),
                  loading: () => const LinearProgressIndicator(),
                  error: (_, __) => const SizedBox.shrink(),
                );
              }),
              const SizedBox(height: 12),
              if (!_isIncome && _category != 'حقوق و دستمزد')
                Consumer(builder: (c, refP, _) {
                  final emps = refP.watch(employeesProvider);
                  return emps.when(
                    data: (list) {
                      final active = list.where((e) => e['status'] == 'فعال').toList();
                      return SearchSelectField(
                        label: 'شخص مرتبط با این هزینه (اختیاری)',
                        icon: Icons.person_outline,
                        value: _employeeId,
                        allowNone: true,
                        noneLabel: 'بدون شخص (هزینهٔ عمومی)',
                        searchHint: 'نام کارمند را تایپ کنید…',
                        options: searchOptionsFromRows(
                          active,
                          label: (e) => '${e['first_name']} ${e['last_name']}',
                          subtitle: (e) => (e['position'] ?? e['specialty'] ?? '').toString(),
                          keywords: (e) => '${e['mobile'] ?? ''}',
                        ),
                        onChanged: (v) => setState(() {
                          _employeeId = v;
                          if (v != null) {
                            final e = active.firstWhere((x) => x['id'] == v);
                            if (_person.text.trim().isEmpty) _person.text = '${e['first_name']} ${e['last_name']}';
                          }
                        }),
                      );
                    },
                    loading: () => const LinearProgressIndicator(),
                    error: (_, __) => const SizedBox.shrink(),
                  );
                }),
              if (!_isIncome && _category == 'حقوق و دستمزد')
                Consumer(builder: (c, refE, _) {
                  final emps = refE.watch(employeesProvider);
                  return emps.when(
                    data: (list) {
                      final active = list.where((e) => e['status'] == 'فعال').toList();
                      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        SearchSelectField(
                          label: 'کارمند دریافت‌کننده حقوق',
                          icon: Icons.badge_outlined,
                          value: _employeeId,
                          allowNone: true,
                          noneLabel: 'خارج از کارکنان (شخص دیگر)',
                          searchHint: 'نام کارمند را تایپ کنید…',
                          options: searchOptionsFromRows(
                            active,
                            label: (e) => '${e['first_name']} ${e['last_name']}',
                            subtitle: (e) => (e['position'] ?? e['specialty'] ?? '').toString(),
                            keywords: (e) => '${e['mobile'] ?? ''}',
                          ),
                          onChanged: (v) => setState(() {
                            _employeeId = v;
                            if (v != null) {
                              final e = active.firstWhere((x) => x['id'] == v);
                              _person.text = '${e['first_name']} ${e['last_name']}';
                              _title.text = 'پرداخت حقوق ${e['first_name']} ${e['last_name']}';
                            }
                          }),
                        ),
                        if (active.isEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text('کارمند فعالی ثبت نشده — می‌توانید «خارج از کارکنان» را انتخاب کنید',
                                style: TextStyle(fontSize: 10, color: AppColors.textMuted(Theme.of(context).brightness))),
                          ),
                        const SizedBox(height: 12),
                      ]);
                    },
                    loading: () => const LinearProgressIndicator(),
                    error: (_, __) => const SizedBox.shrink(),
                  );
                }),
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
                  Text('${widget.type}: ${PersianUtils.formatMoneyToman(parseMoney(_amount.text))}', style: const TextStyle(color: Colors.white)),
                  Text('دسته: $_category', style: const TextStyle(color: Colors.white70, fontSize: 12)),
                  if (_parsed?.trackingNumber != null) Text('پیگیری: ${PersianUtils.toFa(_parsed!.trackingNumber!)}', style: const TextStyle(color: Colors.white70, fontSize: 12)),
                ]),
              ),
            ]),
          ),
        ],
      ),
    ));
  }

  /// اعمال نتیجه ورود رسید (متن/تصویر) در فیلدهای فرم
  void _applyImport(ReceiptImportResult res) {
    final r = res.parsed;
    if (r == null) {
      setState(() {
        if (res.imagePath != null) _receiptPath = res.imagePath;
        if ((res.rawText ?? '').trim().isNotEmpty) _receiptRaw = res.rawText;
      });
      if (mounted) showAppSnack(context, 'تصویر رسید ذخیره شد؛ مبلغ و تاریخ را دستی وارد کنید');
      return;
    }
    setState(() {
      if (res.imagePath != null) _receiptPath = res.imagePath;
      if ((res.rawText ?? '').trim().isNotEmpty) _receiptRaw = res.rawText;
      _parsed = r;
      if (r.amount != null) _amount.text = r.amount!.toString();
      if (r.trackingNumber != null) _tracking.text = r.trackingNumber!;
      if (r.date != null) _date.text = r.date!;
      if ((r.description ?? '').isNotEmpty) _desc.text = r.description!;
      if (_isIncome) {
        final name = r.sourceName ?? r.destName;
        if (name != null) _person.text = name;
      } else {
        final name = r.destName ?? r.sourceName;
        if (name != null) _person.text = name;
      }
      if (r.transactionType == 'دریافت' && !_isIncome) {
        // نوع رسید با فرم هم‌خوان نیست
        _typeHint = 'توجه: این رسید «دریافت» است اما فرم پرداخت باز است';
      }
    });
    _autoMatchAccount(r);
    if ((_typeHint ?? '').isNotEmpty && mounted) showAppSnack(context, _typeHint!);
    if (r.warnings.isNotEmpty && mounted) showAppSnack(context, r.warnings.first);
  }

  Future<void> _autoMatchAccount(ParsedReceipt r) async {
    final accounts = await AppDatabase.query('accounts');
    String? matched;
    if (_isIncome) {
      matched = AccountMatcher.matchByCard(r.destCard, accounts) ?? AccountMatcher.matchByAccount(r.destAccount, accounts);
    } else {
      matched = AccountMatcher.matchByCard(r.sourceCard, accounts) ?? AccountMatcher.matchByAccount(r.sourceAccount, accounts);
    }
    if (matched != null && mounted) setState(() => _accountId = matched);
  }

  Future<void> _checkDuplicate() async {
    final amount = IntegrityRules.parseAmount(_amount.text);
    if (amount <= 0) return;
    final rows = await AppDatabase.query('transactions', where: 'amount = ?', whereArgs: [amount], limit: 8);
    final titleText = _title.text.trim();
    final title = titleText.isEmpty ? _category : titleText;
    var dup = false;
    for (final row in rows) {
      // شمارهٔ پیگیری یکسان همیشه نشانهٔ تکرار است
      if (_tracking.text.trim().isNotEmpty && row['tracking_number'] == _tracking.text.trim()) {
        dup = true;
        break;
      }
      if (IntegrityRules.looksDuplicate(
        amount: amount,
        title: title,
        date: PersianUtils.parseJalaliSafe(_date.text),
        existingAmount: (row['amount'] as num?)?.toInt(),
        existingTitle: (row['title'] as String?) ?? (row['category'] as String?),
        existingDate: (row['date'] as String?),
      )) {
        dup = true;
        break;
      }
    }
    if (mounted) setState(() => _duplicateWarning = dup);
  }

  Future<void> _save() async {
    final amount = IntegrityRules.parseAmount(_amount.text);
    final amountError = IntegrityRules.validateAmount(amount);
    if (amountError != null) {
      showAppSnack(context, amountError, isError: true);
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
      final DateTime parsedDate;
      try {
        parsedDate = PersianUtils.parseJalali(_date.text);
      } catch (_) {
        setState(() => _saving = false);
        showAppSnack(context, 'تاریخ نامعتبر است — مثال: ۱۴۰۵/۱۰/۰۲', isError: true);
        return;
      }
      if (parsedDate.isAfter(DateTime.now().add(const Duration(days: 1)))) {
        setState(() => _saving = false);
        showAppSnack(context, 'تاریخ آینده مجاز نیست', isError: true);
        return;
      }
      final now = DateTime.now().toIso8601String();
      await AppDatabase.insert('transactions', {
        'id': uid('tx'),
        'type': widget.type,
        'title': _title.text.trim().isEmpty ? widget.type : _title.text.trim(),
        'amount': amount,
        'date': parsedDate.toIso8601String(),
        'time': (_parsed?.time != null && _parsed!.time!.isNotEmpty)
            ? _parsed!.time!
            : PersianUtils.formatTime(DateTime.now()),
        'account_id': _accountId,
        'to_account_id': null,
        // حقوق مال شخص است؛ هیچ‌وقت به پروژه نسبت داده نمی‌شود
        'project_id': _category == 'حقوق و دستمزد' ? null : _projectId,
        'person_name': _person.text.trim(),
        'category': _category,
        'method': _method,
        'tracking_number': _tracking.text.trim(),
        'reference_number': _parsed?.referenceNumber,
        'description': _desc.text.trim(),
        'receipt_text': _receiptRaw,
        'receipt_path': _receiptPath,
        'employee_id': _employeeId,
        'source': _employeeId == null ? null : (_category == 'حقوق و دستمزد' ? 'salary' : 'person_expense'),
        'is_duplicate_check': _duplicateWarning ? 1 : 0,
        'created_at': now,
        'updated_at': now,
      });
      await AppDatabase.logAudit('transaction', null, 'create', '${widget.type} ${amount}');
      await ActivityLog.add(
        entityType: 'transaction',
        entityId: _employeeId,
        employeeId: _employeeId,
        projectId: _category == 'حقوق و دستمزد' ? null : _projectId,
        action: _isIncome ? 'ثبت دریافتی' : (_category == 'حقوق و دستمزد' ? 'پرداخت حقوق' : 'ثبت هزینه'),
        after: PersianUtils.formatMoneyToman(amount),
        note: _title.text.trim(),
      );
      // صدا پس از درج قطعی سند: دریافتی / هزینه / حقوق
      await AppSounds.play(_isIncome ? AppSound.income : (_category == 'حقوق و دستمزد' ? AppSound.salary : AppSound.expense));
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
      await AppDatabase.logAudit('transaction', null, 'error', e.toString());
      if (mounted) showAppSnack(context, 'ثبت تراکنش انجام نشد؛ اتصال و اطلاعات را بررسی کنید و دوباره تلاش کنید', isError: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
}

class ReceiptPasteScreen extends StatelessWidget {
  const ReceiptPasteScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return MoneyScope(child: Scaffold(
      appBar: AppBar(title: const Text('ورود سریع از رسید بانکی'), actions: const [MoneyVisibilityButton()]),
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
    ));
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
