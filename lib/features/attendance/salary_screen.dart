import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/database/app_database.dart';
import '../../core/providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/persian_utils.dart';
import '../../core/widgets/common_widgets.dart';
import 'salary_periods_screen.dart';

/// حقوق و دستمزد: محاسبه از کارکرد تأییدشده، پرداخت جزئی/کامل، مانده
class SalaryScreen extends ConsumerStatefulWidget {
  const SalaryScreen({super.key});
  @override
  ConsumerState<SalaryScreen> createState() => _SalaryScreenState();
}

class _SalaryScreenState extends ConsumerState<SalaryScreen> {
  Future<List<Map<String, dynamic>>> _compute() async {
    final employees = await AppDatabase.query('employees', where: 'status = ?', whereArgs: ['فعال']);
    final result = <Map<String, dynamic>>[];
    for (final e in employees) {
      final atts = await AppDatabase.query('attendance', where: 'employee_id = ?', whereArgs: [e['id']]);
      var minutes = 0;
      for (final a in atts) {
        minutes += ((a['work_minutes'] as int?) ?? 0) + ((a['overtime_minutes'] as int?) ?? 0);
      }
      final rate = (e['wage_rate'] as int?) ?? 0;
      final earned = ((minutes / 60.0) * rate).round();
      final pays = await AppDatabase.query('salary_payments', where: 'employee_id = ?', whereArgs: [e['id']]);
      var paid = 0;
      for (final p in pays) paid += (p['amount'] as int?) ?? 0;
      result.add({...e, 'minutes': minutes, 'earned': earned, 'paid': paid, 'balance': earned - paid});
    }
    return result;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('حقوق و دستمزد'), actions: [
        IconButton(tooltip: 'دوره‌های حقوق', icon: const Icon(Icons.date_range), onPressed: () async {
          await Navigator.push(context, MaterialPageRoute(builder: (_) => const SalaryPeriodsScreen()));
          setState(() {});
        }),
      ]),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: _compute(),
        builder: (c, snap) {
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final list = snap.data!;
          var totalDue = 0;
          for (final e in list) { if ((e['balance'] as int) > 0) totalDue += e['balance'] as int; }
          return ListView(padding: const EdgeInsets.all(16), children: [
            GlassCard(gradient: AppColors.primaryGradient, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('مجموع بدهی به کارکنان', style: TextStyle(color: Colors.white70, fontSize: 12)),
              Text(PersianUtils.formatMoneyToman(totalDue), style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold)),
              const SizedBox(height: 6),
              const Text('مبنای محاسبه: کارکرد تأییدشده × نرخ معتبر — پرداخت حقوق هزینه جدید ایجاد نمی‌کند', style: TextStyle(color: Colors.white70, fontSize: 10)),
            ])),
            const SizedBox(height: 16),
            if (list.isEmpty) const EmptyState(icon: Icons.payments, message: 'کارمند فعالی وجود ندارد'),
            ...list.map((e) {
              final balance = e['balance'] as int;
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: GlassCard(
                  onTap: () async {
                    await _showPaymentSheet(context, e);
                    setState(() {});
                  },
                  child: Column(children: [
                    Row(children: [
                      CircleAvatar(backgroundColor: AppColors.secondary.withOpacity(0.12), child: Text('${(e['first_name'] as String)[0]}', style: const TextStyle(color: AppColors.secondary, fontWeight: FontWeight.bold))),
                      const SizedBox(width: 10),
                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('${e['first_name']} ${e['last_name']}', style: const TextStyle(fontWeight: FontWeight.bold)),
                        Text('${PersianUtils.durationText(Duration(minutes: e['minutes'] as int))} کارکرد • نرخ ${e['wage_type']}', style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
                      ])),
                      Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                        Text(PersianUtils.formatMoney(balance), style: TextStyle(fontWeight: FontWeight.bold, color: balance > 0 ? AppColors.danger : (balance < 0 ? AppColors.accent : AppColors.success))),
                        Text(balance > 0 ? 'بدهی' : (balance < 0 ? 'طلبکار' : 'تسویه'), style: TextStyle(fontSize: 10, color: Colors.grey.shade600)),
                      ]),
                    ]),
                    const SizedBox(height: 8),
                    Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                      Text('دستمزد: ${PersianUtils.formatMoney(e['earned'] as int)}', style: const TextStyle(fontSize: 11)),
                      Text('پرداختی: ${PersianUtils.formatMoney(e['paid'] as int)}', style: const TextStyle(fontSize: 11)),
                      const Icon(Icons.chevron_left, size: 18),
                    ]),
                  ]),
                ),
              );
            }),
          ]);
        },
      ),
    );
  }

  Future<void> _showPaymentSheet(BuildContext context, Map<String, dynamic> e) async {
    final amount = TextEditingController(text: (e['balance'] as int) > 0 ? '${e['balance']}' : '');
    final tracking = TextEditingController();
    final desc = TextEditingController();
    String? accountId;
    final accounts = await AppDatabase.query('accounts');
    final periods = await AppDatabase.query('salary_periods', orderBy: 'start_date DESC');
    String? periodId = periods.isNotEmpty ? periods.first['id'] as String : null;
    if (!context.mounted) return;
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (c) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(c).viewInsets.bottom),
        child: StatefulBuilder(builder: (c, setState) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('پرداخت حقوق به ${e['first_name']} ${e['last_name']}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              Text('مانده فعلی: ${PersianUtils.formatMoneyToman(e['balance'] as int)}', style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
              const SizedBox(height: 14),
              TextField(controller: amount, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'مبلغ پرداختی (تومان) *')),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: accountId,
                decoration: const InputDecoration(labelText: 'حساب پرداخت‌کننده'),
                items: accounts.map((a) => DropdownMenuItem(value: a['id'] as String, child: Text('${a['bank_name']} — ${a['title']}'))).toList(),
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
              TextField(controller: tracking, decoration: const InputDecoration(labelText: 'شماره پیگیری')),
              const SizedBox(height: 12),
              TextField(controller: desc, decoration: const InputDecoration(labelText: 'توضیحات')),
              const SizedBox(height: 14),
              SizedBox(width: double.infinity, height: 48, child: ElevatedButton(onPressed: () async {
                final v = int.tryParse(amount.text.replaceAll(RegExp(r'\D'), '')) ?? 0;
                if (v <= 0) { showAppSnack(context, 'مبلغ نامعتبر است', isError: true); return; }
                final now = DateTime.now().toIso8601String();
                await AppDatabase.insert('salary_payments', {
                  'id': uid('pay'), 'employee_id': e['id'], 'period_id': periodId, 'amount': v, 'date': now,
                  'time': PersianUtils.formatTime(DateTime.now()), 'account_id': accountId, 'method': 'واریز',
                  'tracking_number': tracking.text, 'description': desc.text, 'created_at': now,
                });
                // پرداخت حقوق = خروج نقدی از حساب، نه هزینه جدید
                await AppDatabase.insert('transactions', {
                  'id': uid('tx'), 'type': 'پرداخت', 'title': 'پرداخت حقوق ${e['first_name']} ${e['last_name']}',
                  'amount': v, 'date': now, 'time': PersianUtils.formatTime(DateTime.now()), 'account_id': accountId,
                  'employee_id': e['id'], 'source': 'salary',
                  'category': 'حقوق و دستمزد', 'method': 'واریز', 'tracking_number': tracking.text,
                  'description': 'پرداخت حقوق از مانده تأییدشده', 'created_at': now, 'updated_at': now,
                });
                await AppDatabase.logAudit('salary_payment', e['id'] as String, 'create', '$v');
                if (c.mounted) { Navigator.pop(c); showAppSnack(context, 'پرداخت حقوق ثبت شد'); }
              }, child: const Text('ثبت پرداخت'))),
            ]),
          ),
        )),
      ),
    );
  }
}
