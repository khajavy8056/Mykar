import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/persian_utils.dart';
import '../../core/widgets/common_widgets.dart';
import '../accounting/accounting_screen.dart';
import '../notifications/notification_center_screen.dart';

class DashboardScreen extends ConsumerWidget {
  final void Function(int tab) onNavigate;
  const DashboardScreen({super.key, required this.onNavigate});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stats = ref.watch(dashboardStatsProvider);
    final balance = ref.watch(totalBalanceProvider);

    return Scaffold(
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(dashboardStatsProvider);
          ref.invalidate(totalBalanceProvider);
          ref.invalidate(transactionsProvider);
        },
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            // هدر گرادیانی با موجودی کل
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 24),
              decoration: const BoxDecoration(gradient: AppColors.headerGradient, borderRadius: BorderRadius.vertical(bottom: Radius.circular(28))),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('مدیریت پروژه‌ها', style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold)),
                            Text('سلام، مدیر عزیز 👋', style: TextStyle(color: Colors.white70, fontSize: 13)),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'اعلان‌ها',
                        onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const NotificationCenterScreen())),
                        icon: const Icon(Icons.notifications_outlined, color: Colors.white),
                      ),
                      IconButton(onPressed: () => onNavigate(4), icon: const Icon(Icons.settings, color: Colors.white)),
                      CircleAvatar(backgroundColor: Colors.white.withOpacity(0.2), child: const Icon(Icons.person, color: Colors.white)),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(color: Colors.white.withOpacity(0.14), borderRadius: BorderRadius.circular(20), border: Border.all(color: Colors.white.withOpacity(0.2))),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('مجموع موجودی حساب‌ها', style: TextStyle(color: Colors.white70, fontSize: 12)),
                              const SizedBox(height: 6),
                              balance.when(
                                data: (v) => Text(PersianUtils.formatMoneyToman(v), style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold)),
                                loading: () => const Text('...', style: TextStyle(color: Colors.white)),
                                error: (_, __) => const Text('خطا', style: TextStyle(color: Colors.white)),
                              ),
                            ],
                          ),
                        ),
                        Container(padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: Colors.white.withOpacity(0.2), borderRadius: BorderRadius.circular(16)), child: const Icon(Icons.account_balance_wallet, color: Colors.white, size: 28)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            // درآمد / هزینه
            stats.when(
              data: (s) => Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    Expanded(child: StatCard(title: 'درآمد شناسایی‌شده', value: PersianUtils.formatMoney(s['income'] as int), subtitle: 'تومان', icon: Icons.arrow_upward, color: AppColors.success, onTap: () => onNavigate(2))),
                    const SizedBox(width: 12),
                    Expanded(child: StatCard(title: 'هزینه تحقق‌یافته', value: PersianUtils.formatMoney(s['expense'] as int), subtitle: 'تومان', icon: Icons.arrow_downward, color: AppColors.danger, onTap: () => onNavigate(2))),
                  ],
                ),
              ),
              loading: () => const SizedBox(height: 100, child: Center(child: CircularProgressIndicator())),
              error: (_, __) => const SizedBox.shrink(),
            ),
            const SizedBox(height: 12),
            stats.when(
              data: (s) => Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(children: [
                  Expanded(child: StatCard(title: 'مطالبات', value: PersianUtils.formatMoney(s['receivables'] as int), subtitle: 'تومان', icon: Icons.receipt_long, color: AppColors.success)),
                  const SizedBox(width: 12),
                  Expanded(child: StatCard(title: 'بدهی کارکنان', value: PersianUtils.formatMoney(s['payables'] as int), subtitle: 'تومان', icon: Icons.groups, color: AppColors.danger)),
                ]),
              ),
              loading: () => const SizedBox.shrink(),
              error: (_, __) => const SizedBox.shrink(),
            ),
            const SizedBox(height: 12),
            stats.when(
              data: (s) => Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: GlassCard(
                  gradient: AppColors.primaryGradient,
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AccountingScreen())),
                  child: Row(children: [
                    const Icon(Icons.calculate, color: Colors.white, size: 24),
                    const SizedBox(width: 10),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const Text('مرکز حسابداری', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13)),
                      Text('سود واقعی: ${PersianUtils.formatMoneyToman(s['profit'] as int)} • ${PersianUtils.toFaNum(s['issues'] as int)} مورد نیازمند بررسی',
                          style: const TextStyle(color: Colors.white70, fontSize: 10)),
                    ])),
                    const Icon(Icons.chevron_left, color: Colors.white70),
                  ]),
                ),
              ),
              loading: () => const SizedBox.shrink(),
              error: (_, __) => const SizedBox.shrink(),
            ),
            const SizedBox(height: 16),
            // اکشن‌های سریع
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: GridView.count(
                crossAxisCount: 3,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                childAspectRatio: 1.05,
                children: [
                  QuickAction(label: 'ثبت دریافتی', icon: Icons.download, color: AppColors.success, onTap: () => onNavigate(2)),
                  QuickAction(label: 'ثبت هزینه', icon: Icons.wallet, color: AppColors.accent, onTap: () => onNavigate(2)),
                  QuickAction(label: 'ثبت ورود نیروها', icon: Icons.schedule, color: AppColors.secondary, onTap: () => onNavigate(3)),
                  QuickAction(label: 'پروژه‌ها', icon: Icons.apartment, color: AppColors.moduleProjects, onTap: () => onNavigate(1)),
                  QuickAction(label: 'کارکنان', icon: Icons.groups, color: AppColors.moduleEmployees, onTap: () => onNavigate(3)),
                  QuickAction(label: 'ابزار و تجهیزات', icon: Icons.handyman, color: AppColors.moduleTools, onTap: () => onNavigate(3)),
                ],
              ),
            ),
            const SizedBox(height: 16),
            // نمودار روند
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: GlassCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('روند درآمد و هزینه', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                    const SizedBox(height: 4),
                    Text('۷ روز اخیر', style: TextStyle(fontSize: 12, color: Colors.grey.shade500)),
                    const SizedBox(height: 16),
                    SizedBox(height: 140, child: _TrendChart()),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            // هشدارها
            stats.when(
              data: (s) => Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('هشدارها', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                    const SizedBox(height: 10),
                    if ((s['brokenTools'] as int) > 0)
                      _AlertTile(icon: Icons.warning_amber, color: AppColors.warning, text: '${PersianUtils.toFaNum(s['brokenTools'])} ابزار نیازمند تعمیر', onTap: () => onNavigate(3)),
                    if ((s['overdueTasks'] as int) > 0)
                      _AlertTile(icon: Icons.task_alt, color: AppColors.danger, text: '${PersianUtils.toFaNum(s['overdueTasks'])} وظیفه عقب‌افتاده', onTap: () => onNavigate(3)),
                    if ((s['lowStock'] as int) > 0)
                      _AlertTile(icon: Icons.inventory_2, color: AppColors.accent, text: '${PersianUtils.toFaNum(s['lowStock'])} قلم کمبود موجودی', onTap: () => onNavigate(3)),
                    if ((s['issues'] as int) > 0)
                      _AlertTile(icon: Icons.health_and_safety, color: AppColors.warning, text: '${PersianUtils.toFaNum(s['issues'] as int)} مغایرت/هشدار حسابداری', onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AccountingScreen()))),
                    if ((s['brokenTools'] as int) == 0 && (s['overdueTasks'] as int) == 0 && (s['lowStock'] as int) == 0 && (s['issues'] as int) == 0)
                      const GlassCard(child: Text('هشداری وجود ندارد — همه‌چیز تحت کنترل است ✅')),
                  ],
                ),
              ),
              loading: () => const SizedBox.shrink(),
              error: (_, __) => const SizedBox.shrink(),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}

class _AlertTile extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String text;
  final VoidCallback onTap;
  const _AlertTile({required this.icon, required this.color, required this.text, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: GlassCard(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(children: [Icon(icon, color: color), const SizedBox(width: 10), Expanded(child: Text(text)), const Icon(Icons.arrow_back_ios_new, size: 14)]),
      ),
    );
  }
}

class _TrendChart extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final txs = ref.watch(transactionsProvider);
    return txs.when(
      data: (list) {
        // گروه‌بندی ۷ روز اخیر
        final now = DateTime.now();
        final income = List<double>.filled(7, 0);
        final expense = List<double>.filled(7, 0);
        for (final t in list) {
          final d = DateTime.tryParse(t['date'] as String? ?? '');
          if (d == null) continue;
          final diff = now.difference(d).inDays;
          if (diff < 0 || diff >= 7) continue;
          final idx = 6 - diff;
          final amt = ((t['amount'] as int?) ?? 0).toDouble();
          if (t['type'] == 'دریافت') income[idx] += amt;
          if (t['type'] == 'پرداخت') expense[idx] += amt;
        }
        List<FlSpot> spots(List<double> v) => List.generate(7, (i) => FlSpot(i.toDouble(), v[i]));
        return LineChart(
          LineChartData(
            gridData: const FlGridData(show: false),
            titlesData: const FlTitlesData(show: false),
            borderData: FlBorderData(show: false),
            lineBarsData: [
              LineChartBarData(spots: spots(income), isCurved: true, color: AppColors.success, barWidth: 3, dotData: const FlDotData(show: false)),
              LineChartBarData(spots: spots(expense), isCurved: true, color: AppColors.danger, barWidth: 3, dotData: const FlDotData(show: false)),
            ],
          ),
        );
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (_, __) => const Center(child: Text('نمودار در دسترس نیست')),
    );
  }
}
