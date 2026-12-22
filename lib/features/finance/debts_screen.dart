import 'package:flutter/material.dart';
import '../../core/database/app_database.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/persian_utils.dart';
import '../../core/widgets/common_widgets.dart';

/// مطالبات و بدهی‌ها — تفکیک «تحقق‌یافته» از «جریان نقدی»
class DebtsScreen extends StatefulWidget {
  const DebtsScreen({super.key});
  @override
  State<DebtsScreen> createState() => _DebtsScreenState();
}

class _DebtsScreenState extends State<DebtsScreen> {
  int _tab = 0;

  Future<({List<Map<String, dynamic>> receivables, List<Map<String, dynamic>> payables})> _load() async {
    final projects = await AppDatabase.query('projects');
    final txs = await AppDatabase.query('transactions');
    final employees = await AppDatabase.query('employees', where: 'status = ?', whereArgs: ['فعال']);

    // مطالبات از کارفرما: مبلغ قرارداد − دریافت‌شده
    final receivables = <Map<String, dynamic>>[];
    for (final p in projects) {
      final contract = (p['contract_amount'] as int?) ?? 0;
      var received = 0;
      for (final t in txs) {
        if (t['project_id'] == p['id'] && t['type'] == 'دریافت') received += (t['amount'] as int?) ?? 0;
      }
      final remaining = contract - received;
      if (remaining > 0) {
        receivables.add({
          'name': p['name'],
          'client': p['client_name'] ?? '-',
          'total': contract,
          'paid': received,
          'remaining': remaining,
        });
      }
    }

    // بدهی به کارکنان: دستمزد تحقق‌یافته − پرداخت‌ها
    final payables = <Map<String, dynamic>>[];
    for (final e in employees) {
      final atts = await AppDatabase.query('attendance', where: 'employee_id = ?', whereArgs: [e['id']]);
      var minutes = 0;
      for (final a in atts) {
        minutes += ((a['work_minutes'] as int?) ?? 0) + ((a['overtime_minutes'] as int?) ?? 0);
      }
      final earned = ((minutes / 60.0) * ((e['wage_rate'] as int?) ?? 0)).round();
      final pays = await AppDatabase.query('salary_payments', where: 'employee_id = ?', whereArgs: [e['id']]);
      var paid = 0;
      for (final p in pays) paid += (p['amount'] as int?) ?? 0;
      final balance = earned - paid;
      if (balance != 0) {
        payables.add({
          'name': '${e['first_name']} ${e['last_name']}',
          'earned': earned,
          'paid': paid,
          'balance': balance,
        });
      }
    }
    return (receivables: receivables, payables: payables);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('مطالبات و بدهی‌ها')),
      body: FutureBuilder<({List<Map<String, dynamic>> receivables, List<Map<String, dynamic>> payables})>(
        future: _load(),
        builder: (c, snap) {
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final data = snap.data!;
          final totalReceivable = data.receivables.fold<int>(0, (s, r) => s + (r['remaining'] as int));
          final totalPayable = data.payables.fold<int>(0, (s, r) => s + ((r['balance'] as int) > 0 ? r['balance'] as int : 0));
          final totalOverpaid = data.payables.fold<int>(0, (s, r) => s + ((r['balance'] as int) < 0 ? -(r['balance'] as int) : 0));

          return Column(children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(children: [
                Expanded(child: StatCard(title: 'مطالبات از کارفرما', value: PersianUtils.formatMoney(totalReceivable), subtitle: 'تومان', icon: Icons.trending_up, color: AppColors.success)),
                const SizedBox(width: 10),
                Expanded(child: StatCard(title: 'بدهی به کارکنان', value: PersianUtils.formatMoney(totalPayable), subtitle: 'تومان', icon: Icons.trending_down, color: AppColors.danger)),
              ]),
            ),
            if (totalOverpaid > 0)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: GlassCard(
                  child: Row(children: [
                    const Icon(Icons.info_outline, color: AppColors.accent),
                    const SizedBox(width: 8),
                    Expanded(child: Text('اضافه‌پرداخت به کارکنان: ${PersianUtils.formatMoneyToman(totalOverpaid)} — این مبلغ درآمد مجموعه نیست و به‌عنوان طلب از کارمند ثبت می‌شود.', style: const TextStyle(fontSize: 11))),
                  ]),
                ),
              ),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: SegmentedButton<int>(
                segments: const [
                  ButtonSegment(value: 0, label: Text('مطالبات'), icon: Icon(Icons.receipt_long)),
                  ButtonSegment(value: 1, label: Text('بدهی‌ها'), icon: Icon(Icons.payments)),
                ],
                selected: {_tab},
                onSelectionChanged: (s) => setState(() => _tab = s.first),
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: _tab == 0
                  ? (data.receivables.isEmpty
                      ? const EmptyState(icon: Icons.check_circle, message: 'مطالبه دریافت‌نشده‌ای وجود ندارد')
                      : ListView.builder(
                          padding: const EdgeInsets.all(16),
                          itemCount: data.receivables.length,
                          itemBuilder: (c, i) {
                            final r = data.receivables[i];
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: GlassCard(
                                padding: const EdgeInsets.all(14),
                                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                  Row(children: [
                                    Expanded(child: Text(r['name'] as String, style: const TextStyle(fontWeight: FontWeight.bold))),
                                    Text(PersianUtils.formatMoneyToman(r['remaining'] as int), style: const TextStyle(color: AppColors.success, fontWeight: FontWeight.bold, fontSize: 12)),
                                  ]),
                                  const SizedBox(height: 4),
                                  Text('کارفرما: ${r['client']} — قرارداد ${PersianUtils.formatMoney(r['total'] as int)} / دریافت‌شده ${PersianUtils.formatMoney(r['paid'] as int)}', style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
                                  const SizedBox(height: 6),
                                  ProgressBar(value: (r['total'] as int) > 0 ? (r['paid'] as int) / (r['total'] as int) * 100 : 0),
                                ]),
                              ),
                            );
                          },
                        ))
                  : (data.payables.isEmpty
                      ? const EmptyState(icon: Icons.done_all, message: 'همه حساب‌های کارکنان تسویه است')
                      : ListView.builder(
                          padding: const EdgeInsets.all(16),
                          itemCount: data.payables.length,
                          itemBuilder: (c, i) {
                            final p = data.payables[i];
                            final bal = p['balance'] as int;
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: GlassCard(
                                padding: const EdgeInsets.all(14),
                                child: Row(children: [
                                  CircleAvatar(backgroundColor: (bal > 0 ? AppColors.danger : AppColors.accent).withOpacity(0.12), child: Icon(bal > 0 ? Icons.arrow_upward : Icons.arrow_downward, color: bal > 0 ? AppColors.danger : AppColors.accent, size: 18)),
                                  const SizedBox(width: 10),
                                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                    Text(p['name'] as String, style: const TextStyle(fontWeight: FontWeight.w600)),
                                    Text('دستمزد ${PersianUtils.formatMoney(p['earned'] as int)} • پرداختی ${PersianUtils.formatMoney(p['paid'] as int)}', style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
                                    Text(bal > 0 ? 'مجموعه بدهکار است' : 'کارمند اضافه‌پرداخت دارد (طلب مجموعه)', style: TextStyle(fontSize: 10, color: bal > 0 ? AppColors.danger : AppColors.accent)),
                                  ])),
                                  Text(PersianUtils.formatMoney(bal.abs()), style: TextStyle(fontWeight: FontWeight.bold, color: bal > 0 ? AppColors.danger : AppColors.accent)),
                                ]),
                              ),
                            );
                          },
                        )),
            ),
          ]);
        },
      ),
    );
  }
}
