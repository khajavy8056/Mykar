import 'package:flutter/material.dart';

import '../../core/accounting/payroll_service.dart';
import '../../core/settings/money_visibility.dart';
import '../../core/theme/app_colors.dart';
import '../../core/help/help_content.dart';
import '../../core/help/help_widgets.dart';
import '../../core/utils/persian_utils.dart';
import '../../core/widgets/common_widgets.dart';

/// تاریخچهٔ دستمزد هر نفر در هر پروژه (قبل/بعد).
///
/// تصمیم محصول (نسخهٔ ۱.۸): «محاسبهٔ قطعی دوره» و «دورهٔ حقوق» حذف شدند؛
/// درآمد هر روز همان‌روز قطعی است و تغییر نرخ فقط از لحظهٔ ثبت خودش به بعد
/// در محاسبات اثر می‌گذارد. این صفحه فقط تاریخچهٔ نرخ‌ها را نشان می‌دهد.
class PayrollReportScreen extends StatefulWidget {
  final String? employeeId;
  final String? projectId;
  const PayrollReportScreen({super.key, this.employeeId, this.projectId});

  @override
  State<PayrollReportScreen> createState() => _PayrollReportScreenState();
}

class _PayrollReportScreenState extends State<PayrollReportScreen> {
  late Future<List<Map<String, dynamic>>> _changes =
      PayrollService.wageChanges(employeeId: widget.employeeId, projectId: widget.projectId);

  @override
  Widget build(BuildContext context) {
    final muted = AppColors.textMuted(Theme.of(context).brightness);
    return MoneyScope(
      child: Scaffold(
        appBar: AppBar(
          title: const Text('تاریخچهٔ دستمزد'),
          actions: [
            const SectionHelpButton(sectionId: 'wages'),
            const MoneyVisibilityButton(),
            IconButton(
              icon: const Icon(Icons.refresh),
              onPressed: () => setState(() {
                _changes = PayrollService.wageChanges(employeeId: widget.employeeId, projectId: widget.projectId);
              }),
            ),
          ],
        ),
        body: FutureBuilder<List<Map<String, dynamic>>>(
          future: _changes,
          builder: (c, snap) {
            if (snap.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            final rows = snap.data ?? const <Map<String, dynamic>>[];
            if (rows.isEmpty) {
              return const EmptyState(icon: Icons.history, message: 'هنوز قراردادی ثبت نشده است');
            }
            return ListView(padding: const EdgeInsets.all(16), children: [
              GlassCard(
                padding: const EdgeInsets.all(12),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Icon(Icons.info_outline, size: 16, color: AppColors.secondary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'درآمد هر روز کاری همان لحظهٔ ثبت قطعی است. اگر نرخ دستمزد عوض شود، '
                      'فقط روزهای بعد از تاریخ اعتبار با نرخ جدید حساب می‌شوند و گذشته دست‌نخورده می‌ماند.',
                      style: TextStyle(fontSize: 10.5, height: 1.7, color: muted),
                    ),
                  ),
                ]),
              ),
              const SizedBox(height: 12),
              ...rows.take(100).map((r) {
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
                          Text(
                              'معتبر از ${d == null ? '-' : PersianUtils.formatDate(d)}${((r['note'] ?? '') as String).isEmpty ? '' : ' • ${r['note']}'}',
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
      ),
    );
  }
}
