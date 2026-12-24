import 'package:flutter/material.dart';
import '../../core/database/app_database.dart';
import '../../core/utils/smart_search.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/persian_utils.dart';
import '../../core/widgets/common_widgets.dart';
import '../employees/employees_screen.dart';
import '../projects/projects_screen.dart';
import '../tools/tools_screen.dart';
import '../warehouse/warehouse_screen.dart';
import '../../core/settings/money_visibility.dart';

/// جستجوی سراسری در تمام موجودیت‌ها
class GlobalSearchScreen extends StatefulWidget {
  const GlobalSearchScreen({super.key});
  @override
  State<GlobalSearchScreen> createState() => _GlobalSearchScreenState();
}

class _GlobalSearchScreenState extends State<GlobalSearchScreen> {
  final _ctrl = TextEditingController();
  Map<String, List<Map<String, dynamic>>> _results = {};
  bool _searching = false;

  @override
  Widget build(BuildContext context) {
    return MoneyScope(child: Scaffold(
      appBar: AppBar(title: const Text('جستجوی سراسری'), actions: const [MoneyVisibilityButton()]),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: TextField(
            controller: _ctrl,
            autofocus: true,
            decoration: InputDecoration(hintText: 'نام کارمند، پروژه، ابزار، تراکنش...', prefixIcon: const Icon(Icons.search), suffixIcon: _ctrl.text.isNotEmpty ? IconButton(icon: const Icon(Icons.clear), onPressed: () { _ctrl.clear(); setState(() => _results = {}); }) : null),
            onChanged: (v) { setState(() {}); if (v.trim().length >= 2) _search(v.trim()); else setState(() => _results = {}); },
          ),
        ),
        if (_searching) const LinearProgressIndicator(),
        Expanded(
          child: _results.isEmpty
              ? EmptyState(icon: Icons.search, message: _ctrl.text.length < 2 ? 'حداقل ۲ حرف وارد کنید' : 'نتیجه‌ای یافت نشد')
              : ListView(padding: const EdgeInsets.symmetric(horizontal: 16), children: _results.entries.map((e) {
                  return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Text('${e.key} (${PersianUtils.toFaNum(e.value.length)})', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.primary))),
                    ...e.value.map((r) => Card(
                      margin: const EdgeInsets.only(bottom: 6),
                      child: ListTile(
                        dense: true,
                        title: Text(r['title'] as String, style: const TextStyle(fontSize: 13)),
                        subtitle: r['amount'] is int
                            ? Row(children: [
                                Flexible(child: Text(r['subtitle'] as String, style: const TextStyle(fontSize: 11), overflow: TextOverflow.ellipsis)),
                                const SizedBox(width: 6),
                                MoneyText(r['amount'] as int, withToman: true, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
                              ])
                            : Text(r['subtitle'] as String, style: const TextStyle(fontSize: 11)),
                        trailing: const Icon(Icons.arrow_back_ios_new, size: 12),
                        onTap: () => _navigate(e.key, r),
                      ),
                    )),
                    const SizedBox(height: 8),
                  ]);
                }).toList()),
        ),
      ]),
    ));
  }

  Future<void> _search(String q) async {
    setState(() => _searching = true);
    final query = q.trim();
    final results = <String, List<Map<String, dynamic>>>{};
    if (query.isEmpty) {
      if (mounted) setState(() { _results = results; _searching = false; });
      return;
    }

    // جستجوی کلمه‌محور روی همان داده‌ها (فارسی/عربی و نیم‌فاصله یکسان می‌شوند)
    final projects = (await AppDatabase.query('projects'))
        .where((p) => SmartSearch.anyField([p['name'], p['client_name'], p['code'], p['city'], p['province'], p['address']], query))
        .toList();
    if (projects.isNotEmpty) results['پروژه‌ها'] = projects.map((p) => {'title': p['name'], 'subtitle': '${p['status']} •', 'amount': p['contract_amount'] as int? ?? 0, 'id': p['id'], 'type': 'project'}).toList();

    final employees = (await AppDatabase.query('employees'))
        .where((e) => SmartSearch.anyField([e['first_name'], e['last_name'], e['mobile'], e['specialty'], e['position'], e['national_id']], query))
        .toList();
    if (employees.isNotEmpty) results['کارکنان'] = employees.map((e) => {'title': '${e['first_name']} ${e['last_name']}', 'subtitle': '${e['specialty'] ?? ''} • ${PersianUtils.toFa((e['mobile'] as String?) ?? '')}', 'id': e['id'], 'type': 'employee'}).toList();

    final tools = (await AppDatabase.query('tools'))
        .where((t) => SmartSearch.anyField([t['name'], t['code'], t['serial_number'], t['brand'], t['model'], t['category']], query))
        .toList();
    if (tools.isNotEmpty) results['ابزارها'] = tools.map((t) => {'title': t['name'], 'subtitle': '${t['health_status']} • محل: ${t['location'] ?? '-'}', 'id': t['id'], 'type': 'tool'}).toList();

    final txs = (await AppDatabase.query('transactions', orderBy: 'date DESC', limit: 500))
        .where((t) => SmartSearch.anyField([t['title'], t['tracking_number'], t['description'], t['person_name']], query))
        .take(30)
        .toList();
    if (txs.isNotEmpty) results['تراکنش‌ها'] = txs.map((t) => {'title': t['title'], 'subtitle': '${t['type']} • ${PersianUtils.formatDate(DateTime.tryParse(t['date'] as String) ?? DateTime.now())}', 'amount': t['amount'] as int? ?? 0, 'id': t['id'], 'type': 'transaction'}).toList();

    final items = (await AppDatabase.query('inventory_items'))
        .where((i) => SmartSearch.anyField([i['name'], i['code'], i['category'], i['unit']], query))
        .toList();
    if (items.isNotEmpty) results['انبار'] = items.map((i) => {'title': i['name'], 'subtitle': 'موجودی: ${PersianUtils.toFaNum(i['stock'] ?? 0)} ${i['unit']}', 'id': i['id'], 'type': 'inventory'}).toList();

    final tasks = (await AppDatabase.query('tasks'))
        .where((t) => SmartSearch.anyField([t['title'], t['description']], query))
        .toList();
    if (tasks.isNotEmpty) results['وظایف'] = tasks.map((t) => {'title': t['title'], 'subtitle': t['status'] as String, 'id': t['id'], 'type': 'task'}).toList();

    final docs = (await AppDatabase.query('documents'))
        .where((d) => SmartSearch.anyField([d['title'], d['type'], d['description']], query))
        .toList();
    if (docs.isNotEmpty) results['اسناد'] = docs.map((d) => {'title': d['title'], 'subtitle': d['type'] as String, 'id': d['id'], 'type': 'document'}).toList();

    if (mounted) setState(() { _results = results; _searching = false; });
  }

  void _navigate(String category, Map<String, dynamic> r) {
    switch (r['type']) {
      case 'project':
        Navigator.push(context, MaterialPageRoute(builder: (_) => ProjectDetailScreen(projectId: r['id'] as String)));
        break;
      case 'employee':
        Navigator.push(context, MaterialPageRoute(builder: (_) => EmployeeDetailScreen(employeeId: r['id'] as String)));
        break;
      case 'tool':
        Navigator.push(context, MaterialPageRoute(builder: (_) => ToolDetailScreen(toolId: r['id'] as String)));
        break;
      case 'inventory':
        Navigator.push(context, MaterialPageRoute(builder: (_) => InventoryMovementsScreen(itemId: r['id'] as String)));
        break;
      default:
        showAppSnack(context, '${r['title']} — ${r['subtitle']}');
    }
  }
}
