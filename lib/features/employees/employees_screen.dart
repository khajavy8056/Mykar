import '../../core/utils/money_input.dart';
import '../../core/utils/error_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/accounting/accounting_repository.dart';
import '../../core/media/photo_service.dart';
import '../../core/database/app_database.dart';
import '../../core/help/help_content.dart';
import '../../core/help/help_widgets.dart';
import '../../core/providers.dart';
import '../../core/settings/money_visibility.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/decor.dart';
import '../../core/widgets/employee_adjustment.dart';
import '../attendance/attendance_screen.dart';
import '../finance/transaction_form_screen.dart';
import 'salary_payment_sheet.dart';
import '../../core/utils/list_ordering.dart';
import '../../core/utils/smart_search.dart';
import '../../core/utils/persian_utils.dart';
import '../../core/widgets/common_widgets.dart';
import '../../core/database/entity_deletion.dart';
import '../../core/widgets/entity_delete_sheet.dart';
import '../../core/widgets/quick_actions.dart';
import 'employee_profile.dart';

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
    return MoneyScope(child: Scaffold(
      appBar: AppBar(title: const Text('کارکنان'), actions: const [SectionHelpButton(sectionId: 'employees'), MoneyVisibilityButton()]),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: TextField(decoration: const InputDecoration(hintText: 'جستجوی کارمند...', prefixIcon: const Icon(Icons.search)), onChanged: (v) => setState(() => _query = v)),
        ),
        Expanded(child: employees.when(
          data: (list) {
            final q = _query.trim();
            final matched = list.where((e) => SmartSearch.anyField(
                  [e['first_name'], e['last_name'], e['specialty'], e['position'], e['mobile'], e['national_id']],
                  q,
                ));
            // غیرفعال / پایان همکاری: انتهای فهرست و خاکستری
            final filtered = ListOrdering.sortByRank(
              matched,
              (e) => ListOrdering.employeeRank(e['status'] as String?),
            );
            if (filtered.isEmpty) return EmptyState(icon: Icons.groups, message: 'کارمندی یافت نشد', actionLabel: 'کارمند جدید', onAction: () => _openForm(context));
            return ListView.builder(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: filtered.length,
              itemBuilder: (c, i) {
                final e = filtered[i];
                final inactive = ListOrdering.employeeRank(e['status'] as String?) > 0;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Opacity(
                    opacity: inactive ? 0.6 : 1,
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
                        MoneyValue(e['wage_rate'] as int? ?? 0, withToman: true, prefix: '${e['specialty'] ?? 'بدون تخصص'} • ${e['wage_type']} • ', style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
                        if ((e['mobile'] as String?)?.isNotEmpty == true) Text(PersianUtils.toFa(e['mobile'] as String), style: TextStyle(fontSize: 11, color: Colors.grey.shade500)),
                      ])),
                    ]),
                    ),
                  ),
                );
              },
            );
          },
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(child: Text(friendlyError(e))),
        )),
      ]),
      floatingActionButton: FloatingActionButton.extended(onPressed: () => _openForm(context), icon: const Icon(Icons.person_add), label: const Text('کارمند جدید')),
    ));
  }

  Future<void> _openForm(BuildContext context) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => const EmployeeFormScreen()));
    ref.invalidate(employeesProvider);
  }
}

String _normalizeWageType(String? raw) {
  if (raw != null && raw.contains('ساعت')) return 'ساعتی';
  return 'روزمزد';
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
  final _overtimeRate = TextEditingController();
  final _dailyHours = TextEditingController(text: '8');
  String _wageType = 'روزمزد';
  String _status = 'فعال';
  String? _avatarKey;
  String? _colorKey;
  bool _pickingPhoto = false;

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
      _rate.text = moneyFieldText(e['wage_rate']);
      _bank.text = e['bank_info'] ?? '';
      _desc.text = e['description'] ?? '';
      _wageType = _normalizeWageType(e['wage_type'] as String?);
      _overtimeRate.text = ((e['overtime_rate'] as int?) ?? 0) > 0 ? moneyFieldText(e['overtime_rate']) : '';
      _dailyHours.text = '${(e['daily_hours'] as int?) ?? 8}';
      _status = e['status'] ?? _status;
      _avatarKey = e['avatar_key'] as String?;
      _colorKey = e['color_key'] as String?;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.existing == null ? 'کارمند جدید' : 'ویرایش کارمند'),
        actions: const [SectionHelpButton(sectionId: 'employees')],
      ),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        GlassCard(
          child: Row(children: [
            GestureDetector(
              onTap: _pickAvatar,
              child: Stack(alignment: Alignment.bottomLeft, children: [
                EmployeeAvatar(assetKey: _avatarKey, name: _first.text.isEmpty ? 'کارمند' : _first.text, size: 64),
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: const BoxDecoration(color: AppColors.primary, shape: BoxShape.circle),
                  child: const Icon(Icons.edit, size: 12, color: Colors.white),
                ),
              ]),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('تصویر پروفایل', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                Text(
                  _pickingPhoto ? 'در حال آماده‌سازی تصویر…' : 'با دوربین یا گالری عکس واقعی بگیرید — یا ضربه بزنید',
                  style: TextStyle(fontSize: 11, color: AppColors.textMuted(Theme.of(context).brightness)),
                ),
                const SizedBox(height: 6),
                Wrap(spacing: 6, children: Decor.palette.map((c) {
                  final active = _colorKey == Decor.colorKey(c);
                  return GestureDetector(
                    onTap: () => setState(() => _colorKey = Decor.colorKey(c)),
                    child: Container(
                      width: 22,
                      height: 22,
                      decoration: BoxDecoration(
                        color: c,
                        shape: BoxShape.circle,
                        border: Border.all(color: active ? Colors.white : Colors.transparent, width: 2),
                        boxShadow: [BoxShadow(color: c.withOpacity(0.4), blurRadius: 6, offset: const Offset(0, 2))],
                      ),
                    ),
                  );
                }).toList()),
              ]),
            ),
          ]),
        ),
        const SizedBox(height: 12),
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
          decoration: const InputDecoration(labelText: 'نوع دستمزد', suffixIcon: FieldHelpIcon(content: HelpBook.wageType)),
          items: const [
            DropdownMenuItem(value: 'ساعتی', child: Text('ساعتی — بر اساس ساعات واقعی')),
            DropdownMenuItem(value: 'روزمزد', child: Text('روزمزد — روز کاری ۸ ساعت')),
          ],
          onChanged: (v) => setState(() => _wageType = v ?? _wageType),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _rate,
          keyboardType: TextInputType.number, inputFormatters: const [MoneyInputFormatter()],
          decoration: InputDecoration(
            labelText: _wageType == 'ساعتی' ? 'نرخ هر ساعت (تومان) *' : 'دستمزد روزانه (تومان) *',
            suffixIcon: const FieldHelpIcon(content: HelpBook.contractRate),
            helperText: 'تغییر نرخ، سوابق گذشته را تغییر نمی‌دهد',
          ),
        ),
        if (_wageType == 'روزمزد') ...[
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
              child: TextField(
                controller: _dailyHours,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'ساعات استاندارد روز', helperText: 'پیش‌فرض ۸ ساعت', suffixIcon: FieldHelpIcon(content: HelpBook.dailyHours)),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextField(
                controller: _overtimeRate,
                keyboardType: TextInputType.number, inputFormatters: const [MoneyInputFormatter()],
                decoration: const InputDecoration(
                  labelText: 'نرخ اضافه‌کاری (ساعتی)',
                  helperText: 'خالی = ۱.۴ برابر نرخ عادی',
                  suffixIcon: FieldHelpIcon(content: HelpBook.overtimeRate),
                ),
              ),
            ),
          ]),
        ],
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

  Future<void> _pickAvatar() async {
    final choice = await showPhotoSourceSheet(context, title: 'تصویر پروفایل کارمند');
    if (!mounted || choice == null) return;
    if (choice == 'remove') {
      await PhotoService.deleteKey(_avatarKey);
      setState(() => _avatarKey = null);
      return;
    }
    if (choice == 'gallery' || choice == 'camera') {
      setState(() => _pickingPhoto = true);
      final key = await PhotoService.pick(folder: 'employees', fromCamera: choice == 'camera');
      if (!mounted) return;
      setState(() {
        _pickingPhoto = false;
        if (key != null) _avatarKey = key;
      });
      if (key == null) showAppSnack(context, 'تصویری انتخاب نشد', isError: true);
      return;
    }
    // تصاویر پیش‌فرض آمادهٔ برنامه
    if (!mounted) return;
    await showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (c) => AvatarPickerSheet(selected: _avatarKey, onPick: (a) => setState(() => _avatarKey = a)),
    );
  }

  Future<void> _save() async {
    if (_first.text.trim().isEmpty || _last.text.trim().isEmpty) { showAppSnack(context, 'نام و نام خانوادگی الزامی است', isError: true); return; }
    final rateError = moneyInputError(_rate.text) ?? moneyInputError(_overtimeRate.text);
    if (rateError != null) { showAppSnack(context, rateError, isError: true); return; }
    final rateValue = parseMoneyOrNull(_rate.text);
    if (rateValue == null && _rate.text.trim().isNotEmpty) { showAppSnack(context, 'نرخ دستمزد معتبر نیست', isError: true); return; }
    final now = DateTime.now().toIso8601String();
    final rate = rateValue ?? 0;
    final data = {
      'first_name': _first.text.trim(), 'last_name': _last.text.trim(), 'mobile': _mobile.text.trim(),
      'national_code': _national.text.trim(), 'specialty': _specialty.text.trim(), 'position': _position.text.trim(),
      'wage_type': _wageType,
      'wage_rate': rate,
      'overtime_rate': parseMoney(_overtimeRate.text),
      'daily_hours': int.tryParse(_dailyHours.text) ?? 8,
      'bank_info': _bank.text.trim(),
      'description': _desc.text.trim(),
      'status': _status, 'updated_at': now,
      'avatar_key': _avatarKey ?? Decor.randomAvatar(),
      'color_key': _colorKey ?? Decor.randomColorKey(),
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
      if (mounted) showAppSnack(context, friendlyError(e), isError: true);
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
        return MoneyScope(child: Scaffold(
          appBar: AppBar(title: Text('${e['first_name']} ${e['last_name']}'), actions: [
            const MoneyVisibilityButton(),
            IconButton(icon: const Icon(Icons.edit), onPressed: () async {
              await Navigator.push(context, MaterialPageRoute(builder: (_) => EmployeeFormScreen(existing: e)));
              setState(() {});
            }),
            DeleteIconButton(
              kind: EntityKind.employee,
              id: widget.employeeId,
              name: '${e['first_name']} ${e['last_name']}',
              onDeleted: () async {
                ref.invalidate(employeesProvider);
                ref.invalidate(accountingProvider);
                if (context.mounted) Navigator.pop(context);
              },
            ),
          ]),
          body: ListView(padding: const EdgeInsets.all(16), children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: Stack(children: [
                Image.asset(Decor.backdrops[0], fit: BoxFit.cover, height: 150, width: double.infinity,
                    errorBuilder: (c, err, st) => Container(height: 150, color: AppColors.primary)),
                Container(
                  height: 150,
                  decoration: BoxDecoration(gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Colors.black.withOpacity(0.15), Colors.black.withOpacity(0.55)],
                  )),
                ),
                Positioned.fill(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                      EmployeeAvatar(assetKey: e['avatar_key'] as String?, name: '${e['first_name']} ${e['last_name']}', size: 66),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(mainAxisAlignment: MainAxisAlignment.end, crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('${e['first_name']} ${e['last_name']}', style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
                          Text('${e['specialty'] ?? 'بدون تخصص'} • ${e['position'] ?? 'بدون سمت'}', style: const TextStyle(color: Colors.white70, fontSize: 11)),
                          MoneyValue(e['wage_rate'] as int? ?? 0, withToman: true, prefix: '${e['wage_type']} — ', style: const TextStyle(color: Colors.white, fontSize: 12)),
                          Text('موبایل: ${PersianUtils.toFa((e['mobile'] as String?) ?? '-')}', style: const TextStyle(color: Colors.white70, fontSize: 11)),
                        ]),
                      ),
                    ]),
                  ),
                ),
                // دو آیکون کوچک برای واریز حقوق و ثبت هزینه، از داخل خود پروفایل
                Positioned(
                  top: 8,
                  right: 10,
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    QuickActionChip(
                      icon: Icons.south_west,
                      label: 'واریز حقوق',
                      color: AppColors.success,
                      onTap: () async {
                        final engine = await AccountingRepository.load();
                        final balance = engine.employeeAccount(widget.employeeId).balance;
                        if (!mounted) return;
                        await showSalaryPaymentSheet(context, ref, e, balance);
                        if (!mounted) return;
                        setState(() {});
                        ref.invalidate(accountingProvider);
                      },
                    ),
                    const SizedBox(width: 6),
                    QuickActionChip(
                      icon: Icons.north_east,
                      label: 'هزینه',
                      color: AppColors.danger,
                      onTap: () async {
                        await Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => TransactionFormScreen(
                              type: 'پرداخت',
                              category: 'سایر هزینه‌ها',
                              employeeId: widget.employeeId,
                              personName: '${e['first_name']} ${e['last_name']}',
                            ),
                          ),
                        );
                        if (!mounted) return;
                        setState(() {});
                        ref.invalidate(accountingProvider);
                        ref.invalidate(accountsProvider);
                      },
                    ),
                  ]),
                ),
              ]),
            ),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(
                child: GlassCard(
                  onTap: () async {
                    await showAdjustmentSheet(context, employee: e, onSaved: () => setState(() {}));
                  },
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: const Column(children: [
                    Icon(Icons.card_giftcard, color: AppColors.success),
                    SizedBox(height: 4),
                    Text('ثبت پاداش', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                  ]),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: GlassCard(
                  onTap: () async {
                    await showAdjustmentSheet(context, employee: e, penalty: true, onSaved: () => setState(() {}));
                  },
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: const Column(children: [
                    Icon(Icons.gavel, color: AppColors.danger),
                    SizedBox(height: 4),
                    Text('ثبت جریمه', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                  ]),
                ),
              ),
            ]),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(
                child: GlassCard(
                  onTap: () async {
                    // شخص از قبل انتخاب شده است؛ فقط پروژه/تاریخ را انتخاب کنید
                    await Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => CheckInScreen(presetEmployeeId: widget.employeeId)),
                    );
                    setState(() {});
                  },
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: const Column(children: [
                    Icon(Icons.login, color: AppColors.primary),
                    SizedBox(height: 4),
                    Text('ثبت حضور در پروژه', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                  ]),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: GlassCard(
                  onTap: () async {
                    // واریز حقوق همین شخص — دریافت‌کننده از پیش مشخص است
                    final engine = await AccountingRepository.load();
                    final balance = engine.employeeAccount(widget.employeeId).balance;
                    if (!mounted) return;
                    await showSalaryPaymentSheet(context, ref, e, balance);
                    setState(() {});
                  },
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: const Column(children: [
                    Icon(Icons.payments_outlined, color: AppColors.success),
                    SizedBox(height: 4),
                    Text('واریز حقوق / دستمزد', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                  ]),
                ),
              ),
            ]),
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
                  title: MoneyText(r['amount'] as int? ?? 0, withToman: true, style: const TextStyle(fontSize: 13)),
                  subtitle: Text('${(r['wage_type'])} • از ${PersianUtils.formatDate(DateTime.tryParse(r['valid_from'] as String) ?? DateTime.now())}${r['valid_to'] != null ? " تا ${PersianUtils.formatDate(DateTime.tryParse(r['valid_to'] as String) ?? DateTime.now())}" : " (جاری)"}', style: const TextStyle(fontSize: 11)),
                )).toList());
              },
            ),
            const SizedBox(height: 16),
            const Text('پاداش و جریمه‌ها', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 6),
            AdjustmentList(employeeId: widget.employeeId),
            const SizedBox(height: 16),
            EmployeeWorkAndFinance(employeeId: widget.employeeId),
            const SizedBox(height: 16),
          ]),
        ));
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
    return FutureBuilder(
      future: AccountingRepository.load(),
      builder: (c, snap) {
        if (!snap.hasData) {
          return const GlassCard(child: Center(child: Padding(padding: EdgeInsets.all(8), child: CircularProgressIndicator())));
        }
        final engine = snap.data!;
        final account = engine.employeeAccount(employeeId);
        final balance = account.balance;
        final isHourly = engine.wageTypeOf(employeeId) == 'ساعتی';
        final rate = engine.rateAt(employeeId, DateTime.now());
        final equiv = (balance < 0 && rate > 0)
            ? '${PersianUtils.toFa((balance.abs() / rate).toStringAsFixed(1))} ${isHourly ? 'ساعت' : 'روز'} کاری'
            : '';
        return GlassCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('مانده حساب کارمند (بر پایه کارکرد × نرخ معتبر)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
            const SizedBox(height: 8),
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              _cell('دستمزد تحقق‌یافته', null, amount: account.accrued),
              _cell('پرداختی', null, amount: account.paid),
              _cell('مانده', null, amount: balance.abs(),
                  color: balance > 0 ? AppColors.success : (balance < 0 ? AppColors.danger : Colors.grey)),
            ]),
            const SizedBox(height: 8),
            Text(
              balance > 0
                  ? 'مجموعه به کارمند بدهکار است'
                  : (balance < 0
                      ? 'مازاد دریافتی (طلب مجموعه)${equiv.isEmpty ? '' : ' — معادل $equiv'}'
                      : 'حساب تسویه است'),
              style: TextStyle(fontSize: 12, color: balance > 0 ? AppColors.success : (balance < 0 ? AppColors.danger : Colors.grey.shade600)),
            ),
          ]),
        );
      },
    );
  }

  Widget _cell(String t, String? v, {Color? color, int? amount}) => Column(children: [
        Text(t, style: TextStyle(fontSize: 10, color: Colors.grey.shade600)),
        if (amount != null)
          MoneyText(amount, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: color))
        else
          Text(v ?? '', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: color)),
      ]);
}
