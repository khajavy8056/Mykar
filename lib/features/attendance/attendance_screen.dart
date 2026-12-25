import '../../core/utils/money_input.dart';
import '../../core/utils/error_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/accounting/accounting_engine.dart';
import '../../core/accounting/accounting_repository.dart';
import '../../core/database/activity_log.dart';
import '../../core/database/app_database.dart';
import '../../core/help/help_content.dart';
import '../../core/help/help_widgets.dart';
import '../../core/settings/app_sounds.dart';
import '../../core/notifications/notification_engine.dart';
import '../../core/providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/attendance_time.dart';
import '../../core/utils/clock_service.dart';
import '../../core/utils/integrity_rules.dart';
import '../../core/utils/list_ordering.dart';
import '../../core/utils/smart_search.dart';
import '../../core/utils/persian_utils.dart';
import '../../core/widgets/common_widgets.dart';
import '../../core/widgets/search_select.dart';
import '../../core/settings/money_visibility.dart';
import 'group_checkout.dart';
import 'shift_pause.dart';

/// حضور و غیاب دو مرحله‌ای
/// ۱) ثبت ورود (رکورد باز می‌ماند) ۲) ثبت خروج در زمان دیگر
/// هر رکورد به پروژه محل فعالیت متصل است تا هزینه نیروی انسانی تفکیک شود.
class AttendanceScreen extends ConsumerStatefulWidget {
  const AttendanceScreen({super.key});
  @override
  ConsumerState<AttendanceScreen> createState() => _AttendanceScreenState();
}

class _AttendanceScreenState extends ConsumerState<AttendanceScreen> {
  void _refresh() {
    ref.invalidate(attendanceProvider);
    ref.invalidate(accountingProvider);
  }

  @override
  Widget build(BuildContext context) {
    final atts = ref.watch(attendanceProvider);
    final today = ClockService.todayIso();
    final openCount = (atts.valueOrNull ?? []).where(_isOpen).length;

    return MoneyScope(child: Scaffold(
      appBar: AppBar(
        title: const Text('حضور و غیاب'),
        actions: [
          const SectionHelpButton(sectionId: 'attendance'),
          const MoneyVisibilityButton(),
          IconButton(tooltip: 'بررسی یادآوری‌ها', icon: const Icon(Icons.notifications_active_outlined), onPressed: () async {
            await NotificationEngine.sync();
            if (context.mounted) {
              showAppSnack(context, 'یادآوری‌ها بررسی شد — رکوردهای باز و کارکرد غیرعادی شناسایی شدند');
            }
          }),
          IconButton(icon: const Icon(Icons.refresh), onPressed: _refresh),
        ],
      ),
      body: atts.when(
        data: (list) {
          final open = list.where((a) => _isOpen(a)).toList();
          final todayList = list.where((a) => _day(a) == today).toList();
          final closedToday = todayList.where((a) => !_isOpen(a)).toList();
          final history = list.where((a) => _day(a) != today).take(40).toList();

          return RefreshIndicator(
            onRefresh: () async => _refresh(),
            child: ListView(padding: const EdgeInsets.all(16), children: [
              Row(children: [
                Expanded(child: StatCard(title: 'رکورد باز', value: PersianUtils.toFaNum(open.length), icon: Icons.timelapse, color: open.isEmpty ? AppColors.success : AppColors.warning)),
                const SizedBox(width: 10),
                Expanded(child: StatCard(title: 'تکمیل‌شده امروز', value: PersianUtils.toFaNum(closedToday.length), icon: Icons.check_circle, color: AppColors.primary)),
              ]),
              const SizedBox(height: 10),
              Row(children: [
                const Icon(Icons.info_outline, size: 13, color: AppColors.secondary),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(
                    'گام ۱: ثبت ورود (کارمند + پروژه + تاریخ) • گام ۲: ثبت خروج — کارکرد از لحظه ورود حساب می‌شود، نه از نیمه‌شب',
                    style: TextStyle(fontSize: 10, color: AppColors.textMuted(Theme.of(context).brightness)),
                  ),
                ),
              ]),
              const SizedBox(height: 12),

              // ---------- ۱) ورود ----------
              GlassCard(
                gradient: AppColors.primaryGradient,
                onTap: () async {
                  await Navigator.push(context, MaterialPageRoute(builder: (_) => const CheckInScreen()));
                  _refresh();
                },
                child: const Row(children: [
                  Icon(Icons.login, color: Colors.white, size: 26),
                  SizedBox(width: 12),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('ثبت ورود کارمند', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14)),
                    SizedBox(height: 2),
                    Text('ساعت به‌صورت خودکار ثبت می‌شود و رکورد باز می‌ماند تا خروج ثبت شود', style: TextStyle(color: Colors.white70, fontSize: 10)),
                  ])),
                  Icon(Icons.chevron_left, color: Colors.white70),
                ]),
              ),
              const SizedBox(height: 16),

              // ---------- ۲) رکوردهای باز ----------
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                const Text('حاضرین — منتظر ثبت خروج', style: TextStyle(fontWeight: FontWeight.bold)),
                if (open.isNotEmpty) StatusBadge(status: '${PersianUtils.toFaNum(open.length)} نفر باز', color: AppColors.warning),
              ]),
              const SizedBox(height: 8),
              if (open.isEmpty)
                const EmptyState(icon: Icons.done_all, message: 'رکورد بازی وجود ندارد'),
              ...open.map((a) => _OpenRecordCard(attendance: a, onChanged: _refresh)),

              const SizedBox(height: 18),
              const Text('کارکرد امروز', style: TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              if (closedToday.isEmpty) const EmptyState(icon: Icons.schedule, message: 'امروز کارکرد تکمیل‌شده‌ای ثبت نشده است'),
              ...closedToday.map((a) => _AttendanceTile(attendance: a, onChanged: _refresh)),

              const SizedBox(height: 18),
              const Text('سوابق اخیر', style: TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              if (history.isEmpty) const EmptyState(icon: Icons.event_note, message: 'سابقه‌ای وجود ندارد'),
              ...history.map((a) => _AttendanceTile(attendance: a, onChanged: _refresh)),
              const SizedBox(height: 40),
            ]),
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text(friendlyError(e))),
      ),
      // فقط وقتی رکورد باز وجود دارد، میان‌بر «ثبت خروج» نمایش داده می‌شود؛
      // ثبت ورود یک مسیر واحد دارد: کارت «ثبت ورود کارمند» بالای صفحه
      floatingActionButton: openCount == 0
          ? null
          : FloatingActionButton.extended(
              onPressed: () async {
                await Navigator.push(context, MaterialPageRoute(builder: (_) => const _PickOpenRecordScreen()));
                _refresh();
              },
              icon: const Icon(Icons.logout),
              label: Text('ثبت خروج (${PersianUtils.toFaNum(openCount)})'),
            ),
    ));
  }
}

String _day(Map<String, dynamic> a) {
  final raw = PersianUtils.toEnDigits(((a['date'] as String?) ?? '').trim());
  return raw.length >= 10 ? raw.substring(0, 10) : '';
}
bool _isOpen(Map<String, dynamic> a) => ((a['status'] as String?) ?? 'بسته') == 'باز' || ((a['check_out'] as String?) ?? '').isEmpty;

/// میان‌بر ورود به ثبت خروج رکوردهای باز
///
/// خروج تکی: دکمهٔ «ثبت خروج» همان کارت (مثل قبل).
/// خروج چند نفره: نگه‌داشتن انگشت روی یک کارت → حالت انتخاب → لمس بقیه →
/// دکمهٔ «خروج همه» با تاریخ و ساعت مشترک.
class _PickOpenRecordScreen extends ConsumerStatefulWidget {
  const _PickOpenRecordScreen();
  @override
  ConsumerState<_PickOpenRecordScreen> createState() => _PickOpenRecordScreenState();
}

class _PickOpenRecordScreenState extends ConsumerState<_PickOpenRecordScreen> {
  final Set<String> _selected = {};
  bool _selectionMode = false;

  void _toggle(String id) {
    setState(() {
      if (_selected.contains(id)) {
        _selected.remove(id);
      } else {
        _selected.add(id);
      }
      if (_selected.isEmpty) _selectionMode = false;
    });
  }

  void _startSelection(String id) {
    setState(() {
      _selectionMode = true;
      _selected.add(id);
    });
  }

  void _exitSelection() => setState(() {
        _selectionMode = false;
        _selected.clear();
      });

  void _refresh() => ref.invalidate(attendanceProvider);

  Future<void> _groupCheckout(List<Map<String, dynamic>> open) async {
    final chosen = open.where((a) => _selected.contains(a['id'] as String?)).toList();
    if (chosen.isEmpty) return;
    final result = await showGroupCheckoutSheet(context, chosen);
    if (!mounted) return;
    _exitSelection();
    _refresh();
    if (result == null) return;
    final msg = result.saved > 0
        ? 'خروج ${PersianUtils.toFaNum(result.saved)} نفر ثبت شد'
        : 'خروجی ثبت نشد';
    showAppSnack(
      context,
      result.hasSkipped ? '$msg — ${result.skipped.length} مورد رد شد' : msg,
      isError: result.saved == 0,
    );
    if (result.hasSkipped) {
      // جزئیات ردشدگان در یک پیام کوتاه
      await showDialog<void>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('موارد ثبت‌نشده', style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: result.skipped
                .map((t) => Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Text('• $t', style: const TextStyle(fontSize: 11.5, height: 1.6)),
                    ))
                .toList(),
          ),
          actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('باشه'))],
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final atts = ref.watch(attendanceProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('ثبت خروج'), actions: const [SectionHelpButton(sectionId: 'attendance')]),
      body: atts.when(
        data: (list) {
          final open = list.where(_isOpen).toList();
          if (open.isEmpty) return const EmptyState(icon: Icons.done_all, message: 'رکورد باز ندارد');
          final chosenCount = open.where((a) => _selected.contains(a['id'] as String?)).length;
          return Column(children: [
            Expanded(
              child: ListView(padding: const EdgeInsets.all(16), children: [
                Row(children: [
                  Expanded(
                    child: Text(
                      _selectionMode
                          ? 'حالت انتخاب: کارت‌های دیگر را لمس کنید'
                          : 'کارمندی را برای ثبت خروج انتخاب کنید',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                  const FieldHelpIcon(content: HelpBook.groupCheckout, size: 18),
                ]),
                const SizedBox(height: 2),
                if (!_selectionMode)
                  Text('برای خروج چند نفر با هم، انگشت را روی یک کارت نگه دارید',
                      style: TextStyle(fontSize: 10.5, color: AppColors.textMuted(Theme.of(context).brightness))),
                const SizedBox(height: 10),
                ...open.map((a) {
                  final id = a['id'] as String? ?? '';
                  return _OpenRecordCard(
                    attendance: a,
                    selectionMode: _selectionMode,
                    selected: _selected.contains(id),
                    onLongPress: () => _startSelection(id),
                    onToggle: () => _toggle(id),
                    onChanged: _refresh,
                  );
                }),
              ]),
            ),
            if (_selectionMode)
              SafeArea(
                top: false,
                child: Container(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                  decoration: BoxDecoration(
                    color: Theme.of(context).scaffoldBackgroundColor,
                    boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.10), blurRadius: 12, offset: const Offset(0, -4))],
                  ),
                  child: Row(children: [
                    TextButton(onPressed: _exitSelection, child: const Text('انصراف', style: TextStyle(fontSize: 12))),
                    const SizedBox(width: 4),
                    Expanded(
                      child: TextButton(
                        onPressed: () => setState(() {
                          _selected
                            ..clear()
                            ..addAll(open.map((a) => a['id'] as String? ?? ''));
                        }),
                        child: const Text('انتخاب همه', style: TextStyle(fontSize: 12)),
                      ),
                    ),
                    Expanded(
                      flex: 2,
                      child: SizedBox(
                        height: 44,
                        child: ElevatedButton.icon(
                          onPressed: chosenCount == 0 ? null : () => _groupCheckout(open),
                          icon: const Icon(Icons.done_all, size: 18),
                          label: Text('خروج همه (${PersianUtils.toFaNum(chosenCount)})', style: const TextStyle(fontSize: 12.5)),
                        ),
                      ),
                    ),
                  ]),
                ),
              ),
          ]);
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text(friendlyError(e), textAlign: TextAlign.center)),
      ),
    );
  }
}

/// کارت رکورد باز با زمان سپری‌شده و دکمه ثبت خروج
///
/// در حالت انتخاب گروهی، کارت با یک لمس علامت می‌خورد و دکمهٔ خروج تکی پنهان
/// می‌شود تا با انتخاب چندتایی اشتباه نشود.
class _OpenRecordCard extends StatelessWidget {
  final Map<String, dynamic> attendance;
  final VoidCallback onChanged;
  final bool selectionMode;
  final bool selected;
  final VoidCallback? onLongPress;
  final VoidCallback? onToggle;

  const _OpenRecordCard({
    required this.attendance,
    required this.onChanged,
    this.selectionMode = false,
    this.selected = false,
    this.onLongPress,
    this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: AppDatabase.query('employees', where: 'id = ?', whereArgs: [attendance['employee_id']]),
      builder: (c, snap) {
        final emp = (snap.data?.isNotEmpty ?? false) ? snap.data!.first : null;
        final name = emp == null ? 'کارمند' : '${emp['first_name']} ${emp['last_name']}';
        final inText = (attendance['check_in'] as String?) ?? '';
        final elapsed = _elapsedMinutes(attendance);
        final isToday = _day(attendance) == ClockService.todayIso();
        // آستانه هشدار بر پایه «ساعت سپری‌شده از ورود» است، نه ساعت روز
        final over = elapsed >= 8 * 60;
        final content = Container(
          decoration: selected
              ? BoxDecoration(
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: AppColors.primary, width: 2),
                )
              : null,
          child: GlassCard(
            padding: const EdgeInsets.all(12),
            child: Column(children: [
              Row(children: [
                if (selectionMode)
                  Padding(
                    padding: const EdgeInsets.only(left: 4),
                    child: Icon(
                      selected ? Icons.check_circle : Icons.radio_button_unchecked,
                      size: 22,
                      color: selected ? AppColors.primary : AppColors.textMuted(Theme.of(context).brightness),
                    ),
                  ),
                CircleAvatar(backgroundColor: AppColors.warning.withOpacity(0.15), child: const Icon(Icons.person_pin_circle, color: AppColors.warning, size: 20)),
                const SizedBox(width: 10),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                  FutureBuilder<String>(
                    future: _projectName(attendance['project_id'] as String?),
                    builder: (c, s) => Text('ورود ${PersianUtils.timeText(inText)} • ${s.data ?? ''}',
                        style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
                  ),
                ])),
                Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Text(PersianUtils.durationText(Duration(minutes: elapsed)),
                      style: TextStyle(fontWeight: FontWeight.bold, color: over ? AppColors.danger : AppColors.primary)),
                  Text(
                    ShiftBreak.isPaused(attendance)
                        ? 'در استراحت — ${PersianUtils.toFaNum(ShiftBreak.runningMinutes(attendance))} دقیقه'
                        : (isToday ? 'در حال کار' : 'رکورد باز — ${PersianUtils.formatDate(DateTime.tryParse(_day(attendance)) ?? ClockService.now())}'),
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: ShiftBreak.isPaused(attendance) ? FontWeight.bold : null,
                      color: ShiftBreak.isPaused(attendance) ? AppColors.warning : Colors.grey.shade600,
                    ),
                  ),
                  if (((attendance['break_minutes'] as int?) ?? 0) > 0)
                    Text('استراحت ثبت‌شده: ${PersianUtils.toFaNum((attendance['break_minutes'] as int?) ?? 0)} دقیقه',
                        style: TextStyle(fontSize: 9.5, color: Colors.grey.shade600)),
                ]),
              ]),
              if (over) ...[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(color: AppColors.danger.withOpacity(0.08), borderRadius: BorderRadius.circular(10)),
                  child: const Row(children: [
                    Icon(Icons.notification_important, size: 16, color: AppColors.danger),
                    SizedBox(width: 6),
                    Expanded(child: Text('بیش از ۸ ساعت از ورود گذشته و خروج ثبت نشده است. لطفاً خروج را ثبت کنید.', style: TextStyle(fontSize: 10))),
                  ]),
                ),
              ],
              if (!selectionMode) ...[
              const SizedBox(height: 10),
              Row(children: [
                Expanded(
                  child: SizedBox(
                    height: 42,
                    child: ElevatedButton.icon(
                      onPressed: () async {
                        await showCheckOutSheet(context, attendance);
                        onChanged();
                      },
                      icon: const Icon(Icons.logout, size: 18),
                      label: const Text('ثبت خروج'),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                // دکمهٔ ریز استراحت (شیفت بسته نمی‌شود)
                ShiftPauseButton(attendance: attendance, onChanged: onChanged),
                const SizedBox(width: 6),
                IconButton(
                  tooltip: 'اصلاح ساعت ورود',
                  icon: const Icon(Icons.edit_calendar, size: 18),
                  onPressed: () async {
                    await Navigator.push(context, MaterialPageRoute(builder: (_) => CheckInScreen(edit: attendance)));
                    onChanged();
                  },
                ),
                IconButton(
                  tooltip: 'انصراف / حذف رکورد',
                  icon: const Icon(Icons.delete_outline, size: 18),
                  onPressed: () async {
                    final ok = await showConfirmDialog(context, 'حذف رکورد باز', 'این رکورد ورود بدون خروج حذف شود؟ در تاریخچه ثبت می‌شود.');
                    if (ok) {
                      await AppDatabase.delete('attendance', where: 'id = ?', whereArgs: [attendance['id']]);
                      await AppDatabase.logAudit('attendance', attendance['id'] as String, 'delete', 'open-record');
                      onChanged();
                    }
                  },
                ),
              ]),
              ],
            ]),
          ),
        );
        // لمس/نگه‌داشتن: در حالت انتخاب، لمس = تغییر انتخاب؛ بیرون آن، نگه‌داشتن
        // حالت انتخاب را روشن می‌کند و لمس روی کارت هیچ کاری نمی‌کند تا خروج
        // تکی فقط از دکمهٔ خودش انجام شود.
        final interactive = GestureDetector(
          behavior: HitTestBehavior.translucent,
          onLongPress: onLongPress,
          onTap: selectionMode ? onToggle : null,
          child: content,
        );
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: interactive,
        );
      },
    );
  }
}

Future<String> _projectName(String? id) async {
  if (id == null || id.isEmpty) return 'بدون پروژه';
  final rows = await AppDatabase.query('projects', where: 'id = ?', whereArgs: [id]);
  return rows.isEmpty ? 'بدون پروژه' : (rows.first['name'] as String);
}

/// زمان سپری‌شده از «لحظه ورود» تا الان — با تاریخ واقعی رکورد
/// (نه اختلاف با نیمه‌شب؛ همین منبع اشتباه «۱۳ ساعت» بود)
int _elapsedMinutes(Map<String, dynamic> attendance, {DateTime? nowInput}) =>
    AttendanceTime.elapsedMinutes(attendance, nowInput: nowInput ?? ClockService.now());

/// شیت ثبت خروج: ساعت خودکار، قابل ویرایش، با پیش‌نمایش محاسبه
///
/// برای نیروی روزمزد، فیلد «دستمزد این شیفت» اضافه شده است؛ مقدار پیش‌فرض آن
/// نرخ معتبر قرارداد همان پروژه در همان روز است و اگر کاربر آن را تغییر دهد،
/// فقط برای همین رکورد حضور ذخیره می‌شود (نرخ قرارداد دست نمی‌خورد).
Future<void> showCheckOutSheet(BuildContext context, Map<String, dynamic> attendance) async {
  await showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (c) => CheckOutSheet(attendance: attendance),
  );
}

/// بدنهٔ شیت ثبت خروج (ویجت مستقل تا وضعیت نرخ/مبلغ پایدار بماند)
class CheckOutSheet extends ConsumerStatefulWidget {
  final Map<String, dynamic> attendance;
  const CheckOutSheet({super.key, required this.attendance});

  @override
  ConsumerState<CheckOutSheet> createState() => _CheckOutSheetState();
}

class _CheckOutSheetState extends ConsumerState<CheckOutSheet> {
  late TimeOfDay out = TimeOfDay.fromDateTime(ClockService.now());
  // استراحت ثبت‌شده + استراحت در جریان (اگر شیفت الان در استراحت باشد)
  late int breakMinutes = ShiftBreak.totalBreakMinutes(widget.attendance);
  late String note = (widget.attendance['note'] as String?) ?? '';
  final _shiftWage = TextEditingController();

  /// تاریخ کارکرد همین شیفت — هنگام خروج هم قابل تغییر است
  late DateTime _date = AttendanceTime.dateOf(widget.attendance, fallback: ClockService.now());
  late final TextEditingController _dateText = TextEditingController(text: PersianUtils.formatDate(_date));
  bool _dateInvalid = false;

  AccountingEngine? _engine;
  bool _loadingRate = true;
  String _wageType = 'روزمزد';
  int _contractRate = 0;

  Map<String, dynamic> get attendance => widget.attendance;

  /// تاریخ انتخابی به شکل ذخیره‌سازی دیتابیس (YYYY-MM-DD)
  String get _dateIso =>
      '${_date.year.toString().padLeft(4, '0')}-${_date.month.toString().padLeft(2, '0')}-${_date.day.toString().padLeft(2, '0')}';

  @override
  void initState() {
    super.initState();
    // استراحت بیشتر از مدت شیفت معنی ندارد؛ اگر استراحت فراموش‌شده چندروزه
    // مانده باشد، کارکرد به‌صورت منفی/صفر نمایش داده نمی‌شود.
    try {
      final start = AttendanceTime.windowFor(attendance, outHour: 0, outMinute: 0).start;
      final elapsed = ClockService.now().difference(start).inMinutes;
      if (elapsed > 0 && breakMinutes > elapsed) breakMinutes = elapsed;
    } catch (_) {}
    _loadRate();
  }

  @override
  void dispose() {
    _shiftWage.dispose();
    _dateText.dispose();
    super.dispose();
  }

  Future<void> _loadRate() async {
    try {
      final engine = await AccountingRepository.load();
      final empId = (attendance['employee_id'] ?? '').toString();
      final projectId = attendance['project_id'] as String?;
      final type = engine.wageTypeAt(empId, _date, projectId: projectId);
      final rate = engine.rateAt(empId, _date, projectId: projectId);
      if (!mounted) return;
      // اگر کاربر خودش مبلغی جز نرخ قبلی نوشته بود، آن را حفظ می‌کنیم
      final typed = parseMoneyOrNull(_shiftWage.text);
      final userEdited = typed != null && _contractRate > 0 && typed != _contractRate;
      final keptText = _shiftWage.text;
      setState(() {
        _engine = engine;
        _wageType = type;
        _contractRate = rate;
        _loadingRate = false;
        // پیش‌فرض = نرخ قرارداد همان روز؛ اگر قبلاً برای این شیفت مبلغ اختصاصی ثبت شده، همان
        final custom = engine.customShiftWage(attendance);
        _shiftWage.text = userEdited ? keptText : moneyFieldText(custom ?? rate);
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadingRate = false);
    }
  }

  /// تغییر تاریخ شیفت (چیپ میان‌بر یا تایپ دستی)
  void _setDate(DateTime d, {bool fromTyping = false}) {
    setState(() {
      _date = DateTime(d.year, d.month, d.day);
      _dateInvalid = false;
      _loadingRate = true;
      if (!fromTyping) _dateText.text = PersianUtils.formatDate(_date);
    });
    // نرخ و نوع دستمزد باید از همان روز خوانده شود
    _loadRate();
  }

  /// تاریخ تایپ‌شده فقط وقتی پذیرفته می‌شود که یک تاریخ شمسی معتبر باشد
  /// (مثلاً «۱۴۰۵/۱۳/۰۱» به‌جای تبدیل بی‌صدا، نامعتبر اعلام می‌شود)
  void _applyTypedDate(String value) {
    final raw = value.trim();
    if (raw.isEmpty) {
      if (mounted) setState(() => _dateInvalid = false);
      return;
    }
    if (!PersianUtils.isValidJalali(raw)) {
      if (mounted) setState(() => _dateInvalid = true);
      return;
    }
    try {
      final d = PersianUtils.parseJalali(raw);
      _setDate(d, fromTyping: true);
    } catch (_) {
      if (mounted) setState(() => _dateInvalid = true);
    }
  }

  Widget _dateChip(String label, int daysAgo) {
    final now = ClockService.now();
    final d = DateTime(now.year, now.month, now.day).subtract(Duration(days: daysAgo));
    final selected = _dateIso ==
        '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
    return ChoiceChip(
      label: Text(label, style: const TextStyle(fontSize: 11)),
      selected: selected,
      visualDensity: VisualDensity.compact,
      onSelected: (_) => _setDate(d),
    );
  }

  bool get _customChanged {
    final v = parseMoneyOrNull(_shiftWage.text);
    return v != null && v != _contractRate;
  }

  /// آیا کاربر مبلغ را دست‌کاری کرده و نامعتبر است؟
  String? get _wageError => moneyInputError(_shiftWage.text);

  int get _previewAmount {
    if (_engine == null) return 0;
    final sample = Map<String, dynamic>.from(attendance)
      ..['date'] = _dateIso
      ..['work_minutes'] = _normalMinutes(out, breakMinutes)
      ..['overtime_minutes'] = _overtimeMinutes(out, breakMinutes)
      ..['shift_wage'] = _customChanged ? parseMoneyOrNull(_shiftWage.text) : null;
    return _engine!.attendanceEarning(sample);
  }

  int _totalMinutes(TimeOfDay out, int breakMinutes) {
    final m = AttendanceTime.windowFor(
      attendance,
      outHour: out.hour,
      outMinute: out.minute,
      breakMinutes: breakMinutes,
      dateOverride: _date,
    ).minutes;
    // استراحت بیش از مدت شیفت، کارکرد منفی نمی‌سازد
    return m < 0 ? 0 : m;
  }

  int _standardMinutes() {
    if (_engine == null) return 8 * 60;
    try {
      final emp = (attendance['employee_id'] ?? '').toString();
      final hours = _engine!.dailyHoursOf(emp, date: _date, projectId: attendance['project_id'] as String?);
      return (hours <= 0 ? 8 : hours) * 60;
    } catch (_) {
      return 8 * 60;
    }
  }

  int _normalMinutes(TimeOfDay out, int breakMinutes) {
    final total = _totalMinutes(out, breakMinutes);
    final standard = _standardMinutes();
    return total > standard ? standard : total;
  }

  int _overtimeMinutes(TimeOfDay out, int breakMinutes) {
    final total = _totalMinutes(out, breakMinutes);
    final standard = _standardMinutes();
    return total > standard ? total - standard : 0;
  }

  @override
  Widget build(BuildContext context) {
    final minutes = _totalMinutes(out, breakMinutes);
    final inText = (attendance['check_in'] as String?) ?? '';
    final isDaily = _wageType != 'ساعتی';
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('ثبت خروج', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            const SizedBox(height: 4),
            Text('ورود: ${PersianUtils.formatDate(AttendanceTime.dateOf(attendance, fallback: ClockService.now()))} — ساعت ${PersianUtils.toFa(inText)}',
                style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
            const SizedBox(height: 6),
            Text('تاریخ و ساعت خروج را بررسی کنید؛ هر دو قابل تغییر هستند.',
                style: TextStyle(fontSize: 10.5, color: Colors.grey.shade600)),
            const SizedBox(height: 12),
            // ---------- تاریخ کارکرد (هم قابل تایپ، هم میان‌بر) ----------
            GlassCard(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  const Icon(Icons.event, size: 18, color: AppColors.primary),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text('تاریخ کارکرد همین شیفت', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                  ),
                  Text(PersianUtils.toFa(_dateText.text),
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
                    suffixIcon: const FieldHelpIcon(content: HelpBook.attendanceDate),
                    isDense: true,
                    errorText: _dateInvalid ? 'تاریخ نامعتبر است' : null,
                  ),
                  onChanged: _applyTypedDate,
                ),
              ]),
            ),
            const SizedBox(height: 10),
            GlassCard(
              padding: const EdgeInsets.all(14),
              onTap: () async {
                final picked = await showTimePicker(context: context, initialTime: out);
                if (picked != null) setState(() => out = picked);
              },
              child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                Row(children: const [
                  Text('ساعت خروج', style: TextStyle(fontSize: 12)),
                  SizedBox(width: 2),
                  FieldHelpIcon(content: HelpBook.checkOutTime, size: 16),
                ]),
                Text(PersianUtils.toFa('${out.hour.toString().padLeft(2, '0')}:${out.minute.toString().padLeft(2, '0')}'),
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                const Icon(Icons.edit, size: 16),
              ]),
            ),
            const SizedBox(height: 10),
            Row(children: [
              const Text('استراحت (دقیقه)', style: TextStyle(fontSize: 12)),
              const SizedBox(width: 2),
              const FieldHelpIcon(content: HelpBook.shiftBreak, size: 16),
              Expanded(
                child: Slider(
                  value: breakMinutes.clamp(0, 240).toDouble(),
                  max: 240,
                  divisions: 48,
                  label: '$breakMinutes',
                  onChanged: (v) => setState(() => breakMinutes = v.round()),
                ),
              ),
              Text(PersianUtils.toFaNum(breakMinutes), style: const TextStyle(fontSize: 12)),
            ]),
            if (ShiftBreak.isPaused(widget.attendance)) ...[
              const SizedBox(height: 2),
              Row(children: [
                const Icon(Icons.pause_circle_outline, size: 14, color: AppColors.warning),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    'شیفت در استراحت است (${PersianUtils.toFaNum(ShiftBreak.runningMinutes(widget.attendance))} دقیقه). با ثبت خروج، استراحت بسته و از کارکرد کم می‌شود.',
                    style: const TextStyle(fontSize: 9.5, color: AppColors.warning),
                  ),
                ),
              ]),
            ],
            const SizedBox(height: 4),
            if (_loadingRate)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: Row(children: [
                  SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2)),
                  SizedBox(width: 8),
                  Text('در حال خواندن نرخ قرارداد این پروژه...', style: TextStyle(fontSize: 10.5)),
                ]),
              )
            else if (isDaily) ...[
              const SizedBox(height: 6),
              TextField(
                controller: _shiftWage,
                keyboardType: TextInputType.number,
                inputFormatters: const [MoneyInputFormatter()],
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  labelText: 'دستمزد این شیفت (تومان)',
                  helperText: _wageError != null
                      ? _wageError
                      : (moneyFieldText(_contractRate).isEmpty
                          ? 'برای این نیرو در این پروژه قراردادی ثبت نشده است'
                          : _customChanged
                              ? 'مبلغ اختصاصی فقط برای همین شیفت ذخیره می‌شود — نرخ قرارداد تغییری نمی‌کند'
                              : 'پیش‌فرض از قرارداد این پروژه در همین روز خوانده شده است'),
                  helperMaxLines: 3,
                  suffixIconConstraints: const BoxConstraints(minWidth: 0, minHeight: 0),
                  suffixIcon: Row(mainAxisSize: MainAxisSize.min, children: [
                    const FieldHelpIcon(content: HelpBook.shiftWage, size: 18),
                    if (_customChanged)
                      IconButton(
                        tooltip: 'بازگشت به نرخ قرارداد',
                        icon: const Icon(Icons.restore, size: 18),
                        onPressed: () => setState(() => _shiftWage.text = moneyFieldText(_contractRate)),
                      ),
                  ]),
                ),
              ),
              if (_customChanged && _contractRate > 0)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Row(children: [
                    const Icon(Icons.info_outline, size: 14, color: AppColors.warning),
                    const SizedBox(width: 5),
                    Expanded(
                      child: Text('نرخ قرارداد: ${PersianUtils.formatMoneyToman(_contractRate)} — این تغییر روی شبفت‌های دیگر اثر ندارد',
                          style: const TextStyle(fontSize: 10, color: AppColors.warning)),
                    ),
                  ]),
                ),
            ] else
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text('دستمزد این نیرو ساعتی است؛ محاسبه بر اساس ساعت کارکرد و اضافه‌کاری انجام می‌شود.',
                    style: TextStyle(fontSize: 10.5, color: Colors.grey.shade600)),
              ),
            const SizedBox(height: 10),
            TextField(
              decoration: const InputDecoration(labelText: 'توضیحات', hintText: 'مثلاً: خروج زودتر / مأموریت'),
              onChanged: (v) => note = v,
            ),
            const SizedBox(height: 12),
            GlassCard(
              child: Column(children: [
                Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                  const Text('کارکرد محاسبه‌شده', style: TextStyle(fontSize: 12)),
                  Text(PersianUtils.durationText(Duration(minutes: minutes)),
                      style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.primary)),
                ]),
                if (!_loadingRate && minutes > 0 && _engine != null) ...[
                  const SizedBox(height: 6),
                  Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                    const Text('دستمزد این شیفت', style: TextStyle(fontSize: 12)),
                    Text(PersianUtils.formatMoneyToman(_previewAmount),
                        style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.success)),
                  ]),
                  if (isDaily && _customChanged)
                    const Align(
                      alignment: Alignment.centerRight,
                      child: Text('با مبلغ اختصاصی همین شیفت محاسبه شد',
                          style: TextStyle(fontSize: 9.5, color: AppColors.warning)),
                    ),
                ],
              ]),
            ),
            if (minutes <= 0) ...[
              const SizedBox(height: 8),
              const Text('زمان کارکرد نامعتبر است؛ ساعت خروج را بررسی کنید.', style: TextStyle(fontSize: 11, color: AppColors.danger)),
            ],
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton.icon(
                onPressed: _loadingRate ? null : () async {
                  if (minutes <= 0) {
                    showAppSnack(context, 'زمان کارکرد نامعتبر است', isError: true);
                    return;
                  }
                  if (isDaily && _wageError != null) {
                    showAppSnack(context, _wageError!, isError: true);
                    return;
                  }
                  if (_dateInvalid) {
                    showAppSnack(context, 'تاریخ کارکرد را درست وارد کنید', isError: true);
                    return;
                  }
                  final nowIso = ClockService.now().toIso8601String();
                  final oldDate = _day(attendance);
                  final dateChanged = oldDate.isNotEmpty && oldDate != _dateIso;
                  // تفکیک کارکرد عادی و اضافه‌کاری بر پایه ساعت کاری روزانه کارمند
                  final empRows = await AppDatabase.query('employees', where: 'id = ?', whereArgs: [attendance['employee_id']]);
                  final dailyHours = (empRows.isNotEmpty ? (empRows.first['daily_hours'] as int?) : null) ?? 8;
                  final standard = (dailyHours <= 0 ? 8 : dailyHours) * 60;
                  final normalMinutes = minutes > standard ? standard : minutes;
                  final overtimeMinutes = minutes > standard ? minutes - standard : 0;
                  // مبلغ اختصاصی فقط اگر کاربر آن را تغییر داده باشد ذخیره می‌شود
                  final custom = isDaily && _customChanged ? parseMoneyOrNull(_shiftWage.text) : null;
                  await AppDatabase.update('attendance', {
                    // تاریخ کارکرد ممکن است هنگام خروج اصلاح شده باشد
                    'date': '${_dateIso}T00:00:00.000',
                    'check_out': PersianUtils.formatTimeRaw(DateTime(2000, 1, 1, out.hour, out.minute)),
                    'work_minutes': normalMinutes,
                    'overtime_minutes': overtimeMinutes,
                    'break_minutes': breakMinutes,
                    'break_started_at': null,
                    'status': 'بسته',
                    'note': note,
                    'shift_wage': custom,
                    'shift_wage_source': custom != null ? shiftWageSourceCustom : shiftWageSourceContract,
                    'shift_base_rate': _contractRate,
                    'updated_at': nowIso,
                  }, where: 'id = ?', whereArgs: [attendance['id']]);
                  await AppDatabase.logAudit('attendance', attendance['id'] as String, 'check_out',
                      '${minutes}m${custom != null ? ' • دستمزد اختصاصی $custom' : ''}${dateChanged ? ' • تاریخ $oldDate → $_dateIso' : ''}');
                  await ActivityLog.add(
                    entityType: 'attendance',
                    entityId: attendance['id'] as String,
                    projectId: attendance['project_id'] as String?,
                    employeeId: attendance['employee_id'] as String?,
                    action: 'ثبت خروج',
                    after: '${PersianUtils.durationText(Duration(minutes: minutes))}'
                        '${dateChanged ? ' • تاریخ اصلاح‌شده به ${PersianUtils.formatDate(_date)}' : ''}'
                        '${custom != null ? ' — دستمزد اختصاصی ${PersianUtils.formatMoneyToman(custom)}' : ''}',
                  );
                  // صدا فقط بعد از ثبت قطعی خروج
                  await AppSounds.play(AppSound.checkout);
                  await NotificationEngine.sync();
                  if (!mounted) return;
                  Navigator.pop(context);
                  showAppSnack(context,
                      'خروج ثبت شد — ${PersianUtils.durationText(Duration(minutes: minutes))} • ${PersianUtils.formatDate(_date)}');
                },
                icon: const Icon(Icons.check),
                label: const Text('ثبت خروج'),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

/// لیست سوابق (تکمیل‌شده)
class _AttendanceTile extends ConsumerWidget {
  final Map<String, dynamic> attendance;
  final VoidCallback onChanged;
  const _AttendanceTile({required this.attendance, required this.onChanged});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final engineAsync = ref.watch(accountingProvider);
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: AppDatabase.query('employees', where: 'id = ?', whereArgs: [attendance['employee_id']]),
      builder: (c, snap) {
        final emp = (snap.data?.isNotEmpty ?? false) ? snap.data!.first : null;
        final minutes = (attendance['work_minutes'] as int?) ?? 0;
        final open = _isOpen(attendance);
        final engine = engineAsync.valueOrNull;
        ShiftEarning? earning;
        if (engine != null && !open) {
          try {
            earning = engine.earningDetail(attendance);
          } catch (_) {
            earning = null;
          }
        }
        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: GlassCard(
            padding: const EdgeInsets.all(12),
            child: Row(children: [
              CircleAvatar(
                backgroundColor: (open ? AppColors.warning : AppColors.secondary).withOpacity(0.12),
                child: Icon(open ? Icons.timelapse : Icons.check, color: open ? AppColors.warning : AppColors.secondary, size: 18),
              ),
              const SizedBox(width: 10),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(emp != null ? '${emp['first_name']} ${emp['last_name']}' : 'کارمند',
                    style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                Text(
                  '${PersianUtils.formatDate(DateTime.tryParse((attendance['date'] as String?) ?? '') ?? ClockService.now())} • '
                  '${PersianUtils.timeText(attendance['check_in'] as String?)} تا ${(attendance['check_out'] as String?)?.isNotEmpty == true ? PersianUtils.timeText(attendance['check_out'] as String) : 'ثبت نشده'}',
                  style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                ),
              ])),
              Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text(open ? 'باز' : PersianUtils.durationText(Duration(minutes: minutes)),
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: open ? AppColors.warning : null)),
                if (earning != null && earning.amount > 0)
                  Row(mainAxisSize: MainAxisSize.min, children: [
                    MoneyText(earning.amount, withToman: true,
                        style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: AppColors.success)),
                    if (earning.isCustom) ...[
                      const SizedBox(width: 4),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                        decoration: BoxDecoration(color: AppColors.warning.withOpacity(0.16), borderRadius: BorderRadius.circular(5)),
                        child: const Text('اختصاصی', style: TextStyle(fontSize: 8, color: AppColors.warning, fontWeight: FontWeight.bold)),
                      ),
                    ],
                  ]),
                if (open)
                  TextButton(
                    style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: const Size(0, 24)),
                    onPressed: () async {
                      await showCheckOutSheet(context, attendance);
                      onChanged();
                    },
                    child: const Text('ثبت خروج', style: TextStyle(fontSize: 11)),
                  ),
              ]),
              IconButton(
                icon: const Icon(Icons.delete_outline, size: 18),
                onPressed: () async {
                  final ok = await showConfirmDialog(context, 'حذف رکورد', 'این رکورد کارکرد حذف شود؟ در تاریخچه ثبت می‌شود.');
                  if (ok) {
                    await AppDatabase.delete('attendance', where: 'id = ?', whereArgs: [attendance['id']]);
                    await AppDatabase.logAudit('attendance', attendance['id'] as String, 'delete', null);
                    onChanged();
                  }
                },
              ),
            ]),
          ),
        );
      },
    );
  }
}

/// ثبت ورود (یا ویرایش رکورد)
class CheckInScreen extends ConsumerStatefulWidget {
  final Map<String, dynamic>? edit;
  /// پیش‌انتخاب کارمند/پروژه وقتی از پروفایل همان کارمند باز می‌شود
  final String? presetEmployeeId;
  final String? presetProjectId;
  const CheckInScreen({super.key, this.edit, this.presetEmployeeId, this.presetProjectId});
  @override
  ConsumerState<CheckInScreen> createState() => _CheckInScreenState();
}

class _CheckInScreenState extends ConsumerState<CheckInScreen> {
  String? _employeeId;
  /// انتخاب چندگانه برای «ثبت ورود گروهی» — حالت ثبت (نه ویرایش)
  final Set<String> _selected = {};
  final _empQuery = TextEditingController();
  String? _projectId;
  Set<String> _memberIds = {};
  bool _showAll = false;
  /// کارکنانی که در همین تاریخ برای همین پروژه ثبت شده‌اند — دیگر در فهرست نمی‌آیند
  /// کسانی که **رکورد باز** دارند (تا خروج ثبت نشود نمی‌توانند ورود بزنند)
  Set<String> _registered = {};

  /// تعداد شیفت‌های بستهٔ همان روز/پروژه (برای نمایش «۲ شیفت» و اجازهٔ شیفت بعدی)
  Map<String, int> _shiftCounts = {};
  TimeOfDay _in = TimeOfDay.fromDateTime(ClockService.now());
  /// تاریخ کارکرد — پیش‌فرض امروز؛ برای ثبت کارهای گذشته (کاغذی) قابل تغییر است
  late DateTime _date;
  final _dateText = TextEditingController();
  String _type = 'حضور';
  final _note = TextEditingController();
  bool _saving = false;
  bool _dateEdited = false;

  @override
  void initState() {
    super.initState();
    final now = ClockService.now();
    _date = DateTime(now.year, now.month, now.day);
    _dateText.text = PersianUtils.formatDate(_date);
    final e = widget.edit;
    if (e != null) {
      _employeeId = e['employee_id'] as String?;
      _projectId = e['project_id'] as String?;
      final ciMin = PersianUtils.parseMinutes(e['check_in'] as String?);
      if (ciMin != null) {
        _in = TimeOfDay(hour: ciMin ~/ 60, minute: ciMin % 60);
      }
      _date = AttendanceTime.dateOf(e, fallback: now);
      _dateText.text = PersianUtils.formatDate(_date);
      _type = (e['type'] as String?) ?? _type;
      _note.text = (e['note'] as String?) ?? '';
    }
    // پیش‌انتخاب از پروفایل کارمند: شخص دیگر پرسیده نمی‌شود
    _employeeId ??= widget.presetEmployeeId;
    if (widget.edit == null && widget.presetEmployeeId != null) {
      _selected.add(widget.presetEmployeeId!);
    }
    _projectId ??= widget.presetProjectId;
    if (_projectId != null) _loadRegistered();
    if (_projectId != null) _loadMembers();
  }

  @override
  void dispose() {
    _dateText.dispose();
    _note.dispose();
    _empQuery.dispose();
    super.dispose();
  }

  bool get _isEdit => widget.edit != null;

  /// انتخاب/لغو انتخاب یک کارمند در حالت گروهی
  void _toggleEmployee(String id) {
    setState(() {
      if (_selected.contains(id)) {
        _selected.remove(id);
      } else {
        _selected.add(id);
      }
    });
  }

  /// روزهای میانبر برای ثبت کارکرد گذشته
  void _setQuickDate(int daysAgo) {
    final now = ClockService.now();
    final d = DateTime(now.year, now.month, now.day).subtract(Duration(days: daysAgo));
    setState(() {
      _date = d;
      _dateText.text = PersianUtils.formatDate(d);
      _dateEdited = true;
      _registered = {};
      _shiftCounts = {};
    });
    if (_projectId != null) _loadRegistered();
  }

  void _applyTypedDate(String value) {
    try {
      final d = PersianUtils.parseJalali(value);
      setState(() {
        _date = DateTime(d.year, d.month, d.day);
        _dateEdited = true;
        _registered = {};
        _shiftCounts = {};
      });
      if (_projectId != null) _loadRegistered();
    } catch (_) {
      // ورودی نامعتبر: هنگام ذخیره پیام داده می‌شود
    }
  }

  String get _dateIso =>
      '${_date.year.toString().padLeft(4, '0')}-${_date.month.toString().padLeft(2, '0')}-${_date.day.toString().padLeft(2, '0')}';

  /// نیروهای عضو همین پروژه (قرارداد، تخصیص یا کارکرد ثبت‌شده)
  Future<void> _loadMembers() async {
    if (_projectId == null) {
      if (mounted) setState(() => _memberIds = {});
      return;
    }
    final ids = <String>{};
    try {
      for (final r in await AppDatabase.query('project_contracts', where: 'project_id = ?', whereArgs: [_projectId])) {
        final id = r['employee_id'] as String?;
        if (id != null && id.isNotEmpty) ids.add(id);
      }
      for (final r in await AppDatabase.query('project_assignments', where: 'project_id = ?', whereArgs: [_projectId])) {
        final id = r['employee_id'] as String?;
        if (id != null && id.isNotEmpty) ids.add(id);
      }
      for (final r in await AppDatabase.query('attendance', where: 'project_id = ?', whereArgs: [_projectId])) {
        final id = r['employee_id'] as String?;
        if (id != null && id.isNotEmpty) ids.add(id);
      }
    } catch (_) {}
    if (mounted) setState(() => _memberIds = ids);
  }

  /// افزودن سریع نیروی غیرعضو به همین پروژه (با تعیین دستمزد)
  Future<void> _confirmAddMember(String employeeId, String name) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('این نیرو عضو این پروژه نیست', style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
        content: Text('«$name» هنوز به پروژه انتخاب‌شده اضافه نشده است. آیا می‌خواهید او را به این پروژه اضافه کنید؟',
            style: const TextStyle(fontSize: 12)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('انصراف', style: TextStyle(fontSize: 12))),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('بله، اضافه کن', style: TextStyle(fontSize: 12))),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    var type = 'روزمزد';
    final rate = TextEditingController(text: moneyFieldText(1500000));
    final saved = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(builder: (c, setD) => AlertDialog(
        title: Text('قرارداد $name در این پروژه', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          DropdownButtonFormField<String>(
            value: type,
            decoration: const InputDecoration(labelText: 'نوع دستمزد', isDense: true),
            items: const [
              DropdownMenuItem(value: 'روزمزد', child: Text('روزمزد', style: TextStyle(fontSize: 12))),
              DropdownMenuItem(value: 'ساعتی', child: Text('ساعتی', style: TextStyle(fontSize: 12))),
            ],
            onChanged: (v) => setD(() => type = v ?? 'روزمزد'),
          ),
          const SizedBox(height: 8),
          TextField(controller: rate, keyboardType: TextInputType.number, inputFormatters: [MoneyInputFormatter()], decoration: const InputDecoration(labelText: 'مبلغ توافق‌شده (تومان)', isDense: true)),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('انصراف', style: TextStyle(fontSize: 12))),
          FilledButton(
            onPressed: () async {
              final amount = parseMoney(rate.text);
              if (amount <= 0) return;
              final iso = DateTime.now().toIso8601String().substring(0, 10);
              await AppDatabase.insert('project_contracts', {
                'id': 'ctr-${DateTime.now().microsecondsSinceEpoch}-$employeeId',
                'employee_id': employeeId,
                'project_id': _projectId,
                'wage_type': type,
                'rate': amount,
                'daily_hours': 8,
                'overtime_rate': 0,
                'effective_from': iso,
                'status': 'فعال',
                'note': 'افزودن هنگام ثبت حضور',
                'created_at': DateTime.now().toIso8601String(),
              });
              await AppDatabase.insert('project_assignments', {
                'id': 'pa-${DateTime.now().microsecondsSinceEpoch}-$employeeId',
                'employee_id': employeeId,
                'project_id': _projectId,
                'role': null,
                'start_date': iso,
                'end_date': null,
                'custom_rate': amount,
                'description': 'افزودن هنگام ثبت حضور',
                'created_at': DateTime.now().toIso8601String(),
              });
              await ActivityLog.add(
                entityType: 'project',
                entityId: _projectId,
                projectId: _projectId,
                employeeId: employeeId,
                action: 'افزودن نیرو هنگام ثبت حضور',
                after: '$type — ${PersianUtils.formatMoneyToman(amount)} از $iso',
              );
              if (c.mounted) Navigator.pop(c, true);
            },
            child: const Text('ثبت قرارداد', style: TextStyle(fontSize: 12)),
          ),
        ],
      )),
    );
    if (saved == true) {
      await _loadMembers();
      if (mounted) setState(() => _employeeId = employeeId);
    }
  }

  Future<void> _loadRegistered() async {
    if (_projectId == null) {
      if (mounted) {
        setState(() {
          _registered = {};
          _shiftCounts = {};
        });
      }
      return;
    }
    // ورود/خروج چندشیفتی: رکوردهای بستهٔ همان روز مانع ثبت شیفت بعدی نیستند؛
    // فقط رکورد باز مانع است (اول باید خروج ثبت شود).
    final rows = await AppDatabase.query('attendance',
        where: 'date LIKE ? AND project_id = ?', whereArgs: ['$_dateIso%', _projectId]);
    if (!mounted) return;
    setState(() {
      final editId = widget.edit?['id'] as String?;
      final open = <String>{};
      final counts = <String, int>{};
      for (final r in rows) {
        if ((r['id'] as String?) == editId) continue;
        final empId = (r['employee_id'] as String?) ?? '';
        if (empId.isEmpty) continue;
        final checkOut = (r['check_out'] as String?) ?? '';
        final isOpen = (r['status'] as String?) == 'باز' || checkOut.isEmpty;
        if (isOpen) {
          open.add(empId);
        } else {
          counts[empId] = (counts[empId] ?? 0) + 1;
        }
      }
      _registered = open;
      _shiftCounts = counts;
    });
  }

  @override
  Widget build(BuildContext context) {
    final employees = ref.watch(employeesProvider);
    final projects = ref.watch(projectsProvider);
    return Scaffold(
      appBar: AppBar(title: Text(widget.edit == null ? 'ثبت ورود' : 'ویرایش رکورد حضور')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        GlassCard(
          child: Row(children: [
            const Icon(Icons.info_outline, size: 18, color: AppColors.info),
            const SizedBox(width: 8),
            const Expanded(
              child: Text('فقط ورود ثبت می‌شود؛ رکورد باز می‌ماند و در زمان خروج تکمیل می‌شود.',
                  style: TextStyle(fontSize: 11)),
            ),
          ]),
        ),
        const SizedBox(height: 14),
        const SizedBox(height: 12),
        projects.when(
          data: (all) {
            // پروژه‌های تکمیل‌شده/لغوشده/متوقف در ثبت حضور نمی‌آیند
            final open = ListOrdering.openProjects(all);
            // اگر رکوردِ در حال ویرایش مربوط به پروژهٔ بسته باشد، نامش برای
            // نمایش همان رکورد می‌ماند (ولی پروژهٔ جدید قابل انتخاب نیست)
            final selectedRow = all.where((p) => p['id'] == _projectId).toList();
            final rows = [
              ...open,
              ...selectedRow.where((p) => !open.any((o) => o['id'] == p['id'])),
            ];
            return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SearchSelectField(
                label: '۱) پروژه محل فعالیت *',
                icon: Icons.apartment,
                value: _projectId,
                searchHint: 'نام پروژه یا کارفرما را تایپ کنید…',
                emptyText: 'پروژهٔ جاری با این نام پیدا نشد',
                options: searchOptionsFromRows(
                  rows,
                  label: (p) => (p['name'] ?? '').toString(),
                  subtitle: (p) {
                    final client = (p['client_name'] ?? '').toString();
                    final code = (p['code'] ?? '').toString();
                    return [if (code.isNotEmpty) 'کد $code', if (client.isNotEmpty) client].join(' • ');
                  },
                  keywords: (p) => '${p['client_name'] ?? ''} ${p['code'] ?? ''} ${p['city'] ?? ''} ${p['province'] ?? ''}',
                ),
                onChanged: (v) {
                  setState(() {
                    _projectId = v;
                    _employeeId = null;
                    _showAll = false;
                  });
                  _loadRegistered();
                  _loadMembers();
                },
              ),
              if (open.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    'هیچ پروژهٔ جاری وجود ندارد؛ پروژه‌های تکمیل‌شده/لغوشده در ثبت حضور نمی‌آیند. یک پروژهٔ فعال بسازید.',
                    style: TextStyle(fontSize: 10.5, color: AppColors.danger, height: 1.6),
                  ),
                )
              else
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    'اول پروژه را انتخاب کنید؛ سپس فقط نیروهای همان پروژه نمایش داده می‌شوند. پروژه‌های تکمیل‌شده/لغوشده اینجا نمی‌آیند و در گزارش‌ها می‌مانند.',
                    style: TextStyle(fontSize: 10, color: AppColors.textMuted(Theme.of(context).brightness), height: 1.6),
                  ),
                ),
            ]);
          },
          loading: () => const LinearProgressIndicator(),
          error: (e, _) => Text(friendlyError(e, action: 'بارگذاری پروژه‌ها')),
        ),
        const SizedBox(height: 12),
        employees.when(
          data: (list) => _buildEmployeePicker(context, list),
          loading: () => const LinearProgressIndicator(),
          error: (e, _) => Text(friendlyError(e, action: 'بارگذاری کارکنان')),
        ),
        const SizedBox(height: 12),
        // ---------- تاریخ کارکرد ----------
        GlassCard(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              const Icon(Icons.event, size: 18, color: AppColors.primary),
              const SizedBox(width: 8),
              const Expanded(child: Text('تاریخ کارکرد', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold))),
              Text(PersianUtils.toFa(_dateText.text), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppColors.primary)),
            ]),
            const SizedBox(height: 8),
            Wrap(spacing: 8, children: [
              _dateChip('امروز', 0),
              _dateChip('دیروز', 1),
              _dateChip('۲ روز پیش', 2),
              _dateChip('۳ روز پیش', 3),
            ]),
            const SizedBox(height: 8),
            TextField(
              controller: _dateText,
              textAlign: TextAlign.left,
              decoration: const InputDecoration(
                labelText: 'تاریخ شمسی (برای ثبت کارهای گذشته)',
                hintText: 'مثال: ۱۴۰۵/۱۰/۰۲',
                prefixIcon: Icon(Icons.calendar_month, size: 18),
                suffixIcon: FieldHelpIcon(content: HelpBook.attendanceDate),
                isDense: true,
              ),
              onChanged: _applyTypedDate,
            ),
            const SizedBox(height: 6),
            Text('پیش‌فرض امروز است؛ برای کارهای ثبت‌نشده قبلی تاریخ را عوض کنید.',
                style: TextStyle(fontSize: 10, color: AppColors.textMuted(Theme.of(context).brightness))),
          ]),
        ),
        const SizedBox(height: 12),
        GlassCard(
          onTap: () async {
            final picked = await showTimePicker(context: context, initialTime: _in);
            if (picked != null) setState(() => _in = picked);
          },
          padding: const EdgeInsets.all(14),
          child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            const Text('ساعت ورود', style: TextStyle(fontSize: 12)),
            Text(PersianUtils.toFa('${_in.hour.toString().padLeft(2, '0')}:${_in.minute.toString().padLeft(2, '0')}'),
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
            const Icon(Icons.edit, size: 16),
          ]),
        ),
        const SizedBox(height: 6),
        Row(children: [
          const Icon(Icons.schedule, size: 12, color: AppColors.secondary),
          const SizedBox(width: 4),
          Expanded(
            child: Text('ساعت پیش‌فرض از ${ClockService.source} گرفته شده است؛ در صورت نیاز تغییر دهید.',
                style: TextStyle(fontSize: 10, color: AppColors.textMuted(Theme.of(context).brightness))),
          ),
        ]),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          value: _type,
          decoration: const InputDecoration(labelText: 'نوع'),
          items: ['حضور', 'مأموریت', 'مرخصی', 'غیبت'].map((t) => DropdownMenuItem(value: t, child: Text(t))).toList(),
          onChanged: (v) => setState(() => _type = v ?? _type),
        ),
        const SizedBox(height: 12),
        TextField(controller: _note, decoration: const InputDecoration(labelText: 'توضیحات')),
        const SizedBox(height: 20),
        SizedBox(
          height: 50,
          child: ElevatedButton.icon(
            onPressed: _saving ? null : _save,
            icon: _saving
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                : const Icon(Icons.login),
            label: Text(
              widget.edit != null
                  ? 'ذخیره تغییرات'
                  : (_selected.isEmpty ? 'ثبت ورود' : 'ثبت ورود ${PersianUtils.toFaNum(_selected.length)} نفر'),
            ),
          ),
        ),
      ]),
    );
  }

  /// انتخاب کارمند: در حالت ثبت، چندگانه (ورود گروهی) و در حالت ویرایش، تک‌نفره
  Widget _buildEmployeePicker(BuildContext context, List<Map<String, dynamic>> list) {
    final muted = AppColors.textMuted(Theme.of(context).brightness);
    final active = list.where((e) => e['status'] != 'غیرفعال').toList();
    final inProject = active.where((e) => _memberIds.contains(e['id'])).toList();
    final notInProject = active.where((e) => !_memberIds.contains(e['id'])).toList();
    final scoped = (_projectId == null || _showAll) ? active : inProject;

    String nameOf(Map<String, dynamic> e) => '${e['first_name'] ?? ''} ${e['last_name'] ?? ''}'.trim();
    final query = _empQuery.text.trim();
    final visible = query.isEmpty
        ? scoped
        : scoped
            .where((e) => SmartSearch.anyField(
                  [nameOf(e), e['specialty'], e['position'], e['mobile']],
                  query,
                ))
            .toList();

    final alreadyDone = scoped.where((e) => _registered.contains(e['id'])).toList();
    final selectable = scoped.where((e) => !_registered.contains(e['id'])).toList();

    // ---------- حالت ویرایش: یک رکورد، یک نفر ----------
    if (_isEdit) {
      final available = scoped.where((e) => !_registered.contains(e['id']) || e['id'] == _employeeId).toList();
      return SearchSelectField(
        label: 'کارمند *',
        icon: Icons.person,
        value: _employeeId,
        searchHint: 'نام کارمند را تایپ کنید…',
        emptyText: 'کارمندی با این نام پیدا نشد',
        options: searchOptionsFromRows(
          available,
          label: (e) => '${nameOf(e)} — ${e['wage_type']}',
          subtitle: (e) => (e['position'] ?? e['specialty'] ?? '').toString(),
          keywords: (e) => '${e['mobile'] ?? ''} ${e['specialty'] ?? ''} ${e['position'] ?? ''}',
        ),
        onChanged: (v) async {
          if (v == null) return;
          if (_projectId != null && !_memberIds.contains(v)) {
            await _confirmAddMember(v, nameOf(list.firstWhere((e) => e['id'] == v, orElse: () => const {})));
            return;
          }
          setState(() => _employeeId = v);
        },
      );
    }

    // ---------- حالت ثبت: انتخاب چندگانه ----------
    return GlassCard(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(Icons.groups, size: 18, color: AppColors.primary),
          const SizedBox(width: 8),
          const Expanded(
            child: Text('۲) کارکنان *', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: (_selected.isEmpty ? muted : AppColors.success).withOpacity(0.15),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              _selected.isEmpty ? 'انتخاب نشده' : '${PersianUtils.toFaNum(_selected.length)} نفر انتخاب شده',
              style: TextStyle(fontSize: 10, color: _selected.isEmpty ? muted : AppColors.success, fontWeight: FontWeight.bold),
            ),
          ),
        ]),
        const SizedBox(height: 4),
        Text(
          _projectId == null
              ? 'اول پروژه را انتخاب کنید تا نیروهای همان پروژه نشان داده شوند.'
              : 'چند نفر را انتخاب کنید؛ ورود همه با همین تاریخ و همین ساعت یک‌جا ثبت می‌شود.',
          style: TextStyle(fontSize: 10, color: muted),
        ),
        if (selectable.isNotEmpty) ...[
          const SizedBox(height: 6),
          Row(children: [
            TextButton.icon(
              onPressed: () => setState(() => _selected.addAll(selectable.map((e) => e['id'] as String))),
              icon: const Icon(Icons.done_all, size: 14),
              label: Text('انتخاب همه (${PersianUtils.toFaNum(selectable.length)})', style: const TextStyle(fontSize: 10.5)),
            ),
            if (_selected.isNotEmpty)
              TextButton.icon(
                onPressed: () => setState(_selected.clear),
                icon: const Icon(Icons.clear_all, size: 14),
                label: const Text('پاک کردن', style: TextStyle(fontSize: 10.5)),
              ),
            if (_projectId != null && notInProject.isNotEmpty)
              TextButton.icon(
                onPressed: () => setState(() => _showAll = !_showAll),
                icon: Icon(_showAll ? Icons.filter_alt_off : Icons.filter_alt, size: 14),
                label: Text(_showAll ? 'فقط این پروژه' : 'همهٔ کارکنان (${PersianUtils.toFaNum(notInProject.length)})',
                    style: const TextStyle(fontSize: 10.5)),
              ),
          ]),
        ],
        if (visible.length > 8)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: TextField(
              controller: _empQuery,
              decoration: const InputDecoration(
                hintText: 'جست‌وجوی نام کارمند…',
                prefixIcon: Icon(Icons.search, size: 18),
                isDense: true,
              ),
              onChanged: (_) => setState(() {}),
            ),
          ),
        if (visible.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(children: [
              const Icon(Icons.info_outline, size: 14, color: AppColors.info),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  _projectId == null
                      ? 'ابتدا پروژه را انتخاب کنید.'
                      : 'همهٔ کارکنان این پروژه رکورد باز دارند — اول خروج ثبت کنید.',
                  style: TextStyle(fontSize: 10.5, color: muted),
                ),
              ),
            ]),
          )
        else
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: visible.map((e) {
              final id = e['id'] as String;
              final done = _registered.contains(id);
              final shifts = _shiftCounts[id] ?? 0;
              final selected = _selected.contains(id);
              return FilterChip(
                selected: selected,
                onSelected: done ? null : (_) => _toggleEmployee(id),
                avatar: done
                    ? const Icon(Icons.check_circle, size: 16, color: AppColors.success)
                    : (selected ? const Icon(Icons.check, size: 16, color: Colors.white) : null),
                label: Text(
                  done
                      ? '${nameOf(e)} ✓ رکورد باز'
                      : (shifts > 0 ? '${nameOf(e)} • ${PersianUtils.toFaNum(shifts)} شیفت' : nameOf(e)),
                  style: TextStyle(fontSize: 11, color: done ? muted : null),
                ),
                tooltip: done
                    ? 'رکورد باز دارد — اول خروج ثبت کنید، بعد شیفت جدید'
                    : (shifts > 0 ? 'شیفت قبلی بسته شده — می‌توانید شیفت بعدی را ثبت کنید' : '${e['wage_type']}'),
                visualDensity: VisualDensity.compact,
              );
            }).toList(),
          ),
        if (alreadyDone.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
                '${PersianUtils.toFaNum(alreadyDone.length)} نفر رکورد باز دارند — تا خروج ثبت نشود ورود بعدی برایشان ممکن نیست.',
                style: TextStyle(fontSize: 10, color: muted)),
          ),
        if (_selected.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              'ثبت ورود برای: ${_selected.map((id) {
                final e = active.firstWhere((x) => x['id'] == id, orElse: () => const {});
                return nameOf(e);
              }).where((n) => n.isNotEmpty).join('، ')}',
              style: const TextStyle(fontSize: 10.5, color: AppColors.primary),
            ),
          ),
      ]),
    );
  }

  Widget _dateChip(String label, int daysAgo) {
    final now = ClockService.now();
    final target = DateTime(now.year, now.month, now.day).subtract(Duration(days: daysAgo));
    final selected = target.year == _date.year && target.month == _date.month && target.day == _date.day;
    return ChoiceChip(
      label: Text(label, style: const TextStyle(fontSize: 11)),
      selected: selected,
      onSelected: (_) => _setQuickDate(daysAgo),
    );
  }

  Future<void> _save() async {
    final editMode = _isEdit;
    if (editMode) {
      if (_employeeId == null) {
        showAppSnack(context, 'کارمند را انتخاب کنید', isError: true);
        return;
      }
    } else if (_selected.isEmpty) {
      showAppSnack(context, 'حداقل یک کارمند را انتخاب کنید', isError: true);
      return;
    }
    if (_projectId == null) {
      showAppSnack(context, 'پروژه محل فعالیت را انتخاب کنید', isError: true);
      return;
    }
    // تاریخ تایپ‌شده باید معتبر باشد
    if (_dateEdited) {
      try {
        final parsed = PersianUtils.parseJalali(_dateText.text);
        _date = DateTime(parsed.year, parsed.month, parsed.day);
      } catch (_) {
        showAppSnack(context, 'تاریخ شمسی نامعتبر است — مثال: ۱۴۰۵/۱۰/۰۲', isError: true);
        return;
      }
    }
    final clockNow = ClockService.now();
    final todayDate = DateTime(clockNow.year, clockNow.month, clockNow.day);
    if (_date.isAfter(todayDate)) {
      showAppSnack(context, 'تاریخ آینده قابل ثبت نیست', isError: true);
      return;
    }
    setState(() => _saving = true);
    try {
      final now = clockNow.toIso8601String();
      final dayIso = _dateIso;
      final timeText = PersianUtils.formatTimeRaw(DateTime(2000, 1, 1, _in.hour, _in.minute));
      final editId = widget.edit?['id'] as String?;

      // نام کارکنان برای پیام نهایی
      final all = ref.read(employeesProvider).valueOrNull ?? const <Map<String, dynamic>>[];
      String nameOf(String id) {
        final e = all.firstWhere((x) => x['id'] == id, orElse: () => const {});
        final n = '${e['first_name'] ?? ''} ${e['last_name'] ?? ''}'.trim();
        return n.isEmpty ? 'کارمند' : n;
      }

      final targets = editMode ? <String>[_employeeId!] : _selected.toList();
      final added = <String>[];
      final skipped = <String>[];

      for (final empId in targets) {
        // تنها مانع ورود دوباره: **رکورد باز** قبلی (بعد از خروج، شیفت بعدی آزاد است)
        if (!editMode) {
          final openRows = await AppDatabase.query('attendance',
              where: "employee_id = ? AND (status = 'باز' OR check_out IS NULL OR check_out = '')",
              whereArgs: [empId]);
          if (openRows.isNotEmpty) {
            skipped.add('${nameOf(empId)} (${IntegrityRules.attendanceOpenBlockReason(hasOpenRecord: true)})');
            continue;
          }
        }
        // چند شیفت در یک روز مجاز است — بررسی «تکرار همان روز» حذف شد.

        if (editMode) {
          await AppDatabase.update('attendance', {
            'employee_id': empId,
            'project_id': _projectId,
            'date': '${dayIso}T00:00:00.000',
            'check_in': timeText,
            'type': _type,
            'note': _note.text,
            'updated_at': now,
          }, where: 'id = ?', whereArgs: [editId]);
          await AppDatabase.logAudit('attendance', editId, 'update', timeText);
          added.add(nameOf(empId));
        } else {
          final attId = uid('att');
          await AppDatabase.insert('attendance', {
            'id': attId,
            'employee_id': empId,
            'project_id': _projectId,
            'date': '${dayIso}T00:00:00.000',
            'check_in': timeText,
            'check_out': null,
            'break_minutes': 0,
            'work_minutes': 0,
            'overtime_minutes': 0,
            'type': _type,
            'status': 'باز',
            'note': _note.text,
            'created_at': now,
            'updated_at': now,
          });
          await AppDatabase.logAudit('attendance', attId, 'check_in', '$timeText');
          await ActivityLog.add(
            entityType: 'attendance',
            entityId: attId,
            projectId: _projectId,
            employeeId: empId,
            action: 'ثبت ورود${targets.length > 1 ? ' (گروهی)' : ''}',
            after: '$timeText — $dayIso',
          );
          added.add(nameOf(empId));
        }
      }

      if (added.isEmpty) {
        if (mounted) {
          showAppSnack(context, 'هیچ ورودی ثبت نشد: ${skipped.join('، ')}', isError: true);
          setState(() => _saving = false);
        }
        return;
      }

      await NotificationEngine.sync();
      ref.invalidate(attendanceProvider);
      ref.invalidate(accountingProvider);
      // صدا فقط بعد از ثبت قطعی (یک‌بار برای کل گروه)
      await AppSounds.play(AppSound.checkin);

      if (mounted) {
        final label = _date == todayDate ? '' : ' (${PersianUtils.formatDate(_date)})';
        final base = editMode
            ? 'به‌روزرسانی شد$label'
            : 'ورود ${PersianUtils.toFaNum(added.length)} نفر ثبت شد$label — رکوردها باز هستند';
        final msg = skipped.isEmpty ? base : '$base • ثبت نشد: ${skipped.join('، ')}';
        showAppSnack(context, msg, isError: skipped.isNotEmpty && added.isEmpty);
        Navigator.pop(context);
      }
    } catch (e) {
      // پیام فنی خام به کاربر نشان داده نمی‌شود
      await AppDatabase.logAudit('attendance', null, 'error', e.toString());
      if (mounted) showAppSnack(context, 'ثبت حضور انجام نشد؛ ورودی‌ها را بررسی کنید و دوباره تلاش کنید', isError: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
}
