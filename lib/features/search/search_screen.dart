import 'package:flutter/material.dart';
import '../../core/database/app_database.dart';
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
    final results = <String, List<Map<String, dynamic>>>{};

    final projects = await AppDatabase.query('projects', where: 'name LIKE ? OR client_name LIKE ? OR code LIKE ?', whereArgs: ['%$q%', '%$q%', '%$q%']);
    if (projects.isNotEmpty) results['پروژه‌ها'] = projects.map((p) => {'title': p['name'], 'subtitle': '${p['status']} •', 'amount': p['contract_amount'] as int? ?? 0, 'id': p['id'], 'type': 'project'}).toList();

    final employees = await AppDatabase.query('employees', where: 'first_name LIKE ? OR last_name LIKE ? OR mobile LIKE ? OR specialty LIKE ?', whereArgs: ['%$q%', '%$q%', '%$q%', '%$q%']);
    if (employees.isNotEmpty) results['کارکنان'] = employees.map((e) => {'title': '${e['first_name']} ${e['last_name']}', 'subtitle': '${e['specialty'] ?? ''} • ${PersianUtils.toFa((e['mobile'] as String?) ?? '')}', 'id': e['id'], 'type': 'employee'}).toList();

    final tools = await AppDatabase.query('tools', where: 'name LIKE ? OR code LIKE ? OR serial_number LIKE ?', whereArgs: ['%$q%', '%$q%', '%$q%']);
    if (tools.isNotEmpty) results['ابزارها'] = tools.map((t) => {'title': t['name'], 'subtitle': '${t['health_status']} • محل: ${t['location'] ?? '-'}', 'id': t['id'], 'type': 'tool'}).toList();

    final txs = await AppDatabase.query('transactions', where: 'title LIKE ? OR tracking_number LIKE ? OR description LIKE ? OR person_name LIKE ?', whereArgs: ['%$q%', '%$q%', '%$q%', '%$q%'], limit: 30);
    if (txs.isNotEmpty) results['تراکنش‌ها'] = txs.map((t) => {'title': t['title'], 'subtitle': '${t['type']} • ${PersianUtils.formatDate(DateTime.tryParse(t['date'] as String) ?? DateTime.now())}', 'amount': t['amount'] as int? ?? 0, 'id': t['id'], 'type': 'transaction'}).toList();

    final items = await AppDatabase.query('inventory_items', where: 'name LIKE ? OR code LIKE ?', whereArgs: ['%$q%', '%$q%']);
    if (items.isNotEmpty) results['انبار'] = items.map((i) => {'title': i['name'], 'subtitle': 'موجودی: ${PersianUtils.toFaNum(i['stock'] ?? 0)} ${i['unit']}', 'id': i['id'], 'type': 'inventory'}).toList();

    final tasks = await AppDatabase.query('tasks', where: 'title LIKE ? OR description LIKE ?', whereArgs: ['%$q%', '%$q%']);
    if (tasks.isNotEmpty) results['وظایف'] = tasks.map((t) => {'title': t['title'], 'subtitle': t['status'] as String, 'id': t['id'], 'type': 'task'}).toList();

    final docs = await AppDatabase.query('documents', where: 'title LIKE ?', whereArgs: ['%$q%']);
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
