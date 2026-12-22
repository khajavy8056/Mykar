import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'database/app_database.dart';

String uid(String prefix) => '$prefix-${DateTime.now().microsecondsSinceEpoch}';

// ---------- Accounts ----------
final accountsProvider = FutureProvider<List<Map<String, dynamic>>>((ref) async {
  return AppDatabase.query('accounts', orderBy: 'created_at DESC');
});

final totalBalanceProvider = FutureProvider<int>((ref) async {
  final accounts = await ref.watch(accountsProvider.future);
  final txs = await AppDatabase.query('transactions');
  var total = 0;
  for (final a in accounts) {
    total += (a['initial_balance'] as int?) ?? 0;
  }
  for (final t in txs) {
    final amt = (t['amount'] as int?) ?? 0;
    if (t['type'] == 'دریافت') total += amt;
    if (t['type'] == 'پرداخت') total -= amt;
    // انتقال بین حساب‌ها روی مجموع کل اثر ندارد
  }
  return total;
});

final incomeExpenseProvider = FutureProvider<({int income, int expense, int profit})>((ref) async {
  final txs = await AppDatabase.query('transactions');
  var income = 0, expense = 0;
  for (final t in txs) {
    final amt = (t['amount'] as int?) ?? 0;
    if (t['type'] == 'دریافت') income += amt;
    if (t['type'] == 'پرداخت') expense += amt;
  }
  return (income: income, expense: expense, profit: income - expense);
});

// ---------- Projects ----------
final projectsProvider = FutureProvider<List<Map<String, dynamic>>>((ref) async {
  return AppDatabase.query('projects', orderBy: 'updated_at DESC');
});

final projectDetailProvider = FutureProvider.family<Map<String, dynamic>?, String>((ref, id) async {
  final rows = await AppDatabase.query('projects', where: 'id = ?', whereArgs: [id]);
  return rows.isEmpty ? null : rows.first;
});

// ---------- Employees ----------
final employeesProvider = FutureProvider<List<Map<String, dynamic>>>((ref) async {
  return AppDatabase.query('employees', orderBy: 'created_at DESC');
});

// ---------- Attendance ----------
final attendanceProvider = FutureProvider<List<Map<String, dynamic>>>((ref) async {
  return AppDatabase.query('attendance', orderBy: 'date DESC, created_at DESC', limit: 200);
});

// ---------- Transactions ----------
final transactionsProvider = FutureProvider<List<Map<String, dynamic>>>((ref) async {
  return AppDatabase.query('transactions', orderBy: 'date DESC, created_at DESC', limit: 500);
});

// ---------- Tools ----------
final toolsProvider = FutureProvider<List<Map<String, dynamic>>>((ref) async {
  return AppDatabase.query('tools', orderBy: 'updated_at DESC');
});

// ---------- Inventory ----------
final inventoryProvider = FutureProvider<List<Map<String, dynamic>>>((ref) async {
  return AppDatabase.query('inventory_items', orderBy: 'updated_at DESC');
});

// ---------- Tasks ----------
final tasksProvider = FutureProvider<List<Map<String, dynamic>>>((ref) async {
  return AppDatabase.query('tasks', orderBy: 'updated_at DESC');
});

// ---------- Documents ----------
final documentsProvider = FutureProvider<List<Map<String, dynamic>>>((ref) async {
  return AppDatabase.query('documents', orderBy: 'created_at DESC');
});

// ---------- Theme ----------
final themeModeProvider = StateProvider<String>((ref) => 'system');

// ---------- Dashboard stats ----------
final dashboardStatsProvider = FutureProvider<Map<String, dynamic>>((ref) async {
  final projects = await AppDatabase.query('projects');
  final employees = await AppDatabase.query('employees');
  final tools = await AppDatabase.query('tools');
  final tasks = await AppDatabase.query('tasks');
  final inventory = await AppDatabase.query('inventory_items');
  final txs = await AppDatabase.query('transactions');

  var income = 0, expense = 0;
  for (final t in txs) {
    final amt = (t['amount'] as int?) ?? 0;
    if (t['type'] == 'دریافت') income += amt;
    if (t['type'] == 'پرداخت') expense += amt;
  }
  final activeProjects = projects.where((p) => p['status'] == 'فعال').length;
  final brokenTools = tools.where((t) => t['health_status'] == 'خراب' || t['health_status'] == 'نیازمند تعمیر').length;
  final overdueTasks = tasks.where((t) {
    if (t['status'] == 'تکمیل‌شده') return false;
    final due = t['due_date'] as String?;
    if (due == null || due.isEmpty) return false;
    return DateTime.tryParse(due)?.isBefore(DateTime.now()) ?? false;
  }).length;
  final lowStock = inventory.where((i) => ((i['stock'] as int?) ?? 0) <= ((i['min_stock'] as int?) ?? 0)).length;

  return {
    'income': income,
    'expense': expense,
    'profit': income - expense,
    'activeProjects': activeProjects,
    'totalProjects': projects.length,
    'employees': employees.length,
    'tools': tools.length,
    'brokenTools': brokenTools,
    'overdueTasks': overdueTasks,
    'lowStock': lowStock,
  };
});
