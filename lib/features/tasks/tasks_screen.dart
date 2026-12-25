import '../../core/utils/error_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/database/app_database.dart';
import '../../core/providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/help/help_content.dart';
import '../../core/help/help_widgets.dart';
import '../../core/utils/list_ordering.dart';
import '../../core/utils/smart_search.dart';
import '../../core/utils/persian_utils.dart';
import '../../core/widgets/common_widgets.dart';
import '../../core/widgets/search_select.dart';

class TasksScreen extends ConsumerStatefulWidget {
  const TasksScreen({super.key});
  @override
  ConsumerState<TasksScreen> createState() => _TasksScreenState();
}

class _TasksScreenState extends ConsumerState<TasksScreen> {
  String? _statusFilter;
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final tasks = ref.watch(tasksProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('وظایف'), actions: const [SectionHelpButton(sectionId: 'tasks')]),
      body: Column(children: [
        SizedBox(height: 44, child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2), children: [
          _chip('همه', _statusFilter == null, () => setState(() => _statusFilter = null)),
          ...['انجام‌نشده', 'در حال انجام', 'متوقف', 'تکمیل‌شده'].map((s) => _chip(s, _statusFilter == s, () => setState(() => _statusFilter = s))),
        ])),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: TextField(
            decoration: const InputDecoration(hintText: 'جستجوی وظیفه: عنوان یا توضیح', prefixIcon: Icon(Icons.search)),
            onChanged: (v) => setState(() => _query = v),
          ),
        ),
        Expanded(child: tasks.when(
          data: (list) {
            final q = _query.trim();
            final matched = list.where((t) {
              final matchQ = SmartSearch.anyField([t['title'], t['description']], q);
              final matchS = _statusFilter == null || t['status'] == _statusFilter;
              return matchQ && matchS;
            });
            // وظیفه‌های تکمیل‌شده انتهای فهرست و کم‌رنگ
            final filtered = ListOrdering.sortByRank(
              matched,
              (t) => t['status'] == 'تکمیل‌شده' ? 1 : 0,
            );
            if (filtered.isEmpty) return const EmptyState(icon: Icons.task, message: 'وظیفه‌ای یافت نشد');
            return ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: filtered.length,
              itemBuilder: (c, i) {
                final t = filtered[i];
                final overdue = t['status'] != 'تکمیل‌شده' && (DateTime.tryParse(t['due_date'] as String? ?? '')?.isBefore(DateTime.now()) ?? false);
                final done = t['status'] == 'تکمیل‌شده';
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Opacity(
                    opacity: done ? 0.62 : 1,
                    child: GlassCard(
                    padding: const EdgeInsets.all(12),
                    child: Row(children: [
                      Checkbox(value: done, activeColor: AppColors.success, onChanged: (v) async {
                        await AppDatabase.update('tasks', {'status': v == true ? 'تکمیل‌شده' : 'انجام‌نشده', 'updated_at': DateTime.now().toIso8601String()}, where: 'id = ?', whereArgs: [t['id']]);
                        ref.invalidate(tasksProvider);
                      }),
                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(t['title'] as String, style: TextStyle(fontWeight: FontWeight.w600, decoration: done ? TextDecoration.lineThrough : null)),
                        Row(children: [
                          StatusBadge(status: t['status'] as String),
                          const SizedBox(width: 6),
                          StatusBadge(status: t['priority'] as String, color: t['priority'] == 'زیاد' ? AppColors.danger : (t['priority'] == 'کم' ? Colors.grey : AppColors.accent)),
                          if (overdue) ...[const SizedBox(width: 6), const StatusBadge(status: 'عقب‌افتاده', color: AppColors.danger)],
                        ]),
                        if (t['due_date'] != null) Text('مهلت: ${PersianUtils.formatDate(DateTime.tryParse(t['due_date'] as String) ?? DateTime.now())}', style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
                      ])),
                      IconButton(icon: const Icon(Icons.delete_outline, size: 18), onPressed: () async {
                        final ok = await showConfirmDialog(context, 'حذف وظیفه', 'این وظیفه حذف شود؟');
                        if (ok) {
                          await AppDatabase.delete('tasks', where: 'id = ?', whereArgs: [t['id']]);
                          await AppDatabase.logAudit('task', t['id'] as String, 'delete', t['title'] as String?);
                          ref.invalidate(tasksProvider);
                        }
                      }),
                    ]),
                  ),
                  ),
                );
              },
            );
          },
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(child: Text(friendlyError(e))),
        )),
      ]),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          await Navigator.push(context, MaterialPageRoute(builder: (_) => const TaskFormScreen()));
          ref.invalidate(tasksProvider);
        },
        icon: const Icon(Icons.add_task),
        label: const Text('وظیفه جدید'),
      ),
    );
  }

  Widget _chip(String l, bool s, VoidCallback onTap) => Padding(padding: const EdgeInsets.only(left: 8), child: ChoiceChip(label: Text(l), selected: s, onSelected: (_) => onTap()));
}

class TaskFormScreen extends ConsumerStatefulWidget {
  final String? projectId;
  const TaskFormScreen({super.key, this.projectId});
  @override
  ConsumerState<TaskFormScreen> createState() => _TaskFormScreenState();
}

class _TaskFormScreenState extends ConsumerState<TaskFormScreen> {
  final _title = TextEditingController();
  final _desc = TextEditingController();
  final _due = TextEditingController(text: PersianUtils.todayJalali());
  String _priority = 'متوسط';
  String? _projectId;

  @override
  void initState() {
    super.initState();
    _projectId = widget.projectId;
  }

  @override
  Widget build(BuildContext context) {
    final projects = ref.watch(projectsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('وظیفه جدید')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        TextField(controller: _title, decoration: const InputDecoration(labelText: 'عنوان وظیفه *')),
        const SizedBox(height: 12),
        TextField(controller: _desc, maxLines: 2, decoration: const InputDecoration(labelText: 'شرح')),
        const SizedBox(height: 12),
        projects.when(
          data: (list) => SearchSelectField(
            label: 'پروژه',
            icon: Icons.apartment,
            value: _projectId,
            allowNone: true,
            noneLabel: 'بدون پروژه',
            searchHint: 'نام پروژه را تایپ کنید…',
            options: searchOptionsFromRows(
              list,
              label: (p) => (p['name'] ?? '').toString(),
              subtitle: (p) => (p['client_name'] ?? '').toString(),
              keywords: (p) => '${p['code'] ?? ''} ${p['city'] ?? ''}',
            ),
            onChanged: (v) => setState(() => _projectId = v),
          ),
          loading: () => const LinearProgressIndicator(),
          error: (_, __) => const SizedBox.shrink(),
        ),
        const SizedBox(height: 12),
        TextField(controller: _due, decoration: const InputDecoration(labelText: 'مهلت انجام (شمسی)')),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          value: _priority,
          decoration: const InputDecoration(labelText: 'اولویت'),
          items: ['کم', 'متوسط', 'زیاد'].map((p) => DropdownMenuItem(value: p, child: Text(p))).toList(),
          onChanged: (v) => setState(() => _priority = v ?? _priority),
        ),
        const SizedBox(height: 20),
        SizedBox(height: 50, child: ElevatedButton(onPressed: _save, child: const Text('ثبت وظیفه'))),
      ]),
    );
  }

  Future<void> _save() async {
    if (_title.text.trim().isEmpty) { showAppSnack(context, 'عنوان الزامی است', isError: true); return; }
    final now = DateTime.now().toIso8601String();
    DateTime? due;
    try { due = PersianUtils.parseJalali(_due.text); } catch (_) {}
    await AppDatabase.insert('tasks', {
      'id': uid('task'), 'title': _title.text.trim(), 'description': _desc.text.trim(),
      'project_id': _projectId, 'due_date': due?.toIso8601String(), 'priority': _priority,
      'status': 'انجام‌نشده', 'created_at': now, 'updated_at': now,
    });
    if (mounted) { showAppSnack(context, 'وظیفه ثبت شد'); Navigator.pop(context); }
  }
}
