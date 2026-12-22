import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/database/app_database.dart';
import '../../core/providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/persian_utils.dart';
import '../../core/widgets/common_widgets.dart';

class EmployeesScreen extends ConsumerStatefulWidget {
  const EmployeesScreen({super.key});
  @override
  ConsumerState<EmployeesScreen> createState() => _EmployeesScreenState();
}

class _EmployeesScreenState extends ConsumerState<EmployeesScreen> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final employees = ref.watch(employeesProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('کارکنان')),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: TextField(decoration: const InputDecoration(hintText: 'جستجوی کارمند...', prefixIcon: const Icon(Icons.search)), onChanged: (v) => setState(() => _query = v)),
        ),
        Expanded(child: employees.when(
          data: (list) {
            final filtered = list.where((e) => _query.isEmpty || '${e['first_name']} ${e['last_name']}'.contains(_query) || ((e['specialty'] as String?) ?? '').contains(_query) || ((e['mobile'] as String?) ?? '').contains(_query)).toList();
            if (filtered.isEmpty) return EmptyState(icon: Icons.groups, message: 'کارمندی یافت نشد', actionLabel: 'کارمند جدید', onAction: () => _openForm(context));
            return ListView.builder(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: filtered.length,
              itemBuilder: (c, i) {
                final e = filtered[i];
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: GlassCard(
                    onTap: () async {
                      await Navigator.push(context, MaterialPageRoute(builder: (_) => EmployeeDetailScreen(employeeId: e['id'] as String)));
                      ref.invalidate(employeesProvider);
                    },
                    padding: const EdgeInsets.all(12),
                    child: Row(children: [
                      CircleAvatar(radius: 24, backgroundColor: AppColors.secondary.withOpacity(0.15), child: Text('${(e['first_name'] as String).isNotEmpty ? (e['first_name'] as String)[0] : ''}', style: const TextStyle(color: AppColors.secondary, fontWeight: FontWeight.bold, fontSize: 18))),
                      const SizedBox(width: 12),
                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Row(children: [
                          Expanded(child: Text('${e['first_name']} ${e['last_name']}', style: const TextStyle(fontWeight: FontWeight.bold))),
                          StatusBadge(status: e['status'] as String, color: e['status'] == 'فعال' ? AppColors.success : Colors.grey),
                        ]),
                        const SizedBox(height: 2),
                        Text('${e['specialty'] ?? 'بدون تخصص'} • ${e['wage_type']} • ${PersianUtils.formatMoneyToman(e['wage_rate'] as int? ?? 0)}', style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
                        if ((e['mobile'] as String?)?.isNotEmpty == true) Text(PersianUtils.toFa(e['mobile'] as String), style: TextStyle(fontSize: 11, color: Colors.grey.shade500)),
                      ])),
                    ]),
                  ),
                );
              },
            );
          },
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(child: Text('خطا: $e')),
        )),
      ]),
      floatingActionButton: FloatingActionButton.extended(onPressed: () => _openForm(context), icon: const Icon(Icons.person_add), label: const Text('کارمند جدید')),
    );
  }

  Future<void> _openForm(BuildContext context) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => const EmployeeFormScreen()));
    ref.invalidate(employeesProvider);
  }
}

class EmployeeFormScreen extends StatefulWidget {
  final Map<String, dynamic>? existing;
  const EmployeeFormScreen({super.key, this.existing});
  @override
  State<EmployeeFormScreen> createState() => _EmployeeFormScreenState();
}

class _EmployeeFormScreenState extends State<EmployeeFormScreen> {
  final _first = TextEditingController();
  final _last = TextEditingController();
  final _mobile = TextEditingController();
  final _national = TextEditingController();
  final _specialty = TextEditingController();
  final _position = TextEditingController();
  final _rate = TextEditingController();
  final _bank = TextEditingController();
  final _desc = TextEditingController();
  String _wageType = 'روزانه';
  String _status = 'فعال';

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    if (e != null) {
      _first.text = e['first_name'] ?? '';
      _last.text = e['last_name'] ?? '';
      _mobile.text = e['mobile'] ?? '';
      _national.text = e['national_code'] ?? '';
      _specialty.text = e['specialty'] ?? '';
      _position.text = e['position'] ?? '';
      _rate.text = (e['wage_rate'] ?? 0).toString();
      _bank.text = e['bank_info'] ?? '';
      _desc.text = e['description'] ?? '';
      _wageType = e['wage_type'] ?? _wageType;
      _status = e['status'] ?? _status;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.existing == null ? 'کارمند جدید' : 'ویرایش کارمند')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Row(children: [Expanded(child: TextField(controller: _first, decoration: const InputDecoration(labelText: 'نام *'))), const SizedBox(width: 12), Expanded(child: TextField(controller: _last, decoration: const InputDecoration(labelText: 'نام خانوادگی *')))]),
        const SizedBox(height: 12),
        TextField(controller: _mobile, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'شماره موبایل')),
        const SizedBox(height: 12),
        TextField(controller: _national, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'کد ملی')),
        const SizedBox(height: 12),
        Row(children: [Expanded(child: TextField(controller: _specialty, decoration: const InputDecoration(labelText: 'تخصص'))), const SizedBox(width: 12), Expanded(child: TextField(controller: _position, decoration: const InputDecoration(labelText: 'سمت')))]),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          value: _wageType,
          decoration: const InputDecoration(labelText: 'نوع دستمزد'),
          items: ['ساعتی', 'روزانه', 'ماهانه', 'پروژه‌ای'].map((t) => DropdownMenuItem(value: t, child: Text(t))).toList(),
          onChanged: (v) => setState(() => _wageType = v ?? _wageType),
        ),
        const SizedBox(height: 12),
        TextField(controller: _rate, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: 'نرخ دستمزد (تومان) *', helperText: 'تغییر نرخ، سوابق گذشته را تغییر نمی‌دهد')),
        const SizedBox(height: 12),
        TextField(controller: _bank, decoration: const InputDecoration(labelText: 'اطلاعات حساب بانکی')),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          value: _status,
          decoration: const InputDecoration(labelText: 'وضعیت همکاری'),
          items: ['فعال', 'غیرفعال', 'پایان همکاری'].map((t) => DropdownMenuItem(value: t, child: Text(t))).toList(),
          onChanged: (v) => setState(() => _status = v ?? _status),
        ),
        const SizedBox(height: 12),
        TextField(controller: _desc, maxLines: 3, decoration: const InputDecoration(labelText: 'توضیحات')),
        const SizedBox(height: 20),
        SizedBox(height: 50, child: ElevatedButton(onPressed: _save, child: const Text('ذخیره کارمند'))),
      ]),
    );
  }

  Future<void> _save() async {
    if (_first.text.trim().isEmpty || _last.text.trim().isEmpty) { showAppSnack(context, 'نام و نام خانوادگی الزامی است', isError: true); return; }
    final now = DateTime.now().toIso8601String();
    final rate = int.tryParse(_rate.text.replaceAll(',', '')) ?? 0;
    final data = {
      'first_name': _first.text.trim(), 'last_name': _last.text.trim(), 'mobile': _mobile.text.trim(),
      'national_code': _national.text.trim(), 'specialty': _specialty.text.trim(), 'position': _position.text.trim(),
      'wage_type': _wageType, 'wage_rate': rate, 'bank_info': _bank.text.trim(), 'description': _desc.text.trim(),
      'status': _status, 'updated_at': now,
    };
    try {
      if (widget.existing == null) {
        final id = uid('emp');
        await AppDatabase.insert('employees', {...data, 'id': id, 'created_at': now, 'hire_date': now});
        // نرخ اولیه در تاریخچه
        await AppDatabase.insert('employee_rates', {'id': uid('rate'), 'employee_id': id, 'amount': rate, 'wage_type': _wageType, 'valid_from': now, 'created_at': now});
        await AppDatabase.logAudit('employee', id, 'create', '${_first.text} ${_last.text}');
      } else {
        final oldRate = widget.existing!['wage_rate'] as int? ?? 0;
        await AppDatabase.update('employees', data, where: 'id = ?', whereArgs: [widget.existing!['id']]);
        if (oldRate != rate) {
          // بستن نرخ قبلی و ثبت نرخ جدید — سوابق گذشته دست‌نخورده
          await AppDatabase.update('employee_rates', {'valid_to': now}, where: 'employee_id = ? AND valid_to IS NULL', whereArgs: [widget.existing!['id']]);
          await AppDatabase.insert('employee_rates', {'id': uid('rate'), 'employee_id': widget.existing!['id'], 'amount': rate, 'wage_type': _wageType, 'valid_from': now, 'created_at': now});
          await AppDatabase.logAudit('employee_rate', widget.existing!['id'] as String, 'change', '$oldRate -> $rate');
        }
        await AppDatabase.update('employees', data, where: 'id = ?', whereArgs: [widget.existing!['id']]);
      }
      if (mounted) { showAppSnack(context, 'کارمند ذخیره شد'); Navigator.pop(context); }
    } catch (e) {
      if (mounted) showAppSnack(context, 'خطا: $e', isError: true);
    }
  }
}

class EmployeeDetailScreen extends ConsumerStatefulWidget {
  final String employeeId;
  const EmployeeDetailScreen({super.key, required this.employeeId});
  @override
  ConsumerState<EmployeeDetailScreen> createState() => _EmployeeDetailScreenState();
}

class _EmployeeDetailScreenState extends ConsumerState<EmployeeDetailScreen> {
  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: AppDatabase.query('employees', where: 'id = ?', whereArgs: [widget.employeeId]),
      builder: (c, snap) {
        if (!snap.hasData) return const Scaffold(body: Center(child: CircularProgressIndicator()));
        if (snap.data!.isEmpty) return const Scaffold(body: Center(child: Text('کارمند یافت نشد')));
        final e = snap.data!.first;
        return Scaffold(
          appBar: AppBar(title: Text('${e['first_name']} ${e['last_name']}'), actions: [
            IconButton(icon: const Icon(Icons.edit), onPressed: () async {
              await Navigator.push(context, MaterialPageRoute(builder: (_) => EmployeeFormScreen(existing: e)));
              setState(() {});
            }),
          ]),
          body: ListView(padding: const EdgeInsets.all(16), children: [
            GlassCard(gradient: AppColors.primaryGradient, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${e['first_name']} ${e['last_name']}', style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold)),
              Text('${e['specialty'] ?? '-'} • ${e['position'] ?? '-'}', style: const TextStyle(color: Colors.white70)),
              const SizedBox(height: 8),
              Text('${e['wage_type']} — ${PersianUtils.formatMoneyToman(e['wage_rate'] as int? ?? 0)}', style: const TextStyle(color: Colors.white)),
              Text('موبایل: ${PersianUtils.toFa((e['mobile'] as String?) ?? '-')}', style: const TextStyle(color: Colors.white70, fontSize: 12)),
            ])),
            const SizedBox(height: 16),
            _BalanceCard(employeeId: widget.employeeId, wageRate: e['wage_rate'] as int? ?? 0),
            const SizedBox(height: 16),
            const Text('تاریخچه نرخ دستمزد', style: TextStyle(fontWeight: FontWeight.bold)),
            SizedBox(height: 8),
            FutureBuilder<List<Map<String, dynamic>>>(
              future: AppDatabase.query('employee_rates', where: 'employee_id = ?', whereArgs: [widget.employeeId], orderBy: 'valid_from DESC'),
              builder: (c2, s2) {
                if (!s2.hasData) return const LinearProgressIndicator();
                return Column(children: s2.data!.map((r) => ListTile(
                  dense: true,
                  leading: const Icon(Icons.trending_up, size: 18, color: AppColors.secondary),
                  title: Text(PersianUtils.formatMoneyToman(r['amount'] as int? ?? 0), style: const TextStyle(fontSize: 13)),
                  subtitle: Text('${(r['wage_type'])} • از ${PersianUtils.formatDate(DateTime.tryParse(r['valid_from'] as String) ?? DateTime.now())}${r['valid_to'] != null ? " تا ${PersianUtils.formatDate(DateTime.tryParse(r['valid_to'] as String) ?? DateTime.now())}" : " (جاری)"}', style: const TextStyle(fontSize: 11)),
                )).toList());
              },
            ),
            const SizedBox(height: 16),
            const Text('تخصیص به پروژه', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            _Assignments(employeeId: widget.employeeId),
          ]),
        );
      },
    );
  }
}

class _BalanceCard extends StatelessWidget {
  final String employeeId;
  final int wageRate;
  const _BalanceCard({required this.employeeId, required this.wageRate});

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<({int earned, int paid})>(
      future: _calc(),
      builder: (c, snap) {
        final earned = snap.data?.earned ?? 0;
        final paid = snap.data?.paid ?? 0;
        final balance = earned - paid;
        return GlassCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('مانده حساب کارمند', style: TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            _cell('دستمزد قطعی', PersianUtils.formatMoney(earned)),
            _cell('پرداختی', PersianUtils.formatMoney(paid)),
            _cell('مانده', PersianUtils.formatMoney(balance.abs()), color: balance > 0 ? AppColors.success : (balance < 0 ? AppColors.danger : Colors.grey)),
          ]),
          const SizedBox(height: 8),
          Text(
            balance > 0 ? 'مجموعه به کارمند بدهکار است' : (balance < 0 ? 'کارمند اضافه‌پرداخت دریافت کرده (مجموعه طلبکار)' : 'حساب تسویه است'),
            style: TextStyle(fontSize: 12, color: balance > 0 ? AppColors.success : (balance < 0 ? AppColors.danger : Colors.grey.shade600)),
          ),
        ]));
      },
    );
  }

  Future<({int earned, int paid})> _calc() async {
    final atts = await AppDatabase.query('attendance', where: 'employee_id = ?', whereArgs: [employeeId]);
    var minutes = 0;
    for (final a in atts) {
      minutes += ((a['work_minutes'] as int?) ?? 0) + ((a['overtime_minutes'] as int?) ?? 0);
    }
    final earned = ((minutes / 60.0) * wageRate).round();
    final pays = await AppDatabase.query('salary_payments', where: 'employee_id = ?', whereArgs: [employeeId]);
    var paid = 0;
    for (final p in pays) paid += (p['amount'] as int?) ?? 0;
    return (earned: earned, paid: paid);
  }

  Widget _cell(String t, String v, {Color? color}) => Column(children: [Text(t, style: TextStyle(fontSize: 11, color: Colors.grey.shade600)), Text(v, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: color))]);
}

class _Assignments extends StatelessWidget {
  final String employeeId;
  const _Assignments({required this.employeeId});

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: AppDatabase.query('project_assignments', where: 'employee_id = ?', whereArgs: [employeeId]),
      builder: (c, snap) {
        return Column(children: [
          if (snap.hasData)
            ...snap.data!.map((a) => ListTile(
              dense: true,
              leading: const Icon(Icons.apartment, size: 18, color: AppColors.primary),
              title: Text((a['role'] as String?) ?? 'نیروی پروژه'),
              subtitle: Text('${PersianUtils.formatDate(DateTime.tryParse(a['created_at'] as String) ?? DateTime.now())}'),
            )),
          OutlinedButton.icon(
            onPressed: () => _showAssign(context),
            icon: const Icon(Icons.add),
            label: const Text('افزودن تخصیص'),
          ),
        ]);
      },
    );
  }

  void _showAssign(BuildContext context) async {
    final projects = await AppDatabase.query('projects');
    if (!context.mounted) return;
    String? projectId;
    final role = TextEditingController();
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (c) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(c).viewInsets.bottom),
        child: StatefulBuilder(builder: (c, setState) => Padding(
          padding: const EdgeInsets.all(16),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Text('تخصیص به پروژه', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: projectId,
              decoration: const InputDecoration(labelText: 'پروژه'),
              items: projects.map((p) => DropdownMenuItem(value: p['id'] as String, child: Text(p['name'] as String))).toList(),
              onChanged: (v) => setState(() => projectId = v),
            ),
            const SizedBox(height: 12),
            TextField(controller: role, decoration: const InputDecoration(labelText: 'سمت / وظیفه')),
            const SizedBox(height: 12),
            SizedBox(width: double.infinity, height: 46, child: ElevatedButton(onPressed: () async {
              if (projectId == null) return;
              await AppDatabase.insert('project_assignments', {'id': uid('asg'), 'employee_id': employeeId, 'project_id': projectId, 'role': role.text, 'created_at': DateTime.now().toIso8601String()});
              if (c.mounted) Navigator.pop(c);
            }, child: const Text('ثبت تخصیص'))),
          ]),
        )),
      ),
    );
  }
}
