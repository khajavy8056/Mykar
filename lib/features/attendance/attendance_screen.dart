import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/database/app_database.dart';
import '../../core/accounting/accounting_repository.dart';
import '../../core/providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/persian_utils.dart';
import '../../core/widgets/common_widgets.dart';

class AttendanceScreen extends ConsumerStatefulWidget {
  const AttendanceScreen({super.key});
  @override
  ConsumerState<AttendanceScreen> createState() => _AttendanceScreenState();
}

class _AttendanceScreenState extends ConsumerState<AttendanceScreen> {
  @override
  Widget build(BuildContext context) {
    final atts = ref.watch(attendanceProvider);
    final today = DateTime.now().toIso8601String().substring(0, 10);

    return Scaffold(
      appBar: AppBar(title: const Text('حضور و غیاب')),
      body: atts.when(
        data: (list) {
          final todayList = list.where((a) => (a['date'] as String).substring(0, 10) == today).toList();
          return ListView(padding: const EdgeInsets.all(16), children: [
            Row(children: [
              Expanded(child: StatCard(title: 'حاضر امروز', value: PersianUtils.toFaNum(todayList.where((a) => a['type'] == 'حضور').length), icon: Icons.check_circle, color: AppColors.success)),
              const SizedBox(width: 10),
              Expanded(child: StatCard(title: 'کل رکوردها', value: PersianUtils.toFaNum(list.length), icon: Icons.history, color: AppColors.primary)),
            ]),
            const SizedBox(height: 16),
            const Text('رکوردهای امروز', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            if (todayList.isEmpty) const EmptyState(icon: Icons.schedule, message: 'امروز کارکردی ثبت نشده است'),
            ...todayList.map((a) => _AttendanceTile(attendance: a, onChanged: () => ref.invalidate(attendanceProvider))),
            const SizedBox(height: 16),
            const Text('سوابق اخیر', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            ...list.where((a) => (a['date'] as String).substring(0, 10) != today).take(30).map((a) => _AttendanceTile(attendance: a, onChanged: () => ref.invalidate(attendanceProvider))),
            if (list.isEmpty) const EmptyState(icon: Icons.event_note, message: 'هنوز کارکردی ثبت نشده است'),
          ]);
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('خطا: $e')),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          await Navigator.push(context, MaterialPageRoute(builder: (_) => const AttendanceFormScreen()));
          ref.invalidate(attendanceProvider);
        },
        icon: const Icon(Icons.add_alarm),
        label: const Text('ثبت ورود/خروج'),
      ),
    );
  }
}

class _AttendanceTile extends StatelessWidget {
  final Map<String, dynamic> attendance;
  final VoidCallback onChanged;
  const _AttendanceTile({required this.attendance, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: AppDatabase.query('employees', where: 'id = ?', whereArgs: [attendance['employee_id']]),
      builder: (c, snap) {
        final emp = snap.data?.isNotEmpty == true ? snap.data!.first : null;
        final minutes = ((attendance['work_minutes'] as int?) ?? 0);
        final overtime = ((attendance['overtime_minutes'] as int?) ?? 0);
        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: GlassCard(padding: const EdgeInsets.all(12), child: Row(children: [
            CircleAvatar(backgroundColor: AppColors.secondary.withOpacity(0.12), child: Icon(attendance['type'] == 'حضور' ? Icons.check : Icons.event_busy, color: AppColors.secondary, size: 18)),
            const SizedBox(width: 10),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(emp != null ? '${emp['first_name']} ${emp['last_name']}' : 'کارمند', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
              Text('${PersianUtils.formatDate(DateTime.parse(attendance['date'] as String))} • ${attendance['check_in'] ?? '-'} تا ${attendance['check_out'] ?? '-'}', style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
            ])),
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text(PersianUtils.durationText(Duration(minutes: minutes)), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
              if (overtime > 0) Text('اضافه: ${PersianUtils.durationText(Duration(minutes: overtime))}', style: const TextStyle(fontSize: 10, color: AppColors.accent)),
            ]),
            IconButton(icon: const Icon(Icons.delete_outline, size: 18), onPressed: () async {
              final ok = await showConfirmDialog(context, 'حذف رکورد', 'این رکورد کارکرد حذف شود؟ در تاریخچه ثبت می‌شود.');
              if (ok) {
                await AppDatabase.delete('attendance', where: 'id = ?', whereArgs: [attendance['id']]);
                await AppDatabase.logAudit('attendance', attendance['id'] as String, 'delete', null);
                onChanged();
              }
            }),
          ])),
        );
      },
    );
  }
}

class AttendanceFormScreen extends ConsumerStatefulWidget {
  const AttendanceFormScreen({super.key});
  @override
  ConsumerState<AttendanceFormScreen> createState() => _AttendanceFormScreenState();
}

class _AttendanceFormScreenState extends ConsumerState<AttendanceFormScreen> {
  String? _employeeId;
  String? _projectId;
  TimeOfDay _in = TimeOfDay.now();
  TimeOfDay? _out;
  int _breakMinutes = 30;
  int _overtime = 0;
  String _type = 'حضور';
  final _note = TextEditingController();
  bool _saving = false;

  @override
  Widget build(BuildContext context) {
    final employees = ref.watch(employeesProvider);
    final projects = ref.watch(projectsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('ثبت ورود و خروج')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        employees.when(
          data: (list) => DropdownButtonFormField<String>(
            value: _employeeId,
            decoration: const InputDecoration(labelText: 'کارمند *', prefixIcon: Icon(Icons.person)),
            items: list.map((e) => DropdownMenuItem(value: e['id'] as String, child: Text('${e['first_name']} ${e['last_name']}'))).toList(),
            onChanged: (v) => setState(() => _employeeId = v),
          ),
          loading: () => const LinearProgressIndicator(),
          error: (_, __) => const SizedBox.shrink(),
        ),
        const SizedBox(height: 12),
        projects.when(
          data: (list) => DropdownButtonFormField<String>(
            value: _projectId,
            decoration: const InputDecoration(labelText: 'پروژه', prefixIcon: Icon(Icons.apartment)),
            items: [const DropdownMenuItem(value: null, child: Text('بدون پروژه')), ...list.map((p) => DropdownMenuItem(value: p['id'] as String, child: Text(p['name'] as String)))],
            onChanged: (v) => setState(() => _projectId = v),
          ),
          loading: () => const LinearProgressIndicator(),
          error: (_, __) => const SizedBox.shrink(),
        ),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: _timeCard('ساعت ورود', _in, (t) => setState(() => _in = t))),
          const SizedBox(width: 10),
          Expanded(child: _timeCard('ساعت خروج', _out, (t) => setState(() => _out = t))),
        ]),
        const SizedBox(height: 12),
        Text('استراحت: ${PersianUtils.toFaNum(_breakMinutes)} دقیقه'),
        Slider(value: _breakMinutes.toDouble(), max: 120, divisions: 24, label: '$_breakMinutes', onChanged: (v) => setState(() => _breakMinutes = v.round())),
        Text('اضافه‌کاری: ${PersianUtils.toFaNum(_overtime)} دقیقه'),
        Slider(value: _overtime.toDouble(), max: 300, divisions: 20, label: '$_overtime', onChanged: (v) => setState(() => _overtime = v.round())),
        DropdownButtonFormField<String>(
          value: _type,
          decoration: const InputDecoration(labelText: 'نوع کارکرد'),
          items: ['حضور', 'مرخصی', 'غیبت', 'مأموریت'].map((t) => DropdownMenuItem(value: t, child: Text(t))).toList(),
          onChanged: (v) => setState(() => _type = v ?? _type),
        ),
        const SizedBox(height: 12),
        TextField(controller: _note, decoration: const InputDecoration(labelText: 'توضیحات')),
        const SizedBox(height: 12),
        if (_out != null)
          GlassCard(child: Text('محاسبه: ${PersianUtils.durationText(_calcDuration())}', style: const TextStyle(fontWeight: FontWeight.bold))),
        const SizedBox(height: 16),
        SizedBox(height: 50, child: ElevatedButton(onPressed: _saving ? null : _save, child: _saving ? const CircularProgressIndicator(color: Colors.white) : const Text('ثبت کارکرد'))),
      ]),
    );
  }

  Duration _calcDuration() {
    if (_out == null) return Duration.zero;
    final inMin = _in.hour * 60 + _in.minute;
    var outMin = _out!.hour * 60 + _out!.minute;
    if (outMin < inMin) outMin += 24 * 60;
    return Duration(minutes: (outMin - inMin - _breakMinutes).clamp(0, 24 * 60));
  }

  Widget _timeCard(String label, TimeOfDay? t, ValueChanged<TimeOfDay> onPick) {
    return GlassCard(
      onTap: () async {
        final picked = await showTimePicker(context: context, initialTime: t ?? TimeOfDay.now());
        if (picked != null) onPick(picked);
      },
      padding: const EdgeInsets.all(14),
      child: Column(children: [
        Text(label, style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
        const SizedBox(height: 4),
        Text(t == null ? 'انتخاب' : PersianUtils.toFa('${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}'), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
      ]),
    );
  }

  Future<void> _save() async {
    if (_employeeId == null) { showAppSnack(context, 'کارمند را انتخاب کنید', isError: true); return; }
    if (_out == null) { showAppSnack(context, 'ساعت خروج را وارد کنید', isError: true); return; }
    // بررسی هم‌پوشانی
    final existing = await AppDatabase.query('attendance', where: 'employee_id = ?', whereArgs: [_employeeId]);
    final today = DateTime.now().toIso8601String().substring(0, 10);
    final newIn = _in.hour * 60 + _in.minute;
    var newOut = _out!.hour * 60 + _out!.minute;
    if (newOut < newIn) newOut += 24 * 60;
    for (final e in existing) {
      if ((e['date'] as String).substring(0, 10) != today) continue;
      final ci = e['check_in'] as String?;
      final co = e['check_out'] as String?;
      if (ci == null || co == null) continue;
      final p = ci.split(':');
      final q = co.split(':');
      final ei = int.parse(p[0]) * 60 + int.parse(p[1]);
      final eo = int.parse(q[0]) * 60 + int.parse(q[1]);
      if (newIn < eo && ei < newOut) {
        final ok = await showConfirmDialog(context, 'هم‌پوشانی زمانی', 'این بازه با رکورد دیگری برای همین کارمند هم‌پوشانی دارد. ادامه می‌دهید؟');
        if (!ok) return;
        break;
      }
    }
    setState(() => _saving = true);
    try {
      final now = DateTime.now().toIso8601String();
      final dur = _calcDuration();
      await AppDatabase.insert('attendance', {
        'id': uid('att'), 'employee_id': _employeeId, 'project_id': _projectId,
        'date': '${today}T00:00:00.000', 'check_in': PersianUtils.formatTime(DateTime(2000, 1, 1, _in.hour, _in.minute)),
        'check_out': PersianUtils.formatTime(DateTime(2000, 1, 1, _out!.hour, _out!.minute)),
        'break_minutes': _breakMinutes, 'work_minutes': dur.inMinutes, 'overtime_minutes': _overtime,
        'type': _type, 'note': _note.text, 'created_at': now, 'updated_at': now,
      });
      await AppDatabase.logAudit('attendance', null, 'create', _type);
      ref.invalidate(accountingProvider);
      if (mounted) { showAppSnack(context, 'کارکرد ثبت شد'); Navigator.pop(context); }
    } catch (e) {
      if (mounted) showAppSnack(context, 'خطا: $e', isError: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
}
