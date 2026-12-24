import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/accounting/accounting_engine.dart';
import '../../core/accounting/accounting_repository.dart';
import '../../core/database/app_database.dart';
import '../../core/utils/attendance_time.dart';
import '../../core/utils/persian_utils.dart';

/// سه حالت گزارش یک کارمند — دقیقاً همان‌طور که در فرم انتخاب می‌شود
enum EmployeeReportMode { attendance, finance, both }

extension EmployeeReportModeLabel on EmployeeReportMode {
  String get label => switch (this) {
        EmployeeReportMode.attendance => 'گزارش حضور و غیاب (کارکرد)',
        EmployeeReportMode.finance => 'گزارش مالی (واریز/پاداش/جریمه)',
        EmployeeReportMode.both => 'گزارش ترکیبی (کارکرد + مالی)',
      };

  bool get hasAttendance => this != EmployeeReportMode.finance;
  bool get hasFinance => this != EmployeeReportMode.attendance;
}

/// یک ردیف حضور: دقیقاً «روز فلان از ساعت چند تا چند، نرخ آن روز، مبلغ آن روز»
class EmployeeAttendanceRow {
  final DateTime date;
  final String projectName;
  final String checkIn;
  final String checkOut;
  final int breakMinutes;
  final int workMinutes;
  final int overtimeMinutes;
  final int baseRate;
  final int contractRate;
  final int amount;
  final String source;
  final String wageType;
  final String note;

  const EmployeeAttendanceRow({
    required this.date,
    required this.projectName,
    required this.checkIn,
    required this.checkOut,
    required this.breakMinutes,
    required this.workMinutes,
    required this.overtimeMinutes,
    required this.baseRate,
    required this.contractRate,
    required this.amount,
    required this.source,
    required this.wageType,
    this.note = '',
  });

  bool get isOpen => checkOut.isEmpty;
}

/// یک ردیف مالی: واریز حقوق، پاداش، جریمه یا تراکنش — با تاریخ و ساعت (و ثانیهٔ ثبت)
class EmployeeFinanceRow {
  final DateTime at;
  final String kind;
  final String title;
  final int amount;
  final String direction;
  final String projectName;
  final String account;
  final int second;

  const EmployeeFinanceRow({
    required this.at,
    required this.kind,
    required this.title,
    required this.amount,
    required this.direction,
    this.projectName = '',
    this.account = '',
    this.second = 0,
  });

  /// ساعت:دقیقه:ثانیه به ارقام لاتین (برای اکسل)
  String get clockRaw =>
      '${at.hour.toString().padLeft(2, '0')}:${at.minute.toString().padLeft(2, '0')}:${second.toString().padLeft(2, '0')}';

  /// همان ساعت با ارقام فارسی (برای نمایش و PDF)
  String get clockFa => PersianUtils.toFa(clockRaw);
}

/// دادهٔ کامل یک کارمند در گزارش
class EmployeeReportSection {
  final Map<String, dynamic> employee;
  final List<EmployeeAttendanceRow> attendance;
  final List<EmployeeFinanceRow> finance;

  const EmployeeReportSection({
    required this.employee,
    required this.attendance,
    required this.finance,
  });

  String get name {
    final n = '${employee['first_name'] ?? ''} ${employee['last_name'] ?? ''}'.trim();
    return n.isEmpty ? 'کارمند' : n;
  }

  int get totalMinutes => attendance.fold<int>(0, (s, r) => s + r.workMinutes);
  int get totalOvertime => attendance.fold<int>(0, (s, r) => s + r.overtimeMinutes);
  int get totalEarned => attendance.fold<int>(0, (s, r) => s + r.amount);
  int get documentsCount => attendance.length;

  int get totalSalary => finance.where((r) => r.kind == 'حقوق').fold<int>(0, (s, r) => s + r.amount);
  int get totalBonus => finance.where((r) => r.kind == 'پاداش').fold<int>(0, (s, r) => s + r.amount);
  int get totalPenalty => finance.where((r) => r.kind == 'جریمه').fold<int>(0, (s, r) => s + r.amount);
  int get totalCashIn => finance.where((r) => r.direction == 'واریز به کارمند').fold<int>(0, (s, r) => s + r.amount);
  int get totalCashOut => finance.where((r) => r.direction == 'دریافت از کارمند').fold<int>(0, (s, r) => s + r.amount);

  /// مانده: کارکرد + پاداش − جریمه − همهٔ واریزی‌های نقدی به کارمند
  ///
  /// توجه: پرداخت حقوق خودش یکی از «واریزی به کارمند» است؛ پس یک‌بار کم می‌شود
  /// (کم کردن جداگانهٔ [totalSalary] باعث دوباره‌شماری می‌شد).
  int get balance => totalEarned + totalBonus - totalPenalty - totalCashIn + totalCashOut;

  String get fileSafeName => name.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');
}

/// خروجی کامل گزارش (چند کارمند با هم)
class EmployeeReport {
  final DateTime generatedAt;
  final EmployeeReportMode mode;
  final DateTime? from;
  final DateTime? to;
  final String? projectId;
  final String projectName;
  final List<EmployeeReportSection> sections;

  const EmployeeReport({
    required this.generatedAt,
    required this.mode,
    required this.from,
    required this.to,
    required this.projectId,
    required this.projectName,
    required this.sections,
  });

  int get totalMinutes => sections.fold<int>(0, (s, e) => s + e.totalMinutes);
  int get totalEarned => sections.fold<int>(0, (s, e) => s + e.totalEarned);
  int get totalSalary => sections.fold<int>(0, (s, e) => s + e.totalSalary);
  int get totalBonus => sections.fold<int>(0, (s, e) => s + e.totalBonus);
  int get totalPenalty => sections.fold<int>(0, (s, e) => s + e.totalPenalty);
  int get balance => sections.fold<int>(0, (s, e) => s + e.balance);

  String get rangeLabel {
    final f = from == null ? 'ابتدا' : PersianUtils.formatDate(from!);
    final t = to == null ? 'امروز' : PersianUtils.formatDate(to!);
    return '$f تا $t';
  }

  /// فایل‌سازی: نام پیشنهادی فایل خروجی
  String get fileBaseName {
    final stamp = '${generatedAt.year}${generatedAt.month.toString().padLeft(2, '0')}'
        '${generatedAt.day.toString().padLeft(2, '0')}-'
        '${generatedAt.hour.toString().padLeft(2, '0')}${generatedAt.minute.toString().padLeft(2, '0')}';
    if (sections.length == 1) return 'گزارش-${sections.first.fileSafeName}-$stamp';
    return 'گزارش-${PersianUtils.toFaNum(sections.length)}-نفر-$stamp';
  }
}

bool _inRange(DateTime? at, DateTime? from, DateTime? to) {
  if (at == null) return true;
  final day = DateTime(at.year, at.month, at.day);
  if (from != null && day.isBefore(DateTime(from.year, from.month, from.day))) return false;
  if (to != null && day.isAfter(DateTime(to.year, to.month, to.day))) return false;
  return true;
}

DateTime? _parseAt(Map<String, dynamic> row) {
  final rawDate = PersianUtils.toEnDigits(((row['date'] as String?) ?? '').trim());
  if (rawDate.isEmpty) return null;
  final rawTime = PersianUtils.toEnDigits(((row['time'] as String?) ?? '').trim());
  var iso = rawDate.replaceFirst(' ', 'T');
  if (iso.length <= 10) {
    final time = rawTime.isEmpty ? '00:00:00' : (rawTime.split(':').length >= 3 ? rawTime : '$rawTime:00');
    iso = '${iso.length >= 10 ? iso.substring(0, 10) : iso}T$time';
  }
  return DateTime.tryParse(iso) ?? DateTime.tryParse(iso.substring(0, 10));
}

int _secondsOf(Map<String, dynamic> row) {
  final created = DateTime.tryParse(PersianUtils.toEnDigits(((row['created_at'] as String?) ?? '')));
  return created?.second ?? 0;
}

/// ساخت ردیف‌های حضور — خالص و قابل تست (بدون دیتابیس).
///
/// هر ردیف = یک شیفت واقعی: تاریخ، پروژه، ساعت ورود/خروج، استراحت، کارکرد،
/// اضافه‌کاری، نرخی که محاسبه با آن انجام شده و مبلغ همان روز.
List<EmployeeAttendanceRow> buildAttendanceRows(
  List<Map<String, dynamic>> attendance, {
  required Map<String, String> projectNames,
  required ShiftEarning Function(Map<String, dynamic>) detail,
  DateTime? from,
  DateTime? to,
  String? projectId,
}) {
  final rows = <EmployeeAttendanceRow>[];
  for (final a in attendance) {
    final pid = (a['project_id'] as String?) ?? '';
    if (projectId != null && projectId.isNotEmpty && pid != projectId) continue;
    final date = AttendanceTime.dateOf(a, fallback: DateTime(1970));
    if (!_inRange(date, from, to)) continue;
    final earning = detail(a);
    rows.add(EmployeeAttendanceRow(
      date: date,
      projectName: projectNames[pid] ?? 'بدون پروژه',
      checkIn: PersianUtils.timeText((a['check_in'] as String?)),
      checkOut: ((a['check_out'] as String?) ?? '').isEmpty ? '' : PersianUtils.timeText(a['check_out'] as String?),
      breakMinutes: (a['break_minutes'] as int?) ?? 0,
      workMinutes: (a['work_minutes'] as int?) ?? 0,
      overtimeMinutes: (a['overtime_minutes'] as int?) ?? 0,
      baseRate: earning.baseRate,
      contractRate: earning.contractRate,
      amount: earning.amount,
      source: earning.source,
      wageType: earning.wageType,
      note: (a['note'] as String?) ?? '',
    ));
  }
  rows.sort((a, b) => b.date.compareTo(a.date));
  return rows;
}

/// ساخت ردیف‌های مالی — پرداخت حقوق، پاداش، جریمه و تراکنش‌های همان کارمند.
///
/// نکتهٔ مهم ضدِ دوباره‌شماری: پرداخت حقوق هم در `salary_payments` و هم به‌عنوان
/// تراکنش با `source = salary` ثبت می‌شود؛ تراکنش تکراری نادیده گرفته می‌شود تا
/// جمع‌ها دو برابر نشوند.
List<EmployeeFinanceRow> buildFinanceRows({
  required List<Map<String, dynamic>> transactions,
  required List<Map<String, dynamic>> payments,
  required List<Map<String, dynamic>> adjustments,
  required Map<String, String> projectNames,
  required Map<String, String> accountNames,
  DateTime? from,
  DateTime? to,
  String? projectId,
}) {
  final rows = <EmployeeFinanceRow>[];

  for (final p in payments) {
    final pid = (p['project_id'] as String?) ?? '';
    if (projectId != null && projectId.isNotEmpty && pid != projectId) continue;
    final at = _parseAt(p);
    if (!_inRange(at, from, to)) continue;
    rows.add(EmployeeFinanceRow(
      at: at ?? DateTime(1970),
      kind: 'حقوق',
      title: ((p['description'] as String?) ?? '').trim().isEmpty
          ? 'پرداخت حقوق (${(p['method'] as String?) ?? 'واریز'})'
          : (p['description'] as String),
      amount: (p['amount'] as int?) ?? 0,
      direction: 'واریز به کارمند',
      projectName: projectNames[pid] ?? '',
      account: accountNames[(p['account_id'] as String?) ?? ''] ?? '',
      second: _secondsOf(p),
    ));
  }

  for (final t in transactions) {
    // سند نقدیِ همان پرداخت حقوق — دوباره شمرده نمی‌شود
    if (((t['source'] as String?) ?? '') == 'salary') continue;
    final pid = (t['project_id'] as String?) ?? '';
    if (projectId != null && projectId.isNotEmpty && pid != projectId) continue;
    final at = _parseAt(t);
    if (!_inRange(at, from, to)) continue;
    final amount = (t['amount'] as int?) ?? 0;
    final type = (t['type'] as String?) ?? 'پرداخت';
    rows.add(EmployeeFinanceRow(
      at: at ?? DateTime(1970),
      kind: type == 'دریافت' ? 'دریافت از کارمند' : 'پرداخت به کارمند',
      title: (t['title'] as String?) ?? '',
      amount: amount,
      direction: type == 'دریافت' ? 'دریافت از کارمند' : 'واریز به کارمند',
      projectName: projectNames[pid] ?? '',
      account: accountNames[(t['account_id'] as String?) ?? ''] ?? '',
      second: _secondsOf(t),
    ));
  }

  for (final a in adjustments) {
    final pid = (a['project_id'] as String?) ?? '';
    if (projectId != null && projectId.isNotEmpty && pid != projectId) continue;
    final at = _parseAt(a);
    if (!_inRange(at, from, to)) continue;
    final kind = ((a['kind'] as String?) ?? 'پاداش');
    rows.add(EmployeeFinanceRow(
      at: at ?? DateTime(1970),
      kind: kind,
      title: (a['reason'] as String?) ?? '',
      amount: (a['amount'] as int?) ?? 0,
      direction: kind == 'جریمه' ? 'کاهش طلب کارمند' : 'افزایش طلب کارمند',
      projectName: projectNames[pid] ?? '',
      second: _secondsOf(a),
    ));
  }

  rows.sort((a, b) => b.at.compareTo(a.at));
  return rows;
}

/// خواندن داده‌های گزارش از دیتابیس — یک‌جا، تا همهٔ صفحه‌ها یک منبع داشته باشند.
Future<EmployeeReport> loadEmployeeReport({
  required List<String> employeeIds,
  required EmployeeReportMode mode,
  DateTime? from,
  DateTime? to,
  String? projectId,
}) async {
  final engine = await AccountingRepository.load();
  final employees = await AppDatabase.query('employees');
  final projects = await AppDatabase.query('projects');
  final accounts = await AppDatabase.query('accounts');
  final projectNames = {
    for (final p in projects) (p['id'] as String): (p['name'] as String? ?? 'بدون نام'),
  };
  final accountNames = {
    for (final a in accounts) (a['id'] as String): (a['name'] as String? ?? ''),
  };
  final byId = {for (final e in employees) (e['id'] as String): e};

  final sections = <EmployeeReportSection>[];
  for (final id in employeeIds) {
    final emp = byId[id];
    if (emp == null) continue;

    var attendanceRows = <EmployeeAttendanceRow>[];
    if (mode.hasAttendance) {
      final attendance = await AppDatabase.query('attendance', where: 'employee_id = ?', whereArgs: [id]);
      attendanceRows = buildAttendanceRows(
        attendance,
        projectNames: projectNames,
        detail: engine.earningDetail,
        from: from,
        to: to,
        projectId: projectId,
      );
    }

    var financeRows = <EmployeeFinanceRow>[];
    if (mode.hasFinance) {
      final transactions = await AppDatabase.query('transactions', where: 'employee_id = ?', whereArgs: [id]);
      final payments = await AppDatabase.query('salary_payments', where: 'employee_id = ?', whereArgs: [id]);
      final adjustments = await AppDatabase.query('employee_adjustments', where: 'employee_id = ?', whereArgs: [id]);
      financeRows = buildFinanceRows(
        transactions: transactions,
        payments: payments,
        adjustments: adjustments,
        projectNames: projectNames,
        accountNames: accountNames,
        from: from,
        to: to,
        projectId: projectId,
      );
    }

    sections.add(EmployeeReportSection(employee: emp, attendance: attendanceRows, finance: financeRows));
  }

  return EmployeeReport(
    generatedAt: DateTime.now(),
    mode: mode,
    from: from,
    to: to,
    projectId: projectId,
    projectName: projectId == null ? '' : (projectNames[projectId] ?? ''),
    sections: sections,
  );
}

/// دسترسی به گزارش از طریق Provider (برای صفحه‌های دیگر هم قابل استفاده است)
final employeeReportProvider = FutureProvider.family<EmployeeReport, EmployeeReportRequest>(
  (ref, request) => loadEmployeeReport(
    employeeIds: request.employeeIds,
    mode: request.mode,
    from: request.from,
    to: request.to,
    projectId: request.projectId,
  ),
);

class EmployeeReportRequest {
  final List<String> employeeIds;
  final EmployeeReportMode mode;
  final DateTime? from;
  final DateTime? to;
  final String? projectId;

  const EmployeeReportRequest({
    required this.employeeIds,
    required this.mode,
    this.from,
    this.to,
    this.projectId,
  });

  @override
  bool operator ==(Object other) =>
      other is EmployeeReportRequest &&
      other.mode == mode &&
      other.from == from &&
      other.to == to &&
      other.projectId == projectId &&
      other.employeeIds.length == employeeIds.length &&
      other.employeeIds.every(employeeIds.contains);

  @override
  int get hashCode =>
      Object.hash(mode, from, to, projectId, Object.hashAll(employeeIds.map((e) => e)));
}
