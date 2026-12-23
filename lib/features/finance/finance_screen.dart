import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/persian_utils.dart';
import '../../core/widgets/common_widgets.dart';
import '../attendance/salary_screen.dart';
import 'accounts_screen.dart';
import 'cheques_screen.dart';
import 'debts_screen.dart';
import '../accounting/accounting_screen.dart';
import 'transaction_form_screen.dart';
import 'transactions_screen.dart';

class FinanceScreen extends ConsumerWidget {
  const FinanceScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ie = ref.watch(incomeExpenseProvider);
    final balance = ref.watch(totalBalanceProvider);

    return Scaffold(
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          const GradientHeader(title: 'مالی', subtitle: 'حساب‌ها، دریافت‌ها، پرداخت‌ها و انتقال‌ها'),
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: GlassCard(
              gradient: AppColors.primaryGradient,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('موجودی کل', style: TextStyle(color: Colors.white70, fontSize: 13)),
                const SizedBox(height: 6),
                balance.when(
                  data: (v) => Text(PersianUtils.formatMoneyToman(v), style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold)),
                  loading: () => const Text('...', style: TextStyle(color: Colors.white)),
                  error: (_, __) => const Text('-', style: TextStyle(color: Colors.white)),
                ),
                const SizedBox(height: 14),
                ie.when(
                  data: (s) => Row(children: [
                    Expanded(child: _MiniStat(label: 'درآمد', value: PersianUtils.formatMoney(s.income), color: Colors.greenAccent)),
                    Expanded(child: _MiniStat(label: 'هزینه', value: PersianUtils.formatMoney(s.expense), color: Colors.orangeAccent)),
                    Expanded(child: _MiniStat(label: 'سود', value: PersianUtils.formatMoney(s.profit), color: Colors.white)),
                  ]),
                  loading: () => const SizedBox.shrink(),
                  error: (_, __) => const SizedBox.shrink(),
                ),
              ]),
            ),
          ),
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: GlassCard(
              gradient: AppColors.headerGradient,
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AccountingScreen())),
              child: const Row(children: [
                Icon(Icons.calculate, color: Colors.white, size: 26),
                SizedBox(width: 12),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('مرکز حسابداری حرفه‌ای', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14)),
                  Text('تراز آزمایشی، دفتر حساب، کارت حساب کارمند، سود و زیان پروژه و بررسی سلامت داده‌ها', style: TextStyle(color: Colors.white70, fontSize: 10)),
                ])),
                Icon(Icons.chevron_left, color: Colors.white70),
              ]),
            ),
          ),
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 1.5,
              children: [
                _BigTile(icon: Icons.account_balance, title: 'حساب‌ها', color: AppColors.primary, onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AccountsScreen()))),
                _BigTile(icon: Icons.receipt_long, title: 'تراکنش‌ها', color: AppColors.secondary, onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const TransactionsScreen()))),
                _BigTile(icon: Icons.paste, title: 'پیست رسید بانکی', color: AppColors.accent, onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ReceiptPasteScreen()))),
                _BigTile(icon: Icons.swap_horiz, title: 'انتقال بین حساب‌ها', color: AppColors.moduleTools, onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const TransferScreen()))),
                _BigTile(icon: Icons.balance, title: 'مطالبات و بدهی‌ها', color: AppColors.moduleEmployees, onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const DebtsScreen()))),
                _BigTile(icon: Icons.payments, title: 'حقوق و دستمزد', color: AppColors.success, onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SalaryScreen()))),
                _BigTile(icon: Icons.account_balance_wallet, title: 'چک‌ها', color: AppColors.warning, onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ChequesScreen()))),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: const Text('عملیات سریع', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
          ),
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(children: [
              Expanded(child: QuickAction(label: 'ثبت دریافتی', icon: Icons.download, color: AppColors.success, onTap: () => _open(context, ref, 'دریافت'))),
              const SizedBox(width: 10),
              Expanded(child: QuickAction(label: 'ثبت هزینه', icon: Icons.upload, color: AppColors.danger, onTap: () => _open(context, ref, 'پرداخت'))),
            ]),
          ),
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: const Text('آخرین تراکنش‌ها', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
          ),
          const SizedBox(height: 8),
          Consumer(builder: (c, ref2, _) {
            final txs = ref2.watch(transactionsProvider);
            return txs.when(
              data: (list) {
                if (list.isEmpty) return const EmptyState(icon: Icons.receipt, message: 'هنوز تراکنشی ثبت نشده است');
                return Column(
                  children: list.take(8).map((t) {
                    final isIn = t['type'] == 'دریافت';
                    return ListTile(
                      leading: CircleAvatar(backgroundColor: (isIn ? AppColors.success : AppColors.danger).withOpacity(0.12), child: Icon(isIn ? Icons.arrow_downward : Icons.arrow_upward, color: isIn ? AppColors.success : AppColors.danger)),
                      title: Text(t['title'] as String, style: const TextStyle(fontSize: 14)),
                      subtitle: Text('${PersianUtils.formatDate(DateTime.tryParse(t['date'] as String? ?? '') ?? DateTime.now())} • ${t['category'] ?? t['type']}', style: const TextStyle(fontSize: 11)),
                      trailing: Text(PersianUtils.formatMoneyToman(t['amount'] as int? ?? 0), style: TextStyle(color: isIn ? AppColors.success : AppColors.danger, fontWeight: FontWeight.bold, fontSize: 13)),
                    );
                  }).toList(),
                );
              },
              loading: () => const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator())),
              error: (e, _) => Text('خطا: $e'),
            );
          }),
          const SizedBox(height: 30),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => showModalBottomSheet(
          context: context,
          showDragHandle: true,
          builder: (c) => SafeArea(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              ListTile(leading: const Icon(Icons.download, color: AppColors.success), title: const Text('ثبت دریافتی'), onTap: () { Navigator.pop(c); _open(context, ref, 'دریافت'); }),
              ListTile(leading: const Icon(Icons.upload, color: AppColors.danger), title: const Text('ثبت هزینه / پرداخت'), onTap: () { Navigator.pop(c); _open(context, ref, 'پرداخت'); }),
              ListTile(leading: const Icon(Icons.paste, color: AppColors.accent), title: const Text('پیست متن رسید'), onTap: () { Navigator.pop(c); Navigator.push(context, MaterialPageRoute(builder: (_) => const ReceiptPasteScreen())); }),
              ListTile(leading: const Icon(Icons.swap_horiz), title: const Text('انتقال بین حساب‌ها'), onTap: () { Navigator.pop(c); Navigator.push(context, MaterialPageRoute(builder: (_) => const TransferScreen())); }),
            ]),
          ),
        ),
        child: const Icon(Icons.add),
      ),
    );
  }

  void _open(BuildContext context, WidgetRef ref, String type) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => TransactionFormScreen(type: type)));
    ref.invalidate(transactionsProvider);
    ref.invalidate(incomeExpenseProvider);
    ref.invalidate(totalBalanceProvider);
  }
}

class _MiniStat extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  const _MiniStat({required this.label, required this.value, required this.color});
  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: const TextStyle(color: Colors.white70, fontSize: 11)),
      Text(value, style: TextStyle(color: color, fontSize: 13, fontWeight: FontWeight.bold)),
    ]);
  }
}

class _BigTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final Color color;
  final VoidCallback onTap;
  const _BigTile({required this.icon, required this.title, required this.color, required this.onTap});
  @override
  Widget build(BuildContext context) {
    return GlassCard(
      onTap: onTap,
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Container(padding: const EdgeInsets.all(10), decoration: BoxDecoration(color: color.withOpacity(0.12), borderRadius: BorderRadius.circular(14)), child: Icon(icon, color: color, size: 26)),
        const SizedBox(height: 8),
        Text(title, textAlign: TextAlign.center, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
      ]),
    );
  }
}
