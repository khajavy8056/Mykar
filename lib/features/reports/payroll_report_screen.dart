import 'package:flutter/material.dart';

import '../../core/accounting/payroll_service.dart';
import '../../core/database/app_database.dart';
import '../../core/settings/money_visibility.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/persian_utils.dart';
import '../../core/widgets/common_widgets.dart';
import '../../core/widgets/expandable_row.dart';

/// گزارش‌های قرارداد و حقوق:
///  ۱) محاسبات قطعی (snapshot) — مبلغ و مبنای همان زمان، بدون بازمحاسبه
///  ۲) تاریخچهٔ تغییر دستمزد هر نفر در هر پروژه (قبل/بعد)
class PayrollReportScreen extends StatefulWidget {
  final String? employeeId;
  final String? projectId;
  const PayrollReportScreen({super.key, this.employeeId, this.projectId});

  @override
  State<PayrollReportScreen> createState() => _PayrollReportScreenState();
}

class _PayrollReportScreenState extends State<PayrollReportScreen> {
  late Future<List<Map<String, dynamic>>> _snapshots = PayrollService.snapshots(employeeId: widget.employeeId, projectId: widget.projectId);
  late Future<List<Map<String, dynamic>>> _changes = PayrollService.wageChanges(employeeId: widget.employeeId, projectId: widget.projectId);
  bool _busy = false;

  void _reload() => setState(() {
        _snapshots = PayrollService.snapshots(employeeId: widget.employeeId, projectId: widget.projectId);
        _changes = PayrollService.wageChanges(employeeId: widget.employeeId, projectId: widget.projectId);
      });

  Future<void> _closePeriod() async {
    final now = DateTime.now();
    final from = TextEditingController(text: PersianUtils.formatDate(DateTime(now.year, now.month, 1)));
    final to = TextEditingController(text: PersianUtils.todayJalali());
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('بستن دورهٔ حقوق', style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('کارکرد بازه با نرخ معتبر همان روزها محاسبه و به‌صورت قطعی ذخیره می‌شود؛ از آن پس تغییر دستمزد این مبالغ را عوض نمی‌کند.',
              style: TextStyle(fontSize: 11.5)),
          const SizedBox(height: 10),
          TextField(controller: from, decoration: const InputDecoration(labelText: 'از تاریخ (شمسی)', isDense: true)),
          const SizedBox(height: 8),
          TextField(controller: to, decoration: const InputDecoration(labelText: 'تا تاریخ (شمسی)', isDense: true)),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('انصراف', style: TextStyle(fontSize: 12))),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('محاسبه و ثبت', style: TextStyle(fontSize: 12))),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _busy = true);
    try {
      final fromDate = PersianUtils.parseJalali(from.text);
      final toDate = PersianUtils.parseJalali(to.text);
      if (toDate.isBefore(fromDate)) {
        showAppSnack(context, 'تاریخ پایان نباید قبل از شروع باشد', isError: true);
        return;
      }
      final count = await PayrollService.close(fromDate, toDate);
      if (!mounted) return;
      showAppSnack(context, count == 0 ? 'در این بازه کارکردی برای محاسبه نبود' : '${PersianUtils.toFaNum(count)} ردیف حقوق به‌صورت قطعی ثبت شد');
      _reload();
    } catch (_) {
      if (mounted) showAppSnack(context, 'تاریخ شمسی نامعتبر است — مثال: ۱۴۰۵/۱۰/۰۲', isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final muted = AppColors.textMuted(Theme.of(context).brightness);
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('حقوق، قرارداد و تغییر دستمزد'),
          bottom: const TabBar(tabs: [Tab(text: 'محاسبات قطعی'), Tab(text: 'تاریخچهٔ دستمزد')]),
        ),
        body: TabBarView(children: [
          // ---------- محاسبات قطعی ----------
          FutureBuilder<List<Map<String, dynamic>>>(
            future: _snapshots,
            builder: (c, snap) {
              final rows = snap.data ?? const <Map<String, dynamic>>[];
              if (snap.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
              return ListView(padding: const EdgeInsets.all(16), children: [
                GlassCard(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Text('محاسبهٔ قطعی حقوق', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                    const SizedBox(height: 4),
                    Text('هر محاسبه یک‌بار ذخیره می‌شود (نرخ، ساعات و مبلغ همان زمان). تغییر دستمزد آینده، این اعداد را تغییر نمی‌دهد.',
                        style: TextStyle(fontSize: 10.5, color: muted)),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: _busy ? null : _closePeriod,
                        icon: const Icon(Icons.calculate, size: 18),
                        label: const Text('محاسبه و ثبت قطعی یک دوره', style: TextStyle(fontSize: 12)),
                      ),
                    ),
                  ]),
                ),
                const SizedBox(height: 12),
                if (rows.isEmpty)
                  const EmptyState(icon: Icons.receipt_long, message: 'هنوز محاسبهٔ قطعی ثبت نشده — یک دوره را ببندید')
                else
                  ...rows.map((r) {
                    final d = DateTime.tryParse((r['created_at'] ?? '') as String);
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: ExpandableRow(
                        summary: Row(children: [
                          const Icon(Icons.verified, size: 16, color: AppColors.success),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text('${r['from_date']} تا ${r['to_date']}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                              Text('${PersianUtils.toFaNum((r['days'] as int?) ?? 0)} روز • ${PersianUtils.durationText(Duration(minutes: (r['minutes'] as int?) ?? 0))}',
                                  style: TextStyle(fontSize: 10, color: muted)),
                            ]),
                          ),
                          MoneyText((r['amount'] as int?) ?? 0,
                              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.success)),
                        ]),
                        details: [
                          DetailLine(label: 'مبلغ قطعی', amount: (r['amount'] as int?) ?? 0, withToman: true, icon: Icons.payments_outlined),
                          DetailLine(label: 'نوع دستمزد', value: (r['wage_type'] ?? '-').toString(), icon: Icons.assignment_ind),
                          DetailLine(label: 'نرخ استفاده‌شده', amount: (r['rate'] as int?) ?? 0, withToman: true, icon: Icons.price_change),
                          DetailLine(label: 'روزهای کارکرد', value: PersianUtils.toFaNum((r['days'] as int?) ?? 0), icon: Icons.event_available),
                          DetailLine(label: 'دقیقهٔ اضافه‌کاری', value: PersianUtils.toFaNum((r['overtime_minutes'] as int?) ?? 0), icon: Icons.more_time),
                          DetailLine(label: 'ثبت در', value: d == null ? '-' : PersianUtils.formatDate(d), icon: Icons.lock_clock),
                        ],
                      ),
                    );
                  }),
              ]);
            },
          ),
          // ---------- تاریخچهٔ دستمزد ----------
          FutureBuilder<List<Map<String, dynamic>>>(
            future: _changes,
            builder: (c, snap) {
              final rows = snap.data ?? const <Map<String, dynamic>>[];
              if (snap.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
              if (rows.isEmpty) {
                return const EmptyState(icon: Icons.history, message: 'هنوز قراردادی ثبت نشده است');
              }
              return ListView(padding: const EdgeInsets.all(16), children: [
                Text('هر ردیف یک قرارداد با تاریخ اعتبار است؛ ردیف‌های «تغییر» مقدار قبلی و جدید را نشان می‌دهند.',
                    style: TextStyle(fontSize: 10.5, color: muted)),
                const SizedBox(height: 10),
                ...rows.take(80).map((r) {
                  final changed = r['is_change'] == true;
                  final d = DateTime.tryParse((r['effective_from'] ?? '') as String);
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: GlassCard(
                      padding: const EdgeInsets.all(11),
                      child: Row(children: [
                        Icon(changed ? Icons.trending_up : Icons.assignment,
                            size: 16, color: changed ? AppColors.accent : AppColors.secondary),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            MoneyValue((r['rate'] as int?) ?? 0,
                                withToman: true,
                                suffix: ' ${((r['wage_type'] ?? '').toString().contains('ساعت')) ? 'در ساعت' : 'در روز'}',
                                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                            if (changed)
                              MoneyValue((r['previous_rate'] as int?) ?? 0,
                                  withToman: true,
                                  prefix: 'قبلی: ',
                                  suffix: ' • ${r['previous_type']}',
                                  style: TextStyle(fontSize: 10, color: muted)),
                            Text('معتبر از ${d == null ? '-' : PersianUtils.formatDate(d)}${((r['note'] ?? '') as String).isEmpty ? '' : ' • ${r['note']}'}',
                                style: TextStyle(fontSize: 10, color: muted)),
                          ]),
                        ),
                        if (changed)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(color: AppColors.accent.withOpacity(0.15), borderRadius: BorderRadius.circular(8)),
                            child: const Text('تغییر', style: TextStyle(fontSize: 9, color: AppColors.accent, fontWeight: FontWeight.bold)),
                          ),
                      ]),
                    ),
                  );
                }),
              ]);
            },
          ),
        ]),
      ),
    );
  }
}
