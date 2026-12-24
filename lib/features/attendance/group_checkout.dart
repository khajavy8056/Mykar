import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/accounting/accounting_engine.dart';
import '../../core/accounting/accounting_repository.dart';
import '../../core/database/activity_log.dart';
import '../../core/database/app_database.dart';
import '../../core/help/help_content.dart';
import '../../core/help/help_widgets.dart';
import '../../core/notifications/notification_engine.dart';
import '../../core/settings/app_sounds.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/attendance_time.dart';
import '../../core/utils/clock_service.dart';
import '../../core/utils/error_text.dart';
import '../../core/utils/money_input.dart';
import '../../core/utils/persian_utils.dart';
import '../../core/widgets/common_widgets.dart';

/// نتیجهٔ ثبت خروج گروهی: چند نفر ثبت شد و چرا بقیه رد شدند
class GroupCheckoutResult {
  final int saved;
  final List<String> skipped;

  const GroupCheckoutResult({required this.saved, this.skipped = const []});

  bool get hasSkipped => skipped.isNotEmpty;
}

/// فیلدهای به‌روزرسانی یک رکورد حضور برای «ثبت خروج» — بدون دیتابیس، قابل تست.
///
/// کارکرد از [AttendanceTime.windowFor] می‌آید؛ یعنی هم ورود و هم خروج روی
/// تاریخ انتخابی (تاریخ کارکرد) حساب می‌شوند و شیفت شبانه هم درست می‌ماند.
Map<String, dynamic> checkoutFieldsFor({
  required Map<String, dynamic> record,
  required DateTime date,
  required int outHour,
  required int outMinute,
  required int breakMinutes,
  required int dailyHours,
  required int contractRate,
  String note = '',
  int? customWage,
  DateTime? updatedAt,
}) {
  final window = AttendanceTime.windowFor(
    record,
    outHour: outHour,
    outMinute: outMinute,
    breakMinutes: breakMinutes,
    dateOverride: date,
  );
  final standard = (dailyHours <= 0 ? 8 : dailyHours) * 60;
  final normalMinutes = window.minutes > standard ? standard : window.minutes;
  final overtimeMinutes = window.minutes > standard ? window.minutes - standard : 0;
  final iso = '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';
  return {
    'date': '${iso}T00:00:00.000',
    'check_out': PersianUtils.formatTimeRaw(DateTime(2000, 1, 1, outHour, outMinute)),
    'work_minutes': normalMinutes,
    'overtime_minutes': overtimeMinutes,
    'break_minutes': breakMinutes,
    'status': 'بسته',
    'note': note,
    'shift_wage': customWage,
    'shift_wage_source': customWage != null ? shiftWageSourceCustom : shiftWageSourceContract,
    'shift_base_rate': contractRate,
    'updated_at': (updatedAt ?? DateTime.now()).toIso8601String(),
  };
}

/// دستمزد اختصاصی‌ای که برای هر نفر در ثبت گروهی ذخیره می‌شود.
///
/// قاعده (دقیقاً همان چیزی که در فرم به کاربر گفته می‌شود):
///  - اگر مبلغ مشترک وارد شده باشد، برای همهٔ **روزمزد**ها همان مبلغ ثبت می‌شود.
///  - اگر خالی بماند، مبلغ اختصاصی قبلی همان شیفت (اگر بود) حفظ می‌شود؛
///    در غیر این صورت `null` می‌ماند و نرخ از قرارداد همان پروژه/تاریخ می‌آید.
///  - نیروی ساعتی همیشه با نرخ ساعتی قرارداد خودش حساب می‌شود؛ مبلغ روزانه روی
///    نرخ ساعتی او نوشته نمی‌شود تا محاسبه‌اش خراب نشود.
int? resolveGroupCustomWage({
  required String wageType,
  int? sharedWage,
  int? existingCustom,
}) {
  if (wageType == 'ساعتی') return null;
  if (sharedWage != null && sharedWage > 0) return sharedWage;
  return (existingCustom != null && existingCustom > 0) ? existingCustom : null;
}

String _dayKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

String _recordDay(Map<String, dynamic> r) {
  final raw = PersianUtils.toEnDigits(((r['date'] as String?) ?? '').trim());
  return raw.length >= 10 ? raw.substring(0, 10) : '';
}

/// ثبت خروج چند رکورد با تاریخ/ساعت مشترک.
///
/// قاعده‌ها:
///  - کارکرد هر نفر با همان تاریخ و ساعت مشترک محاسبه می‌شود (تاریخ قابل تغییر).
///  - نرخ دستمزد هر نفر از قرارداد معتبر همان تاریخ و همان پروژه خوانده می‌شود.
///  - مبلغ اختصاصی‌ای که قبلاً روی همان شیفت ثبت شده حفظ می‌شود (فقط برای روزمزد).
///  - اگر کارکرد نامعتبر باشد یا همان روز/پروژه رکورد دیگری داشته باشد، آن نفر
///    رد می‌شود و بقیه ثبت می‌شوند (نتیجه با جزئیات برمی‌گردد).
Future<GroupCheckoutResult> performGroupCheckout({
  required List<Map<String, dynamic>> records,
  required DateTime date,
  required int outHour,
  required int outMinute,
  required int breakMinutes,
  String note = '',
  int? sharedWage,
}) async {
  if (records.isEmpty) return const GroupCheckoutResult(saved: 0);
  final engine = await AccountingRepository.load();
  final employees = await AppDatabase.query('employees');
  final empMap = {for (final e in employees) e['id'] as String: e};
  final dateKey = _dayKey(DateTime(date.year, date.month, date.day));

  var saved = 0;
  final skipped = <String>[];
  String nameOf(Map<String, dynamic> r) {
    final emp = empMap[(r['employee_id'] as String?) ?? ''];
    final name = '${emp?['first_name'] ?? ''} ${emp?['last_name'] ?? ''}'.trim();
    return name.isEmpty ? 'یک نفر' : name;
  }

  for (final record in records) {
    final window = AttendanceTime.windowFor(
      record,
      outHour: outHour,
      outMinute: outMinute,
      breakMinutes: breakMinutes,
      dateOverride: date,
    );
    if (window.minutes <= 0) {
      skipped.add('${nameOf(record)} (کارکرد نامعتبر است)');
      continue;
    }
    final empId = (record['employee_id'] as String?) ?? '';
    final projectId = (record['project_id'] as String?) ?? '';
    // رکورد تکراری همان نیرو/روز/پروژه؟
    if (_recordDay(record) != dateKey) {
      final dup = await AppDatabase.query(
        'attendance',
        where: projectId.isEmpty
            ? 'employee_id = ? AND date LIKE ?'
            : 'employee_id = ? AND date LIKE ? AND project_id = ?',
        whereArgs: projectId.isEmpty ? [empId, '$dateKey%'] : [empId, '$dateKey%', projectId],
      );
      if (dup.any((r) => (r['id'] as String?) != (record['id'] as String?))) {
        skipped.add('${nameOf(record)} (در این تاریخ رکورد دیگری دارد)');
        continue;
      }
    }

    final wageType = engine.wageTypeAt(empId, date, projectId: projectId.isEmpty ? null : projectId);
    final contractRate = engine.rateAt(empId, date, projectId: projectId.isEmpty ? null : projectId);
    final custom = resolveGroupCustomWage(
      wageType: wageType,
      sharedWage: sharedWage,
      existingCustom: engine.customShiftWage(record),
    );
    final dailyHours = (empMap[empId]?['daily_hours'] as int?) ?? 8;

    final fields = checkoutFieldsFor(
      record: record,
      date: date,
      outHour: outHour,
      outMinute: outMinute,
      breakMinutes: breakMinutes,
      dailyHours: dailyHours,
      contractRate: contractRate,
      note: note,
      customWage: custom,
    );
    await AppDatabase.update('attendance', fields, where: 'id = ?', whereArgs: [record['id']]);
    await AppDatabase.logAudit(
      'attendance',
      record['id'] as String,
      'check_out',
      '${window.minutes}m (گروهی)${custom != null ? ' • دستمزد اختصاصی $custom' : ''}',
    );
    await ActivityLog.add(
      entityType: 'attendance',
      entityId: record['id'] as String?,
      projectId: projectId.isEmpty ? null : projectId,
      employeeId: empId.isEmpty ? null : empId,
      action: 'ثبت خروج (گروهی)',
      after: '${PersianUtils.durationText(Duration(minutes: window.minutes))} • ${PersianUtils.formatDate(date)}',
    );
    saved++;
  }

  if (saved > 0) {
    try {
      await AppSounds.play(AppSound.checkout);
      await NotificationEngine.sync();
    } catch (_) {}
  }
  return GroupCheckoutResult(saved: saved, skipped: skipped);
}

/// باز کردن فرم «خروج گروهی» برای چند رکورد باز.
///
/// خروج تکی دست‌نخورده است؛ این مسیر فقط وقتی باز می‌شود که کاربر چند نفر را
/// انتخاب کرده باشد.
Future<GroupCheckoutResult?> showGroupCheckoutSheet(
  BuildContext context,
  List<Map<String, dynamic>> records,
) {
  if (records.isEmpty) return Future.value(null);
  return showModalBottomSheet<GroupCheckoutResult>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (c) => GroupCheckoutSheet(records: records),
  );
}

class GroupCheckoutSheet extends ConsumerStatefulWidget {
  final List<Map<String, dynamic>> records;
  const GroupCheckoutSheet({super.key, required this.records});

  @override
  ConsumerState<GroupCheckoutSheet> createState() => _GroupCheckoutSheetState();
}

class _GroupCheckoutSheetState extends ConsumerState<GroupCheckoutSheet> {
  late DateTime _date = ClockService.now();
  late final TextEditingController _dateText = TextEditingController(text: PersianUtils.formatDate(_date));
  bool _dateInvalid = false;
  late TimeOfDay _out = TimeOfDay.fromDateTime(ClockService.now());
  int _breakMinutes = 0;
  final _note = TextEditingController();
  final _sharedWage = TextEditingController();
  bool _saving = false;
  Map<String, String> _names = const {};
  Map<String, String?> _projects = const {};
  AccountingEngine? _engine;
  Map<String, int> _dailyHours = const {};

  /// مبلغ مشترک واردشده (خالی = هر نفر از قرارداد خودش)
  int? get _sharedWageValue => parseMoneyOrNull(_sharedWage.text);
  String? get _sharedWageError => moneyInputError(_sharedWage.text);

  @override
  void initState() {
    super.initState();
    _loadNames();
  }

  @override
  void dispose() {
    _dateText.dispose();
    _note.dispose();
    _sharedWage.dispose();
    super.dispose();
  }

  Future<void> _loadNames() async {
    try {
      final employees = await AppDatabase.query('employees');
      final projects = await AppDatabase.query('projects');
      final engine = await AccountingRepository.load();
      if (!mounted) return;
      setState(() {
        _names = {
          for (final e in employees)
            e['id'] as String: '${e['first_name'] ?? ''} ${e['last_name'] ?? ''}'.trim(),
        };
        _projects = {for (final p in projects) p['id'] as String: p['name'] as String?};
        _dailyHours = {
          for (final e in employees) e['id'] as String: ((e['daily_hours'] as int?) ?? 8),
        };
        _engine = engine;
      });
    } catch (_) {}
  }

  /// مبلغ نهایی این نفر با همین تنظیمات فعلی فرم (پیش‌نمایش پیش از ثبت)
  int _amountOf(Map<String, dynamic> r) {
    final engine = _engine;
    if (engine == null) return 0;
    final empId = (r['employee_id'] as String?) ?? '';
    final projectId = (r['project_id'] as String?) ?? '';
    final wageType = engine.wageTypeAt(empId, _date, projectId: projectId.isEmpty ? null : projectId);
    final contractRate = engine.rateAt(empId, _date, projectId: projectId.isEmpty ? null : projectId);
    final custom = resolveGroupCustomWage(
      wageType: wageType,
      sharedWage: _sharedWageValue,
      existingCustom: engine.customShiftWage(r),
    );
    final fields = checkoutFieldsFor(
      record: r,
      date: _date,
      outHour: _out.hour,
      outMinute: _out.minute,
      breakMinutes: _breakMinutes,
      dailyHours: _dailyHours[empId] ?? 8,
      contractRate: contractRate,
      customWage: custom,
      updatedAt: _date,
    );
    final sample = Map<String, dynamic>.from(r)..addAll(fields);
    return engine.attendanceEarning(sample);
  }

  String _nameOf(Map<String, dynamic> r) {
    final n = _names[(r['employee_id'] as String?) ?? ''];
    return (n == null || n.isEmpty) ? 'کارمند' : n;
  }

  int _minutesOf(Map<String, dynamic> r) => AttendanceTime.windowFor(
        r,
        outHour: _out.hour,
        outMinute: _out.minute,
        breakMinutes: _breakMinutes,
        dateOverride: _date,
      ).minutes;

  void _setDate(DateTime d, {bool fromTyping = false}) {
    setState(() {
      _date = DateTime(d.year, d.month, d.day);
      _dateInvalid = false;
      if (!fromTyping) _dateText.text = PersianUtils.formatDate(_date);
    });
  }

  void _applyTypedDate(String value) {
    final raw = value.trim();
    if (raw.isEmpty) {
      setState(() => _dateInvalid = false);
      return;
    }
    if (!PersianUtils.isValidJalali(raw)) {
      setState(() => _dateInvalid = true);
      return;
    }
    try {
      _setDate(PersianUtils.parseJalali(raw), fromTyping: true);
    } catch (_) {
      setState(() => _dateInvalid = true);
    }
  }

  Widget _dateChip(String label, int daysAgo) {
    final now = ClockService.now();
    final d = DateTime(now.year, now.month, now.day).subtract(Duration(days: daysAgo));
    final selected = _dayKey(_date) == _dayKey(d);
    return ChoiceChip(
      label: Text(label, style: const TextStyle(fontSize: 11)),
      selected: selected,
      visualDensity: VisualDensity.compact,
      onSelected: (_) => _setDate(d),
    );
  }

  int get _validCount => widget.records.where((r) => _minutesOf(r) > 0).length;

  /// نوع دستمزد هر نفر در همان تاریخ/پروژه
  bool _isHourly(Map<String, dynamic> r) {
    final engine = _engine;
    if (engine == null) return false;
    final empId = (r['employee_id'] as String?) ?? '';
    final projectId = (r['project_id'] as String?) ?? '';
    return engine.wageTypeAt(empId, _date, projectId: projectId.isEmpty ? null : projectId) == 'ساعتی';
  }

  /// نیروهای ساعتیِ انتخاب‌شده — مبلغ مشترک روی آن‌ها اعمال نمی‌شود
  List<Map<String, dynamic>> get _hourlySelected =>
      widget.records.where(_isHourly).toList();

  Future<void> _save() async {
    if (_dateInvalid) {
      showAppSnack(context, 'تاریخ کارکرد را درست وارد کنید', isError: true);
      return;
    }
    if (_sharedWageError != null) {
      showAppSnack(context, _sharedWageError!, isError: true);
      return;
    }
    setState(() => _saving = true);
    try {
      final result = await performGroupCheckout(
        records: widget.records,
        date: _date,
        outHour: _out.hour,
        outMinute: _out.minute,
        breakMinutes: _breakMinutes,
        note: _note.text.trim(),
        sharedWage: _sharedWageValue,
      );
      if (!mounted) return;
      Navigator.pop(context, result);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      showAppSnack(context, friendlyError(e, action: 'ثبت خروج گروهی'), isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final muted = AppColors.textMuted(Theme.of(context).brightness);
    final count = widget.records.length;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              const Icon(Icons.groups_2_outlined, size: 20, color: AppColors.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text('ثبت خروج گروهی — ${PersianUtils.toFaNum(count)} نفر',
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
              ),
              const FieldHelpIcon(content: HelpBook.groupCheckout),
            ]),
            const SizedBox(height: 4),
            Text('تاریخ و ساعت برای همهٔ این افراد یکسان ثبت می‌شود.',
                style: TextStyle(fontSize: 10.5, color: muted)),
            const SizedBox(height: 12),
            // ---------- تاریخ مشترک ----------
            GlassCard(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  const Icon(Icons.event, size: 18, color: AppColors.primary),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text('تاریخ کارکرد (مشترک)', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                  ),
                  Text(PersianUtils.formatDate(_date),
                      style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold, color: AppColors.primary)),
                ]),
                const SizedBox(height: 8),
                Wrap(spacing: 8, children: [
                  _dateChip('امروز', 0),
                  _dateChip('دیروز', 1),
                  _dateChip('۲ روز پیش', 2),
                ]),
                const SizedBox(height: 8),
                TextField(
                  controller: _dateText,
                  textAlign: TextAlign.left,
                  decoration: InputDecoration(
                    labelText: 'تاریخ شمسی',
                    hintText: 'مثال: ۱۴۰۵/۱۰/۰۲',
                    prefixIcon: const Icon(Icons.calendar_month, size: 18),
                    isDense: true,
                    errorText: _dateInvalid ? 'تاریخ نامعتبر است' : null,
                  ),
                  onChanged: _applyTypedDate,
                ),
              ]),
            ),
            const SizedBox(height: 10),
            // ---------- ساعت مشترک ----------
            GlassCard(
              padding: const EdgeInsets.all(14),
              onTap: () async {
                final picked = await showTimePicker(context: context, initialTime: _out);
                if (picked != null) setState(() => _out = picked);
              },
              child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                const Text('ساعت خروج (مشترک)', style: TextStyle(fontSize: 12)),
                Text(
                  PersianUtils.toFa('${_out.hour.toString().padLeft(2, '0')}:${_out.minute.toString().padLeft(2, '0')}'),
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
                const Icon(Icons.edit, size: 16),
              ]),
            ),
            const SizedBox(height: 10),
            Row(children: [
              const Text('استراحت (دقیقه)', style: TextStyle(fontSize: 12)),
              Expanded(
                child: Slider(
                  value: _breakMinutes.toDouble(),
                  max: 120,
                  divisions: 24,
                  label: '$_breakMinutes',
                  onChanged: (v) => setState(() => _breakMinutes = v.round()),
                ),
              ),
              Text(PersianUtils.toFaNum(_breakMinutes), style: const TextStyle(fontSize: 12)),
            ]),
            const SizedBox(height: 10),
            // ---------- مبلغ مشترک این شیفت (اختیاری) + هشدار مهم ----------
            GlassCard(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  const Icon(Icons.payments_outlined, size: 18, color: AppColors.primary),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text('مبلغ این شیفت برای همه (اختیاری)',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                  ),
                  const FieldHelpIcon(content: HelpBook.groupShiftWage, size: 18),
                ]),
                const SizedBox(height: 8),
                TextField(
                  controller: _sharedWage,
                  keyboardType: TextInputType.number,
                  inputFormatters: const [MoneyInputFormatter()],
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    labelText: 'مبلغ برای هر نفر (تومان)',
                    hintText: 'خالی بگذارید تا از قرارداد هر نفر حساب شود',
                    isDense: true,
                    prefixIcon: const Icon(Icons.tag, size: 18),
                    errorText: _sharedWageError,
                    suffixIcon: _sharedWage.text.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'پاک کردن مبلغ',
                            icon: const Icon(Icons.close, size: 18),
                            onPressed: () => setState(() => _sharedWage.clear()),
                          ),
                  ),
                ),
                // هشدار اختصاصی نیروهای ساعتی — وقتی مبلغ مشترک وارد شده باشد
                if (_sharedWageValue != null && _hourlySelected.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                    decoration: BoxDecoration(
                      color: AppColors.warning.withOpacity(0.14),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.warning, width: 1.6),
                    ),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        const Icon(Icons.info, color: AppColors.warning, size: 20),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            'هشدار: ${PersianUtils.toFaNum(_hourlySelected.length)} نفر از انتخاب‌شده‌ها ساعتی هستند',
                            style: const TextStyle(
                                fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.warning),
                          ),
                        ),
                      ]),
                      const SizedBox(height: 5),
                      Text(
                        'مبلغ مشترکی که وارد کرده‌اید روی این افراد اعمال نمی‌شود؛ دستمزدشان از نرخ ساعتی قرارداد خودشان در همان پروژه حساب می‌شود:',
                        style: const TextStyle(fontSize: 10.5, height: 1.6),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _hourlySelected.map(_nameOf).join('، '),
                        style: const TextStyle(fontSize: 10.5, height: 1.6, fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'اگر می‌خواهید همه با مبلغ یکسان حساب شوند، این افراد ساعتی را از انتخاب خارج کنید یا مبلغ مشترک را خالی بگذارید.',
                        style: TextStyle(fontSize: 9.5, height: 1.5),
                      ),
                    ]),
                  ),
                ],
                const SizedBox(height: 10),
                // هشدار مهم — عمداً بزرگ، قرمز و پرکنتراست تا اشتباه ثبت نشود
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                  decoration: BoxDecoration(
                    color: AppColors.danger.withOpacity(0.10),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.danger, width: 1.6),
                  ),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      const Icon(Icons.warning_amber_rounded, color: AppColors.danger, size: 22),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text('هشدار مهم — این مبلغ برای همهٔ این افراد ثبت می‌شود',
                            style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: AppColors.danger)),
                      ),
                    ]),
                    const SizedBox(height: 6),
                    Text(
                      _sharedWageValue == null
                          ? 'این خانه را خالی گذاشته‌اید: دستمزد هر نفر از قرارداد خودش در همان پروژه و همان تاریخ خوانده می‌شود (پیش‌فرض و بی‌خطر).'
                          : 'مبلغ ${PersianUtils.formatMoneyToman(_sharedWageValue!)} برای هر ${PersianUtils.toFaNum(count)} نفر انتخاب‌شده در این شیفت ثبت می‌شود؛ این مبلغ جای نرخ قرارداد همان شیفت را می‌گیرد.',
                      style: const TextStyle(fontSize: 11, height: 1.6),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'اگر نمی‌خواهید مبلغ مشترکی تعیین کنید، این خانه را خالی بگذارید تا با مبلغ قرارداد هر نفر در آن پروژه حساب شود.',
                      style: TextStyle(fontSize: 10.5, height: 1.6, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'نیروهای ساعتی همیشه با نرخ ساعتی قرارداد خودشان محاسبه می‌شوند.',
                      style: TextStyle(fontSize: 10, height: 1.5),
                    ),
                  ]),
                ),
              ]),
            ),
            // ---------- پیش‌نمایش نفرها ----------
            const SizedBox(height: 10),
            for (final r in widget.records)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(children: [
                  Icon(
                    _minutesOf(r) > 0 ? Icons.check_circle : Icons.error_outline,
                    size: 15,
                    color: _minutesOf(r) > 0 ? AppColors.success : AppColors.danger,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(
                        '${_nameOf(r)}${(_projects[r['project_id']] ?? '').isEmpty ? '' : ' — ${_projects[r['project_id']]}'}',
                        style: const TextStyle(fontSize: 11.5),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (_isHourly(r))
                        Text(
                          _sharedWageValue != null
                              ? 'ساعتی — مبلغ مشترک روی این نفر اعمال نمی‌شود'
                              : 'ساعتی — محاسبه با نرخ ساعتی قرارداد',
                          style: const TextStyle(fontSize: 9, color: AppColors.warning),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                    ]),
                  ),
                  Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    Text(
                      _minutesOf(r) > 0
                          ? PersianUtils.durationText(Duration(minutes: _minutesOf(r)))
                          : 'نامعتبر',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.bold,
                        color: _minutesOf(r) > 0 ? AppColors.primary : AppColors.danger,
                      ),
                    ),
                    if (_minutesOf(r) > 0 && _engine != null)
                      Text(
                        PersianUtils.formatMoneyToman(_amountOf(r)),
                        style: TextStyle(fontSize: 9.5, color: AppColors.textMuted(Theme.of(context).brightness)),
                      ),
                  ]),
                ]),
              ),
            const SizedBox(height: 8),
            TextField(
              controller: _note,
              maxLines: 2,
              decoration: const InputDecoration(labelText: 'توضیحات (برای همه)', hintText: 'اختیاری'),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton.icon(
                onPressed: _saving || _validCount == 0 ? null : _save,
                icon: _saving
                    ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Icon(Icons.done_all),
                label: Text(
                  _validCount == widget.records.length
                      ? 'ثبت خروج ${PersianUtils.toFaNum(_validCount)} نفر'
                      : 'ثبت خروج ${PersianUtils.toFaNum(_validCount)} نفر (${PersianUtils.toFaNum(widget.records.length - _validCount)} مورد نامعتبر)',
                  style: const TextStyle(fontSize: 12.5),
                ),
              ),
            ),
            if (_validCount == 0)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text('برای این افراد با این ساعت، کارکرد معتبری محاسبه نمی‌شود. تاریخ/ساعت را بررسی کنید.',
                    style: const TextStyle(fontSize: 10.5, color: AppColors.danger)),
              ),
          ]),
        ),
      ),
    );
  }
}
