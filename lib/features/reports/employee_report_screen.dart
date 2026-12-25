import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/database/app_database.dart';
import '../../core/export/export_result_dialog.dart';
import '../../core/export/export_paths.dart';
import '../../core/export/file_opener.dart';
import '../../core/help/help_content.dart';
import '../../core/help/help_widgets.dart';
import '../../core/settings/money_visibility.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/decor.dart';
import '../../core/utils/error_text.dart';
import '../../core/utils/persian_utils.dart';
import '../../core/utils/smart_search.dart';
import '../../core/widgets/common_widgets.dart';
import '../../core/widgets/search_select.dart';
import 'employee_report_data.dart';
import 'employee_report_export.dart';

/// سقف ردیف‌های پیش‌نمایش در صفحه — دادهٔ خیلی زیاد نباید رابط را کند/کرش کند.
/// همهٔ ردیف‌ها همیشه در فایل اکسل/PDF هست؛ این فقط پیش‌نمایش است.
const int kPreviewRowLimit = 80;

/// گزارش کامل یک یا چند کارمند:
///  - حضور و غیاب: هر روز، ساعت ورود/خروج، نرخ آن روز و مبلغ همان شیفت
///  - مالی: واریز حقوق، پاداش، جریمه و تراکنش‌ها با تاریخ و ساعت (و ثانیهٔ ثبت)
///  - خروجی اکسل چندشیتی و PDF با سربرگ، مشخصات و جدول رنگی
class EmployeeReportScreen extends ConsumerStatefulWidget {
  final List<String> initialEmployeeIds;
  const EmployeeReportScreen({super.key, this.initialEmployeeIds = const []});

  @override
  ConsumerState<EmployeeReportScreen> createState() => _EmployeeReportScreenState();
}

class _EmployeeReportScreenState extends ConsumerState<EmployeeReportScreen> {
  final Set<String> _selected = {};
  EmployeeReportMode _mode = EmployeeReportMode.both;
  final _fromCtrl = TextEditingController();
  final _toCtrl = TextEditingController();
  String _projectId = '';
  bool _fromInvalid = false;
  bool _toInvalid = false;

  List<Map<String, dynamic>> _employees = const [];
  List<Map<String, dynamic>> _projects = const [];
  EmployeeReport? _report;
  bool _loading = false;
  bool _exporting = false;

  @override
  void initState() {
    super.initState();
    _selected.addAll(widget.initialEmployeeIds);
    final now = DateTime.now();
    _fromCtrl.text = PersianUtils.formatDate(DateTime(now.year, now.month, 1));
    _toCtrl.text = PersianUtils.todayJalali();
    _loadBasics();
    if (_selected.isNotEmpty) _run();
  }

  @override
  void dispose() {
    _fromCtrl.dispose();
    _toCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadBasics() async {
    try {
      final employees = await AppDatabase.query('employees', orderBy: 'first_name');
      final projects = await AppDatabase.query('projects', orderBy: 'name');
      if (!mounted) return;
      setState(() {
        _employees = employees;
        _projects = projects;
      });
    } catch (_) {}
  }

  String _nameOf(Map<String, dynamic> e) =>
      '${e['first_name'] ?? ''} ${e['last_name'] ?? ''}'.trim().isEmpty
          ? 'کارمند'
          : '${e['first_name'] ?? ''} ${e['last_name'] ?? ''}'.trim();

  Future<void> _pickEmployees() async {
    final picked = await showModalBottomSheet<List<String>>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (c) => _EmployeePickerSheet(
        employees: _employees,
        selected: _selected.toList(),
        nameOf: _nameOf,
      ),
    );
    if (picked == null) return;
    setState(() {
      _selected
        ..clear()
        ..addAll(picked);
    });
  }

  DateTime? _parseRange(String text, void Function(bool) markInvalid) {
    final raw = text.trim();
    if (raw.isEmpty) {
      markInvalid(false);
      return null;
    }
    if (!PersianUtils.isValidJalali(raw)) {
      markInvalid(true);
      return null;
    }
    markInvalid(false);
    return PersianUtils.parseJalali(raw);
  }

  Future<void> _run() async {
    final from = _parseRange(_fromCtrl.text, (v) => setState(() => _fromInvalid = v));
    final to = _parseRange(_toCtrl.text, (v) => setState(() => _toInvalid = v));
    if (_fromInvalid || _toInvalid) {
      showAppSnack(context, 'تاریخ بازه را درست وارد کنید (مثل ۱۴۰۵/۱۰/۰۱)', isError: true);
      return;
    }
    if (_selected.isEmpty) {
      showAppSnack(context, 'حداقل یک کارمند انتخاب کنید', isError: true);
      return;
    }
    setState(() {
      _loading = true;
      _report = null;
    });
    try {
      final report = await loadEmployeeReport(
        employeeIds: _selected.toList(),
        mode: _mode,
        from: from,
        to: to,
        projectId: _projectId.isEmpty ? null : _projectId,
      );
      if (!mounted) return;
      setState(() {
        _report = report;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      showAppSnack(context, friendlyError(e, action: 'گزارش'), isError: true);
    }
  }

  /// ساخت فایل (اکسل/PDF)، ذخیره در پوشهٔ استاندارد برنامه و نمایش پیام
  /// «ساخته شد» با مسیر دقیق فایل و سه گزینه: باز کردن / اشتراک‌گذاری / بستن
  Future<void> _export(EmployeeReportFileKind kind) async {
    final report = _report;
    if (report == null || _exporting) return;
    setState(() => _exporting = true);
    try {
      // فایل هم داخل برنامه و هم در پوشهٔ دانلود گوشی، داخل پوشهٔ همین پروژه ذخیره می‌شود
      final folder = await ExportPaths.folderForProject(_projectId.isEmpty ? null : _projectId);
      final saved = await saveEmployeeReportFile(report, kind, folder: folder);
      final file = saved.localFile;
      if (!mounted) return;
      setState(() => _exporting = false);
      await showExportResultDialog(
        context,
        file: file,
        displayPath: saved.displayPath,
        note: saved.note,
        title: 'گزارش ${kind.label} ساخته شد',
        sizeBytes: file.existsSync() ? file.lengthSync() : null,
        onOpen: () async {
          final uri = saved.uri;
          final result = uri != null
              ? await FileOpener.openUri(uri, mime: kind.mime)
              : await FileOpener.open(file.path, mime: kind.mime);
          return result.ok;
        },
        onShare: () => shareEmployeeReportFile(file, kind),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _exporting = false);
      showAppSnack(context, friendlyError(e, action: 'ساخت فایل ${kind.label}'), isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final muted = AppColors.textMuted(Theme.of(context).brightness);
    return MoneyScope(
      child: Scaffold(
        appBar: AppBar(
          title: const Text('گزارش کارمند'),
          actions: const [MoneyVisibilityButton(), SectionHelpButton(sectionId: 'reports')],
        ),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          _filters(muted),
          const SizedBox(height: 12),
          SizedBox(
            height: 50,
            child: ElevatedButton.icon(
              onPressed: _loading ? null : _run,
              icon: const Icon(Icons.assessment_outlined),
              label: const Text('ساخت گزارش'),
            ),
          ),
          if (_loading) const Padding(
            padding: EdgeInsets.symmetric(vertical: 30),
            child: Center(child: CircularProgressIndicator()),
          ),
          if (_report != null) ...[
            const SizedBox(height: 14),
            _headline(_report!, muted),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(
                child: SizedBox(
                  height: 46,
                  child: ElevatedButton.icon(
                    onPressed: _exporting ? null : () => _export(EmployeeReportFileKind.xlsx),
                    icon: const Icon(Icons.table_chart_outlined, size: 18),
                    label: const Text('اکسل (چند شیتی)', style: TextStyle(fontSize: 12)),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: SizedBox(
                  height: 46,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(backgroundColor: AppColors.danger),
                    onPressed: _exporting ? null : () => _export(EmployeeReportFileKind.pdf),
                    icon: const Icon(Icons.picture_as_pdf, size: 18),
                    label: const Text('PDF با سربرگ', style: TextStyle(fontSize: 12)),
                  ),
                ),
              ),
            ]),
            const SizedBox(height: 6),
            Text('اکسل شامل شیت خلاصه + یک شیت حضور و یک شیت مالی برای هر کارمند است؛ PDF شامل سربرگ، مشخصات کارمند و جدول رنگی.',
                style: TextStyle(fontSize: 10, color: muted)),
            if (_exporting)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Row(children: [
                  const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2)),
                  const SizedBox(width: 8),
                  Text('در حال ساخت فایل…', style: TextStyle(fontSize: 10.5, color: muted)),
                ]),
              ),
            const SizedBox(height: 14),
            if (_report!.sections.isEmpty)
              GlassCard(
                child: Row(children: [
                  const Icon(Icons.search_off, color: AppColors.warning),
                  const SizedBox(width: 8),
                  Expanded(child: Text('برای این فیلترها داده‌ای پیدا نشد', style: TextStyle(fontSize: 12, color: muted))),
                ]),
              )
            else
              ..._report!.sections.map((s) => _EmployeeReportCard(section: s, mode: _report!.mode)),
          ],
          const SizedBox(height: 24),
        ]),
      ),
    );
  }

  Widget _filters(Color muted) {
    return GlassCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(Icons.tune, size: 18, color: AppColors.primary),
          const SizedBox(width: 6),
          const Expanded(child: Text('فیلتر گزارش', style: TextStyle(fontWeight: FontWeight.bold))),
          const FieldHelpIcon(content: HelpBook.employeeReportFilter, size: 18),
        ]),
        const SizedBox(height: 10),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            if (_selected.isEmpty)
              ActionChip(
                avatar: const Icon(Icons.person_add_alt, size: 16),
                label: const Text('انتخاب کارمند', style: TextStyle(fontSize: 11)),
                onPressed: _pickEmployees,
              )
            else
              ..._selected.map((id) {
                final emp = _employees.firstWhere((e) => e['id'] == id,
                    orElse: () => const {'first_name': '', 'last_name': ''});
                return InputChip(
                  avatar: const Icon(Icons.person, size: 16),
                  label: Text(_nameOf(emp), style: const TextStyle(fontSize: 11)),
                  onDeleted: () => setState(() => _selected.remove(id)),
                );
              }),
            if (_selected.isNotEmpty)
              ActionChip(
                avatar: const Icon(Icons.add, size: 16),
                label: const Text('افزودن', style: TextStyle(fontSize: 11)),
                onPressed: _pickEmployees,
              ),
          ],
        ),
        const SizedBox(height: 10),
        Text('نوع گزارش', style: TextStyle(fontSize: 11, color: muted)),
        const SizedBox(height: 4),
        Wrap(spacing: 6, children: [
          for (final m in EmployeeReportMode.values)
            ChoiceChip(
              label: Text(m == EmployeeReportMode.attendance
                  ? 'حضور و غیاب'
                  : m == EmployeeReportMode.finance
                      ? 'مالی'
                      : 'ترکیبی (هر دو)',
                  style: const TextStyle(fontSize: 11)),
              selected: _mode == m,
              onSelected: (_) => setState(() => _mode = m),
            ),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(
            child: TextField(
              controller: _fromCtrl,
              decoration: InputDecoration(
                labelText: 'از تاریخ',
                isDense: true,
                errorText: _fromInvalid ? 'نامعتبر' : null,
                prefixIcon: const Icon(Icons.calendar_today, size: 18),
                suffixIcon: const FieldHelpIcon(content: HelpBook.reportRange, size: 16),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              controller: _toCtrl,
              decoration: InputDecoration(
                labelText: 'تا تاریخ',
                isDense: true,
                errorText: _toInvalid ? 'نامعتبر' : null,
                prefixIcon: const Icon(Icons.event_available, size: 18),
              ),
            ),
          ),
        ]),
        const SizedBox(height: 10),
        SearchSelectField(
          label: 'پروژه (اختیاری)',
          icon: Icons.apartment,
          value: _projectId.isEmpty ? null : _projectId,
          allowNone: true,
          noneLabel: 'همهٔ پروژه‌ها',
          searchHint: 'نام پروژه را تایپ کنید…',
          options: searchOptionsFromRows(
            _projects,
            label: (p) => (p['name'] ?? '').toString(),
            subtitle: (p) => (p['client_name'] ?? '').toString(),
            keywords: (p) => '${p['code'] ?? ''} ${p['status'] ?? ''}',
          ),
          onChanged: (v) => setState(() => _projectId = v ?? ''),
        ),
      ]),
    );
  }

  Widget _headline(EmployeeReport report, Color muted) {
    return GlassCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(Icons.info_outline, size: 18, color: AppColors.primary),
          const SizedBox(width: 6),
          Expanded(
            child: Text('${report.mode.label} — ${report.sections.length} کارمند',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5)),
          ),
        ]),
        const SizedBox(height: 6),
        Text('بازه: ${report.rangeLabel}${report.projectName.isEmpty ? '' : ' • پروژه: ${report.projectName}'}',
            style: TextStyle(fontSize: 10.5, color: muted)),
        Text('تاریخ تولید: ${reportStamp(report.generatedAt)}', style: TextStyle(fontSize: 10.5, color: muted)),
        const Divider(height: 18),
        Wrap(spacing: 18, runSpacing: 8, children: [
          if (report.mode.hasAttendance) ...[
            _stat('جمع کارکرد', _hoursText(report.totalMinutes)),
            _stat('جمع دستمزد کارکرد', null, money: report.totalEarned),
          ],
          if (report.mode.hasFinance) ...[
            _stat('واریزی حقوق', null, money: report.totalSalary),
            _stat('پاداش', null, money: report.totalBonus),
            _stat('جریمه', null, money: report.totalPenalty),
          ],
          if (report.mode == EmployeeReportMode.both) _stat('مانده', null, money: report.balance),
        ]),
      ]),
    );
  }

  Widget _stat(String label, String? text, {int? money}) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: TextStyle(fontSize: 9.5, color: AppColors.textMuted(Theme.of(context).brightness))),
      if (money != null)
        MoneyText(money, withToman: true, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold))
      else
        Text(text ?? '', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
    ]);
  }
}

String _hoursText(int minutes) {
  final h = minutes ~/ 60;
  final m = minutes % 60;
  return '${PersianUtils.toFaNum(h)} ساعت و ${PersianUtils.toFaNum(m)} دقیقه';
}

// ---------------------------------------------------------------------------
// کارت هر کارمند در پیش‌نمایش
// ---------------------------------------------------------------------------
class _EmployeeReportCard extends StatefulWidget {
  final EmployeeReportSection section;
  final EmployeeReportMode mode;
  const _EmployeeReportCard({required this.section, required this.mode});

  @override
  State<_EmployeeReportCard> createState() => _EmployeeReportCardState();
}

class _EmployeeReportCardState extends State<_EmployeeReportCard> {
  bool _showAllAttendance = false;
  bool _showAllFinance = false;

  @override
  Widget build(BuildContext context) {
    final s = widget.section;
    final muted = AppColors.textMuted(Theme.of(context).brightness);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: GlassCard(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            EmployeeAvatar(
              assetKey: s.employee['avatar_key'] as String?,
              name: s.name,
              size: 40,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(s.name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                Text(
                  [
                    if (((s.employee['position'] as String?) ?? '').trim().isNotEmpty) s.employee['position'],
                    (s.employee['wage_type'] as String?) ?? '',
                    if (((s.employee['mobile'] as String?) ?? '').trim().isNotEmpty)
                      'موبایل ${PersianUtils.toFa(s.employee['mobile'] as String)}',
                  ].where((e) => e.toString().trim().isNotEmpty).join(' • '),
                  style: TextStyle(fontSize: 10, color: muted),
                ),
              ]),
            ),
          ]),
          if (widget.mode.hasAttendance) ...[
            const Divider(height: 20),
            _sectionHeader('حضور و غیاب', '${PersianUtils.toFaNum(s.attendance.length)} ردیف'),
            if (s.attendance.isEmpty)
              Text('کارکردی ثبت نشده است', style: TextStyle(fontSize: 11, color: muted))
            else ...[
              for (final r in (_showAllAttendance ? s.attendance.take(kPreviewRowLimit) : s.attendance.take(6)))
                _attendanceRow(r, muted),
              if (s.attendance.length > 6)
                TextButton(
                  onPressed: () => setState(() => _showAllAttendance = !_showAllAttendance),
                  child: Text(_showAllAttendance ? 'نمایش کمتر' : 'نمایش ${PersianUtils.toFaNum(s.attendance.length > kPreviewRowLimit ? kPreviewRowLimit : s.attendance.length)} ردیف از ${PersianUtils.toFaNum(s.attendance.length)}',
                      style: const TextStyle(fontSize: 11)),
                ),
              if (_showAllAttendance && s.attendance.length > kPreviewRowLimit)
                Text('برای دیدن همهٔ ${PersianUtils.toFaNum(s.attendance.length)} ردیف، خروجی اکسل را بگیرید — پیش‌نمایش برای سبک‌ماندن صفحه محدود است.',
                    style: TextStyle(fontSize: 9.5, color: muted)),
              Align(
                alignment: Alignment.centerLeft,
                child: Text('جمع: ${_hoursText(s.totalMinutes)} • دستمزد کارکرد با مبلغ',
                    style: TextStyle(fontSize: 10, color: muted)),
              ),
              Align(alignment: Alignment.centerLeft, child: MoneyText(s.totalEarned, withToman: true, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
            ],
          ],
          if (widget.mode.hasFinance) ...[
            const Divider(height: 20),
            _sectionHeader('واریزی، پاداش و جریمه', '${PersianUtils.toFaNum(s.finance.length)} ردیف'),
            if (s.finance.isEmpty)
              Text('سند مالی ثبت نشده است', style: TextStyle(fontSize: 11, color: muted))
            else ...[
              for (final r in (_showAllFinance ? s.finance.take(kPreviewRowLimit) : s.finance.take(6)))
                _financeRow(r, muted),
              if (s.finance.length > 6)
                TextButton(
                  onPressed: () => setState(() => _showAllFinance = !_showAllFinance),
                  child: Text(_showAllFinance ? 'نمایش کمتر' : 'نمایش ${PersianUtils.toFaNum(s.finance.length > kPreviewRowLimit ? kPreviewRowLimit : s.finance.length)} ردیف از ${PersianUtils.toFaNum(s.finance.length)}',
                      style: const TextStyle(fontSize: 11)),
                ),
              if (_showAllFinance && s.finance.length > kPreviewRowLimit)
                Text('برای دیدن همهٔ ${PersianUtils.toFaNum(s.finance.length)} ردیف، خروجی اکسل را بگیرید — پیش‌نمایش برای سبک‌ماندن صفحه محدود است.',
                    style: TextStyle(fontSize: 9.5, color: muted)),
              Wrap(spacing: 12, runSpacing: 4, children: [
                _miniTotal('حقوق', s.totalSalary),
                _miniTotal('پاداش', s.totalBonus),
                _miniTotal('جریمه', s.totalPenalty),
              ]),
            ],
          ],
        ]),
      ),
    );
  }

  Widget _sectionHeader(String title, String hint) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(children: [
          Expanded(child: Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
          Text(hint, style: TextStyle(fontSize: 9.5, color: AppColors.textMuted(Theme.of(context).brightness))),
        ]),
      );

  Widget _attendanceRow(EmployeeAttendanceRow r, Color muted) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(children: [
        SizedBox(
          width: 76,
          child: Text(PersianUtils.formatDate(r.date), style: const TextStyle(fontSize: 10.5)),
        ),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${r.checkIn} → ${r.isOpen ? 'باز' : r.checkOut} ${r.breakMinutes > 0 ? '• استراحت ${PersianUtils.toFaNum(r.breakMinutes)}′' : ''}',
                style: const TextStyle(fontSize: 10.5)),
            Text('${r.projectName} • ${_hoursText(r.workMinutes)}${r.overtimeMinutes > 0 ? ' + اضافه ${PersianUtils.toFaNum(r.overtimeMinutes)}′' : ''}',
                style: TextStyle(fontSize: 9.5, color: muted), maxLines: 1, overflow: TextOverflow.ellipsis),
          ]),
        ),
        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          MoneyText(r.amount, style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold)),
          Text('نرخ ${PersianUtils.formatMoney(r.baseRate)} • ${r.source}', style: TextStyle(fontSize: 9, color: muted)),
        ]),
      ]),
    );
  }

  Widget _financeRow(EmployeeFinanceRow r, Color muted) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(children: [
        SizedBox(
          width: 76,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(PersianUtils.formatDate(r.at), style: const TextStyle(fontSize: 10.5)),
            Text(r.clockFa, style: TextStyle(fontSize: 9, color: muted)),
          ]),
        ),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${r.kind} — ${r.title.isEmpty ? r.direction : r.title}',
                style: const TextStyle(fontSize: 10.5), maxLines: 1, overflow: TextOverflow.ellipsis),
            Text([r.projectName, r.account].where((e) => e.trim().isNotEmpty).join(' • '),
                style: TextStyle(fontSize: 9, color: muted), maxLines: 1, overflow: TextOverflow.ellipsis),
          ]),
        ),
        MoneyText(r.amount, style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold)),
      ]),
    );
  }

  Widget _miniTotal(String label, int amount) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: TextStyle(fontSize: 9, color: AppColors.textMuted(Theme.of(context).brightness))),
        MoneyText(amount, withToman: true, style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold)),
      ]);
}

// ---------------------------------------------------------------------------
// انتخاب‌گر چندتایی کارمند
// ---------------------------------------------------------------------------
class _EmployeePickerSheet extends StatefulWidget {
  final List<Map<String, dynamic>> employees;
  final List<String> selected;
  final String Function(Map<String, dynamic>) nameOf;

  const _EmployeePickerSheet({required this.employees, required this.selected, required this.nameOf});

  @override
  State<_EmployeePickerSheet> createState() => _EmployeePickerSheetState();
}

class _EmployeePickerSheetState extends State<_EmployeePickerSheet> {
  late final Set<String> _selected = {...widget.selected};
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final filtered = _query.isEmpty
        ? widget.employees
        : widget.employees.where((e) => SmartSearch.matches(widget.nameOf(e), _query)).toList();
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SafeArea(
        child: SizedBox(
          height: MediaQuery.of(context).size.height * 0.7,
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(children: [
                const Expanded(
                  child: Text('انتخاب کارمند (چند نفر هم می‌شود)', style: TextStyle(fontWeight: FontWeight.bold)),
                ),
                Text('${PersianUtils.toFaNum(_selected.length)} انتخاب', style: const TextStyle(fontSize: 11)),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: TextField(
                decoration: const InputDecoration(
                  hintText: 'جستجو بر اساس نام',
                  prefixIcon: Icon(Icons.search, size: 18),
                  isDense: true,
                ),
                onChanged: (v) => setState(() => _query = v.trim()),
              ),
            ),
            Expanded(
              child: filtered.isEmpty
                  ? const Center(child: Text('کارمندی پیدا نشد', style: TextStyle(fontSize: 12)))
                  : ListView.builder(
                      itemCount: filtered.length,
                      itemBuilder: (c, i) {
                        final e = filtered[i];
                        final id = e['id'] as String;
                        final checked = _selected.contains(id);
                        return CheckboxListTile(
                          dense: true,
                          value: checked,
                          onChanged: (_) => setState(() {
                            if (!_selected.remove(id)) _selected.add(id);
                          }),
                          secondary: EmployeeAvatar(
                            assetKey: e['avatar_key'] as String?,
                            name: widget.nameOf(e),
                            size: 32,
                          ),
                          title: Text(widget.nameOf(e), style: const TextStyle(fontSize: 12)),
                          subtitle: Text((e['position'] as String?) ?? '',
                              style: const TextStyle(fontSize: 10)),
                        );
                      },
                    ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              child: Row(children: [
                Expanded(
                  child: TextButton(
                    onPressed: () => setState(() => _selected.clear()),
                    child: const Text('پاک کردن انتخاب‌ها'),
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: SizedBox(
                    height: 44,
                    child: ElevatedButton(
                      onPressed: () => Navigator.pop(context, _selected.toList()),
                      child: const Text('تأیید انتخاب'),
                    ),
                  ),
                ),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}
