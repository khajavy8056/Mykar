import '../../core/utils/error_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/data_revision.dart';
import '../../core/providers.dart';
import '../../core/settings/money_visibility.dart';
import '../../core/theme/app_colors.dart';
import '../../core/help/help_content.dart';
import '../../core/help/help_widgets.dart';
import '../../core/utils/persian_utils.dart';
import '../../core/widgets/common_widgets.dart';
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

    return MoneyScope(child: Scaffold(
      body: RefreshIndicator(
        onRefresh: () async {
          refreshAllData(ref);
          await ref.read(transactionsProvider.future);
        },
        child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.zero,
        children: [
          const GradientHeader(
            title: 'مالی',
            subtitle: 'حساب‌ها، دریافت‌ها، پرداخت‌ها و انتقال‌ها',
            trailing: SectionHelpButton(sectionId: 'finance', color: Colors.white),
          ),
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: GlassCard(
              gradient: AppColors.primaryGradient,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('موجودی کل', style: TextStyle(color: Colors.white70, fontSize: 13)),
                const SizedBox(height: 6),
                balance.when(
                  data: (v) => Row(children: [
                    Expanded(child: MoneyText(v, withToman: true, style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold))),
                    const MoneyVisibilityButton(color: Colors.white70, size: 18),
                  ]),
                  loading: () => const Text('...', style: TextStyle(color: Colors.white)),
                  error: (_, __) => const Text('-', style: TextStyle(color: Colors.white)),
                ),
                const SizedBox(height: 14),
                ie.when(
                  data: (s) => Row(children: [
                    Expanded(child: _MiniStat(label: 'درآمد', value: s.income, color: Colors.greenAccent)),
                    Expanded(child: _MiniStat(label: 'هزینه', value: s.expense, color: Colors.orangeAccent)),
                    Expanded(child: _MiniStat(label: 'سود', value: s.profit, color: Colors.white)),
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
                _BigTile(icon: Icons.swap_horiz, title: 'انتقال بین حساب‌ها', color: AppColors.moduleTools, onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const TransferScreen()))),
                _BigTile(
                  icon: Icons.content_paste_go,
                  title: 'ثبت از متن رسید',
                  color: AppColors.accent,
                  onTap: () => _open(context, ref, 'دریافت'),
                ),
                _BigTile(icon: Icons.balance, title: 'مطالبات و بدهی‌ها', color: AppColors.moduleEmployees, onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const DebtsScreen()))),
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
                    // هر رویداد مالی — از هر جای برنامه (حقوق، هزینه، دریافت،
                    // انتقال، خرید ابزار/انبار) — همین‌جا دیده می‌شود.
                    final isIn = t['type'] == 'دریافت';
                    final isTransfer = t['type'] == 'انتقال';
                    final color = isTransfer ? AppColors.primary : (isIn ? AppColors.success : AppColors.danger);
                    final icon = isTransfer ? Icons.swap_horiz : (isIn ? Icons.arrow_downward : Icons.arrow_upward);
                    final source = (t['source'] ?? '') as String;
                    final tag = source == 'salary'
                        ? 'حقوق'
                        : (source == 'tool_purchase'
                            ? 'خرید ابزار'
                            : (source == 'inventory_purchase'
                                ? 'خرید قطعات'
                                : (t['category'] ?? t['type'])));
                    final person = ((t['person_name'] ?? '') as String).trim();
                    return ListTile(
                      leading: CircleAvatar(backgroundColor: color.withOpacity(0.12), child: Icon(icon, color: color)),
                      title: Text(t['title'] as String, style: const TextStyle(fontSize: 14)),
                      subtitle: Text(
                        '${PersianUtils.formatDate(DateTime.tryParse(t['date'] as String? ?? '') ?? DateTime.now())} • $tag'
                        '${person.isEmpty ? '' : ' • $person'}',
                        style: const TextStyle(fontSize: 11),
                      ),
                      trailing: MoneyText(t['amount'] as int? ?? 0, withToman: true, compact: true, style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 13)),
                    );
                  }).toList(),
                );
              },
              loading: () => const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator())),
              error: (e, _) => Text(friendlyError(e)),
            );
          }),
          const SizedBox(height: 30),
        ],
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => showModalBottomSheet(
          context: context,
          showDragHandle: true,
          builder: (c) => SafeArea(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              ListTile(leading: const Icon(Icons.download, color: AppColors.success), title: const Text('ثبت دریافتی'), onTap: () { Navigator.pop(c); _open(context, ref, 'دریافت'); }),
              ListTile(leading: const Icon(Icons.upload, color: AppColors.danger), title: const Text('ثبت هزینه / پرداخت'), onTap: () { Navigator.pop(c); _open(context, ref, 'پرداخت'); }),
              ListTile(leading: const Icon(Icons.swap_horiz), title: const Text('انتقال بین حساب‌ها'), onTap: () { Navigator.pop(c); Navigator.push(context, MaterialPageRoute(builder: (_) => const TransferScreen())); }),
            ]),
          ),
        ),
        child: const Icon(Icons.add),
      ),
    ));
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
  final int value;
  final Color color;
  const _MiniStat({required this.label, required this.value, required this.color});
  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: const TextStyle(color: Colors.white70, fontSize: 11)),
      MoneyText(value, compact: true, style: TextStyle(color: color, fontSize: 13, fontWeight: FontWeight.bold)),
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
