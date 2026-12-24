import 'package:flutter/material.dart';
import '../../core/accounting/accounting_engine.dart';
import '../../core/accounting/accounting_repository.dart';
import '../../core/settings/money_visibility.dart';
import '../../core/theme/app_colors.dart';
import '../../core/help/help_content.dart';
import '../../core/help/help_widgets.dart';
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

  Future<AccountingEngine> _load() => AccountingRepository.load();

  @override
  Widget build(BuildContext context) {
    return MoneyScope(child: Scaffold(
      appBar: AppBar(title: const Text('مطالبات و بدهی‌ها'), actions: const [SectionHelpButton(sectionId: 'finance'), MoneyVisibilityButton()]),
      body: FutureBuilder<AccountingEngine>(
        future: _load(),
        builder: (c, snap) {
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final engine = snap.data!;
          final pnls = engine.allProjectPnl();
          final receivables = pnls.where((p) => p.receivable > 0).toList();
          final accounts = engine.allEmployeeAccounts();
          final payables = accounts.where((a) => a.balance != 0).toList();
          final totalReceivable = receivables.fold<int>(0, (s, p) => s + p.receivable);
          final totalPayable = payables.fold<int>(0, (s, a) => s + (a.balance > 0 ? a.balance : 0));
          final totalOverpaid = payables.fold<int>(0, (s, a) => s + (a.balance < 0 ? -a.balance : 0));

          return Column(children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(children: [
                Expanded(child: StatCard(title: 'مطالبات از کارفرما', amount: totalReceivable, subtitle: 'تومان', icon: Icons.trending_up, color: AppColors.success)),
                const SizedBox(width: 10),
                Expanded(child: StatCard(title: 'بدهی به کارکنان', amount: totalPayable, subtitle: 'تومان', icon: Icons.trending_down, color: AppColors.danger)),
              ]),
            ),
            if (totalOverpaid > 0)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: GlassCard(
                  child: Row(children: [
                    const Icon(Icons.info_outline, color: AppColors.accent),
                    const SizedBox(width: 8),
                    Expanded(child: MoneyValue(totalOverpaid, withToman: true, prefix: 'اضافه‌پرداخت به کارکنان: ', suffix: ' — این مبلغ درآمد مجموعه نیست و به‌عنوان طلب از کارمند ثبت می‌شود.', style: const TextStyle(fontSize: 11))),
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
                  ? (receivables.isEmpty
                      ? const EmptyState(icon: Icons.check_circle, message: 'مطالبه دریافت‌نشده‌ای وجود ندارد')
                      : ListView.builder(
                          padding: const EdgeInsets.all(16),
                          itemCount: receivables.length,
                          itemBuilder: (c, i) {
                            final r = receivables[i];
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: GlassCard(
                                padding: const EdgeInsets.all(14),
                                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                  Row(children: [
                                    Expanded(child: Text(r.name, style: const TextStyle(fontWeight: FontWeight.bold))),
                                    MoneyText(r.receivable, withToman: true, style: const TextStyle(color: AppColors.success, fontWeight: FontWeight.bold, fontSize: 12)),
                                  ]),
                                  const SizedBox(height: 4),
                                  Wrap(spacing: 8, runSpacing: 2, children: [
                                    MoneyValue(r.contractAmount, prefix: 'قرارداد ', style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
                                    MoneyValue(r.recognizedRevenue, prefix: 'درآمد ', style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
                                    MoneyValue(r.cashIn, prefix: 'دریافت نقدی ', style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
                                  ]),
                                  const SizedBox(height: 6),
                                  ProgressBar(value: r.contractAmount > 0 ? r.cashIn / r.contractAmount * 100 : 0),
                                ]),
                              ),
                            );
                          },
                        ))
                  : (payables.isEmpty
                      ? const EmptyState(icon: Icons.done_all, message: 'همه حساب‌های کارکنان تسویه است')
                      : ListView.builder(
                          padding: const EdgeInsets.all(16),
                          itemCount: payables.length,
                          itemBuilder: (c, i) {
                            final p = payables[i];
                            final bal = p.balance;
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: GlassCard(
                                padding: const EdgeInsets.all(14),
                                child: Row(children: [
                                  CircleAvatar(backgroundColor: (bal > 0 ? AppColors.danger : AppColors.accent).withOpacity(0.12), child: Icon(bal > 0 ? Icons.arrow_upward : Icons.arrow_downward, color: bal > 0 ? AppColors.danger : AppColors.accent, size: 18)),
                                  const SizedBox(width: 10),
                                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                    Text(p.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                                    Wrap(spacing: 8, children: [
                                      MoneyValue(p.accrued, prefix: 'دستمزد ', style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
                                      MoneyValue(p.paid, prefix: 'پرداختی ', style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
                                    ]),
                                    Text(bal > 0 ? 'مجموعه بدهکار است' : 'کارمند اضافه‌پرداخت دارد (طلب مجموعه)', style: TextStyle(fontSize: 10, color: bal > 0 ? AppColors.danger : AppColors.accent)),
                                  ])),
                                  MoneyText(bal.abs(), style: TextStyle(fontWeight: FontWeight.bold, color: bal > 0 ? AppColors.danger : AppColors.accent)),
                                ]),
                              ),
                            );
                          },
                        )),
            ),
          ]);
        },
      ),
    ));
  }
}
