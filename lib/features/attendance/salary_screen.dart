import '../../core/utils/money_input.dart';
import '../../core/utils/error_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/accounting/accounting_repository.dart';
import '../../core/database/activity_log.dart';
import '../../core/database/app_database.dart';
import '../../core/providers.dart';
import '../../core/settings/app_sounds.dart';
import '../../core/settings/money_visibility.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/integrity_rules.dart';
import '../../core/utils/persian_utils.dart';
import '../../core/widgets/common_widgets.dart';
import 'salary_periods_screen.dart';

/// حقوق و دستمزد — اعداد از موتور حسابداری (کارکرد × نرخ معتبر در تاریخ کارکرد)
class SalaryScreen extends ConsumerWidget {
  const SalaryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final engineAsync = ref.watch(accountingProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('حقوق و دستمزد'), actions: [
        IconButton(
          tooltip: 'دوره‌های حقوق',
          icon: const Icon(Icons.date_range),
          onPressed: () async {
            await Navigator.push(context, MaterialPageRoute(builder: (_) => const SalaryPeriodsScreen()));
            ref.invalidate(accountingProvider);
          },
        ),
        IconButton(icon: const Icon(Icons.refresh), onPressed: () => ref.invalidate(accountingProvider)),
      ]),
      body: engineAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text(friendlyError(e))),
        data: (engine) {
          final accounts = engine.allEmployeeAccounts();
          var totalDue = 0;
          var totalAdvance = 0;
          for (final a in accounts) {
            if (a.balance > 0) totalDue += a.balance;
            if (a.balance < 0) totalAdvance += -a.balance;
          }
          final activeEmployees = engine.employees.where((e) => e['status'] == 'فعال').toList();

          return RefreshIndicator(
            onRefresh: () async => ref.invalidate(accountingProvider),
            child: ListView(padding: const EdgeInsets.all(16), children: [
              GlassCard(
                gradient: AppColors.primaryGradient,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('مجموع بدهی به کارکنان', style: TextStyle(color: Colors.white70, fontSize: 12)),
                  MoneyText(totalDue, withToman: true, style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 6),
                  totalAdvance > 0
                      ? MoneyValue(totalAdvance, withToman: true, prefix: 'اضافه‌پرداخت‌ها: ', suffix: ' (طلب مجموعه — درآمد نیست)', style: const TextStyle(color: Colors.white70, fontSize: 10))
                      : const Text('مبنای محاسبه: کارکرد تأییدشده × نرخ معتبر در تاریخ کارکرد', style: TextStyle(color: Colors.white70, fontSize: 10)),
                ]),
              ),
              const SizedBox(height: 16),
              if (activeEmployees.isEmpty) const EmptyState(icon: Icons.payments, message: 'کارمند فعالی وجود ندارد'),
              ...activeEmployees.map((e) {
                final acc = engine.employeeAccount(e['id'] as String);
                var normalMinutes = 0;
                var overtimeMinutes = 0;
                var overtimePay = 0;
                var shiftCount = 0;
                for (final a in engine.attendance) {
                  if (a['employee_id'] != e['id']) continue;
                  final b = engine.earningBreakdown(a);
                  normalMinutes += b['normal_minutes'] ?? 0;
                  overtimeMinutes += b['overtime_minutes'] ?? 0;
                  overtimePay += b['overtime_pay'] ?? 0;
                  shiftCount++;
                }
                final minutes = normalMinutes + overtimeMinutes;
                final balance = acc.balance;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: GlassCard(
                    onTap: () async {
                      await _showPaymentSheet(context, ref, e, acc.balance);
                      ref.invalidate(accountingProvider);
                    },
                    child: Column(children: [
                      Row(children: [
                        CircleAvatar(
                          backgroundColor: AppColors.secondary.withOpacity(0.12),
                          child: Text('${(e['first_name'] as String).isNotEmpty ? (e['first_name'] as String)[0] : 'ک'}',
                              style: const TextStyle(color: AppColors.secondary, fontWeight: FontWeight.bold)),
                        ),
                        const SizedBox(width: 10),
                        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('${e['first_name']} ${e['last_name']}', style: const TextStyle(fontWeight: FontWeight.bold)),
                          Text(
                              '${PersianUtils.durationText(Duration(minutes: minutes))} کارکرد در $shiftCount شیفت • ${e['wage_type']}',
                              style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
                          Text(
                              normalMinutes == minutes && overtimeMinutes == 0
                                  ? 'کل ساعات عادی'
                                  : '${PersianUtils.durationText(Duration(minutes: normalMinutes))} عادی + ${PersianUtils.durationText(Duration(minutes: overtimeMinutes))} اضافه‌کاری${overtimePay > 0 ? ' • ${PersianUtils.formatMoney(overtimePay)}' : ''}',
                              style: TextStyle(fontSize: 10, color: Colors.grey.shade500)),
                        ])),
                        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                          MoneyText(balance.abs(),
                              style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: balance > 0 ? AppColors.danger : (balance < 0 ? AppColors.accent : AppColors.success))),
                          Text(balance > 0 ? 'بدهی' : (balance < 0 ? 'اضافه‌پرداخت' : 'تسویه'),
                              style: TextStyle(fontSize: 10, color: Colors.grey.shade600)),
                        ]),
                      ]),
                      const SizedBox(height: 8),
                      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                        MoneyValue(acc.accrued, prefix: 'دستمزد تحقق‌یافته: ', style: const TextStyle(fontSize: 11)),
                        MoneyValue(acc.paid, prefix: 'پرداختی: ', style: const TextStyle(fontSize: 11)),
                        const Icon(Icons.chevron_left, size: 18),
                      ]),
                    ]),
                  ),
                );
              }),
            ]),
          );
        },
      ),
    );
  }

  Future<void> _showPaymentSheet(BuildContext context, WidgetRef ref, Map<String, dynamic> e, int balance) =>
      showSalaryPaymentSheet(context, ref, e, balance);
}

/// شیت پرداخت حقوق/دستمزد — از پروفایل کارمند و صفحهٔ حقوق قابل استفاده است
Future<void> showSalaryPaymentSheet(BuildContext context, WidgetRef? ref, Map<String, dynamic> e, int balance) async {
    final amount = TextEditingController(text: balance > 0 ? moneyFieldText(balance) : '');
    final tracking = TextEditingController();
    final desc = TextEditingController();
    final outsideName = TextEditingController();
    String? accountId;
    final accounts = await AppDatabase.query('accounts');
    final periods = await AppDatabase.query('salary_periods', orderBy: 'start_date DESC');
    final allEmployees = await AppDatabase.query('employees', where: "status = 'فعال'", orderBy: 'first_name');
    final projects = await AppDatabase.query('projects', where: "status != 'آرشیو'", orderBy: 'name');
    String? projectId;
    var selectedId = e['id'] as String?;
    String? periodId = periods.isNotEmpty ? periods.first['id'] as String : null;
    if (!context.mounted) return;

    await showModalBottomSheet(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (c) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(c).viewInsets.bottom),
        child: StatefulBuilder(builder: (c, setState) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('پرداخت حقوق / دستمزد', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              MoneyValue(balance, withToman: true, prefix: 'مانده فعلی: ', style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
              Text('پرداخت حقوق، تسویه بدهی است و هزینه جدید ایجاد نمی‌کند.', style: TextStyle(fontSize: 10, color: Colors.grey.shade500)),
              const SizedBox(height: 12),
              DropdownButtonFormField<String?>(
                value: selectedId,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'دریافت‌کننده', prefixIcon: Icon(Icons.badge_outlined)),
                items: [
                  const DropdownMenuItem<String?>(value: null, child: Text('خارج از کارکنان (شخص دیگر)')),
                  ...allEmployees.map((x) => DropdownMenuItem<String?>(
                        value: x['id'] as String,
                        child: Text('${x['first_name']} ${x['last_name']}'),
                      )),
                ],
                onChanged: (v) => setState(() => selectedId = v),
              ),
              if (selectedId == null) ...[
                const SizedBox(height: 10),
                TextField(controller: outsideName, decoration: const InputDecoration(labelText: 'نام دریافت‌کننده *', prefixIcon: Icon(Icons.person_outline))),
              ],
              const SizedBox(height: 14),
              TextField(controller: amount, keyboardType: TextInputType.number, inputFormatters: [MoneyInputFormatter()], decoration: const InputDecoration(labelText: 'مبلغ پرداختی (تومان) *')),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: accountId,
                decoration: const InputDecoration(labelText: 'حساب پرداخت‌کننده'),
                items: accounts
                    .map((a) => DropdownMenuItem(value: a['id'] as String, child: Text('${a['bank_name']} — ${a['title']}')))
                    .toList(),
                onChanged: (v) => setState(() => accountId = v),
              ),
              const SizedBox(height: 12),
              if (periods.isNotEmpty)
                DropdownButtonFormField<String>(
                  value: periodId,
                  decoration: const InputDecoration(labelText: 'دوره حقوق'),
                  items: periods.map((p) => DropdownMenuItem(value: p['id'] as String, child: Text(p['title'] as String))).toList(),
                  onChanged: (v) => setState(() => periodId = v),
                ),
              if (periods.isNotEmpty) const SizedBox(height: 12),
              // پروژه‌ای که این دستمزد به آن تخصیص می‌یابد (برای گزارش پروژه)
              if (projects.isNotEmpty)
                DropdownButtonFormField<String?>(
                  value: projectId,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'تخصیص این پرداخت به پروژه (اختیاری)',
                    prefixIcon: Icon(Icons.apartment),
                    helperText: 'با انتخاب پروژه، این پرداخت در پروفایل و گزارش مالی همان پروژه هم دیده می‌شود',
                  ),
                  items: [
                    const DropdownMenuItem<String?>(value: null, child: Text('بدون پروژه (اداری)')),
                    ...projects.map((x) => DropdownMenuItem<String?>(
                          value: x['id'] as String,
                          child: Text(x['name'] as String, style: const TextStyle(fontSize: 12)),
                        )),
                  ],
                  onChanged: (v) => setState(() => projectId = v),
                ),
              if (projects.isNotEmpty) const SizedBox(height: 12),
              TextField(controller: tracking, decoration: const InputDecoration(labelText: 'شماره پیگیری')),
              const SizedBox(height: 12),
              TextField(controller: desc, decoration: const InputDecoration(labelText: 'توضیحات')),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  onPressed: () async {
                    final v = IntegrityRules.parseAmount(amount.text);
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
                    if (selectedId == null && outsideName.text.trim().isEmpty) {
                      showAppSnack(context, 'نام دریافت‌کننده خارج از کارکنان را وارد کنید', isError: true);
                      return;
                    }
                    final now = DateTime.now().toIso8601String();
                    final payee = selectedId == null
                        ? outsideName.text.trim()
                        : '${allEmployees.firstWhere((x) => x['id'] == selectedId, orElse: () => e)['first_name']} ${allEmployees.firstWhere((x) => x['id'] == selectedId, orElse: () => e)['last_name']}';
                    await AppDatabase.insert('salary_payments', {
                      'id': uid('pay'),
                      'employee_id': selectedId ?? '',
                      'period_id': periodId,
                      'amount': v,
                      'date': now,
                      'time': PersianUtils.formatTime(DateTime.now()),
                      'account_id': accountId,
                      'method': 'واریز',
                      'tracking_number': tracking.text,
                      'description': desc.text,
                      'project_id': projectId,
                      'created_at': now,
                    });
                    // سند نقدی: انتقال از بانک به بدهی کارمند (نه هزینه)
                    await AppDatabase.insert('transactions', {
                      'id': uid('tx'),
                      'type': 'پرداخت',
                      'title': 'پرداخت حقوق $payee',
                      'amount': v,
                      'date': now,
                      'time': PersianUtils.formatTime(DateTime.now()),
                      'account_id': accountId,
                      'project_id': projectId,
                      'employee_id': selectedId,
                      'person_name': payee,
                      'source': 'salary',
                      'category': 'حقوق و دستمزد',
                      'method': 'واریز',
                      'tracking_number': tracking.text,
                      'description': 'تسویه بدهی حقوق — هزینه جدید نیست',
                      'created_at': now,
                      'updated_at': now,
                    });
                    await AppDatabase.logAudit('salary_payment', selectedId, 'create', '$v');
                    await ActivityLog.add(
                      entityType: 'salary',
                      entityId: selectedId,
                      employeeId: selectedId,
                      projectId: projectId,
                      action: 'پرداخت حقوق',
                      after: PersianUtils.formatMoneyToman(v),
                      note: payee,
                    );
                    // صدا فقط پس از ثبت موفق
                    await AppSounds.play(AppSound.salary);
                    ref?.invalidate(accountingProvider);
                    if (c.mounted) {
                      Navigator.pop(c);
                      showAppSnack(context, 'پرداخت حقوق ثبت شد');
                    }
                  },
                  child: const Text('ثبت پرداخت'),
                ),
              ),
            ]),
          ),
        )),
      ),
    );
}
