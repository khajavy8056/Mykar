import 'dart:async';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/data_revision.dart';
import '../../core/providers.dart';
import '../../core/settings/app_settings.dart';
import '../../core/utils/clock_service.dart';
import '../../core/utils/greeting.dart';
import '../../core/settings/money_visibility.dart';
import '../../core/theme/app_colors.dart';
import '../../core/help/help_content.dart';
import '../../core/help/help_widgets.dart';
import '../../core/theme/decor.dart';
import '../../core/utils/persian_utils.dart';
import '../../core/widgets/common_widgets.dart';
import '../accounting/accounting_screen.dart';
import '../finance/transaction_form_screen.dart';
import '../attendance/attendance_screen.dart';
import '../attendance/shift_pause.dart';
import '../attendance/group_checkout.dart';
import '../../core/database/app_database.dart';
import '../../core/utils/attendance_time.dart';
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

    return MoneyScope(child: Scaffold(
      body: RefreshIndicator(
        onRefresh: () async {
          refreshAllData(ref);
          await ref.read(dashboardStatsProvider.future);
        },
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            // هدر گرادیانی — با احترام کامل به نوار وضعیت گوشی
            Container(
              width: double.infinity,
              padding: EdgeInsets.fromLTRB(16, MediaQuery.of(context).padding.top + 10, 16, 22),
              decoration: const BoxDecoration(gradient: AppColors.headerGradient, borderRadius: BorderRadius.vertical(bottom: Radius.circular(28))),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // ردیف ابزارها بالای هدر؛ سلام و ساعت تمام‌عرض پایین‌تر می‌آیند تا متن بریده نشود
                  Row(
                    children: [
                      const _OwnerAvatar(),
                      const Spacer(),
                      const SectionHelpButton(sectionId: 'dashboard', color: Colors.white, size: 19),
                      const SizedBox(width: 2),
                      const MoneyVisibilityButton(color: Colors.white, size: 19),
                      IconButton(
                        tooltip: 'اعلان‌ها',
                        visualDensity: VisualDensity.compact,
                        onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const NotificationCenterScreen())),
                        icon: const Icon(Icons.notifications_outlined, color: Colors.white, size: 20),
                      ),
                      IconButton(
                        tooltip: 'تنظیمات',
                        visualDensity: VisualDensity.compact,
                        onPressed: () => onNavigate(4),
                        icon: const Icon(Icons.settings, color: Colors.white, size: 20),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  // سلامِ کامل با فضای کافی (تا دو خط) — دیگر پشت آیکون‌ها جا نمی‌ماند
                  const _GreetingHeader(),
                  const SizedBox(height: 16),
                  Row(children: [
                    Expanded(
                      child: _QuickActionButton(
                        label: 'ثبت دریافتی',
                        icon: Icons.south_west,
                        // سبز، هم‌رنگ «دریافتی/واریزی» در بقیهٔ برنامه
                        color: const Color(0xFF16A34A),
                        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const TransactionFormScreen(type: 'دریافت'))),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _QuickActionButton(
                        label: 'ثبت مخارج',
                        icon: Icons.north_east,
                        color: const Color(0xFFDC2626),
                        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const TransactionFormScreen(type: 'پرداخت'))),
                      ),
                    ),
                  ]),
                ],
              ),
            ),
            const SizedBox(height: 14),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: _LiveAttendanceCard(),
            ),
            const SizedBox(height: 12),
            stats.when(
              data: (s) => Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(children: [
                  Expanded(child: StatCard(title: 'مطالبات', amount: s['receivables'] as int, subtitle: 'تومان', icon: Icons.receipt_long, color: AppColors.success)),
                  const SizedBox(width: 12),
                  Expanded(child: StatCard(title: 'بدهی کارکنان', amount: s['payables'] as int, subtitle: 'تومان', icon: Icons.groups, color: AppColors.danger)),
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
                      Text('ترازنامه، تناقض‌ها و سندهای نیازمند بررسی • ${PersianUtils.toFaNum(s['issues'] as int)} مورد',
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
                  QuickAction(label: 'ثبت حضور', icon: Icons.fact_check_outlined, color: AppColors.success, onTap: () => _push(context, const AttendanceScreen())),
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
    ));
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
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.bold, height: 1.35),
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


/// کارت حضور زندهٔ داشبورد: چه کسی همین حالا سرِ کار است + ثبت خروج سریع
/// اگر کسی حاضر نباشد، همان کارت میان‌بر مستقیم «ثبت ورود» می‌شود.
class _LiveAttendanceCard extends StatefulWidget {
  const _LiveAttendanceCard();

  @override
  State<_LiveAttendanceCard> createState() => _LiveAttendanceCardState();
}

class _LiveAttendanceCardState extends State<_LiveAttendanceCard> {
  bool _loading = true;
  List<Map<String, dynamic>> _rows = const [];
  final Set<String> _selected = {};
  bool _selectionMode = false;

  void _toggleRow(String id) {
    setState(() {
      if (!_selected.remove(id)) _selected.add(id);
      if (_selected.isEmpty) _selectionMode = false;
    });
  }

  void _startSelection(String id) {
    setState(() {
      _selectionMode = true;
      _selected.add(id);
    });
  }

  void _exitSelection() => setState(() {
        _selectionMode = false;
        _selected.clear();
      });

  /// خروج چند نفره با تاریخ/ساعت مشترک — خروج تکی دست‌نخورده است
  Future<void> _groupCheckout() async {
    final chosen = _rows.where((r) => _selected.contains(r['id'] as String?)).toList();
    if (chosen.isEmpty) return;
    final result = await showGroupCheckoutSheet(context, chosen);
    if (!mounted) return;
    _exitSelection();
    await _load();
    if (result == null) return;
    final msg = result.saved > 0 ? 'خروج ${PersianUtils.toFaNum(result.saved)} نفر ثبت شد' : 'خروجی ثبت نشد';
    showAppSnack(
      context,
      result.hasSkipped ? '$msg — ${result.skipped.length} مورد رد شد' : msg,
      isError: result.saved == 0,
    );
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final open = await AppDatabase.query(
        'attendance',
        where: "(status = 'باز' OR check_out IS NULL OR check_out = '')",
        orderBy: 'date DESC, check_in DESC',
        limit: 20,
      );
      final employees = await AppDatabase.query('employees');
      final projects = await AppDatabase.query('projects');
      final empMap = {for (final e in employees) e['id'] as String: e};
      final projMap = {for (final p in projects) p['id'] as String: p};
      final rows = open.map((a) {
        final emp = empMap[a['employee_id']] ?? <String, dynamic>{};
        final proj = projMap[a['project_id']] ?? <String, dynamic>{};
        return <String, dynamic>{
          ...a,
          'emp_name': '${emp['first_name'] ?? ''} ${emp['last_name'] ?? ''}'.trim(),
          'emp_photo': emp['avatar_key'],
          'project_name': proj['name'] ?? '',
        };
      }).toList();
      if (!mounted) return;
      setState(() {
        _rows = rows;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  Future<void> _checkOut(Map<String, dynamic> record) async {
    await showCheckOutSheet(context, record);
    await _load();
  }

  Future<void> _openAttendance() async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => const AttendanceScreen()));
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final muted = AppColors.textMuted(Theme.of(context).brightness);
    final now = ClockService.now();
    if (_loading) {
      return const GlassCard(
        padding: EdgeInsets.all(14),
        child: SizedBox(height: 36, child: Center(child: CircularProgressIndicator(strokeWidth: 2))),
      );
    }
    if (_rows.isEmpty) {
      return GlassCard(
        onTap: _openAttendance,
        child: Row(children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: AppColors.success.withOpacity(0.12), borderRadius: BorderRadius.circular(14)),
            child: const Icon(Icons.login, color: AppColors.success, size: 20),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('هیچ‌کس الان سرِ کار نیست', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5)),
              Text('برای ثبت ورود امروز، همین‌جا بزنید', style: TextStyle(fontSize: 10.5, color: muted)),
            ]),
          ),
          const Icon(Icons.chevron_left, size: 18),
        ]),
      );
    }
    return GlassCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(Icons.timelapse, size: 16, color: AppColors.success),
          const SizedBox(width: 6),
          Expanded(
            child: Text('حاضرین الان (${PersianUtils.toFaNum(_rows.length)})',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5)),
          ),
          TextButton.icon(
            onPressed: _openAttendance,
            icon: const Icon(Icons.add, size: 14),
            label: const Text('ثبت ورود', style: TextStyle(fontSize: 10.5)),
          ),
        ]),
        const SizedBox(height: 4),
        ..._rows.take(4).map((r) {
          final start = AttendanceTime.startOf(r, fallback: now);
          final minutes = start == null ? 0 : now.difference(start).inMinutes;
          final selected = _selected.contains(r['id'] as String?);
          return GestureDetector(
            behavior: HitTestBehavior.translucent,
            onLongPress: () => _startSelection(r['id'] as String? ?? ''),
            onTap: _selectionMode ? () => _toggleRow(r['id'] as String? ?? '') : null,
            child: Container(
              margin: const EdgeInsets.symmetric(vertical: 1),
              padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
              decoration: selected
                  ? BoxDecoration(
                      color: AppColors.primary.withOpacity(0.07),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.primary.withOpacity(0.5)),
                    )
                  : null,
              child: Row(children: [
              if (_selectionMode)
                Padding(
                  padding: const EdgeInsets.only(left: 2),
                  child: Icon(
                    selected ? Icons.check_circle : Icons.radio_button_unchecked,
                    size: 18,
                    color: selected ? AppColors.primary : AppColors.textMuted(Theme.of(context).brightness),
                  ),
                ),
              EmployeeAvatar(
                assetKey: r['emp_photo'] as String?,
                name: (r['emp_name'] as String?) ?? 'کارمند',
                size: 34,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text((r['emp_name'] as String?)?.isEmpty == true ? 'کارمند' : r['emp_name'] as String,
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                  Text(
                    '${(r['project_name'] as String?)?.isEmpty == true ? 'بدون پروژه' : r['project_name']} • ورود ${PersianUtils.timeText(r['check_in'] as String?)} • ${PersianUtils.durationText(Duration(minutes: minutes.clamp(0, 100000)))}',
                    style: TextStyle(fontSize: 9.5, color: muted),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ]),
              ),
              if (!_selectionMode) ...[
                // دکمهٔ ریز استراحت/توقف شیفت (فقط شیفت بازِ امروز)
                ShiftPauseButton(attendance: r, onChanged: _load),
                const SizedBox(width: 6),
                SizedBox(
                  height: 30,
                  child: FilledButton(
                    style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 10)),
                    onPressed: () => _checkOut(r),
                    child: const Text('خروج', style: TextStyle(fontSize: 10.5)),
                  ),
                ),
              ],
            ]),
            ),
          );
        }),
        if (_rows.length > 4)
          Text('و ${PersianUtils.toFaNum(_rows.length - 4)} نفر دیگر — برای همه، صفحهٔ حضور و غیاب را باز کنید',
              style: TextStyle(fontSize: 9.5, color: muted)),
        // ---------- نوار انتخاب گروهی ----------
        if (_selectionMode)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Row(children: [
              TextButton(onPressed: _exitSelection, child: const Text('انصراف', style: TextStyle(fontSize: 10.5))),
              const SizedBox(width: 4),
              Expanded(
                child: TextButton(
                  onPressed: () => setState(() {
                    _selected
                      ..clear()
                      ..addAll(_rows.take(4).map((r) => r['id'] as String? ?? ''));
                  }),
                  child: const Text('همه', style: TextStyle(fontSize: 10.5)),
                ),
              ),
              Expanded(
                flex: 2,
                child: SizedBox(
                  height: 36,
                  child: ElevatedButton.icon(
                    onPressed: _selected.isEmpty ? null : _groupCheckout,
                    icon: const Icon(Icons.done_all, size: 16),
                    label: Text('خروج همه (${PersianUtils.toFaNum(_selected.length)})', style: const TextStyle(fontSize: 11)),
                  ),
                ),
              ),
            ]),
          )
        else
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Row(children: [
              const FieldHelpIcon(content: HelpBook.groupCheckout, size: 16),
              Text('برای خروج چند نفر با هم، انگشت را روی کارت نگه دارید',
                  style: TextStyle(fontSize: 9, color: muted)),
            ]),
          ),
      ]),
    );
  }
}

/// دکمهٔ میان‌بر مالی صفحهٔ اصلی — همان فرم دریافت/پرداخت بخش مالی
class _QuickActionButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  const _QuickActionButton({required this.label, required this.icon, required this.color, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withOpacity(0.16),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.white.withOpacity(0.28)),
            gradient: LinearGradient(colors: [color.withOpacity(0.95), color.withOpacity(0.75)], begin: Alignment.topRight, end: Alignment.bottomLeft),
          ),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(icon, color: Colors.white, size: 18),
            const SizedBox(width: 8),
            Text(label, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13)),
          ]),
        ),
      ),
    );
  }
}

/// خلاصهٔ کوچک درآمد/هزینه با آیکون چشم (مبلغ در صورت مخفی بودن ستاره می‌شود)
