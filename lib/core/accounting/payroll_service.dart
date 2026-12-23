import 'dart:math';

import '../database/activity_log.dart';
import '../database/app_database.dart';
import '../utils/persian_utils.dart';
import 'accounting_engine.dart';
import 'accounting_repository.dart';

/// یک ردیف «محاسبهٔ قطعی حقوق» — مبلغ و مبنای آن برای همیشه ذخیره می‌شود.
class PayrollLine {
  final String employeeId;
  final String employeeName;
  final String? projectId;
  final String projectName;
  final int days;
  final int minutes;
  final int overtimeMinutes;
  final String wageType;
  final int rate;
  final int amount;

  const PayrollLine({
    required this.employeeId,
    required this.employeeName,
    required this.projectId,
    required this.projectName,
    required this.days,
    required this.minutes,
    required this.overtimeMinutes,
    required this.wageType,
    required this.rate,
    required this.amount,
  });
}

/// بستن دورهٔ حقوق: کارکرد بازهٔ انتخابی با «نرخ معتبر همان روز» محاسبه و
/// به‌صورت قطعی ذخیره می‌شود. از آن پس تغییر دستمزد، این مبالغ را عوض نمی‌کند.
class PayrollService {
  PayrollService._();

  /// محاسبهٔ ردیف‌های حقوق برای بازه (بدون ذخیره) — برای پیش‌نمایش و تست
  static Future<List<PayrollLine>> preview(DateTime from, DateTime to) async {
    final engine = await AccountingRepository.load();
    return aggregate(engine.attendance, engine, from, to);
  }

  /// تجمیع خالص کارکرد بازه بر اساس نرخ معتبر همان روز/پروژه (قابل تست)
  static List<PayrollLine> aggregate(
    List<Map<String, dynamic>> attendanceList,
    AccountingEngine engine,
    DateTime from,
    DateTime to,
  ) {
    final fromKey = _dayKey(from);
    final toKey = _dayKey(to);
    final buckets = <String, PayrollLine>{};

    for (final a in attendanceList) {
      final day = (a['date'] as String?) ?? '';
      final key = day.length >= 10 ? day.substring(0, 10) : day;
      if (key.isEmpty || key.compareTo(fromKey) < 0 || key.compareTo(toKey) > 0) continue;
      if ((a['type'] as String?) == 'غیبت') continue;
      final earning = engine.attendanceEarning(a);
      if (earning <= 0) continue;
      final empId = a['employee_id'] as String? ?? '';
      final projectId = (a['project_id'] as String?) ?? '';
      final bucketKey = '$empId|$projectId';
      final date = DateTime.tryParse(day) ?? DateTime.now();
      final rate = engine.rateAt(empId, date, projectId: projectId);
      final type = engine.wageTypeAt(empId, date, projectId: projectId);
      final prev = buckets[bucketKey];
      final emp = engine.employees.firstWhere((e) => e['id'] == empId, orElse: () => const {});
      final project = engine.projects.firstWhere((p) => p['id'] == projectId, orElse: () => const {});
      buckets[bucketKey] = PayrollLine(
        employeeId: empId,
        employeeName: emp.isEmpty ? 'کارمند' : '${emp['first_name']} ${emp['last_name']}',
        projectId: projectId.isEmpty ? null : projectId,
        projectName: project.isEmpty ? 'بدون پروژه' : (project['name'] as String? ?? 'بدون پروژه'),
        days: (prev?.days ?? 0) + 1,
        minutes: (prev?.minutes ?? 0) + ((a['work_minutes'] as int?) ?? 0) + ((a['overtime_minutes'] as int?) ?? 0),
        overtimeMinutes: (prev?.overtimeMinutes ?? 0) + ((a['overtime_minutes'] as int?) ?? 0),
        wageType: type,
        rate: rate,
        amount: (prev?.amount ?? 0) + earning,
      );
    }
    final list = buckets.values.toList()..sort((a, b) => b.amount.compareTo(a.amount));
    return list;
  }

  /// ثبت قطعی محاسبات بازه — هر ردیف یک‌بار ذخیره و در گزارش‌ها از همین می‌خوانیم
  static Future<int> close(DateTime from, DateTime to, {String? note}) async {
    final lines = await preview(from, to);
    final now = DateTime.now().toIso8601String();
    var saved = 0;
    for (final l in lines) {
      await AppDatabase.insert('payroll_snapshots', {
        'id': 'pr-${DateTime.now().microsecondsSinceEpoch}-${l.employeeId}-${l.projectId ?? 'none'}',
        'employee_id': l.employeeId,
        'project_id': l.projectId,
        'from_date': _dayKey(from),
        'to_date': _dayKey(to),
        'days': l.days,
        'minutes': l.minutes,
        'overtime_minutes': l.overtimeMinutes,
        'wage_type': l.wageType,
        'rate': l.rate,
        'amount': l.amount,
        'note': note ?? '',
        'created_at': now,
      });
      await ActivityLog.add(
        entityType: 'payroll',
        entityId: l.employeeId,
        projectId: l.projectId,
        employeeId: l.employeeId,
        action: 'ثبت قطعی محاسبهٔ حقوق',
        after: '${PersianUtils.formatMoneyToman(l.amount)} — ${l.days} روز',
        note: '${l.employeeName}${l.projectId == null ? '' : ' — ${l.projectName}'}',
      );
      saved++;
    }
    return saved;
  }

  /// محاسبات قطعی‌شده (برای گزارش) — این اعداد هرگز بازمحاسبه نمی‌شوند
  static Future<List<Map<String, dynamic>>> snapshots({String? employeeId, String? projectId}) async {
    final where = <String>[];
    final args = <Object?>[];
    if (employeeId != null) {
      where.add('employee_id = ?');
      args.add(employeeId);
    }
    if (projectId != null) {
      where.add('project_id = ?');
      args.add(projectId);
    }
    return AppDatabase.query(
      'payroll_snapshots',
      where: where.isEmpty ? null : where.join(' AND '),
      whereArgs: args.isEmpty ? null : args,
      orderBy: 'created_at DESC',
      limit: 200,
    );
  }

  /// تغییرات دستمزد (تاریخچه) برای گزارش — با مقدار قبل/بعد هر تغییر
  static Future<List<Map<String, dynamic>>> wageChanges({String? employeeId, String? projectId}) async {
    final where = <String>[];
    final args = <Object?>[];
    if (employeeId != null) {
      where.add('employee_id = ?');
      args.add(employeeId);
    }
    if (projectId != null) {
      where.add('project_id = ?');
      args.add(projectId);
    }
    final rows = await AppDatabase.query(
      'project_contracts',
      where: where.isEmpty ? null : where.join(' AND '),
      whereArgs: args.isEmpty ? null : args,
      orderBy: 'employee_id ASC, project_id ASC, effective_from ASC',
      limit: 400,
    );
    // هر ردیف با ردیف قبلیِ همان (کارمند، پروژه) مقایسه می‌شود
    final prev = <String, Map<String, dynamic>>{};
    final out = <Map<String, dynamic>>[];
    for (final r in rows) {
      final key = '${r['employee_id']}|${r['project_id']}';
      final p = prev[key];
      out.add({
        ...r,
        'previous_rate': p?['rate'],
        'previous_type': p?['wage_type'],
        'is_change': p != null && (p['rate'] != r['rate'] || p['wage_type'] != r['wage_type']),
      });
      prev[key] = r;
    }
    return out.reversed.toList();
  }

  static String _dayKey(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  /// تفکیک دستمزد روز/ساعت برای نمایش خلاصه (بدون side-effect)
  static ({int days, int hours}) splitMinutes(int minutes) {
    final h = minutes ~/ 60;
    final d = max(0, minutes) ~/ (8 * 60);
    return (days: d, hours: h);
  }
}
