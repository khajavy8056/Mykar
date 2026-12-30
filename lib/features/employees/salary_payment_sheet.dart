import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/accounting/accounting_repository.dart';
import '../../core/accounting/wage_rounding.dart';
import '../../core/help/help_content.dart';
import '../../core/help/help_widgets.dart';
import '../../core/database/activity_log.dart';
import '../../core/database/app_database.dart';
import '../../core/providers.dart';
import '../../core/settings/app_sounds.dart';
import '../../core/settings/money_visibility.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/error_text.dart';
import '../../core/utils/integrity_rules.dart';
import '../../core/utils/money_input.dart';
import '../../core/utils/persian_utils.dart';
import '../../core/utils/receipt_parser.dart';
import '../../core/widgets/common_widgets.dart';
import '../../core/widgets/receipt_import.dart';

/// فرم «واریز حقوق/دستمزد» — از پروفایل خود کارمند باز می‌شود.
///
/// تصمیم محصول (۱.۸): دورهٔ حقوق و «محاسبهٔ قطعی» حذف شدند؛ تنها چیزی که
/// ثبت می‌شود یک واریزی است با مبلغ، حساب، **ساعت و دقیقهٔ واریز** (قابل ویرایش)
/// و **ساعت و دقیقهٔ ثبت** (خودکار). هر دو در پروفایل جدا نمایش داده می‌شوند.
///
/// تصمیم محصول (۱.۱۵.۳): در پرداخت حقوق **پروژه انتخاب نمی‌شود**؛ حقوق مال
/// خودِ شخص است. هزینهٔ دستمزد هر شیفت همان لحظهٔ ثبت کارکرد روی همان پروژه
/// در حساب و کتاب پروژه ثبت می‌شود و این پرداخت تنها بدهی کارمند را تسویه
/// می‌کند (سند نقدی: بانک ← بدهی کارمند).
Future<void> showSalaryPaymentSheet(
  BuildContext context,
  WidgetRef? ref,
  Map<String, dynamic> e,
  int balance, {
  String? fixedEmployeeId,
}) async {
  // مبلغ پیشنهادی = ماندهٔ کارمند، گردشده به نزدیک‌ترین ۵۰ هزار تومان
  final suggested = balance > 0 ? WageRounding.round(balance) : 0;
  final amount = TextEditingController(text: suggested > 0 ? moneyFieldText(suggested) : '');
  final tracking = TextEditingController();
  final desc = TextEditingController();
  String? accountId;
  String? receiptRaw;
  String? receiptPath;
  final accounts = await AppDatabase.query('accounts');
  final selectedId = fixedEmployeeId ?? e['id'] as String?;
  // زمان واریز (قابل تنظیم) — پیش‌فرض همین لحظه
  final registeredAt = DateTime.now();
  var depositTime = TimeOfDay(hour: registeredAt.hour, minute: registeredAt.minute);
  if (!context.mounted) return;

  await showModalBottomSheet(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (c) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(c).viewInsets.bottom),
      child: StatefulBuilder(builder: (c, setState) => MoneyScope(child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(
                  child: Text('واریز حقوق / دستمزد — ${e['first_name']} ${e['last_name']}',
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                ),
                const MoneyVisibilityButton(size: 18),
              ]),
              Row(children: [
                Expanded(child: MoneyValue(balance, withToman: true, prefix: 'مانده فعلی: ', style: const TextStyle(fontSize: 12))),
                if (suggested > 0 && suggested != balance)
                  Text('پیشنهاد گردشده: ${PersianUtils.formatMoneyToman(suggested)}',
                      style: const TextStyle(fontSize: 10, color: AppColors.secondary)),
              ]),
              Text('پرداخت حقوق، تسویهٔ بدهی است و هزینهٔ جدید ایجاد نمی‌کند.',
                  style: TextStyle(fontSize: 10, color: AppColors.textMuted(Theme.of(c).brightness))),
              const SizedBox(height: 12),
              // رسید بانکی همان واریز — متن رسید را بچسبانید تا مبلغ، پیگیری،
              // تاریخ و حساب خودکار پر شوند و متن خام برای حسابرسی نگه داشته شود.
              ReceiptImportBar(
                title: 'چسباندن رسید واریز حقوق',
                onImported: (res) async {
                  final r = res.parsed;
                  final rawText = (res.rawText ?? '').trim();
                  setState(() {
                    if (rawText.isNotEmpty) receiptRaw = rawText;
                    if (res.imagePath != null) receiptPath = res.imagePath;
                    if (r != null) {
                      if (r.amount != null && r.amount! > 0) {
                        amount.text = moneyFieldText(WageRounding.round(r.amount!));
                      }
                      if ((r.trackingNumber ?? '').isNotEmpty) tracking.text = r.trackingNumber!;
                      if ((r.description ?? '').isNotEmpty) desc.text = r.description!;
                    }
                  });
                  if (r != null) {
                    // حساب پرداخت‌کننده از کارت/حساب مبدأ رسید
                    final matched = AccountMatcher.matchByCard(r.sourceCard, accounts) ??
                        AccountMatcher.matchByAccount(r.sourceAccount, accounts);
                    if (matched != null) setState(() => accountId = matched);
                    final diff = r.amount == null ? 0 : WageRounding.round(r.amount!) - r.amount!;
                    if (c.mounted && diff != 0) {
                      showAppSnack(c, 'مبلغ رسید ${PersianUtils.formatMoneyToman(r.amount!)} بود؛ برای واریز حقوق به ${PersianUtils.formatMoneyToman(WageRounding.round(r.amount!))} گرد شد');
                    }
                    if (c.mounted && r.transactionType == 'دریافت') {
                      showAppSnack(c, 'توجه: این رسید «دریافت» است، اما فرم واریز حقوق باز است', isError: true);
                    }
                    if (c.mounted && r.warnings.isNotEmpty) showAppSnack(c, r.warnings.first);
                  }
                },
              ),
              const SizedBox(height: 12),
              TextField(
                controller: amount,
                keyboardType: TextInputType.number,
                inputFormatters: [MoneyInputFormatter()],
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  labelText: 'مبلغ پرداختی (تومان) *',
                  suffixIcon: const FieldHelpIcon(content: HelpBook.salaryPayment),
                  helperText: _roundedHint(amount.text),
                  helperMaxLines: 2,
                ),
              ),
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Icon(Icons.straighten, size: 14, color: AppColors.secondary),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'مبلغ واریز حقوق به نزدیک‌ترین ${WageRounding.stepLabel} گرد می‌شود؛ ${_roundingRuleText()}',
                    style: TextStyle(fontSize: 10, height: 1.6, color: AppColors.textMuted(Theme.of(c).brightness)),
                  ),
                ),
              ]),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: accountId,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'حساب پرداخت‌کننده'),
                items: accounts
                    .map((a) => DropdownMenuItem(value: a['id'] as String, child: Text('${a['bank_name']} — ${a['title']}', style: const TextStyle(fontSize: 12))))
                    .toList(),
                onChanged: (v) => setState(() => accountId = v),
              ),
              const SizedBox(height: 12),
              // ساعت و دقیقهٔ واریز — جدا از زمان ثبت رکورد
              InkWell(
                onTap: () async {
                  final picked = await showTimePicker(
                    context: c,
                    initialTime: depositTime,
                    helpText: 'ساعت و دقیقهٔ واریز',
                  );
                  if (picked != null) setState(() => depositTime = picked);
                },
                child: InputDecorator(
                  decoration: const InputDecoration(
                    labelText: 'ساعت و دقیقهٔ واریز',
                    helperText: 'زمانی که پول از حساب خارج شده — پیش‌فرض همین لحظه',
                    prefixIcon: Icon(Icons.schedule),
                  ),
                  child: Text(PersianUtils.formatClock(depositTime)),
                ),
              ),
              const SizedBox(height: 6),
              Row(children: [
                const Icon(Icons.fact_check_outlined, size: 14, color: AppColors.secondary),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'ثبت این رکورد: ${PersianUtils.formatDate(registeredAt)} — ساعت ${PersianUtils.formatClock(TimeOfDay.fromDateTime(registeredAt))}',
                    style: TextStyle(fontSize: 10, color: AppColors.textMuted(Theme.of(c).brightness)),
                  ),
                ),
              ]),
              const SizedBox(height: 12),
              // یادآوری: پروژه اینجا انتخاب نمی‌شود — هزینهٔ شیفت‌ها همان زمان
              // روی پروژهٔ خودشان ثبت شده و این واریز فقط بدهی شخص را می‌بندد.
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Icon(Icons.info_outline, size: 14, color: AppColors.info),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'پروژه‌ای انتخاب نمی‌شود: دستمزد هر شیفت همان زمان روی حساب پروژهٔ همان شیفت ثبت شده است؛ '
                    'این پرداخت فقط حقوق خودِ ${e['first_name']} را تسویه می‌کند.',
                    style: TextStyle(fontSize: 10, height: 1.6, color: AppColors.textMuted(Theme.of(c).brightness)),
                  ),
                ),
              ]),
              const SizedBox(height: 12),
              TextField(controller: tracking, decoration: const InputDecoration(labelText: 'شماره پیگیری')),
              const SizedBox(height: 12),
              TextField(controller: desc, decoration: const InputDecoration(labelText: 'توضیحات')),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  onPressed: () async {
                    final typed = IntegrityRules.parseAmount(amount.text);
                    final v = WageRounding.round(typed);
                    final amountError = IntegrityRules.validateAmount(v);
                    if (amountError != null) {
                      showAppSnack(context, amountError, isError: true);
                      return;
                    }
                    if (v > balance && balance > 0) {
                      final ok = await showConfirmDialog(context, 'مبلغ بیش از مانده',
                          'مبلغ پرداختی از مانده بدهی بیشتر است و به‌عنوان اضافه‌پرداخت (طلب مجموعه از کارمند) ثبت می‌شود. ادامه می‌دهید؟');
                      if (!ok) return;
                    }
                    if (selectedId == null || selectedId.isEmpty) {
                      showAppSnack(context, 'کارمند مشخص نیست — از پروفایل همان شخص وارد شوید', isError: true);
                      return;
                    }
                    final createdIso = DateTime.now().toIso8601String();
                    final payee = '${e['first_name']} ${e['last_name']}';
                    final paidAt = '${registeredAt.toIso8601String().substring(0, 10)} ${depositTime.hour.toString().padLeft(2, '0')}:${depositTime.minute.toString().padLeft(2, '0')}:00';
                    await AppDatabase.insert('salary_payments', {
                      'id': uid('pay'),
                      'employee_id': selectedId ?? '',
                      'period_id': null,
                      'amount': v,
                      'date': paidAt.substring(0, 10),
                      'time': PersianUtils.formatClock(depositTime),
                      'account_id': accountId,
                      'method': 'واریز',
                      'tracking_number': tracking.text,
                      'description': desc.text,
                      // حقوق مال شخص است، نه پروژه — تخصیص پروژه اینجا معنا ندارد
                      'project_id': null,
                      'receipt_text': receiptRaw,
                      'receipt_path': receiptPath,
                      'created_at': createdIso,
                    });
                    // سند نقدی: انتقال از بانک به بدهی کارمند (نه هزینه)
                    await AppDatabase.insert('transactions', {
                      'id': uid('tx'),
                      'type': 'پرداخت',
                      'title': 'پرداخت حقوق $payee',
                      'amount': v,
                      'date': paidAt,
                      'time': PersianUtils.formatClock(depositTime),
                      'account_id': accountId,
                      'project_id': null,
                      'employee_id': selectedId,
                      'person_name': payee,
                      'source': 'salary',
                      'category': 'حقوق و دستمزد',
                      'method': 'واریز',
                      'tracking_number': tracking.text,
                      'receipt_text': receiptRaw,
                      'receipt_path': receiptPath,
                      'description': 'تسویهٔ بدهی حقوق — هزینهٔ جدید نیست',
                      'created_at': createdIso,
                      'updated_at': createdIso,
                    });
                    await AppDatabase.logAudit('salary_payment', selectedId, 'create', '$v');
                    await ActivityLog.add(
                      entityType: 'salary',
                      entityId: selectedId,
                      employeeId: selectedId,
                      projectId: null,
                      action: 'پرداخت حقوق',
                      after: PersianUtils.formatMoneyToman(v),
                      note: payee,
                    );
                    // صدا فقط پس از ثبت موفق
                    await AppSounds.play(AppSound.salary);
                    ref?.invalidate(accountingProvider);
                    if (c.mounted) {
                      Navigator.pop(c);
                      if (context.mounted) {
                        final roundedNote = v == typed ? '' : ' (گردشده از ${PersianUtils.formatMoneyToman(typed)})';
                        showAppSnack(context, 'واریز ${PersianUtils.formatMoneyToman(v)} ثبت شد — ساعت ${PersianUtils.formatClock(depositTime)}$roundedNote');
                      }
                    }
                  },
                  child: const Text('ثبت پرداخت'),
                ),
              ),
            ]),
          ),
        ),
      ))),
    ),
  );
}

/// راهنمای زیر فیلد مبلغ: مقدار گردشده و جهت گرد شدن
String? _roundedHint(String text) {
  final typed = IntegrityRules.parseAmount(text);
  if (typed <= 0) return null;
  final rounded = WageRounding.round(typed);
  if (rounded == typed) return 'مضرب ${WageRounding.stepLabel} است — بدون تغییر';
  final dir = rounded > typed ? 'بالا' : 'پایین';
  return 'ثبت می‌شود: ${PersianUtils.formatMoneyToman(rounded)} ($dir گرد شد)';
}

/// یک نمونهٔ کوتاه از قاعده، برای اینکه کاربر بدون آزمون‌وخطا بداند چه می‌شود
String _roundingRuleText() =>
    'مثلاً ${PersianUtils.formatMoneyToman(1235000)} به ${PersianUtils.formatMoneyToman(WageRounding.round(1235000))} '
    'و ${PersianUtils.formatMoneyToman(1210000)} به ${PersianUtils.formatMoneyToman(WageRounding.round(1210000))}.';
