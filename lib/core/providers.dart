import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'accounting/accounting_repository.dart';
import 'data_revision.dart';
import 'database/app_database.dart';

String uid(String prefix) => '$prefix-${DateTime.now().microsecondsSinceEpoch}';

// ---------- Accounts ----------
final accountsProvider = FutureProvider<List<Map<String, dynamic>>>((ref) async {
  ref.watch(dataRevisionProvider);
  return AppDatabase.query('accounts', orderBy: 'created_at DESC');
});

final totalBalanceProvider = FutureProvider<int>((ref) async {
  final engine = await ref.watch(accountingProvider.future);
  final balances = engine.accountBalances();
  return balances.values.fold<int>(0, (a, b) => a + b);
});

final incomeExpenseProvider = FutureProvider<({int income, int expense, int profit})>((ref) async {
  final engine = await ref.watch(accountingProvider.future);
  final summary = engine.summary();
  return (income: summary.revenue, expense: summary.expenses, profit: summary.netProfit);
});

// ---------- Projects ----------
final projectsProvider = FutureProvider<List<Map<String, dynamic>>>((ref) async {
  ref.watch(dataRevisionProvider);
  return AppDatabase.query('projects', orderBy: 'updated_at DESC');
});

final projectDetailProvider = FutureProvider.family<Map<String, dynamic>?, String>((ref, id) async {
  ref.watch(dataRevisionProvider);
  final rows = await AppDatabase.query('projects', where: 'id = ?', whereArgs: [id]);
  return rows.isEmpty ? null : rows.first;
});

// ---------- Employees ----------
final employeesProvider = FutureProvider<List<Map<String, dynamic>>>((ref) async {
  ref.watch(dataRevisionProvider);
  return AppDatabase.query('employees', orderBy: 'created_at DESC');
});

// ---------- Attendance ----------
final attendanceProvider = FutureProvider<List<Map<String, dynamic>>>((ref) async {
  ref.watch(dataRevisionProvider);
  return AppDatabase.query('attendance', orderBy: 'date DESC, created_at DESC', limit: 200);
});

// ---------- Transactions ----------
final transactionsProvider = FutureProvider<List<Map<String, dynamic>>>((ref) async {
  ref.watch(dataRevisionProvider);
  return AppDatabase.query('transactions', orderBy: 'date DESC, created_at DESC', limit: 500);
});

// ---------- Tools ----------
final toolsProvider = FutureProvider<List<Map<String, dynamic>>>((ref) async {
  ref.watch(dataRevisionProvider);
  return AppDatabase.query('tools', orderBy: 'updated_at DESC');
});

// ---------- Inventory ----------
final inventoryProvider = FutureProvider<List<Map<String, dynamic>>>((ref) async {
  ref.watch(dataRevisionProvider);
  return AppDatabase.query('inventory_items', orderBy: 'updated_at DESC');
});

// ---------- Tasks ----------
final tasksProvider = FutureProvider<List<Map<String, dynamic>>>((ref) async {
  ref.watch(dataRevisionProvider);
  return AppDatabase.query('tasks', orderBy: 'updated_at DESC');
});

// ---------- Documents ----------
final documentsProvider = FutureProvider<List<Map<String, dynamic>>>((ref) async {
  ref.watch(dataRevisionProvider);
  return AppDatabase.query('documents', orderBy: 'created_at DESC');
});

// ---------- Theme ----------
final themeModeProvider = StateProvider<String>((ref) => 'system');

// ---------- Dashboard stats ----------
final dashboardStatsProvider = FutureProvider<Map<String, dynamic>>((ref) async {
  ref.watch(dataRevisionProvider);
  final engine = await ref.watch(accountingProvider.future);
  final summary = engine.summary();
  final projects = engine.projects;
  final employees = engine.employees;
  final tools = engine.tools;
  final tasks = await AppDatabase.query('tasks');
  final inventory = engine.inventoryItems;

  final activeProjects = projects.where((p) => p['status'] == 'فعال').length;
  final brokenTools = tools.where((t) => t['health_status'] == 'خراب' || t['health_status'] == 'نیازمند تعمیر').length;
  final overdueTasks = tasks.where((t) {
    if (t['status'] == 'تکمیل‌شده') return false;
    final due = t['due_date'] as String?;
    if (due == null || due.isEmpty) return false;
    return DateTime.tryParse(due)?.isBefore(DateTime.now()) ?? false;
  }).length;
  final lowStock = inventory.where((i) => ((i['stock'] as int?) ?? 0) <= ((i['min_stock'] as int?) ?? 0)).length;
  final findings = engine.audit();

  return {
    'income': summary.revenue,
    'expense': summary.expenses,
    'profit': summary.netProfit,
    'activeProjects': activeProjects,
    'totalProjects': projects.length,
    'employees': employees.length,
    'tools': tools.length,
    'brokenTools': brokenTools,
    'overdueTasks': overdueTasks,
    'lowStock': lowStock,
    'receivables': summary.receivables,
    'payables': summary.employeePayables,
    'cash': summary.cashAndBank,
    'issues': findings.where((f) => f.severity != 'info').length,
  };
});

/// پاک‌کردن همهٔ کش‌های داده — بعد از عوض شدن دیتابیس (ورود/خروج پیش‌نمایش)
void resetDataCaches(BuildContext context) {
  try {
    final c = ProviderScope.containerOf(context, listen: false);
    c.invalidate(accountingProvider);
    c.invalidate(accountsProvider);
    c.invalidate(totalBalanceProvider);
    c.invalidate(incomeExpenseProvider);
    c.invalidate(projectsProvider);
    c.invalidate(projectDetailProvider);
    c.invalidate(employeesProvider);
    c.invalidate(attendanceProvider);
    c.invalidate(transactionsProvider);
    c.invalidate(toolsProvider);
    c.invalidate(inventoryProvider);
    c.invalidate(tasksProvider);
    c.invalidate(documentsProvider);
    c.invalidate(dashboardStatsProvider);
  } catch (_) {}
}
