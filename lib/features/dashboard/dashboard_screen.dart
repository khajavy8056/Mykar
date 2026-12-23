import 'dart:async';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/providers.dart';
import '../../core/settings/app_settings.dart';
import '../../core/utils/clock_service.dart';
import '../../core/utils/greeting.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/decor.dart';
import '../../core/utils/persian_utils.dart';
import '../../core/widgets/common_widgets.dart';
import '../accounting/accounting_screen.dart';
import '../attendance/attendance_screen.dart';
import '../attendance/salary_screen.dart';
import '../employees/employees_screen.dart';
import '../notifications/notification_center_screen.dart';
import '../tools/tools_screen.dart';
import '../warehouse/warehouse_screen.dart';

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
                      const Expanded(child: _GreetingHeader()),
                      IconButton(
                        tooltip: 'اعلان‌ها',
                        onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const NotificationCenterScreen())),
                        icon: const Icon(Icons.notifications_outlined, color: Colors.white),
                      ),
                      IconButton(onPressed: () => onNavigate(4), icon: const Icon(Icons.settings, color: Colors.white)),
                      const _OwnerAvatar(),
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
                  QuickAction(label: 'ثبت ورود', icon: Icons.login, color: AppColors.secondary, onTap: () => _push(context, const CheckInScreen())),
                  QuickAction(label: 'کارکنان', icon: Icons.groups, color: AppColors.moduleEmployees, onTap: () => _push(context, const EmployeesScreen())),
                  QuickAction(label: 'حقوق', icon: Icons.payments, color: AppColors.success, onTap: () => _push(context, const SalaryScreen())),
                  QuickAction(label: 'پروژه‌ها', icon: Icons.apartment, color: AppColors.moduleProjects, onTap: () => onNavigate(1)),
                  QuickAction(label: 'ابزار', icon: Icons.handyman, color: AppColors.moduleTools, onTap: () => _push(context, const ToolsScreen())),
                  QuickAction(label: 'انبار', icon: Icons.inventory_2, color: AppColors.moduleWarehouse, onTap: () => _push(context, const WarehouseScreen())),
                ],
              ),
            ),
            const SizedBox(height: 16),
            // ترکیب هزینه‌ها و وضعیت پروژه‌ها — نمودار دایره‌ای
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(children: [
                const Expanded(child: _ExpenseDonut()),
                const SizedBox(width: 12),
                const Expanded(child: _ProjectDonut()),
              ]),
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

void _push(BuildContext context, Widget screen) {
  Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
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

/// نمودار دایره‌ای ترکیب هزینه‌ها — پنج دستهٔ اصلی
class _ExpenseDonut extends ConsumerWidget {
  const _ExpenseDonut();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final txs = ref.watch(transactionsProvider);
    final brightness = Theme.of(context).brightness;
    return GlassCard(
      padding: const EdgeInsets.all(14),
      child: txs.when(
        data: (list) {
          final byCat = <String, int>{};
          for (final t in list) {
            if (t['type'] != 'پرداخت') continue;
            final cat = (t['category'] as String?) ?? 'سایر';
            byCat[cat] = (byCat[cat] ?? 0) + ((t['amount'] as int?) ?? 0);
          }
          final sorted = byCat.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
          final top = sorted.take(4).toList();
          final rest = sorted.skip(4).fold<int>(0, (s, e) => s + e.value);
          if (rest > 0) top.add(MapEntry('سایر', rest));
          final total = top.fold<int>(0, (s, e) => s + e.value);
          if (total == 0) {
            return Column(children: [
              const SizedBox(height: 6),
              Icon(Icons.pie_chart_outline, color: AppColors.textMuted(brightness)),
              const SizedBox(height: 6),
              const Text('هزینه‌ای ثبت نشده', style: TextStyle(fontSize: 11)),
              const SizedBox(height: 12),
            ]);
          }
          final colors = [AppColors.danger, AppColors.accent, AppColors.secondary, AppColors.info, AppColors.purpleGradient.colors.first];
          return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              const Icon(Icons.pie_chart, size: 15, color: AppColors.danger),
              const SizedBox(width: 6),
              const Text('ترکیب هزینه‌ها', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
            ]),
            const SizedBox(height: 8),
            SizedBox(
              height: 104,
              child: PieChart(
                PieChartData(
                  sectionsSpace: 2,
                  centerSpaceRadius: 30,
                  startDegreeOffset: -90,
                  sections: top.asMap().entries.map((e) {
                    final pct = (e.value.value * 100 / total).round();
                    return PieChartSectionData(
                      value: e.value.value.toDouble(),
                      color: colors[e.key % colors.length],
                      radius: 24,
                      showTitle: pct >= 15,
                      title: '$pct٪',
                      titleStyle: const TextStyle(fontSize: 9, color: Colors.white, fontWeight: FontWeight.bold),
                    );
                  }).toList(),
                ),
              ),
            ),
            const SizedBox(height: 6),
            ...top.asMap().entries.take(3).map((e) => Padding(
                  padding: const EdgeInsets.only(bottom: 3),
                  child: Row(children: [
                    Container(width: 8, height: 8, decoration: BoxDecoration(color: colors[e.key % colors.length], shape: BoxShape.circle)),
                    const SizedBox(width: 5),
                    Expanded(
                      child: Text(e.value.key,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 9.5, color: AppColors.textSecondary(brightness))),
                    ),
                  ]),
                )),
          ]);
        },
        loading: () => const SizedBox(height: 150, child: Center(child: CircularProgressIndicator(strokeWidth: 2))),
        error: (_, __) => const SizedBox(height: 150),
      ),
    );
  }
}

/// نمودار دایره‌ای وضعیت پروژه‌ها
class _ProjectDonut extends ConsumerWidget {
  const _ProjectDonut();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final projects = ref.watch(projectsProvider);
    final brightness = Theme.of(context).brightness;
    return GlassCard(
      padding: const EdgeInsets.all(14),
      child: projects.when(
        data: (list) {
          if (list.isEmpty) {
            return Column(children: [
              const SizedBox(height: 6),
              Icon(Icons.donut_large, color: AppColors.textMuted(brightness)),
              const SizedBox(height: 6),
              const Text('پروژه‌ای ثبت نشده', style: TextStyle(fontSize: 11)),
              const SizedBox(height: 12),
            ]);
          }
          final counts = <String, int>{};
          for (final p in list) {
            final st = (p['status'] as String?) ?? 'سایر';
            counts[st] = (counts[st] ?? 0) + 1;
          }
          final entries = counts.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
          final total = list.length;
          Color colorOf(String s) {
            if (s.contains('تکمیل')) return AppColors.success;
            if (s.contains('فعال')) return AppColors.primaryLight;
            if (s.contains('توقف') || s.contains('لغو')) return AppColors.danger;
            return AppColors.accent;
          }
          return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              const Icon(Icons.donut_large, size: 15, color: AppColors.primaryLight),
              const SizedBox(width: 6),
              const Text('وضعیت پروژه‌ها', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
            ]),
            const SizedBox(height: 8),
            Stack(alignment: Alignment.center, children: [
              SizedBox(
                height: 104,
                child: PieChart(
                  PieChartData(
                    sectionsSpace: 2,
                    centerSpaceRadius: 30,
                    startDegreeOffset: -90,
                    sections: entries
                        .map((e) => PieChartSectionData(
                              value: e.value.toDouble(),
                              color: colorOf(e.key),
                              radius: 24,
                              showTitle: false,
                            ))
                        .toList(),
                  ),
                ),
              ),
              Column(mainAxisSize: MainAxisSize.min, children: [
                Text(PersianUtils.toFaNum(total), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                Text('پروژه', style: TextStyle(fontSize: 9, color: AppColors.textMuted(brightness))),
              ]),
            ]),
            const SizedBox(height: 6),
            ...entries.take(3).map((e) => Padding(
                  padding: const EdgeInsets.only(bottom: 3),
                  child: Row(children: [
                    Container(width: 8, height: 8, decoration: BoxDecoration(color: colorOf(e.key), shape: BoxShape.circle)),
                    const SizedBox(width: 5),
                    Expanded(
                      child: Text(e.key,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 9.5, color: AppColors.textSecondary(brightness))),
                    ),
                  ]),
                )),
          ]);
        },
        loading: () => const SizedBox(height: 150, child: Center(child: CircularProgressIndicator(strokeWidth: 2))),
        error: (_, __) => const SizedBox(height: 150),
      ),
    );
  }
}


/// کارت بالای داشبورد: ساعت روز، تاریخ شمسی، ساعت زنده و سلامِ متناسب با وقت روز
class _GreetingHeader extends StatefulWidget {
  const _GreetingHeader();

  @override
  State<_GreetingHeader> createState() => _GreetingHeaderState();
}

class _GreetingHeaderState extends State<_GreetingHeader> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    // هر ۲۰ ثانیه ساعت و سلام تازه می‌شود (بدون مصرف زیاد باتری)
    _timer = Timer.periodic(const Duration(seconds: 20), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final now = ClockService.now();
    final name = AppSettings.displayName;
    final clock = '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(children: [
          Icon(Greeting.iconForHour(now.hour), color: Colors.amber.shade300, size: 18),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              Greeting.line(now, name),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
            ),
          ),
        ]),
        const SizedBox(height: 4),
        Row(children: [
          const Icon(Icons.schedule, color: Colors.white70, size: 13),
          const SizedBox(width: 4),
          Text(PersianUtils.toFa(clock), style: const TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w600)),
          const SizedBox(width: 10),
          const Icon(Icons.calendar_month, color: Colors.white70, size: 13),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              PersianUtils.formatDate(now),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.white70, fontSize: 11),
            ),
          ),
        ]),
      ],
    );
  }
}


/// تصویر پروفایل مدیر در هدر داشبورد (اگر عکسی ثبت شده باشد)
class _OwnerAvatar extends StatelessWidget {
  const _OwnerAvatar();

  @override
  Widget build(BuildContext context) {
    final photo = AppSettings.get(AppSettings.ownerPhoto);
    final name = AppSettings.displayName;
    if (photo != null && photo.isNotEmpty) {
      return EmployeeAvatar(assetKey: photo, name: name.isEmpty ? 'مدیر' : name, size: 36);
    }
    return EmployeeAvatar(assetKey: null, name: name.isEmpty ? 'مدیر' : name, size: 36);
  }
}
