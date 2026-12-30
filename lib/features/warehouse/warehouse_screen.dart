import '../../core/utils/money_input.dart';
import '../../core/utils/error_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/database/app_database.dart';
import '../../core/help/help_content.dart';
import '../../core/help/help_widgets.dart';
import '../../core/accounting/accounting_repository.dart';
import '../../core/providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/list_ordering.dart';
import '../../core/utils/smart_search.dart';
import '../../core/utils/persian_utils.dart';
import '../../core/widgets/common_widgets.dart';
import '../../core/widgets/receipt_import.dart';
import '../../core/widgets/search_select.dart';
import '../../core/database/entity_deletion.dart';
import '../../core/widgets/entity_delete_sheet.dart';

class WarehouseScreen extends ConsumerStatefulWidget {
  const WarehouseScreen({super.key});
  @override
  ConsumerState<WarehouseScreen> createState() => _WarehouseScreenState();
}

class _WarehouseScreenState extends ConsumerState<WarehouseScreen> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final items = ref.watch(inventoryProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('انبار و قطعات'), actions: const [SectionHelpButton(sectionId: 'warehouse')]),
      body: items.when(
        data: (list) {
          final lowStock = list.where((i) => ((i['stock'] as int?) ?? 0) <= ((i['min_stock'] as int?) ?? 0)).length;
          final q = _query.trim();
          final matched = list.where((i) => SmartSearch.anyField(
                [i['name'], i['code'], i['category'], i['unit'], i['location'], i['description']],
                q,
              ));
          // کالاهای تمام‌شده (موجودی صفر) انتهای فهرست و خاکستری
          final filtered = ListOrdering.sortByRank(
            matched,
            (i) => ListOrdering.inventoryRank(i['stock'] as int?),
          );
          return ListView(padding: const EdgeInsets.all(16), children: [
            Row(children: [
              Expanded(child: StatCard(title: 'اقلام مختلف', value: PersianUtils.toFaNum(list.length), icon: Icons.inventory_2, color: AppColors.moduleWarehouse)),
              const SizedBox(width: 10),
              Expanded(child: StatCard(title: 'کمبود موجودی', value: PersianUtils.toFaNum(lowStock), icon: Icons.warning_amber, color: lowStock > 0 ? AppColors.danger : AppColors.success)),
            ]),
            const SizedBox(height: 12),
            TextField(decoration: const InputDecoration(hintText: 'جستجوی قطعه...', prefixIcon: const Icon(Icons.search)), onChanged: (v) => setState(() => _query = v)),
            const SizedBox(height: 12),
            if (filtered.isEmpty) const EmptyState(icon: Icons.inventory_2, message: 'کالایی ثبت نشده است'),
            ...filtered.map((i) {
              final stock = (i['stock'] as int?) ?? 0;
              final minStock = (i['min_stock'] as int?) ?? 0;
              final isLow = stock <= minStock;
              final out = ListOrdering.inventoryRank(stock) > 0;
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Opacity(
                  opacity: out ? 0.6 : 1,
                  child: GlassCard(
                  onTap: () async {
                    await _showItemMenu(context, i);
                    ref.invalidate(inventoryProvider);
                  },
                  child: Row(children: [
                    Container(padding: const EdgeInsets.all(10), decoration: BoxDecoration(color: AppColors.moduleWarehouse.withOpacity(0.1), borderRadius: BorderRadius.circular(12)), child: const Icon(Icons.inventory_2, color: AppColors.moduleWarehouse)),
                    const SizedBox(width: 12),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [Expanded(child: Text(i['name'] as String, style: const TextStyle(fontWeight: FontWeight.bold))), if (isLow) const Icon(Icons.warning_amber, color: AppColors.accent, size: 16)]),
                      Text('کد: ${i['code'] ?? '-'} • واحد: ${i['unit']}', style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
                      Text('موجودی انبار: ${PersianUtils.toFaNum(stock)} • در پروژه: ${PersianUtils.toFaNum(i['project_stock'] ?? 0)}', style: TextStyle(fontSize: 11, color: isLow ? AppColors.danger : Colors.grey.shade600)),
                    ])),
                  ]),
                  ),
                ),
              );
            }),
          ]);
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text(friendlyError(e))),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          await Navigator.push(context, MaterialPageRoute(builder: (_) => const InventoryItemFormScreen()));
          ref.invalidate(inventoryProvider);
        },
        icon: const Icon(Icons.add),
        label: const Text('کالای جدید'),
      ),
    );
  }

  Future<void> _showItemMenu(BuildContext context, Map<String, dynamic> i) async {
    await showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(child: Column(mainAxisSize: MainAxisSize.min, children: [
        ListTile(leading: const Icon(Icons.add_box, color: AppColors.success), title: const Text('خرید و ورود به انبار'), onTap: () { Navigator.pop(c); _movement(context, i, 'خرید'); }),
        ListTile(leading: const Icon(Icons.local_shipping, color: AppColors.primary), title: const Text('تحویل به پروژه'), onTap: () { Navigator.pop(c); _movement(context, i, 'تحویل به پروژه'); }),
        ListTile(leading: const Icon(Icons.remove_circle, color: AppColors.danger), title: const Text('مصرف در پروژه'), onTap: () { Navigator.pop(c); _movement(context, i, 'مصرف'); }),
        ListTile(leading: const Icon(Icons.keyboard_return, color: AppColors.success), title: const Text('برگشت سالم از پروژه'), subtitle: const Text('اقلام استفاده‌نشده و سالم به انبار برمی‌گردند', style: TextStyle(fontSize: 10)), onTap: () { Navigator.pop(c); _movement(context, i, 'برگشت از پروژه'); }),
        ListTile(leading: const Icon(Icons.delete_forever, color: AppColors.danger), title: const Text('ثبت ضایعات'), subtitle: const Text('اقلام خراب؛ جدا از موجودی سالم محاسبه می‌شود', style: TextStyle(fontSize: 10)), onTap: () { Navigator.pop(c); _movement(context, i, 'ضایعات'); }),
        ListTile(leading: const Icon(Icons.assignment_return, color: AppColors.accent), title: const Text('برگشت / ضایعات'), onTap: () { Navigator.pop(c); _movement(context, i, 'ضایعات'); }),
        ListTile(leading: const Icon(Icons.edit, color: Colors.grey), title: const Text('ویرایش کالا'), onTap: () { Navigator.pop(c); Navigator.push(context, MaterialPageRoute(builder: (_) => InventoryItemFormScreen(existing: i))); }),
        ListTile(leading: const Icon(Icons.history, color: AppColors.secondary), title: const Text('گردش کالا'), onTap: () { Navigator.pop(c); Navigator.push(context, MaterialPageRoute(builder: (_) => InventoryMovementsScreen(itemId: i['id'] as String))); }),
        ListTile(
          leading: const Icon(Icons.delete_outline, color: AppColors.danger),
          title: const Text('حذف کامل کالا…'),
          subtitle: const Text('اول همهٔ گردش‌های وابسته نشان داده می‌شود', style: TextStyle(fontSize: 10)),
          onTap: () async {
            Navigator.pop(c);
            final done = await showEntityDeleteSheet(
              context,
              kind: EntityKind.inventoryItem,
              id: i['id'] as String,
              name: (i['name'] as String?) ?? 'کالا',
            );
            if (done && context.mounted) ref.invalidate(inventoryProvider);
          },
        ),
      ])),
    );
  }

  Future<void> _movement(BuildContext context, Map<String, dynamic> item, String type) async {
    final qty = TextEditingController();
    final cost = TextEditingController();
    final desc = TextEditingController();
    final receipt = ReceiptCapture();
    final tracking = TextEditingController();
    final projects = await AppDatabase.query('projects');
    String? projectId;
    if (!context.mounted) return;
    await showModalBottomSheet(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (c) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(c).viewInsets.bottom),
        child: StatefulBuilder(builder: (c, setState) => SafeArea(child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('$type — ${item['name']}', style: const TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            TextField(controller: qty, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'تعداد *')),
            const SizedBox(height: 12),
            if (type == 'خرید')
              TextField(controller: cost, keyboardType: TextInputType.number, inputFormatters: const [MoneyInputFormatter()], decoration: const InputDecoration(labelText: 'مبلغ خرید کل (تومان)', suffixIcon: FieldHelpIcon(content: HelpBook.warehousePurchase))),
            if (type == 'خرید') ...[
              const SizedBox(height: 12),
              // خرید کالا سند پرداخت می‌سازد؛ رسید همان خرید اینجا پیوست می‌شود
              ReceiptImportBar(
                title: 'چسباندن رسید خرید کالا',
                onImported: (res) => setState(() {
                  receipt.apply(res);
                  final r = res.parsed;
                  if (r?.amount != null && r!.amount! > 0 && parseMoney(cost.text) == 0) {
                    cost.text = r.amount!.toString();
                  }
                  if ((r?.trackingNumber ?? '').isNotEmpty) tracking.text = r!.trackingNumber!;
                }),
              ),
            ],
            if (type != 'خرید' && type != 'برگشت از پروژه')
              SearchSelectField(
                label: 'پروژه',
                icon: Icons.apartment,
                value: projectId,
                searchHint: 'نام پروژه را تایپ کنید…',
                options: searchOptionsFromRows(
                  projects,
                  label: (p) => (p['name'] ?? '').toString(),
                  subtitle: (p) => (p['client_name'] ?? '').toString(),
                  keywords: (p) => '${p['code'] ?? ''}',
                ),
                onChanged: (v) => setState(() => projectId = v),
              ),
            if (type == 'برگشت از پروژه')
              FutureBuilder<List<Map<String, dynamic>>>(
                future: AppDatabase.query('projects', where: "status != 'لغو‌شده'", orderBy: 'name'),
                builder: (c2, snap) => SearchSelectField(
                  label: 'از کدام پروژه برمی‌گردد؟ *',
                  icon: Icons.keyboard_return,
                  value: projectId,
                  searchHint: 'نام پروژه را تایپ کنید…',
                  options: searchOptionsFromRows(
                    snap.data ?? const <Map<String, dynamic>>[],
                    label: (p) => (p['name'] ?? '').toString(),
                    subtitle: (p) => (p['client_name'] ?? '').toString(),
                  ),
                  onChanged: (v) => setState(() => projectId = v),
                ),
              ),
            const SizedBox(height: 12),
            TextField(controller: desc, decoration: const InputDecoration(labelText: 'توضیحات')),
            const SizedBox(height: 12),
            SizedBox(width: double.infinity, height: 46, child: ElevatedButton(onPressed: () async {
              final q = int.tryParse(qty.text) ?? 0;
              if (q <= 0) { showAppSnack(context, 'تعداد نامعتبر', isError: true); return; }
              final now = DateTime.now().toIso8601String();
              final currentStock = (item['stock'] as int?) ?? 0;
              final currentProject = (item['project_stock'] as int?) ?? 0;
              var newStock = currentStock;
              var newProject = currentProject;
              if (type == 'خرید') newStock += q;
              if (type == 'تحویل به پروژه') { newStock -= q; newProject += q; }
              if (type == 'مصرف') newProject -= q;
              if (type == 'ضایعات') newStock -= q;
              if (type == 'برگشت از پروژه') { newProject -= q; newStock += q; }
              await AppDatabase.update('inventory_items', {'stock': newStock, 'project_stock': newProject, 'updated_at': now}, where: 'id = ?', whereArgs: [item['id']]);
              await AppDatabase.insert('inventory_movements', {
                'id': uid('mov'), 'item_id': item['id'], 'movement_type': type, 'quantity': q,
                'project_id': projectId, 'date': now, 'cost': parseMoney(cost.text), 'description': desc.text, 'created_at': now,
              });
              // خرید کالا = سند هزینه (یک‌بار). تحویل به پروژه هزینه جدید ایجاد نمی‌کند.
              final costVal = parseMoney(cost.text);
              if (type == 'خرید' && costVal > 0) {
                await AppDatabase.insert('transactions', {
                  'id': uid('tx'), 'type': 'پرداخت', 'title': 'خرید ${item['name']}', 'amount': costVal,
                  'date': now, 'category': 'خرید قطعات', 'project_id': projectId, 'method': 'واریز',
                  'source': 'inventory_purchase',
                  'tracking_number': tracking.text.trim().isEmpty ? null : tracking.text.trim(),
                  'description': 'خرید کالای انبار',
                  ...receipt.columns,
                  'created_at': now, 'updated_at': now,
                });
              }
              await AppDatabase.logAudit('inventory', item['id'] as String, type, 'qty=$q');
              if (c.mounted) { Navigator.pop(c); showAppSnack(context, 'گردش کالا ثبت شد'); }
            }, child: const Text('ثبت'))),
          ]),
        ))),
      ),
    );
    ref.invalidate(inventoryProvider);
    ref.invalidate(accountingProvider);
  }
}

class InventoryItemFormScreen extends StatefulWidget {
  final Map<String, dynamic>? existing;
  const InventoryItemFormScreen({super.key, this.existing});
  @override
  State<InventoryItemFormScreen> createState() => _InventoryItemFormScreenState();
}

class _InventoryItemFormScreenState extends State<InventoryItemFormScreen> {
  final _name = TextEditingController();
  final _code = TextEditingController();
  final _category = TextEditingController();
  final _unit = TextEditingController(text: 'عدد');
  final _stock = TextEditingController(text: '0');
  final _price = TextEditingController();
  final _min = TextEditingController(text: '0');
  final _location = TextEditingController();
  final _desc = TextEditingController();

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    if (e != null) {
      _name.text = e['name'] ?? '';
      _code.text = e['code'] ?? '';
      _category.text = e['category'] ?? '';
      _unit.text = e['unit'] ?? 'عدد';
      _stock.text = (e['stock'] ?? 0).toString();
      _price.text = moneyFieldText(e['purchase_price']);
      _min.text = (e['min_stock'] ?? 0).toString();
      _location.text = e['location'] ?? '';
      _desc.text = e['description'] ?? '';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.existing == null ? 'کالای جدید' : 'ویرایش کالا')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        TextField(controller: _name, decoration: const InputDecoration(labelText: 'نام کالا *')),
        const SizedBox(height: 12),
        Row(children: [Expanded(child: TextField(controller: _code, decoration: const InputDecoration(labelText: 'کد'))), const SizedBox(width: 12), Expanded(child: TextField(controller: _category, decoration: const InputDecoration(labelText: 'دسته‌بندی')))]),
        const SizedBox(height: 12),
        Row(children: [Expanded(child: TextField(controller: _unit, decoration: const InputDecoration(labelText: 'واحد شمارش'))), const SizedBox(width: 12), Expanded(child: TextField(controller: _stock, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'موجودی اولیه')))]),
        const SizedBox(height: 12),
        Row(children: [Expanded(child: TextField(controller: _price, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'قیمت خرید (تومان)', suffixIcon: FieldHelpIcon(content: HelpBook.warehousePurchase)))), const SizedBox(width: 12), Expanded(child: TextField(controller: _min, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'حداقل موجودی', suffixIcon: FieldHelpIcon(content: HelpBook.warehouseMinStock))))]),
        const SizedBox(height: 12),
        TextField(controller: _location, decoration: const InputDecoration(labelText: 'محل نگهداری')),
        const SizedBox(height: 12),
        TextField(controller: _desc, maxLines: 2, decoration: const InputDecoration(labelText: 'توضیحات')),
        const SizedBox(height: 20),
        SizedBox(height: 50, child: ElevatedButton(onPressed: _save, child: const Text('ذخیره'))),
      ]),
    );
  }

  Future<void> _save() async {
    if (_name.text.trim().isEmpty) { showAppSnack(context, 'نام کالا الزامی است', isError: true); return; }
    final now = DateTime.now().toIso8601String();
    final data = {
      'name': _name.text.trim(), 'code': _code.text.trim(), 'category': _category.text.trim(),
      'unit': _unit.text.trim(), 'stock': int.tryParse(_stock.text) ?? 0,
      'purchase_price': parseMoney(_price.text),
      'min_stock': int.tryParse(_min.text) ?? 0, 'location': _location.text.trim(),
      'description': _desc.text.trim(), 'updated_at': now,
    };
    try {
      if (widget.existing == null) {
        await AppDatabase.insert('inventory_items', {...data, 'id': uid('inv'), 'project_stock': 0, 'created_at': now});
      } else {
        await AppDatabase.update('inventory_items', data, where: 'id = ?', whereArgs: [widget.existing!['id']]);
      }
      if (mounted) { showAppSnack(context, 'کالا ذخیره شد'); Navigator.pop(context); }
    } catch (e) {
      if (mounted) showAppSnack(context, friendlyError(e), isError: true);
    }
  }
}

class InventoryMovementsScreen extends StatelessWidget {
  final String itemId;
  const InventoryMovementsScreen({super.key, required this.itemId});
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('گردش کالا')),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: AppDatabase.query('inventory_movements', where: 'item_id = ?', whereArgs: [itemId], orderBy: 'date DESC'),
        builder: (c, snap) {
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          if (snap.data!.isEmpty) return const EmptyState(icon: Icons.history, message: 'گردشی ثبت نشده');
          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: snap.data!.length,
            itemBuilder: (c, i) {
              final m = snap.data![i];
              return ListTile(
                leading: Icon(m['movement_type'] == 'خرید' ? Icons.add_circle : Icons.remove_circle, color: m['movement_type'] == 'خرید' ? AppColors.success : AppColors.danger),
                title: Text('${m['movement_type']} — ${PersianUtils.toFaNum(m['quantity'] ?? 0)}'),
                subtitle: Text('${PersianUtils.formatDate(DateTime.tryParse(m['date'] as String) ?? DateTime.now())} — ${m['description'] ?? ''}'),
              );
            },
          );
        },
      ),
    );
  }
}
