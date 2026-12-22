import 'package:flutter/material.dart';
import '../../core/database/app_database.dart';
import '../../core/providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/persian_utils.dart';
import '../../core/widgets/common_widgets.dart';

/// دوره‌های حقوق — ماهانه یا بازه دلخواه
class SalaryPeriodsScreen extends StatefulWidget {
  const SalaryPeriodsScreen({super.key});
  @override
  State<SalaryPeriodsScreen> createState() => _SalaryPeriodsScreenState();
}

class _SalaryPeriodsScreenState extends State<SalaryPeriodsScreen> {
  Future<List<Map<String, dynamic>>> _load() => AppDatabase.query('salary_periods', orderBy: 'start_date DESC');

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('دوره‌های حقوق')),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: _load(),
        builder: (c, snap) {
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final list = snap.data!;
          if (list.isEmpty) return const EmptyState(icon: Icons.date_range, message: 'دوره‌ای تعریف نشده است');
          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: list.length,
            itemBuilder: (c, i) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: GlassCard(
                padding: const EdgeInsets.all(14),
                child: Row(children: [
                  const Icon(Icons.date_range, color: AppColors.secondary),
                  const SizedBox(width: 10),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(list[i]['title'] as String, style: const TextStyle(fontWeight: FontWeight.bold)),
                    Text('${PersianUtils.formatDate(DateTime.parse(list[i]['start_date'] as String))} تا ${PersianUtils.formatDate(DateTime.parse(list[i]['end_date'] as String))}', style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
                  ])),
                  IconButton(icon: const Icon(Icons.delete_outline, size: 18), onPressed: () async {
                    final ok = await showConfirmDialog(context, 'حذف دوره', 'این دوره حذف شود؟ پرداخت‌های مرتبط حفظ می‌شوند.');
                    if (ok) {
                      await AppDatabase.delete('salary_periods', where: 'id = ?', whereArgs: [list[i]['id']]);
                      await AppDatabase.logAudit('salary_period', list[i]['id'] as String, 'delete', null);
                      setState(() {});
                    }
                  }),
                ]),
              ),
            ),
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _addDialog(context),
        icon: const Icon(Icons.add),
        label: const Text('دوره جدید'),
      ),
    );
  }

  Future<void> _addDialog(BuildContext context) async {
    final title = TextEditingController();
    final now = DateTime.now();
    title.text = PersianUtils.formatDate(DateTime(now.year, now.month, 1));
    final start = TextEditingController(text: PersianUtils.formatDate(DateTime(now.year, now.month, 1)));
    final end = TextEditingController(text: PersianUtils.todayJalali());
    await showDialog(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('دوره حقوق جدید'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: title, decoration: const InputDecoration(labelText: 'عنوان دوره')),
          const SizedBox(height: 10),
          TextField(controller: start, decoration: const InputDecoration(labelText: 'از تاریخ (شمسی)')),
          const SizedBox(height: 10),
          TextField(controller: end, decoration: const InputDecoration(labelText: 'تا تاریخ (شمسی)')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('انصراف')),
          ElevatedButton(onPressed: () async {
            try {
              final s = PersianUtils.parseJalali(start.text);
              final e = PersianUtils.parseJalali(end.text);
              await AppDatabase.insert('salary_periods', {
                'id': uid('per'), 'title': title.text.isEmpty ? 'دوره حقوق' : title.text,
                'start_date': s.toIso8601String(), 'end_date': e.toIso8601String(),
                'created_at': DateTime.now().toIso8601String(),
              });
              if (c.mounted) Navigator.pop(c);
            } catch (_) {
              if (c.mounted) showAppSnack(c, 'تاریخ نامعتبر است', isError: true);
            }
          }, child: const Text('ثبت')),
        ],
      ),
    );
    setState(() {});
  }
}
