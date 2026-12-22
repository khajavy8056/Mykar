import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/database/app_database.dart';
import '../../core/accounting/accounting_repository.dart';
import '../../core/providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/persian_utils.dart';
import '../../core/widgets/common_widgets.dart';

class ToolsScreen extends ConsumerStatefulWidget {
  const ToolsScreen({super.key});
  @override
  ConsumerState<ToolsScreen> createState() => _ToolsScreenState();
}

class _ToolsScreenState extends ConsumerState<ToolsScreen> {
  String _query = '';
  String? _status;

  @override
  Widget build(BuildContext context) {
    final tools = ref.watch(toolsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('ابزار و تجهیزات'), actions: [
        IconButton(icon: const Icon(Icons.history), tooltip: 'تاریخچه رویدادها', onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ToolEventsScreen()))),
      ]),
      body: tools.when(
        data: (list) {
          final total = list.fold<int>(0, (s, t) => s + ((t['quantity'] as int?) ?? 1));
          final healthy = list.where((t) => t['health_status'] == 'سالم').length;
          final needRepair = list.where((t) => t['health_status'] == 'نیازمند تعمیر' || t['health_status'] == 'خراب').length;
          final inProject = list.where((t) => t['location_type'] != 'انبار').length;
          final filtered = list.where((t) {
            final q = _query;
            final matchQ = q.isEmpty || (t['name'] as String).contains(q) || ((t['code'] as String?) ?? '').contains(q) || ((t['serial_number'] as String?) ?? '').contains(q);
            final matchS = _status == null || t['health_status'] == _status;
            return matchQ && matchS;
          }).toList();
          return ListView(padding: const EdgeInsets.all(16), children: [
            GridView.count(
              crossAxisCount: 3,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 1.05,
              children: [
                QuickAction(label: 'کل ابزارها', icon: Icons.handyman, color: AppColors.moduleTools, onTap: () => setState(() => _status = null)),
                QuickAction(label: 'سالم', icon: Icons.check_circle, color: AppColors.success, onTap: () => setState(() => _status = 'سالم')),
                QuickAction(label: 'نیازمند تعمیر', icon: Icons.warning_amber, color: AppColors.accent, onTap: () => setState(() => _status = 'نیازمند تعمیر')),
              ],
            ),
            const SizedBox(height: 12),
            Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
              _chipStat('تعداد کل', PersianUtils.toFaNum(total)),
              _chipStat('سالم', PersianUtils.toFaNum(healthy)),
              _chipStat('خراب', PersianUtils.toFaNum(needRepair)),
              _chipStat('در پروژه', PersianUtils.toFaNum(inProject)),
            ]),
            const SizedBox(height: 14),
            TextField(decoration: const InputDecoration(hintText: 'جستجو بر اساس نام، کد یا سریال...', prefixIcon: const Icon(Icons.search)), onChanged: (v) => setState(() => _query = v)),
            const SizedBox(height: 14),
            if (filtered.isEmpty) const EmptyState(icon: Icons.construction, message: 'ابزاری یافت نشد', actionLabel: 'ثبت ابزار جدید', onAction: null),
            ...filtered.map((t) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: GlassCard(
                onTap: () => _openTool(context, t),
                child: Row(children: [
                  Container(padding: const EdgeInsets.all(10), decoration: BoxDecoration(color: AppColors.moduleTools.withOpacity(0.1), borderRadius: BorderRadius.circular(12)), child: const Icon(Icons.handyman, color: AppColors.moduleTools)),
                  const SizedBox(width: 12),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Expanded(child: Text(t['name'] as String, style: const TextStyle(fontWeight: FontWeight.bold))),
                      StatusBadge(status: t['health_status'] as String),
                    ]),
                    Text('کد: ${t['code'] ?? '-'} • محل: ${t['location'] ?? '-'}', style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
                    if ((t['serial_number'] as String?)?.isNotEmpty == true) Text('سریال: ${t['serial_number']}', style: TextStyle(fontSize: 11, color: Colors.grey.shade500)),
                  ])),
                ]),
              ),
            )),
          ]);
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('خطا: $e')),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          await showModalBottomSheet(context: context, showDragHandle: true, builder: (c) => SafeArea(child: Column(mainAxisSize: MainAxisSize.min, children: [
            ListTile(leading: const Icon(Icons.add, color: AppColors.moduleTools), title: const Text('ثبت ابزار جدید'), onTap: () { Navigator.pop(c); Navigator.push(context, MaterialPageRoute(builder: (_) => const ToolFormScreen())); }),
            ListTile(leading: const Icon(Icons.swap_horiz, color: AppColors.primary), title: const Text('انتقال ابزار'), onTap: () { Navigator.pop(c); Navigator.push(context, MaterialPageRoute(builder: (_) => const ToolEventFormScreen(eventType: 'انتقال'))); }),
            ListTile(leading: const Icon(Icons.warning_amber, color: AppColors.accent), title: const Text('ثبت خرابی'), onTap: () { Navigator.pop(c); Navigator.push(context, MaterialPageRoute(builder: (_) => const ToolEventFormScreen(eventType: 'خرابی'))); }),
          ])));
          ref.invalidate(toolsProvider);
          ref.invalidate(accountingProvider);
        },
        icon: const Icon(Icons.add),
        label: const Text('ابزار جدید'),
      ),
    );
  }

  Widget _chipStat(String l, String v) => Column(children: [Text(v, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)), Text(l, style: TextStyle(fontSize: 10, color: Colors.grey.shade600))]);

  void _openTool(BuildContext context, Map<String, dynamic> t) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => ToolDetailScreen(toolId: t['id'] as String)));
    ref.invalidate(toolsProvider);
  }
}

class ToolFormScreen extends StatefulWidget {
  final Map<String, dynamic>? existing;
  final int? presetPurchasePrice;
  const ToolFormScreen({super.key, this.existing, this.presetPurchasePrice});
  @override
  State<ToolFormScreen> createState() => _ToolFormScreenState();
}

class _ToolFormScreenState extends State<ToolFormScreen> {
  final _name = TextEditingController();
  final _code = TextEditingController();
  final _category = TextEditingController();
  final _brand = TextEditingController();
  final _model = TextEditingController();
  final _serial = TextEditingController();
  final _qty = TextEditingController(text: '1');
  final _price = TextEditingController();
  final _desc = TextEditingController();
  String _health = 'سالم';
  final _location = TextEditingController(text: 'انبار');
  bool _createExpense = false;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    if (e != null) {
      _name.text = e['name'] ?? '';
      _code.text = e['code'] ?? '';
      _category.text = e['category'] ?? '';
      _brand.text = e['brand'] ?? '';
      _model.text = e['model'] ?? '';
      _serial.text = e['serial_number'] ?? '';
      _qty.text = (e['quantity'] ?? 1).toString();
      _price.text = (e['purchase_price'] ?? 0).toString();
      _desc.text = e['description'] ?? '';
      _health = e['health_status'] ?? _health;
      _location.text = (e['location'] as String?) ?? 'انبار';
    } else if (widget.presetPurchasePrice != null) {
      _price.text = widget.presetPurchasePrice.toString();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.existing == null ? 'ابزار جدید' : 'ویرایش ابزار')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        TextField(controller: _name, decoration: const InputDecoration(labelText: 'نام ابزار *')),
        const SizedBox(height: 12),
        Row(children: [Expanded(child: TextField(controller: _code, decoration: const InputDecoration(labelText: 'کد اختصاصی'))), const SizedBox(width: 12), Expanded(child: TextField(controller: _category, decoration: const InputDecoration(labelText: 'دسته‌بندی')))]),
        const SizedBox(height: 12),
        Row(children: [Expanded(child: TextField(controller: _brand, decoration: const InputDecoration(labelText: 'برند'))), const SizedBox(width: 12), Expanded(child: TextField(controller: _model, decoration: const InputDecoration(labelText: 'مدل')))]),
        const SizedBox(height: 12),
        TextField(controller: _serial, decoration: const InputDecoration(labelText: 'شماره سریال')),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: TextField(controller: _qty, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'تعداد'))),
          const SizedBox(width: 12),
          Expanded(child: TextField(controller: _price, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'قیمت خرید (تومان)'))),
        ]),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          value: _health,
          decoration: const InputDecoration(labelText: 'وضعیت سلامت'),
          items: ['سالم', 'نیازمند تعمیر', 'خراب', 'مفقود', 'اسقاط‌شده'].map((s) => DropdownMenuItem(value: s, child: Text(s))).toList(),
          onChanged: (v) => setState(() => _health = v ?? _health),
        ),
        const SizedBox(height: 12),
        TextField(controller: _location, decoration: const InputDecoration(labelText: 'محل نگهداری')),
        const SizedBox(height: 12),
        TextField(controller: _desc, maxLines: 2, decoration: const InputDecoration(labelText: 'توضیحات')),
        if (widget.existing == null) ...[
          const SizedBox(height: 12),
          SwitchListTile(
            value: _createExpense,
            onChanged: (v) => setState(() => _createExpense = v),
            title: const Text('ثبت سند هزینه خرید', style: TextStyle(fontSize: 13)),
            subtitle: const Text('خرید ابزار هم سند مالی می‌سازد و هم دارایی ثبت می‌کند — فقط یک‌بار', style: TextStyle(fontSize: 11)),
            activeColor: AppColors.secondary,
          ),
        ],
        const SizedBox(height: 20),
        SizedBox(height: 50, child: ElevatedButton(onPressed: _save, child: const Text('ذخیره'))),
      ]),
    );
  }

  Future<void> _save() async {
    if (_name.text.trim().isEmpty) { showAppSnack(context, 'نام ابزار الزامی است', isError: true); return; }
    final now = DateTime.now().toIso8601String();
    final price = int.tryParse(_price.text.replaceAll(RegExp(r'\D'), '')) ?? 0;
    final data = {
      'name': _name.text.trim(), 'code': _code.text.trim(), 'category': _category.text.trim(),
      'brand': _brand.text.trim(), 'model': _model.text.trim(), 'serial_number': _serial.text.trim(),
      'quantity': int.tryParse(_qty.text) ?? 1, 'purchase_price': price,
      'health_status': _health,
      // هر ابزار جدید ابتدا در انبار مرکزی ثبت می‌شود؛ انتقال بعدی زنجیره را می‌سازد
      'location': widget.existing == null ? 'انبار مرکزی' : (_location.text.trim().isEmpty ? 'انبار مرکزی' : _location.text.trim()),
      'location_type': widget.existing == null ? 'انبار' : (_location.text.contains('انبار') ? 'انبار' : 'پروژه'),
      'current_project_id': widget.existing == null ? null : widget.existing!['current_project_id'],
      'description': _desc.text.trim(), 'updated_at': now,
    };
    try {
      if (widget.existing == null) {
        final id = uid('tool');
        await AppDatabase.insert('tools', {...data, 'id': id, 'created_at': now});
        await AppDatabase.insert('tool_events', {
          'id': uid('tev'),
          'tool_id': id,
          'event_type': 'ثبت اولیه',
          'to_location': 'انبار مرکزی',
          'to_type': 'انبار',
          'date': now,
          'cost': price,
          'description': 'ثبت اولیه در انبار مرکزی',
          'created_at': now,
        });
        if (_createExpense && price > 0) {
          await AppDatabase.insert('transactions', {
            'id': uid('tx'), 'type': 'پرداخت', 'title': 'خرید ابزار: ${_name.text.trim()}', 'amount': price,
            'date': now, 'category': 'خرید ابزار', 'method': 'واریز', 'source': 'tool_purchase',
            'description': 'ثبت خودکار از خرید ابزار',
            'created_at': now, 'updated_at': now,
          });
        }
        await AppDatabase.logAudit('tool', id, 'create', _name.text.trim());
      } else {
        await AppDatabase.update('tools', data, where: 'id = ?', whereArgs: [widget.existing!['id']]);
        await AppDatabase.logAudit('tool', widget.existing!['id'] as String, 'update', _name.text.trim());
      }
      if (mounted) { showAppSnack(context, 'ابزار ذخیره شد'); Navigator.pop(context); }
    } catch (e) {
      if (mounted) showAppSnack(context, 'خطا: $e', isError: true);
    }
  }
}

class ToolDetailScreen extends StatelessWidget {
  final String toolId;
  const ToolDetailScreen({super.key, required this.toolId});

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: AppDatabase.query('tools', where: 'id = ?', whereArgs: [toolId]),
      builder: (c, snap) {
        if (!snap.hasData) return const Scaffold(body: Center(child: CircularProgressIndicator()));
        if (snap.data!.isEmpty) return const Scaffold(body: Center(child: Text('ابزار یافت نشد')));
        final t = snap.data!.first;
        return Scaffold(
          appBar: AppBar(title: Text(t['name'] as String), actions: [
            IconButton(icon: const Icon(Icons.edit), onPressed: () async {
              await Navigator.push(context, MaterialPageRoute(builder: (_) => ToolFormScreen(existing: t)));
              if (context.mounted) Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => ToolDetailScreen(toolId: toolId)));
            }),
          ]),
          body: ListView(padding: const EdgeInsets.all(16), children: [
            GlassCard(gradient: AppColors.primaryGradient, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(t['name'] as String, style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
              Text('کد: ${t['code'] ?? '-'} • سریال: ${t['serial_number'] ?? '-'}', style: const TextStyle(color: Colors.white70, fontSize: 11)),
              const SizedBox(height: 5),
              const SizedBox(height: 8),
              StatusBadge(status: t['health_status'] as String, color: Colors.white),
            ])),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(child: QuickAction(label: 'انتقال', icon: Icons.swap_horiz, color: AppColors.primary, onTap: () => _ev(context, 'انتقال', t))),
              const SizedBox(width: 10),
              Expanded(child: QuickAction(label: 'خرابی', icon: Icons.warning_amber, color: AppColors.accent, onTap: () => _ev(context, 'خرابی', t))),
              const SizedBox(width: 10),
              Expanded(child: QuickAction(label: 'تعمیر', icon: Icons.build, color: AppColors.success, onTap: () => _ev(context, 'تعمیر', t))),
            ]),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(child: QuickAction(label: 'مفقودی', icon: Icons.search_off, color: AppColors.danger, onTap: () => _ev(context, 'مفقودی', t))),
              const SizedBox(width: 10),
              Expanded(child: QuickAction(label: 'خرید جایگزین', icon: Icons.shopping_cart, color: AppColors.secondary, onTap: () => _ev(context, 'خرید جایگزین', t))),
              const SizedBox(width: 10),
              Expanded(child: QuickAction(label: 'ضایعات', icon: Icons.delete_forever, color: AppColors.danger, onTap: () => _ev(context, 'ضایعات', t))),
            ]),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(child: QuickAction(label: 'بازگشت به انبار', icon: Icons.warehouse, color: AppColors.success, onTap: () => _ev(context, 'بازگشت به انبار', t))),
              const SizedBox(width: 10),
              Expanded(child: QuickAction(label: 'تاریخچه کل', icon: Icons.history, color: AppColors.secondary, onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ToolEventsScreen())))),
            ]),
            const SizedBox(height: 16),
            GlassCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('مشخصات', style: TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              _row('دسته‌بندی', (t['category'] ?? '-').toString()),
              _row('برند/مدل', '${t['brand'] ?? '-'} / ${t['model'] ?? '-'}'),
              _row('تعداد', PersianUtils.toFaNum(t['quantity'] ?? 1)),
              _row('قیمت خرید', PersianUtils.formatMoneyToman(t['purchase_price'] as int? ?? 0)),
              _row('محل فعلی', (t['location'] ?? '-').toString()),
              if ((t['description'] as String?)?.isNotEmpty == true) _row('توضیحات', t['description'] as String),
            ])),
            const SizedBox(height: 16),
            const Text('تاریخچه رویدادها', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            FutureBuilder<List<Map<String, dynamic>>>(
              future: AppDatabase.query('tool_events', where: 'tool_id = ?', whereArgs: [toolId], orderBy: 'date DESC'),
              builder: (c2, s2) {
                if (!s2.hasData) return const LinearProgressIndicator();
                if (s2.data!.isEmpty) return const Text('رویدادی ثبت نشده');
                return Column(children: s2.data!.map((e) => ListTile(
                  dense: true,
                  leading: const Icon(Icons.history, size: 18, color: AppColors.secondary),
                  title: Text(e['event_type'] as String, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                  subtitle: Text('${PersianUtils.formatDate(DateTime.tryParse(e['date'] as String) ?? DateTime.now())}${e['description'] != null ? " — ${e['description']}" : ""}${e['cost'] != null ? " (${PersianUtils.formatMoney(e['cost'] as int)})" : ""}', style: const TextStyle(fontSize: 11)),
                )).toList());
              },
            ),
          ]),
        );
      },
    );
  }

  void _ev(BuildContext context, String type, Map<String, dynamic> t) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => ToolEventFormScreen(eventType: type, toolId: toolId)));
    if (context.mounted) Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => ToolDetailScreen(toolId: toolId)));
  }

  Widget _row(String l, String v) => Padding(padding: const EdgeInsets.symmetric(vertical: 3), child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text(l, style: TextStyle(fontSize: 12, color: Colors.grey.shade600)), Flexible(child: Text(v, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600), textAlign: TextAlign.left))]));
}

class ToolEventFormScreen extends ConsumerStatefulWidget {
  final String eventType;
  final String? toolId;
  const ToolEventFormScreen({super.key, required this.eventType, this.toolId});
  @override
  ConsumerState<ToolEventFormScreen> createState() => _ToolEventFormScreenState();
}

class _ToolEventFormScreenState extends ConsumerState<ToolEventFormScreen> {
  String? _toolId;
  final _qty = TextEditingController(text: '1');
  final _from = TextEditingController();
  String? _toProjectId;
  String _toLocation = 'انبار مرکزی';
  final _cost = TextEditingController();
  final _desc = TextEditingController();
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _toolId = widget.toolId;
  }

  @override
  Widget build(BuildContext context) {
    final tools = ref.watch(toolsProvider);
    return Scaffold(
      appBar: AppBar(title: Text('ثبت ${widget.eventType}')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        tools.when(
          data: (list) => Column(children: [
            if (_toolId == null)
              DropdownButtonFormField<String>(
                value: _toolId,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'انتخاب ابزار *'),
                items: list.map((t) => DropdownMenuItem(value: t['id'] as String, child: Text('${t['name']} (${t['code'] ?? "-"})'))).toList(),
                onChanged: (v) => setState(() => _toolId = v),
              )
            else
              GlassCard(child: Row(children: [const Icon(Icons.handyman, color: AppColors.moduleTools), const SizedBox(width: 10), Expanded(child: Text(list.firstWhere((t) => t['id'] == _toolId, orElse: () => {'name': 'ابزار'})['name'] as String))])),
          ]),
          loading: () => const LinearProgressIndicator(),
          error: (_, __) => const SizedBox.shrink(),
        ),
        const SizedBox(height: 12),
        if (widget.eventType == 'انتقال' || widget.eventType == 'بازگشت به انبار' || widget.eventType == 'ضایعات')
          FutureBuilder<List<Map<String, dynamic>>>(
            future: AppDatabase.query('projects', where: "status != 'لغو‌شده'", orderBy: 'name'),
            builder: (c, snap) {
              final projects = snap.data ?? const [];
              return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                GlassCard(
                  padding: const EdgeInsets.all(12),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Text('مبدأ', style: TextStyle(fontSize: 11)),
                    FutureBuilder<List<Map<String, dynamic>>>(
                      future: _toolId == null
                          ? Future.value(const [])
                          : AppDatabase.query('tools', where: 'id = ?', whereArgs: [_toolId]),
                      builder: (c2, s2) {
                        final t = (s2.data?.isNotEmpty ?? false) ? s2.data!.first : null;
                        return Text(
                          t == null ? '—' : '${t['location'] ?? 'انبار مرکزی'}',
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                        );
                      },
                    ),
                  ]),
                ),
                const SizedBox(height: 12),
                if (widget.eventType == 'انتقال') ...[
                  DropdownButtonFormField<String?>(
                    value: _toProjectId,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'مقصد *',
                      prefixIcon: Icon(Icons.moving),
                      helperText: 'زنجیره انتقال: انبار مرکزی ← پروژه ← پروژه دیگر ← بازگشت به انبار',
                    ),
                    items: [
                      const DropdownMenuItem<String?>(value: null, child: Text('انبار مرکزی')),
                      ...projects.map((p) => DropdownMenuItem<String?>(value: p['id'] as String, child: Text(p['name'] as String))),
                    ],
                    onChanged: (v) => setState(() {
                      _toProjectId = v;
                      _toLocation = v == null ? 'انبار مرکزی' : projects.firstWhere((p) => p['id'] == v)['name'] as String;
                    }),
                  ),
                  const SizedBox(height: 12),
                ],
                if (widget.eventType == 'بازگشت به انبار')
                  const GlassCard(
                    child: Row(children: [
                      Icon(Icons.warehouse, size: 18, color: AppColors.success),
                      SizedBox(width: 8),
                      Expanded(child: Text('این ابزار سالم است و به انبار مرکزی برمی‌گردد تا در پروژه‌های دیگر استفاده شود.', style: TextStyle(fontSize: 11))),
                    ]),
                  ),
                if (widget.eventType == 'ضایعات')
                  const GlassCard(
                    child: Row(children: [
                      Icon(Icons.delete_forever, size: 18, color: AppColors.danger),
                      SizedBox(width: 8),
                      Expanded(child: Text('این قلم غیرقابل استفاده است و به‌عنوان ضایعات ثبت می‌شود (از موجودی سالم جدا می‌شود).', style: TextStyle(fontSize: 11))),
                    ]),
                  ),
                const SizedBox(height: 12),
              ]);
            },
          ),
        if (widget.eventType != 'انتقال')
          TextField(controller: _cost, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: widget.eventType == 'خرید جایگزین' ? 'مبلغ خرید (تومان)' : 'هزینه تعمیر/خسارت (تومان)')),
        const SizedBox(height: 12),
        TextField(controller: _qty, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'تعداد')),
        const SizedBox(height: 12),
        TextField(controller: _desc, maxLines: 3, decoration: const InputDecoration(labelText: 'توضیحات / شرح رویداد')),
        const SizedBox(height: 16),
        if (widget.eventType == 'خرید جایگزین')
          OutlinedButton.icon(onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ToolFormScreen(presetPurchasePrice: int.tryParse(_cost.text)))), icon: const Icon(Icons.add), label: const Text('ثبت ابزار جدید')),
        const SizedBox(height: 16),
        SizedBox(height: 50, child: ElevatedButton(onPressed: _saving ? null : _save, child: _saving ? const CircularProgressIndicator(color: Colors.white) : const Text('ثبت رویداد'))),
      ]),
    );
  }

  Future<void> _save() async {
    if (_toolId == null) { showAppSnack(context, 'ابزار را انتخاب کنید', isError: true); return; }
    setState(() => _saving = true);
    try {
      final now = DateTime.now().toIso8601String();
      final cost = int.tryParse(_cost.text.replaceAll(RegExp(r'\D'), ''));
      final current = (await AppDatabase.query('tools', where: 'id = ?', whereArgs: [_toolId])).first;
      final currentLocation = (current['location'] as String?) ?? 'انبار مرکزی';
      final targetLocation = widget.eventType == 'انتقال'
          ? _toLocation
          : (widget.eventType == 'بازگشت به انبار' ? 'انبار مرکزی' : currentLocation);
      await AppDatabase.insert('tool_events', {
        'id': uid('tev'),
        'tool_id': _toolId,
        'event_type': widget.eventType,
        'quantity': int.tryParse(_qty.text) ?? 1,
        'from_location': currentLocation,
        'from_type': (current['location_type'] as String?) ?? 'انبار',
        'to_location': targetLocation,
        'to_type': widget.eventType == 'انتقال' ? (_toProjectId == null ? 'انبار' : 'پروژه') : (widget.eventType == 'بازگشت به انبار' ? 'انبار' : (current['location_type'] as String?) ?? 'انبار'),
        'date': now,
        'cost': cost,
        'description': _desc.text,
        'created_at': now,
      });
      // به‌روزرسانی وضعیت ابزار
      final updates = <String, dynamic>{'updated_at': now};
      switch (widget.eventType) {
        case 'انتقال':
          updates['location'] = targetLocation;
          updates['location_type'] = _toProjectId == null ? 'انبار' : 'پروژه';
          updates['current_project_id'] = _toProjectId;
          break;
        case 'بازگشت به انبار':
          updates['location'] = 'انبار مرکزی';
          updates['location_type'] = 'انبار';
          updates['current_project_id'] = null;
          break;
        case 'ضایعات':
          updates['health_status'] = 'ضایعات';
          updates['location_type'] = 'ضایعات';
          updates['current_project_id'] = null;
          break;
        case 'خرابی':
          updates['health_status'] = 'خراب';
          break;
        case 'مفقودی':
          updates['health_status'] = 'مفقود';
          break;
        case 'تعمیر':
          updates['health_status'] = 'سالم';
          break;
        case 'اسقاط':
          updates['health_status'] = 'اسقاط‌شده';
          break;
      }
      await AppDatabase.update('tools', updates, where: 'id = ?', whereArgs: [_toolId]);
      if (widget.eventType == 'تعمیر' && cost != null && cost > 0) {
        await AppDatabase.insert('transactions', {
          'id': uid('tx'), 'type': 'پرداخت', 'title': 'هزینه تعمیر ابزار', 'amount': cost,
          'date': now, 'category': 'تعمیرات', 'method': 'واریز', 'description': _desc.text, 'created_at': now, 'updated_at': now,
        });
      }
      await AppDatabase.logAudit('tool_event', _toolId, widget.eventType, _desc.text);
      ref.invalidate(toolsProvider);
      if (mounted) { showAppSnack(context, 'رویداد ثبت شد'); Navigator.pop(context); }
    } catch (e) {
      if (mounted) showAppSnack(context, 'خطا: $e', isError: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
}

class ToolEventsScreen extends StatelessWidget {
  const ToolEventsScreen({super.key});
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('تاریخچه رویدادهای ابزار')),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: AppDatabase.query('tool_events', orderBy: 'date DESC', limit: 200),
        builder: (c, snap) {
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          if (snap.data!.isEmpty) return const EmptyState(icon: Icons.history, message: 'رویدادی ثبت نشده است');
          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: snap.data!.length,
            itemBuilder: (c, i) {
              final e = snap.data![i];
              return ListTile(
                leading: Icon(Icons.history, color: e['event_type'] == 'خرابی' || e['event_type'] == 'مفقودی' ? AppColors.danger : AppColors.secondary),
                title: Text(e['event_type'] as String),
                subtitle: Text('${PersianUtils.formatDate(DateTime.tryParse(e['date'] as String) ?? DateTime.now())} — ${e['description'] ?? ''}'),
              );
            },
          );
        },
      ),
    );
  }
}
