import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/accounting/accounting_repository.dart';
import '../../core/database/app_database.dart';
import '../../core/notifications/notification_engine.dart';
import '../../core/providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/persian_utils.dart';
import '../../core/widgets/common_widgets.dart';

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
    final today = DateTime.now().toIso8601String().substring(0, 10);

    return Scaffold(
      appBar: AppBar(
        title: const Text('حضور و غیاب'),
        actions: [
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
              const SizedBox(height: 16),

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
        error: (e, _) => Center(child: Text('خطا: $e')),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          final hasOpen = (atts.valueOrNull ?? []).any(_isOpen);
          if (hasOpen) {
            await Navigator.push(context, MaterialPageRoute(builder: (_) => const _PickOpenRecordScreen()));
          } else {
            await Navigator.push(context, MaterialPageRoute(builder: (_) => const CheckInScreen()));
          }
          _refresh();
        },
        icon: const Icon(Icons.timer_outlined),
        label: const Text('ثبت ورود / خروج'),
      ),
    );
  }
}

String _day(Map<String, dynamic> a) => ((a['date'] as String?) ?? '').substring(0, 10);
bool _isOpen(Map<String, dynamic> a) => ((a['status'] as String?) ?? 'بسته') == 'باز' || ((a['check_out'] as String?) ?? '').isEmpty;

/// میان‌بر ورود به ثبت خروج رکوردهای باز
class _PickOpenRecordScreen extends ConsumerWidget {
  const _PickOpenRecordScreen();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final atts = ref.watch(attendanceProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('ثبت خروج')),
      body: atts.when(
        data: (list) {
          final open = list.where(_isOpen).toList();
          if (open.isEmpty) return const EmptyState(icon: Icons.done_all, message: 'رکورد باز ندارد');
          return ListView(padding: const EdgeInsets.all(16), children: [
            const Text('کارمندی را برای ثبت خروج انتخاب کنید', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 10),
            ...open.map((a) => _OpenRecordCard(attendance: a, onChanged: () => ref.invalidate(attendanceProvider))),
          ]);
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('$e')),
      ),
    );
  }
}

/// کارت رکورد باز با زمان سپری‌شده و دکمه ثبت خروج
class _OpenRecordCard extends StatelessWidget {
  final Map<String, dynamic> attendance;
  final VoidCallback onChanged;
  const _OpenRecordCard({required this.attendance, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: AppDatabase.query('employees', where: 'id = ?', whereArgs: [attendance['employee_id']]),
      builder: (c, snap) {
        final emp = (snap.data?.isNotEmpty ?? false) ? snap.data!.first : null;
        final name = emp == null ? 'کارمند' : '${emp['first_name']} ${emp['last_name']}';
        final inText = (attendance['check_in'] as String?) ?? '';
        final elapsed = _elapsedMinutes(attendance);
        final isToday = _day(attendance) == DateTime.now().toIso8601String().substring(0, 10);
        final over = isToday && elapsed >= 8 * 60;
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: GlassCard(
            padding: const EdgeInsets.all(12),
            child: Column(children: [
              Row(children: [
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
                  Text(isToday ? 'در حال کار' : 'خروج ثبت نشده', style: TextStyle(fontSize: 10, color: Colors.grey.shade600)),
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
                const SizedBox(width: 8),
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
            ]),
          ),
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

/// زمان سپری‌شده از ورود تا الان — با تاریخ واقعی رکورد و تحمل ارقام فارسی
int _elapsedMinutes(Map<String, dynamic> attendance, {DateTime? nowInput}) {
  final now = nowInput ?? DateTime.now();
  final inMin = PersianUtils.parseMinutes(attendance['check_in'] as String?);
  if (inMin == null) return 0;
  final parsed = DateTime.tryParse(_day(attendance));
  final base = parsed == null ? DateTime(now.year, now.month, now.day) : DateTime(parsed.year, parsed.month, parsed.day);
  final start = DateTime(base.year, base.month, base.day, inMin ~/ 60, inMin % 60);
  var diff = now.difference(start).inMinutes;
  if (diff < 0) diff += 24 * 60; // ساعت گوشی عقب‌تر از ساعت ثبت ورود
  return diff < 0 ? 0 : diff;
}

/// شیت ثبت خروج: ساعت خودکار، قابل ویرایش، با پیش‌نمایش محاسبه
Future<void> showCheckOutSheet(BuildContext context, Map<String, dynamic> attendance) async {
  final now = TimeOfDay.now();
  var out = now;
  var breakMinutes = (attendance['break_minutes'] as int?) ?? 0;
  var note = (attendance['note'] as String?) ?? '';
  final inText = (attendance['check_in'] as String?) ?? '';

  await showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (c) => StatefulBuilder(builder: (c, setState) {
      final minutes = _workedMinutes(inText, out, breakMinutes);
      return Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(c).viewInsets.bottom),
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('ثبت خروج', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              const SizedBox(height: 4),
              Text('ساعت ورود: ${PersianUtils.toFa(inText)} — ساعت خروج به‌صورت خودکار الان ثبت می‌شود',
                  style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
              const SizedBox(height: 14),
              GlassCard(
                padding: const EdgeInsets.all(14),
                onTap: () async {
                  final picked = await showTimePicker(context: c, initialTime: out);
                  if (picked != null) setState(() => out = picked);
                },
                child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                  const Text('ساعت خروج', style: TextStyle(fontSize: 12)),
                  Text(PersianUtils.toFa('${out.hour.toString().padLeft(2, '0')}:${out.minute.toString().padLeft(2, '0')}'),
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                  const Icon(Icons.edit, size: 16),
                ]),
              ),
              const SizedBox(height: 10),
              Row(children: [
                const Text('استراحت (دقیقه)', style: TextStyle(fontSize: 12)),
                Expanded(
                  child: Slider(
                    value: breakMinutes.toDouble(),
                    max: 120,
                    divisions: 24,
                    label: '$breakMinutes',
                    onChanged: (v) => setState(() => breakMinutes = v.round()),
                  ),
                ),
                Text(PersianUtils.toFaNum(breakMinutes), style: const TextStyle(fontSize: 12)),
              ]),
              TextField(
                decoration: const InputDecoration(labelText: 'توضیحات', hintText: 'مثلاً: خروج زودتر / مأموریت'),
                onChanged: (v) => note = v,
              ),
              const SizedBox(height: 12),
              GlassCard(
                child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                  const Text('کارکرد محاسبه‌شده', style: TextStyle(fontSize: 12)),
                  Text(PersianUtils.durationText(Duration(minutes: minutes)),
                      style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.primary)),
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
                  onPressed: () async {
                    if (minutes <= 0) {
                      showAppSnack(context, 'زمان کارکرد نامعتبر است', isError: true);
                      return;
                    }
                    final nowIso = DateTime.now().toIso8601String();
                    // تفکیک کارکرد عادی و اضافه‌کاری بر پایه ساعت کاری روزانه کارمند
                    final empRows = await AppDatabase.query('employees', where: 'id = ?', whereArgs: [attendance['employee_id']]);
                    final dailyHours = (empRows.isNotEmpty ? (empRows.first['daily_hours'] as int?) : null) ?? 8;
                    final standard = (dailyHours <= 0 ? 8 : dailyHours) * 60;
                    final normalMinutes = minutes > standard ? standard : minutes;
                    final overtimeMinutes = minutes > standard ? minutes - standard : 0;
                    await AppDatabase.update('attendance', {
                      'check_out': PersianUtils.formatTimeRaw(DateTime(2000, 1, 1, out.hour, out.minute)),
                      'work_minutes': normalMinutes,
                      'overtime_minutes': overtimeMinutes,
                      'break_minutes': breakMinutes,
                      'status': 'بسته',
                      'note': note,
                      'updated_at': nowIso,
                    }, where: 'id = ?', whereArgs: [attendance['id']]);
                    await AppDatabase.logAudit('attendance', attendance['id'] as String, 'check_out', '${minutes}m');
                    await NotificationEngine.sync();
                    if (c.mounted) {
                      Navigator.pop(c);
                      showAppSnack(context, 'خروج ثبت شد — ${PersianUtils.durationText(Duration(minutes: minutes))}');
                    }
                  },
                  icon: const Icon(Icons.check),
                  label: const Text('ثبت خروج'),
                ),
              ),
            ]),
          ),
        ),
      );
    }),
  );
}

int _workedMinutes(String inText, TimeOfDay out, int breakMinutes) {
  final inMin = PersianUtils.parseMinutes(inText);
  if (inMin == null) return 0;
  var outMin = out.hour * 60 + out.minute;
  if (outMin < inMin) outMin += 24 * 60; // شیفت شبانه
  return (outMin - inMin - breakMinutes).clamp(0, 24 * 60);
}

/// لیست سوابق (تکمیل‌شده)
class _AttendanceTile extends StatelessWidget {
  final Map<String, dynamic> attendance;
  final VoidCallback onChanged;
  const _AttendanceTile({required this.attendance, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: AppDatabase.query('employees', where: 'id = ?', whereArgs: [attendance['employee_id']]),
      builder: (c, snap) {
        final emp = (snap.data?.isNotEmpty ?? false) ? snap.data!.first : null;
        final minutes = (attendance['work_minutes'] as int?) ?? 0;
        final open = _isOpen(attendance);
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
                  '${PersianUtils.formatDate(DateTime.tryParse(attendance['date'] as String) ?? DateTime.now())} • '
                  '${PersianUtils.timeText(attendance['check_in'] as String?)} تا ${(attendance['check_out'] as String?)?.isNotEmpty == true ? PersianUtils.timeText(attendance['check_out'] as String) : 'ثبت نشده'}',
                  style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                ),
              ])),
              Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text(open ? 'باز' : PersianUtils.durationText(Duration(minutes: minutes)),
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: open ? AppColors.warning : null)),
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
  const CheckInScreen({super.key, this.edit});
  @override
  ConsumerState<CheckInScreen> createState() => _CheckInScreenState();
}

class _CheckInScreenState extends ConsumerState<CheckInScreen> {
  String? _employeeId;
  String? _projectId;
  /// کارکنانی که امروز برای همین پروژه ثبت شده‌اند — دیگر در فهرست نمی‌آیند
  Set<String> _registered = {};
  TimeOfDay _in = TimeOfDay.now();
  String _type = 'حضور';
  final _note = TextEditingController();
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final e = widget.edit;
    if (e != null) {
      _employeeId = e['employee_id'] as String?;
      _projectId = e['project_id'] as String?;
      final ciMin = PersianUtils.parseMinutes(e['check_in'] as String?);
      if (ciMin != null) {
        _in = TimeOfDay(hour: ciMin ~/ 60, minute: ciMin % 60);
      }
      _type = (e['type'] as String?) ?? _type;
      _note.text = (e['note'] as String?) ?? '';
    }
    if (_projectId != null) _loadRegistered();
  }

  Future<void> _loadRegistered() async {
    if (_projectId == null) {
      if (mounted) setState(() => _registered = {});
      return;
    }
    final today = DateTime.now().toIso8601String().substring(0, 10);
    final rows = await AppDatabase.query('attendance',
        where: 'date LIKE ? AND project_id = ?', whereArgs: ['$today%', _projectId]);
    if (!mounted) return;
    setState(() {
      _registered = rows
          .map((r) => r['employee_id'] as String? ?? '')
          .where((id) => id.isNotEmpty && id != _employeeId)
          .toSet();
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
        employees.when(
          data: (list) {
            final available = list
                .where((e) => e['status'] != 'غیرفعال' && !_registered.contains(e['id']))
                .toList();
            return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              DropdownButtonFormField<String>(
                value: _employeeId,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: 'کارمند *',
                  prefixIcon: const Icon(Icons.person),
                  helperText: available.isEmpty
                      ? 'همه کارکنان برای این پروژه امروز ثبت شده‌اند'
                      : (_registered.isEmpty ? null : '${PersianUtils.toFaNum(_registered.length)} نفر قبلاً برای این پروژه ثبت شده‌اند'),
                ),
                items: available.map((e) => DropdownMenuItem(
                      value: e['id'] as String,
                      child: Text('${e['first_name']} ${e['last_name']} — ${e['wage_type']}'),
                    )).toList(),
                onChanged: (v) => setState(() => _employeeId = v),
              ),
              if (available.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Row(children: [
                    const Icon(Icons.check_circle, size: 14, color: AppColors.success),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text('همه کارکنان فعال امروز برای این پروژه حضورشان ثبت شده است.',
                          style: TextStyle(fontSize: 10, color: AppColors.textMuted(Theme.of(context).brightness))),
                    ),
                  ]),
                ),
            ]);
          },
          loading: () => const LinearProgressIndicator(),
          error: (e, _) => Text('خطا در بارگذاری کارکنان: $e'),
        ),
        const SizedBox(height: 12),
        projects.when(
          data: (list) => DropdownButtonFormField<String>(
            value: _projectId,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'پروژه محل فعالیت *',
              prefixIcon: Icon(Icons.apartment),
              helperText: 'دستمزد این کارکرد به هزینه نیروی انسانی همین پروژه اضافه می‌شود',
            ),
            items: list.map((p) => DropdownMenuItem(value: p['id'] as String, child: Text(p['name'] as String))).toList(),
            onChanged: (v) {
              setState(() {
                _projectId = v;
                _employeeId = null;
              });
              _loadRegistered();
            },
          ),
          loading: () => const LinearProgressIndicator(),
          error: (e, _) => Text('خطا در بارگذاری پروژه‌ها: $e'),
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
        Text('ساعت به‌صورت خودکار روی زمان فعلی است؛ در صورت نیاز تغییر دهید.',
            style: TextStyle(fontSize: 10, color: Colors.grey.shade600)),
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
            label: Text(widget.edit == null ? 'ثبت ورود و باز نگه داشتن رکورد' : 'ذخیره تغییرات'),
          ),
        ),
      ]),
    );
  }

  Future<void> _save() async {
    if (_employeeId == null) {
      showAppSnack(context, 'کارمند را انتخاب کنید', isError: true);
      return;
    }
    if (_projectId == null) {
      showAppSnack(context, 'پروژه محل فعالیت را انتخاب کنید', isError: true);
      return;
    }
    setState(() => _saving = true);
    try {
      final now = DateTime.now().toIso8601String();
      final today = now.substring(0, 10);
      final timeText = PersianUtils.formatTimeRaw(DateTime(2000, 1, 1, _in.hour, _in.minute));

      // جلوگیری از دو رکورد باز برای یک کارمند
      final openRows = await AppDatabase.query('attendance',
          where: "employee_id = ? AND (status = 'باز' OR check_out IS NULL OR check_out = '')", whereArgs: [_employeeId]);
      if (widget.edit == null && openRows.isNotEmpty) {
        showAppSnack(context, 'برای این کارمند یک رکورد باز وجود دارد؛ ابتدا خروج ثبت کنید', isError: true);
        return;
      }

      if (widget.edit != null) {
        await AppDatabase.update('attendance', {
          'employee_id': _employeeId,
          'project_id': _projectId,
          'check_in': timeText,
          'type': _type,
          'note': _note.text,
          'updated_at': now,
        }, where: 'id = ?', whereArgs: [widget.edit!['id']]);
        await AppDatabase.logAudit('attendance', widget.edit!['id'] as String, 'update', timeText);
      } else {
        await AppDatabase.insert('attendance', {
          'id': uid('att'),
          'employee_id': _employeeId,
          'project_id': _projectId,
          'date': '${today}T00:00:00.000',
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
        await AppDatabase.logAudit('attendance', null, 'check_in', '$timeText');
      }
      await NotificationEngine.sync();
      ref.invalidate(attendanceProvider);
      ref.invalidate(accountingProvider);
      if (mounted) {
        showAppSnack(context, widget.edit == null ? 'ورود ثبت شد — رکورد باز است' : 'به‌روزرسانی شد');
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) showAppSnack(context, 'خطا: $e', isError: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
}
