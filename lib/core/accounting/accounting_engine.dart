/// موتور حسابداری Mykar
/// ------------------------------------------------------------------
/// این فایل یک دفتر روزنامه دوطرفه (Double-Entry) مشتق‌شده از داده‌های
/// عملیاتی می‌سازد؛ یعنی بدون نیاز به ورود دستی سند، هر رویداد
/// (دریافت، پرداخت، انتقال، کارکرد نیرو، مصرف مصالح، خرید دارایی)
/// به سطرهای بدهکار/بستانکار تبدیل می‌شود.
///
/// کدینگ حساب‌ها:
///   1xxx دارایی   : 1001 نقد/بانک، 1101 مطالبات کارفرما، 1201 موجودی انبار، 1301 ابزار
///   2xxx بدهی     : 2001 بدهی به کارکنان، 2101 بدهی به کارفرما
///   3xxx سرمایه   : 3000 سرمایه اولیه
///   4xxx درآمد    : 4001 درآمد پروژه، 4002 سایر درآمدها
///   5xxx هزینه    : 5001 هزینه مستقیم پروژه، 5002 دستمزد، 5003 مصالح، 5099 هزینه عمومی
///
/// قواعد کلیدی که در همین موتور تضمین می‌شوند:
///  - انتقال بین حساب‌ها فقط جابه‌جایی دارایی است (نه درآمد، نه هزینه)
///  - خرید ابزار/قطعه = افزایش دارایی (نه هزینه) → مصرف/تحویل است که هزینه می‌شود
///  - دستمزد با «کارکرد × نرخ معتبر در تاریخ کارکرد» شناسایی می‌شود (تعهدی)
///  - پرداخت حقوق فقط تسویه بدهی است، هزینه جدید نمی‌سازد
///  - اضافه‌پرداخت به کارمند = طلب از کارمند (دارایی)، نه درآمد
///  - درآمد تعهدی از پیشرفت پروژه شناسایی می‌شود؛ تفاوت با نقد = مطالبات
library;

import '../utils/money_input.dart';
import '../utils/persian_utils.dart';
import 'wage_rounding.dart';

// ---------------------------------------------------------------------------
// مدل‌ها
// ---------------------------------------------------------------------------

class LedgerRow {
  final String code;
  final String title;
  final int debit;
  final int credit;
  final DateTime date;
  final String ref;
  final String kind; // opening|asset|liability|equity|revenue|expense|labor|material
  final String? projectId;
  final String? employeeId;
  final String entryId;

  const LedgerRow({
    required this.code,
    required this.title,
    required this.debit,
    required this.credit,
    required this.date,
    required this.ref,
    required this.kind,
    required this.entryId,
    this.projectId,
    this.employeeId,
  });

  /// مانده بدهکار منهای بستانکار این سطر
  int get delta => debit - credit;
}

class TrialBalanceLine {
  final String code;
  final String title;
  final int debit;
  final int credit;
  const TrialBalanceLine({required this.code, required this.title, required this.debit, required this.credit});

  /// مانده؛ برای حساب‌های بدهی/سرمایه/درآمد قرینه نمایش داده می‌شود
  int get balance => debit - credit;
  bool get isDebitSide => debit >= credit;
}

class TrialBalance {
  final List<TrialBalanceLine> lines;
  final int totalDebit;
  final int totalCredit;
  const TrialBalance({required this.lines, required this.totalDebit, required this.totalCredit});

  bool get balanced => totalDebit == totalCredit;
  int get difference => totalDebit - totalCredit;
}

class LedgerRowView {
  final DateTime date;
  final String ref;
  final int debit;
  final int credit;
  final int running;
  const LedgerRowView({required this.date, required this.ref, required this.debit, required this.credit, required this.running});
}

class AccountLedgerView {
  final String code;
  final String title;
  final int opening;
  final List<LedgerRowView> rows;
  final int closing;
  const AccountLedgerView({required this.code, required this.title, required this.opening, required this.rows, required this.closing});
}

/// تفکیک کامل دستمزد یک شیفت — برای نمایش «دستمزد به تفکیک روز»
class ShiftEarning {
  /// مبلغ نهایی همان شیفت (با احتساب اضافه‌کاری)
  final int amount;

  /// مبلغ کارکرد عادی (پیش از اضافه‌کاری)
  final int baseAmount;

  /// مبلغ اضافه‌کاری
  final int overtimePay;

  /// نرخ مبنای استفاده‌شده (قرارداد یا دستمزد اختصاصی)
  final int baseRate;

  /// «اختصاصی» یا «قرارداد»
  final String source;

  /// نرخ معتبر قرارداد در همان روز (برای مقایسه و نمایش)
  final int contractRate;

  /// نوع دستمزد همان روز: روزمزد / ساعتی
  final String wageType;

  final int normalMinutes;
  final int overtimeMinutes;

  /// مبلغ دقیق پیش از گرد کردن (کارکرد عادی + اضافه‌کاری)
  final int exactAmount;

  const ShiftEarning({
    required this.amount,
    required this.baseAmount,
    required this.overtimePay,
    required this.baseRate,
    required this.source,
    required this.contractRate,
    required this.wageType,
    required this.normalMinutes,
    required this.overtimeMinutes,
    int? exactAmount,
  }) : exactAmount = exactAmount ?? amount;

  bool get isCustom => source == shiftWageSourceCustom;

  /// تفاضل گرد کردن؛ صفر یعنی مبلغ از ابتدا مضرب ۵۰ هزار تومان بوده است
  int get roundingAdjustment => amount - exactAmount;

  /// توضیح فارسی گرد کردن برای نمایش در جزئیات محاسبه
  String get roundingLabel => WageRounding.adjustmentLabel(exactAmount);
}

const String shiftWageSourceCustom = 'اختصاصی';
const String shiftWageSourceContract = 'قرارداد';

class EmployeeLedgerRow {
  final DateTime date;
  final String description;
  final int earned; // بستانکار کارمند (حقوق تحقق‌یافته)
  final int paid; // تسویه نقدی
  final int running; // مانده بدهی مجموعه به کارمند
  const EmployeeLedgerRow({required this.date, required this.description, required this.earned, required this.paid, required this.running});
}

class EmployeeAccountView {
  final String employeeId;
  final String name;
  final List<EmployeeLedgerRow> rows;
  final int accrued;
  final int paid;
  const EmployeeAccountView({required this.employeeId, required this.name, required this.rows, required this.accrued, required this.paid});

  /// مثبت: مجموعه بدهکار است | منفی: اضافه‌پرداخت (طلب مجموعه از کارمند)
  int get balance => accrued - paid;
  bool get hasAdvance => balance < 0;
}

class ProjectPnl {
  final String projectId;
  final String name;
  final String status;
  final int progress;
  final int contractAmount;
  final int recognizedRevenue;
  final int cashIn;
  final int cashOut;
  final int directCost;
  final int laborCost;
  final int materialCost;
  final Map<String, int> costByCategory;
  const ProjectPnl({
    required this.projectId,
    required this.name,
    required this.status,
    required this.progress,
    required this.contractAmount,
    required this.recognizedRevenue,
    required this.cashIn,
    required this.cashOut,
    required this.directCost,
    required this.laborCost,
    required this.materialCost,
    required this.costByCategory,
  });

  int get totalCost => directCost + laborCost + materialCost;
  int get profit => recognizedRevenue - totalCost;
  int get receivable => recognizedRevenue - cashIn;
  int get cashFlow => cashIn - cashOut;
  int get marginPercent => recognizedRevenue == 0 ? 0 : ((profit / recognizedRevenue) * 100).round();
}

class AccountingSummary {
  final int cashAndBank;
  final int receivables;
  final int inventoryValue;
  final int toolsValue;
  final int employeePayables;
  final int customerAdvances;
  final int revenue;
  final int expenses;
  final int equityOpening;
  const AccountingSummary({
    required this.cashAndBank,
    required this.receivables,
    required this.inventoryValue,
    required this.toolsValue,
    required this.employeePayables,
    required this.customerAdvances,
    required this.revenue,
    required this.expenses,
    required this.equityOpening,
  });

  int get totalAssets => cashAndBank + receivables + inventoryValue + toolsValue;
  int get totalLiabilities => employeePayables + customerAdvances;
  int get netProfit => revenue - expenses;
  int get equity => equityOpening + netProfit;
  /// باید صفر باشد اگر دفتر متوازن است
  int get balanceCheck => totalAssets - totalLiabilities - equity;
}

class AuditFinding {
  final String severity; // error | warn | info
  final String code;
  final String title;
  final String detail;
  const AuditFinding({required this.severity, required this.code, required this.title, required this.detail});
}

// ---------------------------------------------------------------------------
// ابزارهای داخلی
// ---------------------------------------------------------------------------

/// تبدیل امن هر مقدار دیتابیسی به عدد؛ ارقام فارسی/عربی و جداکننده‌ها را هم می‌فهمد
/// (اگر ستون متنی با «۱٬۵۰۰٬۰۰۰» پر شده باشد، به‌جای صفر شدن درست خوانده می‌شود)
int _int(dynamic v) {
  if (v == null) return 0;
  if (v is int) return v;
  if (v is num) return v.round();
  final raw = v.toString().trim();
  if (raw.isEmpty) return 0;
  if (raw.startsWith('-')) {
    final m = parseMoneyOrNull(raw.substring(1));
    return m == null ? 0 : -m;
  }
  return parseMoneyOrNull(raw) ?? 0;
}

String _str(dynamic v) => v?.toString() ?? '';

DateTime _date(dynamic v, {DateTime? fallback}) {
  if (v is String) {
    final d = DateTime.tryParse(v);
    if (d != null) return d;
  }
  if (v is DateTime) return v;
  return fallback ?? DateTime(2000);
}

int _dayKey(DateTime d) => d.year * 10000 + d.month * 100 + d.day;

// ---------------------------------------------------------------------------
// موتور
// ---------------------------------------------------------------------------

class AccountingEngine {
  final List<Map<String, dynamic>> accounts;
  final List<Map<String, dynamic>> transactions;
  final List<Map<String, dynamic>> employees;
  final List<Map<String, dynamic>> rates;
  final List<Map<String, dynamic>> attendance;
  final List<Map<String, dynamic>> salaryPayments;
  final List<Map<String, dynamic>> projects;
  final List<Map<String, dynamic>> inventoryItems;
  final List<Map<String, dynamic>> inventoryMovements;
  final List<Map<String, dynamic>> tools;
  final List<Map<String, dynamic>> toolEvents;

  /// پاداش/جریمه کارکنان (اختیاری برای سازگاری با نسخه‌های قبلی)
  final List<Map<String, dynamic>> employeeAdjustments;

  /// قرارداد هر نیرو در هر پروژه — با تاریخ اعتبار (تغییر نرخ، گذشته را عوض نمی‌کند)
  final List<Map<String, dynamic>> projectContracts;

  AccountingEngine({
    required this.accounts,
    required this.transactions,
    required this.employees,
    required this.rates,
    required this.attendance,
    required this.salaryPayments,
    required this.projects,
    required this.inventoryItems,
    required this.inventoryMovements,
    required this.tools,
    required this.toolEvents,
    this.employeeAdjustments = const [],
    this.projectContracts = const [],
  });

  // کدینگ
  static const String cash = '1001';
  static const String receivable = '1101';
  static const String inventory = '1201';
  static const String toolsAsset = '1301';
  static const String employeePayable = '2001';
  static const String customerAdvance = '2101';
  static const String equity = '3000';
  static const String projectRevenue = '4001';
  static const String otherRevenue = '4002';
  static const String projectExpense = '5001';
  static const String laborExpense = '5002';
  static const String materialExpense = '5003';
  static const String generalExpense = '5099';

  String accountCode(String accountId) => '$cash-$accountId';
  String employeeCode(String id) => '$employeePayable-$id';
  String projectRevenueCode(String id) => '$projectRevenue-$id';
  String projectReceivableCode(String id) => '$receivable-$id';
  String projectAdvanceCode(String id) => '$customerAdvance-$id';
  String projectExpenseCode(String id) => '$projectExpense-$id';
  String projectLaborCode(String id) => '$laborExpense-$id';
  String projectMaterialCode(String id) => '$materialExpense-$id';

  Map<String, Map<String, dynamic>> get _accountsById => {for (final a in accounts) _str(a['id']): a};
  Map<String, Map<String, dynamic>> get _employeesById => {for (final e in employees) _str(e['id']): e};
  Map<String, Map<String, dynamic>> get _projectsById => {for (final p in projects) _str(p['id']): p};
  Map<String, Map<String, dynamic>> get _itemsById => {for (final i in inventoryItems) _str(i['id']): i};

  /// قرارداد معتبر یک نیرو در یک پروژه در تاریخ مشخص
  /// (آخرین قراردادی که تاریخ اعتبارش از آن روز بعدتر نباشد)
  Map<String, dynamic>? contractAt(String employeeId, DateTime date, {String? projectId}) {
    if (projectId == null || projectId.isEmpty) return null;
    final day = _dayKey(date);
    Map<String, dynamic>? best;
    DateTime? bestFrom;
    for (final c in projectContracts) {
      if (_str(c['employee_id']) != employeeId) continue;
      if (_str(c['project_id']) != projectId) continue;
      final from = _date(c['effective_from'], fallback: DateTime(1970));
      if (_dayKey(from) > day) continue;
      if (bestFrom == null || from.isAfter(bestFrom)) {
        bestFrom = from;
        best = c;
      }
    }
    return best;
  }

  /// نوع دستمزد معتبر در تاریخ/پروژه (قرارداد پروژه مقدم است)
  String wageTypeAt(String employeeId, DateTime date, {String? projectId}) {
    final c = contractAt(employeeId, date, projectId: projectId);
    if (c != null) {
      final t = _str(c['wage_type']);
      if (t.contains('ساعت')) return 'ساعتی';
      if (t.isNotEmpty) return 'روزمزد';
    }
    final scoped = rates.where((r) => _str(r['employee_id']) == employeeId && _str(r['project_id']) == (projectId ?? '')).toList();
    if (scoped.isNotEmpty) {
      final t = _str(scoped.last['wage_type']);
      if (t.contains('ساعت')) return 'ساعتی';
      if (t.isNotEmpty) return 'روزمزد';
    }
    return wageTypeOf(employeeId);
  }

  /// نرخ معتبر دستمزد یک کارمند در یک تاریخ و (در صورت وجود) یک پروژه.
  /// تغییر نرخ، سوابق گذشته را تغییر نمی‌دهد چون هر رکورد نرخ، تاریخ اعتبار دارد.
  int rateAt(String employeeId, DateTime date, {String? projectId}) {
    final contract = contractAt(employeeId, date, projectId: projectId);
    if (contract != null) {
      final r = _int(contract['rate']);
      if (r > 0) return r;
    }
    final list = rates.where((r) => _str(r['employee_id']) == employeeId).toList();
    if (list.isEmpty) return _int(_employeesById[employeeId]?['wage_rate']);
    final day = _dayKey(date);
    Map<String, dynamic>? best;
    DateTime? bestFrom;
    for (final r in list) {
      final from = _date(r['valid_from'], fallback: DateTime(1970));
      final toRaw = r['valid_to'];
      final to = toRaw == null ? null : _date(toRaw, fallback: DateTime(2999));
      if (_dayKey(from) > day) continue;
      if (to != null && _dayKey(to) < day) continue;
      if (bestFrom == null || from.isAfter(bestFrom)) {
        bestFrom = from;
        best = r;
      }
    }
    if (best != null) return _int(best['amount']);
    if (projectId != null && projectId.isNotEmpty) {
      final scoped = list.where((r) => _str(r['project_id']) == projectId).toList();
      if (scoped.isNotEmpty) {
        scoped.sort((a, b) => _date(b['valid_from']).compareTo(_date(a['valid_from'])));
        return _int(scoped.first['amount']);
      }
    }
    // اگر هیچ نرخی در آن تاریخ معتبر نبود، قدیمی‌ترین نرخ را مبنا می‌گیریم
    list.sort((a, b) => _date(a['valid_from']).compareTo(_date(b['valid_from'])));
    return _int(list.first['amount']);
  }

  int _attendanceMinutes(Map<String, dynamic> a) => _int(a['work_minutes']) + _int(a['overtime_minutes']);

  /// نوع قرارداد کارمند: «ساعتی» یا «روزمزد»
  String wageTypeOf(String employeeId) {
    final t = _str(_employeesById[employeeId]?['wage_type']);
    if (t.contains('ساعت')) return 'ساعتی';
    return 'روزمزد';
  }

  /// نرخ اضافه‌کاری ساعتی؛ اگر تعیین نشده باشد ۱.۴ برابر نرخ ساعتی عادی
  int overtimeRateOf(String employeeId, DateTime date, int dailyRate, {String? projectId}) {
    final c = contractAt(employeeId, date, projectId: projectId);
    final cv = c == null ? 0 : _int(c['overtime_rate']);
    if (cv > 0) return cv;
    final v = _int(_employeesById[employeeId]?['overtime_rate']);
    if (v > 0) return v;
    return (dailyRate / 8.0 * 1.4).round();
  }

  /// ساعات استاندارد روزانه (پیش‌فرض ۸) — با احترام به قرارداد پروژه
  int dailyHoursOf(String employeeId, {DateTime? date, String? projectId}) {
    if (date != null) {
      final c = contractAt(employeeId, date, projectId: projectId);
      final cv = c == null ? 0 : _int(c['daily_hours']);
      if (cv > 0) return cv;
    }
    final v = _int(_employeesById[employeeId]?['daily_hours']);
    return v > 0 ? v : 8;
  }

  /// نرخ اختصاصی ثبت‌شده برای همین شیفت (اگر کاربر هنگام ثبت خروج تعیین کرده باشد)
  int? customShiftWage(Map<String, dynamic> a) {
    final raw = a['shift_wage'];
    if (raw == null) return null;
    final v = _int(raw);
    return v > 0 ? v : null;
  }

  /// تفکیک کامل دستمزد یک شیفت (منبع نرخ، مبنا، اضافه‌کاری و مبلغ نهایی)
  ///
  /// قاعدهٔ «دستمزد اختصاصی شیفت»: اگر برای همین رکورد `shift_wage` ثبت شده باشد،
  /// همان مبلغ مبنای محاسبهٔ **همین شیفت** است و هیچ نرخ دیگری در محاسبه دخالت نمی‌کند؛
  /// نرخ قرارداد، تاریخچهٔ دستمزد و سایر روزها/پروژه‌ها دست‌نخورده می‌مانند.
  /// گرد کردن دستمزد به نزدیک‌ترین ۵۰ هزار تومان — قاعدهٔ «مبلغ ریز نداشته باشیم».
  /// مبلغ دقیق در [ShiftEarning.exactAmount] نگه داشته می‌شود تا در جزئیات
  /// محاسبه، هم مبلغ دقیق و هم میزان گرد شدن دیده شود.
  int roundedWage(int exact) => WageRounding.round(exact);

  ShiftEarning earningDetail(Map<String, dynamic> a) {
    final empId = _str(a['employee_id']);
    final date = _date(a['date']);
    final projectId = _str(a['project_id']);
    final contractRate = rateAt(empId, date, projectId: projectId);
    final custom = customShiftWage(a);
    final wageType = wageTypeAt(empId, date, projectId: projectId);
    final base = custom ?? contractRate;
    final regularMinutes = _int(a['work_minutes']);
    final overtimeMinutes = _int(a['overtime_minutes']);
    final totalMinutes = regularMinutes + overtimeMinutes;

    if (wageType == 'ساعتی') {
      // ساعتی: نرخ ساعتی × همهٔ ساعات کارکرد، سپس گرد کردن مبلغ شیفت
      final pay = ((totalMinutes.clamp(0, 1 << 30)) / 60.0 * base).round();
      return ShiftEarning(
        amount: roundedWage(pay),
        exactAmount: pay,
        baseAmount: pay,
        overtimePay: 0,
        baseRate: base,
        source: custom == null ? shiftWageSourceContract : shiftWageSourceCustom,
        contractRate: contractRate,
        wageType: wageType,
        normalMinutes: totalMinutes,
        overtimeMinutes: overtimeMinutes,
      );
    }

    // روزمزد
    final dailyHours = dailyHoursOf(empId, date: date, projectId: projectId);
    final standardMinutes = dailyHours * 60;
    final otRate = overtimeRateOf(empId, date, base, projectId: projectId);
    if (totalMinutes <= standardMinutes) {
      final pay = standardMinutes <= 0 ? 0 : (base * totalMinutes / standardMinutes).round();
      return ShiftEarning(
        amount: roundedWage(pay),
        exactAmount: pay,
        baseAmount: pay,
        overtimePay: 0,
        baseRate: base,
        source: custom == null ? shiftWageSourceContract : shiftWageSourceCustom,
        contractRate: contractRate,
        wageType: wageType,
        normalMinutes: totalMinutes,
        overtimeMinutes: 0,
      );
    }
    final extraMinutes = totalMinutes - standardMinutes;
    final otPay = (extraMinutes / 60.0 * otRate).round();
    final exact = base + otPay;
    return ShiftEarning(
      amount: roundedWage(exact),
      exactAmount: exact,
      baseAmount: base,
      overtimePay: otPay,
      baseRate: base,
      source: custom == null ? shiftWageSourceContract : shiftWageSourceCustom,
      contractRate: contractRate,
      wageType: wageType,
      normalMinutes: standardMinutes,
      overtimeMinutes: extraMinutes,
    );
  }

  /// تفکیک دستمزد یک رکورد کارکرد به ساعات عادی/اضافه و مبلغ
  /// - نیروی ساعتی: نرخ ساعتی × همه ساعات (+ نرخ اضافه‌کاری برای ساعات اضافه‌کاری ثبت‌شده)
  /// - نیروی روزمزد: ۸ ساعت = یک روز کامل؛ کمتر = متناسب؛ بیشتر = یک روز + اضافه‌کاری ساعات مازاد
  Map<String, int> earningBreakdown(Map<String, dynamic> a) {
    final d = earningDetail(a);
    return {
      'normal_minutes': d.normalMinutes,
      'overtime_minutes': d.overtimeMinutes,
      'overtime_pay': d.overtimePay,
      'base_rate': d.baseRate,
      'contract_rate': d.contractRate,
      'base_amount': d.baseAmount,
      'exact_amount': d.exactAmount,
      'rounding_adjustment': d.roundingAdjustment,
      'amount': d.amount,
    };
  }

  /// دستمزد به تفکیک روز — هر ردیف یک شیفت، بدون ادغام چند روز در یک مبلغ
  ///
  /// خروجی هر ردیف: تاریخ، پروژه، ساعت ورود/خروج، کارکرد، نوع دستمزد، نرخ مبنا،
  /// نرخ قرارداد، مبلغ اضافه‌کاری، مبلغ نهایی و منبع («قرارداد» یا «اختصاصی»).
  List<Map<String, dynamic>> dailyWorkRows({String? projectId, String? employeeId, DateTime? from, DateTime? to}) {
    final rows = <Map<String, dynamic>>[];
    for (final a in attendance) {
      if (projectId != null && _str(a['project_id']) != projectId) continue;
      if (employeeId != null && _str(a['employee_id']) != employeeId) continue;
      final date = _date(a['date']);
      if (from != null && date.isBefore(_dayOnly(from))) continue;
      if (to != null && date.isAfter(_dayOnly(to).add(const Duration(days: 1)))) continue;
      final d = earningDetail(a);
      final emp = _employeesById[_str(a['employee_id'])];
      rows.add({
        'attendance_id': _str(a['id']),
        'date': date,
        'employee_id': _str(a['employee_id']),
        'employee_name': emp == null ? '' : '${_str(emp['first_name'])} ${_str(emp['last_name'])}'.trim(),
        'project_id': _str(a['project_id']),
        'project_name': _projectName(_str(a['project_id'])),
        'check_in': a['check_in'],
        'check_out': a['check_out'],
        'work_minutes': _int(a['work_minutes']),
        'overtime_minutes': d.overtimeMinutes,
        'wage_type': d.wageType,
        'base_rate': d.baseRate,
        'contract_rate': d.contractRate,
        'overtime_pay': d.overtimePay,
        'earning': d.amount,
        'source': d.source,
        'is_custom': d.isCustom,
      });
    }
    rows.sort((a, b) {
      final c = (a['date'] as DateTime).compareTo(b['date'] as DateTime);
      return c != 0 ? c : (a['attendance_id'] as String).compareTo(b['attendance_id'] as String);
    });
    return rows;
  }

  List<Map<String, dynamic>> projectDailyWork(String projectId, {DateTime? from, DateTime? to}) =>
      dailyWorkRows(projectId: projectId, from: from, to: to);

  List<Map<String, dynamic>> employeeDailyWork(String employeeId, {DateTime? from, DateTime? to}) =>
      dailyWorkRows(employeeId: employeeId, from: from, to: to);

  DateTime _dayOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  String _projectName(String id) {
    for (final p in projects) {
      if (_str(p['id']) == id) return _str(p['name']);
    }
    return '';
  }

  /// دستمزد تحقق‌یافته یک رکورد کارکرد
  int attendanceEarning(Map<String, dynamic> a) => earningBreakdown(a)['amount']!;

  /// تاریخچهٔ قراردادهای یک نیرو (همه پروژه‌ها) از قدیم به جدید
  List<Map<String, dynamic>> contractsOf(String employeeId, {String? projectId}) {
    final list = projectContracts
        .where((c) => _str(c['employee_id']) == employeeId && (projectId == null || _str(c['project_id']) == projectId))
        .toList();
    list.sort((a, b) => _date(a['effective_from']).compareTo(_date(b['effective_from'])));
    return list;
  }

  // -------------------------------------------------------------------------
  // ساخت دفتر
  // -------------------------------------------------------------------------

  List<LedgerRow>? _cache;

  List<LedgerRow> get journal => _cache ??= _buildJournal();

  List<LedgerRow> _buildJournal() {
    final rows = <LedgerRow>[];
    var seq = 0;
    String nextEntry() => 'e${++seq}';

    void add(String code, String title, int debit, int credit, DateTime date, String ref, String kind,
        {String? projectId, String? employeeId, String? entry}) {
      if (debit == 0 && credit == 0) return;
      rows.add(LedgerRow(
        code: code,
        title: title,
        debit: debit,
        credit: credit,
        date: date,
        ref: ref,
        kind: kind,
        projectId: projectId,
        employeeId: employeeId,
        entryId: entry ?? nextEntry(),
      ));
    }

    final accs = _accountsById;
    final projs = _projectsById;

    // ۱) سرمایه اولیه
    for (final a in accounts) {
      final init = _int(a['initial_balance']);
      if (init == 0) continue;
      final entry = nextEntry();
      final title = '${_str(a['bank_name'])} — ${_str(a['title'])}';
      add(accountCode(_str(a['id'])), title, init, 0, _date(a['created_at'], fallback: DateTime(2000)), 'موجودی اولیه', 'opening', entry: entry);
      add(equity, 'سرمایه اولیه', 0, init, _date(a['created_at'], fallback: DateTime(2000)), 'موجودی اولیه', 'equity', entry: entry);
    }

    // ۲) تراکنش‌های نقدی
    for (final t in transactions) {
      final amount = _int(t['amount']);
      if (amount <= 0) continue;
      final type = _str(t['type']);
      final date = _date(t['date']);
      final accId = _str(t['account_id']);
      final toId = _str(t['to_account_id']);
      final projectId = _str(t['project_id']);
      final employeeId = _str(t['employee_id']);
      final source = _str(t['source']);
      final category = _str(t['category']);
      final desc = _str(t['title']).isEmpty ? type : _str(t['title']);
      final accTitle = accs[accId] == null ? 'حساب' : '${_str(accs[accId]!['bank_name'])} — ${_str(accs[accId]!['title'])}';
      final entry = nextEntry();

      if (type == 'دریافت') {
        add(accountCode(accId), accTitle, amount, 0, date, desc, 'cash', projectId: projectId.isEmpty ? null : projectId, entry: entry);
        add(projectId.isEmpty ? otherRevenue : projectRevenueCode(projectId),
            projectId.isEmpty ? 'سایر درآمدها' : 'درآمد پروژه ${_str(projs[projectId]?['name'])}', 0, amount, date, desc, 'revenue',
            projectId: projectId.isEmpty ? null : projectId, entry: entry);
      } else if (type == 'پرداخت') {
        // بستانکار: حساب پرداخت‌کننده
        add(accountCode(accId), accTitle, 0, amount, date, desc, 'cash', projectId: projectId.isEmpty ? null : projectId, entry: entry);
        // بدهکار: بدهی کارمند / دارایی / هزینه
        if (employeeId.isNotEmpty) {
          add(employeeCode(employeeId), 'بدهی به ${_employeeName(employeeId)}', amount, 0, date, desc, 'liability',
              employeeId: employeeId, entry: entry);
        } else if (source == 'salary') {
          // پرداخت حقوق به شخص خارج از کارکنان — تعهد حقوقی عمومی
          add(employeePayable, 'بدهی حقوق (خارج از کارکنان)', amount, 0, date, desc, 'liability', entry: entry);
        } else if (source == 'tool_purchase' || category == 'خرید ابزار') {
          add(toolsAsset, 'ابزار و تجهیزات', amount, 0, date, desc, 'asset', entry: entry);
        } else if (source == 'inventory_purchase' || category == 'خرید قطعات') {
          add(inventory, 'موجودی انبار', amount, 0, date, desc, 'asset', entry: entry);
        } else if (projectId.isNotEmpty) {
          add(projectExpenseCode(projectId), 'هزینه پروژه ${_str(projs[projectId]?['name'])}', amount, 0, date, desc, 'expense',
              projectId: projectId, entry: entry);
        } else {
          add(generalExpense, 'هزینه عمومی', amount, 0, date, desc, 'expense', entry: entry);
        }
      } else if (type == 'انتقال') {
        add(accountCode(toId), accs[toId] == null ? 'حساب مقصد' : '${_str(accs[toId]!['bank_name'])} — ${_str(accs[toId]!['title'])}',
            amount, 0, date, desc, 'transfer', entry: entry);
        add(accountCode(accId), accTitle, 0, amount, date, desc, 'transfer', entry: entry);
      }
    }

    // ۳) کارکرد نیروها → شناسایی دستمزد تعهدی
    for (final a in attendance) {
      final empId = _str(a['employee_id']);
      if (empId.isEmpty) continue;
      if (_str(a['type']) == 'غیبت') continue;
      final earning = attendanceEarning(a);
      if (earning <= 0) continue;
      final projectId = _str(a['project_id']);
      final entry = nextEntry();
      final date = _date(a['date']);
      final minutes = _attendanceMinutes(a);
      final desc = 'کارکرد ${(minutes / 60).toStringAsFixed(1)} ساعت — ${_employeeName(empId)}';
      add(projectId.isEmpty ? generalExpense : projectLaborCode(projectId),
          projectId.isEmpty ? 'هزینه دستمزد (عمومی)' : 'دستمزد پروژه ${_str(projs[projectId]?['name'])}',
          earning, 0, date, desc, 'labor', projectId: projectId.isEmpty ? null : projectId, employeeId: empId, entry: entry);
      add(employeeCode(empId), 'بدهی به ${_employeeName(empId)}', 0, earning, date, desc, 'liability', employeeId: empId, entry: entry);
    }

    // ۴) پرداخت‌های حقوقی که سند نقدی ندارند (جلوگیری از دوباره‌شماری)
    final cashSalaryKeys = <String>{
      for (final t in transactions)
        if (_str(t['source']) == 'salary' || _str(t['employee_id']).isNotEmpty)
          '${_str(t['employee_id'])}|${_int(t['amount'])}|${_dayKey(_date(t['date']))}'
    };
    for (final p in salaryPayments) {
      final empId = _str(p['employee_id']);
      final amount = _int(p['amount']);
      if (amount <= 0) continue;
      final key = '$empId|$amount|${_dayKey(_date(p['date']))}';
      if (cashSalaryKeys.contains(key)) continue;
      final accId = _str(p['account_id']);
      final date = _date(p['date']);
      final entry = nextEntry();
      final accTitle = accs[accId] == null ? 'حساب' : '${_str(accs[accId]!['bank_name'])} — ${_str(accs[accId]!['title'])}';
      add(employeeCode(empId), 'بدهی به ${_employeeName(empId)}', amount, 0, date, 'پرداخت حقوق', 'liability', employeeId: empId, entry: entry);
      add(accountCode(accId), accTitle, 0, amount, date, 'پرداخت حقوق', 'cash', entry: entry);
    }

    // ۴.۵) پاداش/جریمه کارکنان — پاداش هزینه دستمزد، جریمه کاهش هزینه
    for (final adj in employeeAdjustments) {
      final empId = _str(adj['employee_id']);
      final amount = _int(adj['amount']);
      if (empId.isEmpty || amount <= 0) continue;
      final isBonus = _str(adj['kind']) == 'پاداش';
      final date = _date(adj['date']);
      final entry = nextEntry();
      final reason = _str(adj['reason']);
      final desc = '${isBonus ? 'پاداش' : 'جریمه'} ${_employeeName(empId)}${reason.isEmpty ? '' : ' — $reason'}';
      if (isBonus) {
        add(laborExpense, 'هزینه پاداش', amount, 0, date, desc, 'labor', employeeId: empId, entry: entry);
        add(employeeCode(empId), 'بدهی به ${_employeeName(empId)} (پاداش)', 0, amount, date, desc, 'liability', employeeId: empId, entry: entry);
      } else {
        add(employeeCode(empId), 'بدهی به ${_employeeName(empId)}', amount, 0, date, desc, 'liability', employeeId: empId, entry: entry);
        add(laborExpense, 'کاهش هزینه (جریمه)', 0, amount, date, desc, 'labor', employeeId: empId, entry: entry);
      }
    }

    // ۵) مصرف مصالح در پروژه‌ها → انتقال از انبار به هزینه
    final items = _itemsById;
    for (final m in inventoryMovements) {
      final type = _str(m['movement_type']);
      if (type != 'تحویل به پروژه' && type != 'مصرف' && type != 'ضایعات') continue;
      final item = items[_str(m['item_id'])];
      final price = _int(item?['purchase_price']);
      final qty = _int(m['quantity']);
      final cost = _int(m['cost']) > 0 ? _int(m['cost']) : price * qty;
      if (cost <= 0) continue;
      final projectId = _str(m['project_id']);
      final date = _date(m['date']);
      final entry = nextEntry();
      final itemName = _str(item?['name']);
      add(projectId.isEmpty ? generalExpense : projectMaterialCode(projectId),
          projectId.isEmpty ? 'مصالح مصرف‌شده (عمومی)' : 'مصالح پروژه ${_str(projs[projectId]?['name'])}',
          cost, 0, date, 'مصرف $qty ${_str(item?['unit'])} $itemName', 'material',
          projectId: projectId.isEmpty ? null : projectId, entry: entry);
      add(inventory, 'موجودی انبار', 0, cost, date, 'مصرف $itemName', 'asset', entry: entry);
    }

    // ۶) تعدیل درآمد تعهدی پروژه‌ها (پیشرفت در برابر نقد دریافت‌شده)
    for (final p in projects) {
      final id = _str(p['id']);
      final pnl = projectPnlBase(p);
      final diff = pnl.recognizedRevenue - pnl.cashIn;
      if (diff == 0) continue;
      final entry = nextEntry();
      final date = DateTime.now();
      if (diff > 0) {
        add(projectReceivableCode(id), 'مطالبات از ${_str(p['client_name'])}', diff, 0, date, 'شناسایی درآمد تعهدی ${_str(p['name'])}', 'asset', projectId: id, entry: entry);
        add(projectRevenueCode(id), 'درآمد پروژه ${_str(p['name'])}', 0, diff, date, 'تعدیل درآمد تعهدی', 'revenue', projectId: id, entry: entry);
      } else {
        add(projectRevenueCode(id), 'درآمد پروژه ${_str(p['name'])}', -diff, 0, date, 'دریافت بیش از درآمد شناسایی‌شده', 'revenue', projectId: id, entry: entry);
        add(projectAdvanceCode(id), 'بدهی به ${_str(p['client_name'])}', 0, -diff, date, 'پیش‌دریافت', 'liability', projectId: id, entry: entry);
      }
    }

    rows.sort((a, b) {
      final c = a.date.compareTo(b.date);
      if (c != 0) return c;
      return a.entryId.compareTo(b.entryId);
    });
    return rows;
  }

  /// نام نمایشی پروژه (برای گزارش‌ها و اعلان‌ها)
  String projectName(String id) {
    if (id.isEmpty) return 'بدون پروژه';
    return _str(_projectsById[id]?['name']);
  }

  String _employeeName(String id) {
    final e = _employeesById[id];
    if (e == null) return 'کارمند';
    return '${_str(e['first_name'])} ${_str(e['last_name'])}'.trim();
  }

  // -------------------------------------------------------------------------
  // گزارش‌ها
  // -------------------------------------------------------------------------

  /// تراز آزمایشی: جمع بدهکار و بستانکار همه حساب‌ها
  TrialBalance trialBalance() {
    final map = <String, _TbAcc>{};
    for (final r in journal) {
      final acc = map.putIfAbsent(r.code, () => _TbAcc(title: r.title));
      acc.debit += r.debit;
      acc.credit += r.credit;
    }
    final lines = map.entries
        .where((e) => e.value.debit != 0 || e.value.credit != 0)
        .map((e) => TrialBalanceLine(code: e.key, title: e.value.title, debit: e.value.debit, credit: e.value.credit))
        .toList()
      ..sort((a, b) => a.code.compareTo(b.code));
    var td = 0, tc = 0;
    for (final l in lines) {
      td += l.debit;
      tc += l.credit;
    }
    return TrialBalance(lines: lines, totalDebit: td, totalCredit: tc);
  }

  /// دفتر یک حساب با مانده جاری
  AccountLedgerView accountLedger(String code) {
    final rows = journal.where((r) => r.code == code).toList();
    var opening = 0;
    var running = 0;
    final views = <LedgerRowView>[];
    for (final r in rows) {
      if (r.kind == 'opening') {
        opening += r.delta;
        running = opening;
        continue;
      }
      running += r.delta;
      views.add(LedgerRowView(
        date: r.date,
        ref: r.ref,
        debit: r.debit,
        credit: r.credit,
        running: running,
      ));
    }
    return AccountLedgerView(
      code: code,
      title: rows.isEmpty ? code : rows.first.title,
      opening: opening,
      rows: views,
      closing: running,
    );
  }

  /// کارت حساب کارمند: تعهدی (کارکرد × نرخ) در برابر پرداخت‌ها
  EmployeeAccountView employeeAccount(String employeeId) {
    final earnRows = <EmployeeLedgerRow>[];
    var accrued = 0;
    var paid = 0;

    final events = <({DateTime date, String desc, int earned, int paid})>[];
    for (final a in attendance) {
      if (_str(a['employee_id']) != employeeId) continue;
      if (_str(a['type']) == 'غیبت') continue;
      final earning = attendanceEarning(a);
      if (earning <= 0) continue;
      final projectId = _str(a['project_id']);
      final projectName = projectId.isEmpty ? 'بدون پروژه' : _str(_projectsById[projectId]?['name']);
      events.add((
        date: _date(a['date']),
        desc: 'کارکرد ${(_attendanceMinutes(a) / 60).toStringAsFixed(1)} ساعت — $projectName',
        earned: earning,
        paid: 0
      ));
    }
    for (final p in salaryPayments) {
      if (_str(p['employee_id']) != employeeId) continue;
      final amount = _int(p['amount']);
      if (amount <= 0) continue;
      events.add((date: _date(p['date']), desc: 'پرداخت حقوق ${_str(p['method'])}', earned: 0, paid: amount));
    }
    for (final adj in employeeAdjustments) {
      if (_str(adj['employee_id']) != employeeId) continue;
      final amount = _int(adj['amount']);
      if (amount <= 0) continue;
      final isBonus = _str(adj['kind']) == 'پاداش';
      final reason = _str(adj['reason']);
      events.add((
        date: _date(adj['date']),
        desc: '${isBonus ? 'پاداش' : 'جریمه'}${reason.isEmpty ? '' : ' — $reason'}',
        earned: isBonus ? amount : -amount,
        paid: 0
      ));
    }
    events.sort((a, b) => a.date.compareTo(b.date));
    var running = 0;
    for (final e in events) {
      accrued += e.earned;
      paid += e.paid;
      running += e.earned - e.paid;
      earnRows.add(EmployeeLedgerRow(date: e.date, description: e.desc, earned: e.earned, paid: e.paid, running: running));
    }
    return EmployeeAccountView(employeeId: employeeId, name: _employeeName(employeeId), rows: earnRows, accrued: accrued, paid: paid);
  }

  List<EmployeeAccountView> allEmployeeAccounts() {
    return employees.map((e) => employeeAccount(_str(e['id']))).toList()
      ..sort((a, b) => b.balance.abs().compareTo(a.balance.abs()));
  }

  /// محاسبه درآمد تعهدی و هزینه‌های یک پروژه (پایه، بدون کش)
  ProjectPnl projectPnlBase(Map<String, dynamic> project) {
    final id = _str(project['id']);
    final contract = _int(project['contract_amount']);
    final progress = _int(project['progress']).clamp(0, 100);
    final status = _str(project['status']);
    final recognized = status == 'تکمیل‌شده' ? contract : (contract * progress / 100).round();

    var cashIn = 0;
    var cashOut = 0;
    var directCost = 0;
    final byCat = <String, int>{};

    for (final t in transactions) {
      if (_str(t['project_id']) != id) continue;
      final amount = _int(t['amount']);
      if (_str(t['type']) == 'دریافت') cashIn += amount;
      if (_str(t['type']) == 'پرداخت') {
        cashOut += amount;
        final isAssetOrSettlement = _str(t['employee_id']).isNotEmpty ||
            _str(t['source']) == 'salary' ||
            _str(t['source']) == 'tool_purchase' ||
            _str(t['source']) == 'inventory_purchase' ||
            _str(t['category']) == 'خرید ابزار' ||
            _str(t['category']) == 'خرید قطعات';
        if (!isAssetOrSettlement) {
          directCost += amount;
          final cat = _str(t['category']).isEmpty ? 'سایر' : _str(t['category']);
          byCat[cat] = (byCat[cat] ?? 0) + amount;
        }
      }
    }

    var laborCost = 0;
    for (final a in attendance) {
      if (_str(a['project_id']) != id) continue;
      if (_str(a['type']) == 'غیبت') continue;
      laborCost += attendanceEarning(a);
    }

    var materialCost = 0;
    final items = _itemsById;
    for (final m in inventoryMovements) {
      if (_str(m['project_id']) != id) continue;
      final type = _str(m['movement_type']);
      if (type != 'تحویل به پروژه' && type != 'مصرف') continue;
      final item = items[_str(m['item_id'])];
      final qty = _int(m['quantity']);
      final cost = _int(m['cost']) > 0 ? _int(m['cost']) : _int(item?['purchase_price']) * qty;
      materialCost += cost;
    }

    if (laborCost > 0) byCat['دستمزد نیرو'] = laborCost;
    if (materialCost > 0) byCat['مصالح'] = materialCost;

    return ProjectPnl(
      projectId: id,
      name: _str(project['name']),
      status: status,
      progress: progress,
      contractAmount: contract,
      recognizedRevenue: recognized,
      cashIn: cashIn,
      cashOut: cashOut,
      directCost: directCost,
      laborCost: laborCost,
      materialCost: materialCost,
      costByCategory: byCat,
    );
  }

  List<ProjectPnl> allProjectPnl() {
    final list = projects.map(projectPnlBase).toList();
    list.sort((a, b) => b.profit.compareTo(a.profit));
    return list;
  }

  /// خلاصه وضعیت مالی بر پایه دفتر
  AccountingSummary summary() {
    int balanceOf(String prefix) {
      var sum = 0;
      for (final r in journal) {
        if (r.code == prefix || r.code.startsWith('$prefix-')) sum += r.delta;
      }
      return sum;
    }

    var openingEquity = 0;
    for (final r in journal) {
      if (r.code == equity) openingEquity += -r.delta;
    }

    final revenue = -balanceOf(otherRevenue) - _sumCodesStarting(projectRevenue);
    final expenses = (balanceOf(projectExpense) + balanceOf(laborExpense) + balanceOf(materialExpense) + balanceOf(generalExpense)) * 1;
    return AccountingSummary(
      cashAndBank: balanceOf(cash),
      receivables: balanceOf(receivable),
      inventoryValue: balanceOf(inventory),
      toolsValue: balanceOf(toolsAsset),
      employeePayables: -balanceOf(employeePayable),
      customerAdvances: -balanceOf(customerAdvance),
      revenue: revenue,
      expenses: expenses,
      equityOpening: openingEquity,
    );
  }

  int _sumCodesStarting(String prefix) {
    var sum = 0;
    for (final r in journal) {
      if (r.code.startsWith('$prefix-')) sum += r.delta;
    }
    return sum;
  }

  /// موجودی هر حساب بانکی/صندوق از دفتر
  Map<String, int> accountBalances() {
    final map = <String, int>{};
    for (final a in accounts) {
      map[_str(a['id'])] = 0;
    }
    for (final r in journal) {
      if (!r.code.startsWith('$cash-')) continue;
      final id = r.code.substring(cash.length + 1);
      map[id] = (map[id] ?? 0) + r.delta;
    }
    return map;
  }

  // -------------------------------------------------------------------------
  // موتور تشخیص تناقض و سلامت داده
  // -------------------------------------------------------------------------

  List<AuditFinding> audit() {
    final findings = <AuditFinding>[];

    void err(String code, String title, String detail) => findings.add(AuditFinding(severity: 'error', code: code, title: title, detail: detail));
    void warn(String code, String title, String detail) => findings.add(AuditFinding(severity: 'warn', code: code, title: title, detail: detail));
    void info(String code, String title, String detail) => findings.add(AuditFinding(severity: 'info', code: code, title: title, detail: detail));

    // ۱) توازن دفتر
    final tb = trialBalance();
    if (!tb.balanced) {
      err('TB', 'دفتر نامتوازن است', 'تفاوت بدهکار و بستانکار: ${tb.difference} تومان');
    }

    // ۲) حساب‌های نقدی منفی
    final balances = accountBalances();
    for (final a in accounts) {
      final id = _str(a['id']);
      final b = balances[id] ?? 0;
      if (b < 0) {
        warn('CASH_NEG', 'موجودی منفی حساب', '${_str(a['bank_name'])} — ${_str(a['title'])}: ${b.abs()} تومان کسری');
      }
    }

    // ۳) انتقال‌های ناقص یا به خود
    for (final t in transactions) {
      if (_str(t['type']) != 'انتقال') continue;
      if (_str(t['to_account_id']).isEmpty) {
        err('TR_NO_DEST', 'انتقال بدون مقصد', 'تراکنش ${_str(t['title'])} مقصد ندارد');
      } else if (_str(t['to_account_id']) == _str(t['account_id'])) {
        err('TR_SELF', 'انتقال به همان حساب', 'تراکنش ${_str(t['title'])} مبدأ و مقصد یکسان دارد');
      }
    }

    // ۴) پرداخت بدون حساب
    for (final t in transactions) {
      if (_str(t['type']) == 'دریافت' || _str(t['type']) == 'پرداخت') {
        if (_str(t['account_id']).isEmpty) {
          err('NO_ACCOUNT', 'تراکنش بدون حساب', '${_str(t['title'])} (${_int(t['amount'])} تومان) حساب ندارد');
        }
      }
    }

    // ۵) تراکنش‌های تکراری (مبلغ + شماره پیگیری)
    final seen = <String, Map<String, dynamic>>{};
    for (final t in transactions) {
      final tracking = _str(t['tracking_number']);
      if (tracking.isEmpty) continue;
      final key = '${tracking}|${_int(t['amount'])}';
      final prev = seen[key];
      if (prev != null) {
        warn('DUP', 'تراکنش تکراری احتمالی', 'شماره پیگیری $tracking با مبلغ ${_int(t['amount'])} دو بار ثبت شده است');
      } else {
        seen[key] = t;
      }
    }

    // ۶) دریافت بیش از مبلغ قرارداد
    for (final p in projects) {
      final pnl = projectPnlBase(p);
      if (pnl.cashIn > pnl.contractAmount && pnl.contractAmount > 0) {
        warn('OVER_RECEIPT', 'دریافت بیش از قرارداد', '${pnl.name}: دریافت ${pnl.cashIn} در برابر قرارداد ${pnl.contractAmount}');
      }
      if (pnl.status == 'تکمیل‌شده' && pnl.receivable.abs() > 0) {
        info('DONE_NOT_SETTLED', 'پروژه تکمیل‌شده با مانده مالی', '${pnl.name}: مانده ${pnl.receivable} تومان');
      }
      if (pnl.contractAmount == 0 && pnl.totalCost > 0) {
        warn('NO_CONTRACT', 'پروژه بدون مبلغ قرارداد', '${pnl.name}: هزینه ثبت شده اما قرارداد صفر است');
      }
    }

    // ۷) پرداخت بیشتر از مانده کارمند (اضافه‌پرداخت)
    for (final e in employees) {
      final acc = employeeAccount(_str(e['id']));
      if (acc.hasAdvance) {
        info('ADVANCE', 'اضافه‌پرداخت به کارمند', '${acc.name}: ${acc.balance.abs()} تومان طلب مجموعه (درآمد نیست)');
      }
    }

    // ۸) پرداخت حقوق بدون کارکرد متناظر
    for (final p in salaryPayments) {
      final empId = _str(p['employee_id']);
      final acc = employeeAccount(empId);
      if (acc.accrued == 0 && _int(p['amount']) > 0) {
        warn('PAY_NO_WORK', 'پرداخت بدون کارکرد', '${_employeeName(empId)}: پرداخت ${_int(p['amount'])} بدون کارکرد ثبت‌شده');
      }
    }

    // ۹) هم‌پوشانی بازه‌های کارکرد یک کارمند در یک روز
    final byEmpDay = <String, List<Map<String, dynamic>>>{};
    for (final a in attendance) {
      final key = '${_str(a['employee_id'])}|${_dayKey(_date(a['date']))}';
      byEmpDay.putIfAbsent(key, () => []).add(a);
    }
    byEmpDay.forEach((key, list) {
      if (list.length < 2) return;
      final parsed = <({int start, int end})>[];
      for (final a in list) {
        final ci = _str(a['check_in']);
        final co = _str(a['check_out']);
        if (ci.isEmpty || co.isEmpty) continue;
        final s = _minutesOfDay(ci);
        var e = _minutesOfDay(co);
        if (e < s) e += 24 * 60;
        parsed.add((start: s, end: e));
      }
      parsed.sort((a, b) => a.start.compareTo(b.start));
      for (var i = 1; i < parsed.length; i++) {
        if (parsed[i].start < parsed[i - 1].end) {
          final empId = key.split('|').first;
          warn('OVERLAP', 'هم‌پوشانی بازه کارکرد', '${_employeeName(empId)} در یک روز بازه‌های هم‌پوشان دارد');
          break;
        }
      }
    });

    // ۱۰) کارکرد بیش از ۱۶ ساعت در روز
    byEmpDay.forEach((key, list) {
      var minutes = 0;
      for (final a in list) {
        minutes += _attendanceMinutes(a);
      }
      if (minutes > 16 * 60) {
        final empId = key.split('|').first;
        warn('LONG_DAY', 'کارکرد غیرعادی', '${_employeeName(empId)}: ${(minutes / 60).toStringAsFixed(1)} ساعت در یک روز');
      }
    });

    // ۱۱) نرخ‌های هم‌پوشان
    final byEmp = <String, List<Map<String, dynamic>>>{};
    for (final r in rates) {
      byEmp.putIfAbsent(_str(r['employee_id']), () => []).add(r);
    }
    byEmp.forEach((empId, list) {
      list.sort((a, b) => _date(a['valid_from']).compareTo(_date(b['valid_from'])));
      for (var i = 1; i < list.length; i++) {
        final prevTo = list[i - 1]['valid_to'];
        if (prevTo == null) {
          warn('RATE_OVERLAP', 'هم‌پوشانی نرخ دستمزد', '${_employeeName(empId)}: نرخ قبلی بسته نشده و نرخ جدید باز شده است');
          break;
        }
        if (_date(prevTo).isAfter(_date(list[i]['valid_from']))) {
          warn('RATE_OVERLAP', 'هم‌پوشانی نرخ دستمزد', '${_employeeName(empId)}: بازه نرخ‌ها هم‌پوشانی دارد');
          break;
        }
      }
    });

    // ۱۲) موجودی منفی انبار یا اختلاف با دفاتر
    for (final i in inventoryItems) {
      final stock = _int(i['stock']);
      final projectStock = _int(i['project_stock']);
      if (stock < 0) err('INV_NEG', 'موجودی منفی انبار', '${_str(i['name'])}: ${stock} ${_str(i['unit'])}');
      if (projectStock < 0) err('INV_NEG_PROJ', 'موجودی منفی پروژه', '${_str(i['name'])}: ${projectStock} ${_str(i['unit'])} در پروژه');
    }
    final ledgerInventory = journal.where((r) => r.code == inventory).fold<int>(0, (s, r) => s + r.delta);
    var physicalValue = 0;
    for (final i in inventoryItems) {
      physicalValue += (_int(i['stock']) + _int(i['project_stock'])) * _int(i['purchase_price']);
    }
    if (physicalValue > 0 && (ledgerInventory - physicalValue).abs() > 0) {
      info('INV_DIFF', 'اختلاف ارزش انبار با دفاتر', 'ارزش فیزیکی ${physicalValue} در برابر دفتر ${ledgerInventory} تومان (خرید بدون سند یا مصرف بدون ثبت)');
    }

    // ۱۳) ابزار ثبت‌شده بدون سند خرید
    for (final t in tools) {
      if (_int(t['purchase_price']) > 0 && _str(t['health_status']) != 'اسقاط‌شده') {
        final hasDoc = transactions.any((tx) =>
            _str(tx['category']) == 'خرید ابزار' && (_str(tx['title']).contains(_str(t['name'])) || _str(tx['source']) == 'tool_purchase'));
        if (!hasDoc) {
          info('TOOL_NO_DOC', 'ابزار بدون سند خرید', '${_str(t['name'])}: ${_int(t['purchase_price'])} تومان سند مالی ندارد');
        }
      }
    }

    // ۱۴) ابزار خراب/مفقود در وضعیت نامناسب
    for (final t in tools) {
      final health = _str(t['health_status']);
      if ((health == 'خراب' || health == 'مفقود') && _str(t['location_type']) == 'انبار') {
        info('TOOL_BAD_STOCK', 'ابزار معیوب در انبار', '${_str(t['name'])}: وضعیت $health اما در انبار است');
      }
    }

    // ۱۵) رکورد کارکرد با نرخ صفر
    for (final a in attendance) {
      final earning = attendanceEarning(a);
      if (earning == 0 && _attendanceMinutes(a) > 0) {
        warn('ZERO_RATE', 'کارکرد بدون نرخ', '${_employeeName(_str(a['employee_id']))}: کارکرد ثبت شده اما نرخ دستمزد صفر است');
      }
    }

    // ۱۶) تاریخ آینده
    final now = DateTime.now();
    for (final t in transactions) {
      if (_date(t['date']).isAfter(now.add(const Duration(days: 1)))) {
        info('FUTURE_DATE', 'تاریخ آینده', '${_str(t['title'])}: تاریخ ${_date(t['date']).toIso8601String().substring(0, 10)}');
      }
    }

    // ۱۷) تراکنش‌های بدون دسته‌بندی
    final uncategorized = transactions.where((t) => _str(t['category']).isEmpty).length;
    if (uncategorized > 0) {
      info('NO_CAT', 'تراکنش بدون دسته‌بندی', '$uncategorized تراکنش دسته‌بندی ندارد و در گزارش‌های تفکیکی «سایر» شمرده می‌شود');
    }

    findings.sort((a, b) {
      const order = {'error': 0, 'warn': 1, 'info': 2};
      return (order[a.severity] ?? 3).compareTo(order[b.severity] ?? 3);
    });
    return findings;
  }

  /// دقیقه از نیمه‌شب — ارقام فارسی/عربی و ساعت ISO هم پشتیبانی می‌شوند
  int _minutesOfDay(String hhmm) => PersianUtils.parseMinutes(hhmm) ?? 0;
}

class _TbAcc {
  final String title;
  int debit = 0;
  int credit = 0;
  _TbAcc({required this.title});
}
