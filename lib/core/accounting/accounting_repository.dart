import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data_revision.dart';
import '../database/app_database.dart';
import 'accounting_engine.dart';

/// بارگذاری همه داده‌های مالی و ساخت موتور حسابداری
/// همه صفحات مالی از همین منبع تغذیه می‌شوند تا اعداد یکسان و قابل تطبیق باشند.
class AccountingRepository {
  static Future<AccountingEngine> load() async {
    final results = await Future.wait([
      AppDatabase.query('accounts'),
      AppDatabase.query('transactions'),
      AppDatabase.query('employees'),
      AppDatabase.query('employee_rates'),
      AppDatabase.query('attendance'),
      AppDatabase.query('salary_payments'),
      AppDatabase.query('projects'),
      AppDatabase.query('inventory_items'),
      AppDatabase.query('inventory_movements'),
      AppDatabase.query('tools'),
      AppDatabase.query('tool_events'),
      AppDatabase.query('employee_adjustments'),
      AppDatabase.query('project_contracts'),
    ]);
    return AccountingEngine(
      accounts: results[0],
      transactions: results[1],
      employees: results[2],
      rates: results[3],
      attendance: results[4],
      salaryPayments: results[5],
      projects: results[6],
      inventoryItems: results[7],
      inventoryMovements: results[8],
      tools: results[9],
      toolEvents: results[10],
      employeeAdjustments: results[11],
      projectContracts: results[12],
    );
  }
}

/// موتور حسابداری مشترک؛ با هر تغییر مالی invalidate می‌شود
final accountingProvider = FutureProvider<AccountingEngine>((ref) {
  // با هر تغییر در دیتابیس، موتور و همهٔ اعداد وابسته تازه می‌شوند
  ref.watch(dataRevisionProvider);
  return AccountingRepository.load();
});
