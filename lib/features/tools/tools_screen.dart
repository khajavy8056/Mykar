import '../../core/utils/money_input.dart';
import '../../core/utils/error_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/accounting/accounting_repository.dart';
import '../../core/database/app_database.dart';
import '../../core/help/help_content.dart';
import '../../core/help/help_widgets.dart';
import '../../core/providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/decor.dart';
import '../../core/tools/tool_stock.dart';
import '../../core/utils/list_ordering.dart';
import '../../core/utils/smart_search.dart';
import '../../core/utils/persian_utils.dart';
import '../../core/widgets/common_widgets.dart';
import '../../core/widgets/receipt_import.dart';
import '../../core/widgets/search_select.dart';
import '../../core/database/entity_deletion.dart';
import '../../core/widgets/entity_delete_sheet.dart';
import '../../core/media/photo_service.dart';
import '../../core/media/stock_image_service.dart';

/// ابزار و تجهیزات — با انبار چندمحلی
/// هر ابزار می‌تواند هم‌زمان در چند محل باشد (۲ در انبار، ۲ در پروژه الف، …)
/// و انتقال فقط از محلی که موجودی دارد انجام می‌شود.
class ToolsScreen extends ConsumerStatefulWidget {
  const ToolsScreen({super.key});
  @override
  ConsumerState<ToolsScreen> createState() => _ToolsScreenState();
}

class _ToolsScreenState extends ConsumerState<ToolsScreen> {
  String _query = '';
  String? _status;
  Map<String, List<ToolLocation>> _stock = {};
  bool _loadingStock = true;

  @override
  void initState() {
    super.initState();
    _loadStock();
  }

  Future<void> _loadStock() async {
    final map = await ToolStock.map();
    if (!mounted) return;
    setState(() {
      _stock = map;
      _loadingStock = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final tools = ref.watch(toolsProvider);
    final brightness = Theme.of(context).brightness;
    return Scaffold(
      appBar: AppBar(title: const Text('ابزار و تجهیزات'), actions: [
        const SectionHelpButton(sectionId: 'tools'),
        IconButton(
            icon: const Icon(Icons.history),
            tooltip: 'تاریخچه گردش',
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ToolEventsScreen()))),
      ]),
      body: tools.when(
        data: (list) {
          final total = list.fold<int>(0, (s, t) => s + ((t['quantity'] as int?) ?? 1));
          final healthy = list.where((t) => t['health_status'] == 'سالم').length;
          final needRepair = list.where((t) => t['health_status'] == 'نیازمند تعمیر' || t['health_status'] == 'خراب').length;
          final locations = _stock.values.fold<int>(0, (s, l) => s + l.where((x) => x.locationType == 'پروژه').length);
          final q = _query.trim();
          final matched = list.where((t) {
            final matchQ = SmartSearch.anyField(
              [t['name'], t['code'], t['serial_number'], t['category'], t['brand'], t['model']],
              q,
            );
            final matchS = _status == null || t['health_status'] == _status;
            return matchQ && matchS;
          });
          int rankOf(Map<String, dynamic> t) {
            final locs = _stock[t['id'] as String] ?? const <ToolLocation>[];
            final qty = locs.isEmpty ? ((t['quantity'] as int?) ?? 1) : ToolStock.healthyTotal(locs);
            return ListOrdering.toolRank(health: t['health_status'] as String?, quantity: qty);
          }
          // اسقاط/ضایعات/موجودی صفر: انتهای فهرست و خاکستری
          final filtered = ListOrdering.sortByRank(matched, rankOf);
          return RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(toolsProvider);
              await _loadStock();
            },
            child: ListView(padding: const EdgeInsets.all(16), children: [
              // خلاصه آماری
              GlassCard(
                gradient: AppColors.primaryGradient,
                child: Row(children: [
                  _miniStat('کل', PersianUtils.toFaNum(total)),
                  _miniStat('سالم', PersianUtils.toFaNum(healthy)),
                  _miniStat('تعمیر', PersianUtils.toFaNum(needRepair)),
                  _miniStat('محل استقرار', PersianUtils.toFaNum(locations)),
                ]),
              ),
              const SizedBox(height: 12),
              Row(children: [
                _filterChip('همه', null, Icons.apps),
                const SizedBox(width: 6),
                _filterChip('سالم', 'سالم', Icons.check_circle),
                const SizedBox(width: 6),
                _filterChip('خراب', 'خراب', Icons.warning_amber),
              ]),
              const SizedBox(height: 12),
              TextField(
                decoration: const InputDecoration(hintText: 'جستجو: نام، کد یا سریال', prefixIcon: Icon(Icons.search)),
                onChanged: (v) => setState(() => _query = v),
              ),
              const SizedBox(height: 14),
              if (_loadingStock) const LinearProgressIndicator(),
              if (filtered.isEmpty)
                EmptyState(icon: Icons.construction, message: 'ابزاری یافت نشد', actionLabel: 'ثبت ابزار جدید', onAction: () => _openForm(context)),
              ...filtered.map((t) {
                final key = t['id'] as String;
                final locs = _stock[key] ?? const <ToolLocation>[];
                final totalQty = locs.isEmpty ? ((t['quantity'] as int?) ?? 1) : ToolStock.healthyTotal(locs);
                final dim = rankOf(t) > 0;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Opacity(
                    opacity: dim ? 0.6 : 1,
                    child: GlassCard(
                    onTap: () async {
                      await Navigator.push(context, MaterialPageRoute(builder: (_) => ToolDetailScreen(toolId: key)));
                      ref.invalidate(toolsProvider);
                      await _loadStock();
                    },
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        _iconBox(t),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(t['name'] as String, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                            Text('کد ${t['code'] ?? '-'} • ${PersianUtils.toFaNum(totalQty)} عدد',
                                style: TextStyle(fontSize: 11, color: AppColors.textSecondary(brightness))),
                          ]),
                        ),
                        StatusBadge(status: t['health_status'] as String),
                      ]),
                      if (locs.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Wrap(spacing: 6, runSpacing: 6, children: locs.map((l) => _locationChip(l)).toList()),
                      ],
                    ]),
                  ),
                  ),
                );
              }),
              const SizedBox(height: 60),
            ]),
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text(friendlyError(e))),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _newMenu(context),
        icon: const Icon(Icons.add),
        label: const Text('ابزار / انتقال'),
      ),
    );
  }

  void _newMenu(BuildContext context) {
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
            leading: const Icon(Icons.add_box, color: AppColors.moduleTools),
            title: const Text('ثبت ابزار جدید'),
            onTap: () {
              Navigator.pop(c);
              _openForm(context);
            },
          ),
          ListTile(
            leading: const Icon(Icons.swap_horiz, color: AppColors.primary),
            title: const Text('انتقال بین محل‌ها'),
            subtitle: const Text('از محل فعلی ابزار به انبار یا پروژه دیگر'),
            onTap: () async {
              Navigator.pop(c);
              await Navigator.push(context, MaterialPageRoute(builder: (_) => const ToolTransferScreen()));
              ref.invalidate(toolsProvider);
              await _loadStock();
            },
          ),
          ListTile(
            leading: const Icon(Icons.warning_amber, color: AppColors.accent),
            title: const Text('ثبت خرابی / تعمیر'),
            onTap: () {
              Navigator.pop(c);
              Navigator.push(context, MaterialPageRoute(builder: (_) => const ToolEventFormScreen(eventType: 'خرابی')));
            },
          ),
        ]),
      ),
    );
  }

  Future<void> _openForm(BuildContext context) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => const ToolFormScreen()));
    ref.invalidate(toolsProvider);
    await _loadStock();
  }

  Widget _filterChip(String label, String? value, IconData icon) {
    final active = _status == value;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _status = value),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            gradient: active ? AppColors.primaryGradient : null,
            color: active ? null : AppColors.primary.withOpacity(0.06),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(icon, size: 15, color: active ? Colors.white : AppColors.primary),
            const SizedBox(width: 4),
            Text(label, style: TextStyle(fontSize: 11, color: active ? Colors.white : null, fontWeight: active ? FontWeight.bold : null)),
          ]),
        ),
      ),
    );
  }

  Widget _miniStat(String label, String value) => Expanded(
        child: Column(children: [
          Text(value, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
          Text(label, style: const TextStyle(color: Colors.white70, fontSize: 10)),
        ]),
      );

  Widget _iconBox(Map<String, dynamic> t) {
    final color = Decor.resolveColor(t['color_key'] as String?, fallback: AppColors.moduleTools);
    final icon = Decor.resolveIcon(t['icon_key'] as String?, tool: true);
    final photo = t['photo_path'] as String?;
    if (photo != null && photo.isNotEmpty) {
      return EntityThumb(photoKey: photo, icon: icon, color: color, size: 46, radius: 14);
    }
    return Container(
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: [color.withOpacity(0.9), color.withOpacity(0.55)]),
        borderRadius: BorderRadius.circular(14),
        boxShadow: [BoxShadow(color: color.withOpacity(0.35), blurRadius: 10, offset: const Offset(0, 4))],
      ),
      child: Icon(icon, color: Colors.white, size: 22),
    );
  }

  Widget _locationChip(ToolLocation l) {
    final isWarehouse = l.locationType == 'انبار';
    final isScrap = l.locationType == 'ضایعات';
    final color = isScrap ? AppColors.danger : (isWarehouse ? AppColors.secondary : AppColors.primaryLight);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withOpacity(0.25)),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(isScrap ? Icons.delete_outline : (isWarehouse ? Icons.warehouse : Icons.apartment), size: 13, color: color),
        const SizedBox(width: 4),
        Text('${l.name} × ${PersianUtils.toFaNum(l.quantity)}', style: TextStyle(fontSize: 10, color: color, fontWeight: FontWeight.w600)),
      ]),
    );
  }
}

// ---------------------------------------------------------------------------
// فرم ابزار
// ---------------------------------------------------------------------------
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
  String? _iconKey;
  String? _colorKey;
  bool _createExpense = false;
  final _purchaseReceipt = ReceiptCapture();
  String _receiptTracking = '';
  String? _photoPath;
  String? _photoUrl;
  bool _fetchingPhoto = false;
  String _kind = 'ابزار';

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
      _price.text = moneyFieldText(e['purchase_price']);
      _desc.text = e['description'] ?? '';
      _health = e['health_status'] ?? _health;
      _iconKey = e['icon_key'] as String?;
      _colorKey = e['color_key'] as String?;
      _photoPath = e['photo_path'] as String?;
      _photoUrl = e['photo_url'] as String?;
      _kind = (e['kind'] as String?) ?? 'ابزار';
    } else if (widget.presetPurchasePrice != null) {
      _price.text = moneyFieldText(widget.presetPurchasePrice);
    }
    _iconKey ??= Decor.randomIconKey(tool: true);
    _colorKey ??= Decor.randomColorKey();
  }

  @override
  Widget build(BuildContext context) {
    final color = Decor.resolveColor(_colorKey, fallback: AppColors.moduleTools);
    return Scaffold(
      appBar: AppBar(title: Text(widget.existing == null ? 'ابزار جدید' : 'ویرایش ابزار')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        GlassCard(
          child: Row(children: [
            GestureDetector(
              onTap: _pickIcon,
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  gradient: LinearGradient(colors: [color.withOpacity(0.9), color.withOpacity(0.5)]),
                  borderRadius: BorderRadius.circular(18),
                  boxShadow: [BoxShadow(color: color.withOpacity(0.35), blurRadius: 12, offset: const Offset(0, 5))],
                ),
                child: Icon(Decor.resolveIcon(_iconKey, tool: true), color: Colors.white, size: 28),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('آیکون و رنگ ابزار', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                Text('برای انتخاب از ۴۰ آیکون ضربه بزنید', style: TextStyle(fontSize: 11, color: AppColors.textMuted(Theme.of(context).brightness))),
                const SizedBox(height: 8),
                Wrap(spacing: 6, children: Decor.palette.map((c) {
                  final active = _colorKey == Decor.colorKey(c);
                  return GestureDetector(
                    onTap: () => setState(() => _colorKey = Decor.colorKey(c)),
                    child: Container(
                      width: 20,
                      height: 20,
                      decoration: BoxDecoration(
                        color: c,
                        shape: BoxShape.circle,
                        border: Border.all(color: active ? Colors.white : Colors.transparent, width: 2),
                      ),
                    ),
                  );
                }).toList()),
              ]),
            ),
          ]),
        ),
        const SizedBox(height: 12),
        GlassCard(
          padding: const EdgeInsets.all(12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              EntityThumb(
                photoKey: _photoPath,
                icon: Decor.resolveIcon(_iconKey, tool: true),
                color: color,
                size: 64,
                radius: 18,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('تصویر ابزار / قطعه', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                  const SizedBox(height: 2),
                  Text(
                    _fetchingPhoto
                        ? 'در حال جستجوی تصویر در اینترنت…'
                        : 'خودکار از اینترنت، از گالری یا با دوربین',
                    style: TextStyle(fontSize: 10.5, color: AppColors.textMuted(Theme.of(context).brightness)),
                  ),
                ]),
              ),
              if (_fetchingPhoto) const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
            ]),
            const SizedBox(height: 10),
            Wrap(spacing: 8, runSpacing: 8, children: [
              _photoChip(Icons.auto_awesome, 'خودکار از اینترنت', _autoFetchPhoto),
              _photoChip(Icons.photo_library_outlined, 'گالری', () => _pickPhoto(false)),
              _photoChip(Icons.photo_camera_outlined, 'دوربین', () => _pickPhoto(true)),
              if ((_photoPath ?? '').isNotEmpty) _photoChip(Icons.delete_outline, 'حذف', _removePhoto, danger: true),
            ]),
            const SizedBox(height: 4),
            Text(
              'نام ابزار را بنویسید (مثلاً دریل، دستگاه جوش، پنل خورشیدی، کابل) و «خودکار» را بزنید؛ تصویر مرتبط از اینترنت آورده و ذخیره می‌شود و دیگر دوباره دانلود نمی‌شود.',
              style: TextStyle(fontSize: 10, height: 1.6, color: AppColors.textMuted(Theme.of(context).brightness)),
            ),
          ]),
        ),
        const SizedBox(height: 12),
        TextField(controller: _name, decoration: const InputDecoration(labelText: 'نام ابزار *')),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: TextField(controller: _code, decoration: const InputDecoration(labelText: 'کد اختصاصی'))),
          const SizedBox(width: 12),
          Expanded(child: TextField(controller: _category, decoration: const InputDecoration(labelText: 'دسته‌بندی'))),
        ]),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: TextField(controller: _brand, decoration: const InputDecoration(labelText: 'برند'))),
          const SizedBox(width: 12),
          Expanded(child: TextField(controller: _model, decoration: const InputDecoration(labelText: 'مدل'))),
        ]),
        const SizedBox(height: 12),
        TextField(controller: _serial, decoration: const InputDecoration(labelText: 'شماره سریال')),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: TextField(controller: _qty, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'تعداد'))),
          const SizedBox(width: 12),
          Expanded(child: TextField(controller: _price, keyboardType: TextInputType.number, inputFormatters: const [MoneyInputFormatter()], decoration: const InputDecoration(labelText: 'قیمت خرید (تومان)', suffixIcon: FieldHelpIcon(content: HelpBook.toolPrice)))),
        ]),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(
            child: DropdownButtonFormField<String>(
              value: _health,
              decoration: const InputDecoration(labelText: 'وضعیت سلامت'),
              items: ['سالم', 'نیازمند تعمیر', 'خراب', 'مفقود', 'اسقاط‌شده'].map((s) => DropdownMenuItem(value: s, child: Text(s))).toList(),
              onChanged: (v) => setState(() => _health = v ?? _health),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: DropdownButtonFormField<String>(
              value: _kind,
              decoration: const InputDecoration(labelText: 'نوع'),
              items: ['ابزار', 'قطعه'].map((s) => DropdownMenuItem(value: s, child: Text(s))).toList(),
              onChanged: (v) => setState(() => _kind = v ?? _kind),
            ),
          ),
        ]),
        const SizedBox(height: 12),
        if (widget.existing == null)
          GlassCard(
            padding: const EdgeInsets.all(12),
            child: Row(children: [
              const Icon(Icons.warehouse, size: 18, color: AppColors.secondary),
              const SizedBox(width: 8),
              const Expanded(child: Text('ابزار جدید ابتدا در انبار مرکزی ثبت می‌شود؛ بعد با «انتقال» به پروژه‌ها می‌رود.', style: TextStyle(fontSize: 11))),
            ]),
          ),
        const SizedBox(height: 12),
        TextField(controller: _desc, maxLines: 2, decoration: const InputDecoration(labelText: 'توضیحات')),
        if (widget.existing == null) ...[
          const SizedBox(height: 12),
          SwitchListTile(
            value: _createExpense,
            onChanged: (v) => setState(() => _createExpense = v),
            title: const Text('ثبت سند هزینه خرید', style: TextStyle(fontSize: 13)),
            subtitle: const Text('هم دارایی ثبت می‌شود هم سند مالی — فقط یک‌بار', style: TextStyle(fontSize: 11)),
            activeColor: AppColors.secondary,
          ),
          if (_createExpense) ...[
            const SizedBox(height: 4),
            ReceiptImportBar(
              title: 'چسباندن رسید خرید ابزار',
              onImported: (res) => setState(() {
                _purchaseReceipt.apply(res);
                final r = res.parsed;
                if (r?.amount != null && r!.amount! > 0 && _price.text.trim().isEmpty) {
                  _price.text = r.amount!.toString();
                }
                if ((r?.trackingNumber ?? '').isNotEmpty) _receiptTracking = r!.trackingNumber!;
              }),
            ),
          ],
        ],
        const SizedBox(height: 20),
        SizedBox(height: 50, child: ElevatedButton(onPressed: _save, child: const Text('ذخیره'))),
      ]),
    );
  }

  Future<void> _pickIcon() async {
    await showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (c) => IconPickerSheet(tool: true, selected: _iconKey, onPick: (k) => setState(() => _iconKey = k)),
    );
  }

  Widget _photoChip(IconData icon, String label, VoidCallback onTap, {bool danger = false}) {
    final color = danger ? AppColors.danger : AppColors.primary;
    return ActionChip(
      avatar: Icon(icon, size: 16, color: color),
      label: Text(label, style: TextStyle(fontSize: 11, color: color)),
      onPressed: onTap,
    );
  }

  /// تصویر خودکار از اینترنت بر اساس نام و دسته‌بندی
  Future<void> _autoFetchPhoto() async {
    if (_name.text.trim().isEmpty) {
      showAppSnack(context, 'اول نام ابزار یا قطعه را بنویسید', isError: true);
      return;
    }
    setState(() => _fetchingPhoto = true);
    final query = StockImageService.queryFor(_name.text.trim(), category: _category.text.trim(), kind: _kind);
    final path = await StockImageService.forQuery(query, folder: 'tools');
    if (!mounted) return;
    setState(() {
      _fetchingPhoto = false;
      if (path != null) {
        _photoPath = path;
        _photoUrl = null;
      }
    });
    if (path == null) {
      showAppSnack(context, 'تصویری پیدا نشد (اینترنت یا نتیجه جستجو) — می‌توانید از گالری انتخاب کنید', isError: true);
    } else {
      showAppSnack(context, 'تصویر «$query» ذخیره شد');
    }
  }

  Future<void> _pickPhoto(bool camera) async {
    final key = await PhotoService.pick(folder: 'tools', fromCamera: camera);
    if (!mounted) return;
    if (key == null) {
      showAppSnack(context, 'تصویری انتخاب نشد', isError: true);
      return;
    }
    setState(() {
      _photoPath = key;
      _photoUrl = null;
    });
  }

  Future<void> _removePhoto() async {
    final old = _photoPath;
    setState(() => _photoPath = null);
    if (old != null && old.startsWith('file:')) await PhotoService.deleteKey(old);
  }

  Future<void> _save() async {
    if (_name.text.trim().isEmpty) {
      showAppSnack(context, 'نام ابزار الزامی است', isError: true);
      return;
    }
    final now = DateTime.now().toIso8601String();
    final price = parseMoney(_price.text);
    final qty = int.tryParse(_qty.text) ?? 1;
    final data = {
      'name': _name.text.trim(),
      'code': _code.text.trim(),
      'category': _category.text.trim(),
      'brand': _brand.text.trim(),
      'model': _model.text.trim(),
      'serial_number': _serial.text.trim(),
      'quantity': qty,
      'purchase_price': price,
      'health_status': _health,
      'icon_key': _iconKey,
      'color_key': _colorKey,
      'kind': _kind,
      'photo_path': _photoPath,
      'photo_url': _photoUrl,
      'location': 'انبار مرکزی',
      'location_type': 'انبار',
      'description': _desc.text.trim(),
      'updated_at': now,
    };
    try {
      if (widget.existing == null) {
        final id = uid('tool');
        await AppDatabase.insert('tools', {...data, 'id': id, 'created_at': now});
        // موجودی اولیه در انبار مرکزی
        await AppDatabase.insert('tool_stock', {
          'id': 'ts-${DateTime.now().microsecondsSinceEpoch}',
          'tool_id': id,
          'location_type': 'انبار',
          'project_id': null,
          'quantity': qty <= 0 ? 1 : qty,
          'updated_at': now,
        });
        await AppDatabase.insert('tool_events', {
          'id': uid('tev'),
          'tool_id': id,
          'event_type': 'ثبت اولیه',
          'quantity': qty,
          'to_location': 'انبار مرکزی',
          'to_type': 'انبار',
          'date': now,
          'cost': price,
          'description': 'ثبت اولیه در انبار مرکزی',
          'created_at': now,
        });
        if (_createExpense && price > 0) {
          await AppDatabase.insert('transactions', {
            'id': uid('tx'),
            'type': 'پرداخت',
            'title': 'خرید ابزار: ${_name.text.trim()}',
            'amount': price,
            'date': now,
            'category': 'خرید ابزار',
            'method': 'واریز',
            'source': 'tool_purchase',
            'tracking_number': _receiptTracking.isEmpty ? null : _receiptTracking,
            'description': 'ثبت خودکار از خرید ابزار',
            ..._purchaseReceipt.columns,
            'created_at': now,
            'updated_at': now,
          });
        }
        await AppDatabase.logAudit('tool', id, 'create', _name.text.trim());
        // تصویر خودکار برای ابزار تازه (بعد از ذخیره، در پس‌زمینه)
        if ((_photoPath ?? '').isEmpty) {
          StockImageService.autoAssignTool(
            id,
            name: _name.text.trim(),
            category: _category.text.trim(),
            kind: _kind,
          );
        }
      } else {
        await AppDatabase.update('tools', data, where: 'id = ?', whereArgs: [widget.existing!['id']]);
        await AppDatabase.logAudit('tool', widget.existing!['id'] as String, 'update', _name.text.trim());
      }
      if (mounted) {
        showAppSnack(context, 'ابزار ذخیره شد');
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) showAppSnack(context, friendlyError(e), isError: true);
    }
  }
}

// ---------------------------------------------------------------------------
// جزئیات ابزار
// ---------------------------------------------------------------------------
class ToolDetailScreen extends ConsumerStatefulWidget {
  final String toolId;
  const ToolDetailScreen({super.key, required this.toolId});
  @override
  ConsumerState<ToolDetailScreen> createState() => _ToolDetailScreenState();
}

class _ToolDetailScreenState extends ConsumerState<ToolDetailScreen> {
  List<ToolLocation> _locs = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final locs = await ToolStock.locationsOf(widget.toolId);
    if (mounted) {
      setState(() {
        _locs = locs;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: AppDatabase.query('tools', where: 'id = ?', whereArgs: [widget.toolId]),
      builder: (c, snap) {
        if (!snap.hasData) return const Scaffold(body: Center(child: CircularProgressIndicator()));
        if (snap.data!.isEmpty) return const Scaffold(body: Center(child: Text('ابزار یافت نشد')));
        final t = snap.data!.first;
        final color = Decor.resolveColor(t['color_key'] as String?, fallback: AppColors.moduleTools);
        return Scaffold(
          appBar: AppBar(title: Text(t['name'] as String), actions: [
            IconButton(
              icon: const Icon(Icons.edit),
              onPressed: () async {
                await Navigator.push(context, MaterialPageRoute(builder: (_) => ToolFormScreen(existing: t)));
                if (mounted) setState(() {});
              },
            ),
            DeleteIconButton(
              kind: EntityKind.tool,
              id: widget.toolId,
              name: (t['name'] as String?) ?? 'این ابزار',
              onDeleted: () async {
                ref.invalidate(toolsProvider);
                if (context.mounted) Navigator.pop(context);
              },
            ),
          ]),
          body: RefreshIndicator(
            onRefresh: _load,
            child: ListView(padding: const EdgeInsets.all(16), children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(24),
                child: Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(gradient: LinearGradient(colors: [color, Color.lerp(color, Colors.white, 0.25)!])),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(color: Colors.white.withOpacity(0.22), borderRadius: BorderRadius.circular(16)),
                        child: Icon(Decor.resolveIcon(t['icon_key'] as String?, tool: true), color: Colors.white, size: 26),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(t['name'] as String, style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
                          Text('کد ${t['code'] ?? '-'} • سریال ${t['serial_number'] ?? '-'}', style: const TextStyle(color: Colors.white70, fontSize: 11)),
                        ]),
                      ),
                      StatusBadge(status: t['health_status'] as String, color: Colors.white),
                    ]),
                    const SizedBox(height: 10),
                    Text('تعداد کل: ${PersianUtils.toFaNum((t['quantity'] as int?) ?? 1)} عدد',
                        style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600)),
                  ]),
                ),
              ),
              const SizedBox(height: 14),
              Row(children: [
                Expanded(child: QuickAction(label: 'انتقال', icon: Icons.swap_horiz, color: AppColors.primary, onTap: () => _transfer(t))),
                const SizedBox(width: 10),
                Expanded(child: QuickAction(label: 'خرابی', icon: Icons.warning_amber, color: AppColors.accent, onTap: () => _ev(context, 'خرابی', t))),
                const SizedBox(width: 10),
                Expanded(child: QuickAction(label: 'تعمیر', icon: Icons.build, color: AppColors.success, onTap: () => _ev(context, 'تعمیر', t))),
              ]),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(child: QuickAction(label: 'ضایعات', icon: Icons.delete_forever, color: AppColors.danger, onTap: () => _scrap(t))),
                const SizedBox(width: 10),
                Expanded(child: QuickAction(label: 'بازگشت', icon: Icons.warehouse, color: AppColors.secondary, onTap: () => _returnAll(t))),
                const SizedBox(width: 10),
                Expanded(child: QuickAction(label: 'تاریخچه', icon: Icons.history, color: AppColors.primaryLight, onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ToolEventsScreen(toolId: widget.toolId))))),
              ]),
              const SizedBox(height: 16),
              const Text('محل‌های استقرار', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
              const SizedBox(height: 8),
              if (_loading)
                const LinearProgressIndicator()
              else if (_locs.isEmpty)
                const GlassCard(child: Text('این ابزار در هیچ محلی موجود نیست (ضایعات یا مفقود)', style: TextStyle(fontSize: 12)))
              else
                ..._locs.map((l) => Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: GlassCard(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        child: Row(children: [
                          Icon(l.locationType == 'انبار' ? Icons.warehouse : (l.locationType == 'ضایعات' ? Icons.delete_outline : Icons.apartment),
                              color: l.locationType == 'انبار' ? AppColors.secondary : (l.locationType == 'ضایعات' ? AppColors.danger : AppColors.primary)),
                          const SizedBox(width: 10),
                          Expanded(child: Text(l.name, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13))),
                          Text('${PersianUtils.toFaNum(l.quantity)} عدد', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                          const SizedBox(width: 6),
                          if (l.locationType == 'پروژه')
                            TextButton(
                              onPressed: () => _returnOne(t, l),
                              style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 6)),
                              child: const Text('بازگشت', style: TextStyle(fontSize: 11)),
                            ),
                        ]),
                      ),
                    )),
              const SizedBox(height: 16),
              Text('توضیحات', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.textSecondary(brightness))),
              const SizedBox(height: 4),
              Text((t['description'] as String?)?.isEmpty == true ? '—' : (t['description'] as String? ?? '—'), style: const TextStyle(fontSize: 12)),
              const SizedBox(height: 40),
            ]),
          ),
        );
      },
    );
  }

  Future<void> _transfer(Map<String, dynamic> t) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => ToolTransferScreen(toolId: t['id'] as String)));
    await _load();
  }

  Future<void> _ev(BuildContext context, String type, Map<String, dynamic> t) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => ToolEventFormScreen(eventType: type, toolId: t['id'] as String)));
    await _load();
  }

  Future<void> _returnOne(Map<String, dynamic> t, ToolLocation l) async {
    final ok = await showConfirmDialog(context, 'بازگشت به انبار',
        '${PersianUtils.toFaNum(l.quantity)} عدد از «${t['name']}» از ${l.name} به انبار مرکزی برگردد؟');
    if (!ok) return;
    await ToolStock.transfer(
      toolId: t['id'] as String,
      from: l,
      toType: 'انبار',
      toProjectId: null,
      quantity: l.quantity,
      note: 'بازگشت از ${l.name}',
      eventType: 'بازگشت به انبار',
    );
    await _load();
  }

  Future<void> _returnAll(Map<String, dynamic> t) async {
    final inProjects = _locs.where((l) => l.locationType == 'پروژه').toList();
    if (inProjects.isEmpty) {
      showAppSnack(context, 'این ابزار در پروژه‌ای نیست', isError: true);
      return;
    }
    final ok = await showConfirmDialog(context, 'بازگشت همه به انبار', 'همه واحدهای این ابزار از پروژه‌ها به انبار مرکزی برگردند؟');
    if (!ok) return;
    for (final l in inProjects) {
      await ToolStock.transfer(
        toolId: t['id'] as String,
        from: l,
        toType: 'انبار',
        toProjectId: null,
        quantity: l.quantity,
        note: 'بازگشت از ${l.name}',
        eventType: 'بازگشت به انبار',
      );
    }
    await _load();
  }

  Future<void> _scrap(Map<String, dynamic> t) async {
    if (_locs.isEmpty) {
      showAppSnack(context, 'موجودی برای ضایعات وجود ندارد', isError: true);
      return;
    }
    await Navigator.push(
        context, MaterialPageRoute(builder: (_) => ToolTransferScreen(toolId: t['id'] as String, scrapMode: true)));
    await _load();
  }
}

// ---------------------------------------------------------------------------
// انتقال موجودی — مبدأ فقط محل‌های دارای موجودی
// ---------------------------------------------------------------------------
class ToolTransferScreen extends StatefulWidget {
  final String? toolId;
  final bool scrapMode;
  const ToolTransferScreen({super.key, this.toolId, this.scrapMode = false});
  @override
  State<ToolTransferScreen> createState() => _ToolTransferScreenState();
}

class _ToolTransferScreenState extends State<ToolTransferScreen> {
  String? _toolId;
  ToolLocation? _from;
  String? _toProjectId;
  String _toType = 'پروژه';
  List<ToolLocation> _locs = [];
  List<Map<String, dynamic>> _projects = [];
  List<Map<String, dynamic>> _tools = [];
  final _qty = TextEditingController(text: '1');
  final _note = TextEditingController();
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _toolId = widget.toolId;
    _toType = widget.scrapMode ? 'ضایعات' : 'پروژه';
    _boot();
  }

  Future<void> _boot() async {
    final tools = await AppDatabase.query('tools', orderBy: 'name');
    final projects = await AppDatabase.query('projects', where: "status != 'لغو‌شده'", orderBy: 'name');
    if (!mounted) return;
    setState(() {
      _tools = tools;
      _projects = projects;
    });
    if (_toolId != null) await _loadLocations();
  }

  Future<void> _loadLocations() async {
    final locs = await ToolStock.locationsOf(_toolId!);
    if (!mounted) return;
    setState(() {
      _locs = locs;
      _from = locs.isEmpty ? null : locs.first;
    });
  }

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final total = _locs.where((l) => l.locationType != 'ضایعات').fold<int>(0, (s, l) => s + l.quantity);
    return Scaffold(
      appBar: AppBar(title: Text(widget.scrapMode ? 'ثبت ضایعات' : 'انتقال ابزار')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        GlassCard(
          padding: const EdgeInsets.all(12),
          child: Row(children: [
            const Icon(Icons.info_outline, color: AppColors.info, size: 18),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'مبدأ فقط محلی است که واقعاً موجودی دارد. با انتخاب ابزار، محل‌های استقرار با تعداد نمایش داده می‌شود.',
                style: TextStyle(fontSize: 11, color: AppColors.textSecondary(brightness)),
              ),
            ),
          ]),
        ),
        const SizedBox(height: 12),
        SearchSelectField(
          label: 'ابزار *',
          icon: Icons.handyman,
          value: _toolId,
          searchHint: 'نام، کد یا سریال ابزار را تایپ کنید…',
          emptyText: 'ابزاری با این مشخصات پیدا نشد',
          options: searchOptionsFromRows(
            _tools,
            label: (t) => '${t['name']} (${t['code'] ?? '-'})',
            subtitle: (t) => (t['serial_number'] ?? '').toString(),
            keywords: (t) => '${t['code'] ?? ''} ${t['serial_number'] ?? ''} ${t['brand'] ?? ''}',
          ),
          onChanged: (v) async {
            setState(() {
              _toolId = v;
              _locs = [];
              _from = null;
            });
            await _loadLocations();
          },
        ),
        const SizedBox(height: 12),
        if (_toolId != null) ...[
          Text('محل فعلی ابزار — مبدأ انتقال', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.textSecondary(brightness))),
          const SizedBox(height: 8),
          if (_locs.isEmpty)
            const GlassCard(child: Text('این ابزار موجودی فعال ندارد', style: TextStyle(fontSize: 12)))
          else
            ..._locs.map((l) {
              final active = _from?.key == l.key;
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: GlassCard(
                  onTap: () => setState(() => _from = l),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  gradient: active ? AppColors.primaryGradient : null,
                  child: Row(children: [
                    Icon(
                        l.locationType == 'انبار'
                            ? Icons.warehouse
                            : (l.locationType == 'ضایعات' ? Icons.delete_outline : Icons.apartment),
                        size: 18,
                        color: active ? Colors.white : AppColors.primary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(l.name,
                          style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: active ? Colors.white : null)),
                    ),
                    Text('${PersianUtils.toFaNum(l.quantity)} عدد',
                        style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: active ? Colors.white : AppColors.textSecondary(brightness))),
                    const SizedBox(width: 8),
                    Icon(active ? Icons.radio_button_checked : Icons.radio_button_unchecked,
                        size: 18, color: active ? Colors.white : AppColors.textMuted(brightness)),
                  ]),
                ),
              );
            }),
          const SizedBox(height: 4),
          Text('موجودی قابل انتقال: ${PersianUtils.toFaNum(_from?.quantity ?? 0)} عدد',
              style: TextStyle(fontSize: 11, color: AppColors.textMuted(brightness))),
          const SizedBox(height: 14),
          if (!widget.scrapMode) ...[
            Text('مقصد', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.textSecondary(brightness))),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(
                child: GestureDetector(
                  onTap: () => setState(() {
                    _toType = 'انبار';
                    _toProjectId = null;
                  }),
                  child: _destChip('انبار مرکزی', Icons.warehouse, _toType == 'انبار'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: GestureDetector(
                  onTap: () => setState(() => _toType = 'پروژه'),
                  child: _destChip('پروژه', Icons.apartment, _toType == 'پروژه'),
                ),
              ),
            ]),
            if (_toType == 'پروژه') ...[
              const SizedBox(height: 12),
              SearchSelectField(
                label: 'پروژه مقصد *',
                icon: Icons.apartment,
                value: _toProjectId,
                searchHint: 'نام پروژه را تایپ کنید…',
                options: searchOptionsFromRows(
                  _projects,
                  label: (p) => (p['name'] ?? '').toString(),
                  subtitle: (p) => (p['client_name'] ?? '').toString(),
                  keywords: (p) => '${p['code'] ?? ''}',
                ),
                onChanged: (v) => setState(() => _toProjectId = v),
              ),
            ],
          ] else
            const GlassCard(
              child: Row(children: [
                Icon(Icons.delete_forever, color: AppColors.danger, size: 18),
                SizedBox(width: 8),
                Expanded(child: Text('این واحدها از موجودی سالم جدا و به‌عنوان ضایعات ثبت می‌شوند.', style: TextStyle(fontSize: 11))),
              ]),
            ),
          const SizedBox(height: 14),
          TextField(
            controller: _qty,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              labelText: 'تعداد *',
              suffixText: 'از ${PersianUtils.toFaNum(_from?.quantity ?? 0)}',
              helperText: total > 0 ? 'کل موجودی این ابزار: ${PersianUtils.toFaNum(total)} عدد' : null,
            ),
          ),
          const SizedBox(height: 12),
          TextField(controller: _note, decoration: const InputDecoration(labelText: 'توضیح / علت انتقال')),
          const SizedBox(height: 18),
          SizedBox(
            height: 50,
            child: ElevatedButton.icon(
              onPressed: _saving ? null : _save,
              icon: Icon(widget.scrapMode ? Icons.delete_forever : Icons.swap_horiz),
              label: Text(widget.scrapMode ? 'ثبت ضایعات' : 'ثبت انتقال'),
            ),
          ),
        ],
      ]),
    );
  }

  Widget _destChip(String label, IconData icon, bool active) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        gradient: active ? AppColors.primaryGradient : null,
        color: active ? null : AppColors.primary.withOpacity(0.06),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        Icon(icon, size: 16, color: active ? Colors.white : AppColors.primary),
        const SizedBox(width: 6),
        Text(label, style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: active ? Colors.white : null)),
      ]),
    );
  }

  Future<void> _save() async {
    if (_toolId == null || _from == null) {
      showAppSnack(context, 'ابزار و مبدأ را انتخاب کنید', isError: true);
      return;
    }
    if (!widget.scrapMode && _toType == 'پروژه' && _toProjectId == null) {
      showAppSnack(context, 'پروژه مقصد را انتخاب کنید', isError: true);
      return;
    }
    final qty = int.tryParse(_qty.text) ?? 0;
    if (qty <= 0) {
      showAppSnack(context, 'تعداد معتبر وارد کنید', isError: true);
      return;
    }
    if (qty > _from!.quantity) {
      showAppSnack(context, 'موجودی مبدأ فقط ${PersianUtils.toFaNum(_from!.quantity)} عدد است', isError: true);
      return;
    }
    setState(() => _saving = true);
    try {
      await ToolStock.transfer(
        toolId: _toolId!,
        from: _from!,
        toType: widget.scrapMode ? 'ضایعات' : _toType,
        toProjectId: widget.scrapMode ? null : (_toType == 'پروژه' ? _toProjectId : null),
        quantity: qty,
        note: _note.text.trim(),
        eventType: widget.scrapMode ? 'ضایعات' : 'انتقال',
      );
      if (mounted) {
        showAppSnack(context, widget.scrapMode ? 'ضایعات ثبت شد' : 'انتقال ثبت شد');
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) showAppSnack(context, friendlyError(e), isError: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
}

// ---------------------------------------------------------------------------
// رویدادهای ساده (خرابی/تعمیر/مفقودی/خرید جایگزین)
// ---------------------------------------------------------------------------
class ToolEventFormScreen extends ConsumerStatefulWidget {
  final String eventType;
  final String? toolId;
  const ToolEventFormScreen({super.key, required this.eventType, this.toolId});
  @override
  ConsumerState<ToolEventFormScreen> createState() => _ToolEventFormScreenState();
}

class _ToolEventFormScreenState extends ConsumerState<ToolEventFormScreen> {
  String? _toolId;
  final _receipt = ReceiptCapture();
  final _tracking = TextEditingController();
  final _cost = TextEditingController();
  final _qty = TextEditingController(text: '1');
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
      appBar: AppBar(title: Text(widget.eventType)),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        tools.when(
          data: (list) => SearchSelectField(
            label: 'انتخاب ابزار *',
            icon: Icons.handyman,
            value: _toolId,
            searchHint: 'نام، کد یا سریال ابزار را تایپ کنید…',
            emptyText: 'ابزاری با این مشخصات پیدا نشد',
            options: searchOptionsFromRows(
              list,
              label: (t) => '${t['name']} (${t['code'] ?? '-'})',
              subtitle: (t) => (t['serial_number'] ?? '').toString(),
              keywords: (t) => '${t['code'] ?? ''} ${t['serial_number'] ?? ''} ${t['brand'] ?? ''}',
            ),
            onChanged: (v) => setState(() => _toolId = v),
          ),
          loading: () => const LinearProgressIndicator(),
          error: (_, __) => const SizedBox.shrink(),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _cost,
          keyboardType: TextInputType.number, inputFormatters: [MoneyInputFormatter()],
          decoration: InputDecoration(
              labelText: widget.eventType == 'خرید جایگزین' ? 'مبلغ خرید (تومان)' : 'هزینه تعمیر/خسارت (تومان)'),
        ),
        const SizedBox(height: 12),
        TextField(controller: _qty, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'تعداد')),
        const SizedBox(height: 12),
        TextField(controller: _desc, maxLines: 3, decoration: const InputDecoration(labelText: 'توضیحات / شرح رویداد')),
        const SizedBox(height: 12),
        // رسید پرداخت تعمیر/خرید جایگزین — برای هر رویدادی که هزینه دارد
        ReceiptImportBar(
          title: widget.eventType == 'تعمیر' ? 'چسباندن رسید هزینه تعمیر' : 'چسباندن رسید (اختیاری)',
          onImported: (res) => setState(() {
            _receipt.apply(res);
            final r = res.parsed;
            if (r?.amount != null && r!.amount! > 0 && parseMoney(_cost.text) == 0) {
              _cost.text = r.amount!.toString();
            }
            if ((r?.trackingNumber ?? '').isNotEmpty) _tracking.text = r!.trackingNumber!;
          }),
        ),
        if (_tracking.text.trim().isNotEmpty) ...[
          const SizedBox(height: 8),
          Text('شماره پیگیری رسید: ${PersianUtils.toFa(_tracking.text.trim())}',
              style: TextStyle(fontSize: 10.5, color: AppColors.textMuted(Theme.of(context).brightness))),
        ],
        const SizedBox(height: 16),
        if (widget.eventType == 'خرید جایگزین')
          OutlinedButton.icon(
            onPressed: () => Navigator.push(
                context, MaterialPageRoute(builder: (_) => ToolFormScreen(presetPurchasePrice: int.tryParse(_cost.text)))),
            icon: const Icon(Icons.add),
            label: const Text('ثبت ابزار جدید'),
          ),
        const SizedBox(height: 16),
        SizedBox(
          height: 50,
          child: ElevatedButton(
            onPressed: _saving ? null : _save,
            child: _saving
                ? const CircularProgressIndicator(color: Colors.white)
                : const Text('ثبت رویداد'),
          ),
        ),
      ]),
    );
  }

  Future<void> _save() async {
    if (_toolId == null) {
      showAppSnack(context, 'ابزار را انتخاب کنید', isError: true);
      return;
    }
    setState(() => _saving = true);
    try {
      final now = DateTime.now().toIso8601String();
      final cost = parseMoney(_cost.text);
      final updates = <String, dynamic>{'updated_at': now};
      switch (widget.eventType) {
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
      await AppDatabase.insert('tool_events', {
        'id': uid('tev'),
        'tool_id': _toolId,
        'event_type': widget.eventType,
        'quantity': int.tryParse(_qty.text) ?? 1,
        'date': now,
        'cost': cost,
        'description': _desc.text,
        'created_at': now,
      });
      if (widget.eventType == 'تعمیر' && cost != null && cost > 0) {
        await AppDatabase.insert('transactions', {
          'id': uid('tx'),
          'type': 'پرداخت',
          'title': 'هزینه تعمیر ابزار',
          'amount': cost,
          'date': now,
          'category': 'تعمیرات',
          'method': 'واریز',
          'tracking_number': _tracking.text.trim().isEmpty ? null : _tracking.text.trim(),
          'description': _desc.text,
          ..._receipt.columns,
          'created_at': now,
          'updated_at': now,
        });
      }
      await AppDatabase.logAudit('tool_event', _toolId, widget.eventType, _desc.text);
      ref.invalidate(toolsProvider);
      ref.invalidate(accountingProvider);
      if (mounted) {
        showAppSnack(context, 'رویداد ثبت شد');
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) showAppSnack(context, friendlyError(e), isError: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
}

// ---------------------------------------------------------------------------
// تاریخچه گردش
// ---------------------------------------------------------------------------
class ToolEventsScreen extends StatelessWidget {
  final String? toolId;
  const ToolEventsScreen({super.key, this.toolId});

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    return Scaffold(
      appBar: AppBar(title: Text(toolId == null ? 'تاریخچه گردش ابزار' : 'تاریخچه این ابزار')),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: AppDatabase.query('tool_events',
            where: toolId == null ? null : 'tool_id = ?', whereArgs: toolId == null ? null : [toolId], orderBy: 'date DESC', limit: 300),
        builder: (c, snap) {
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          if (snap.data!.isEmpty) return const EmptyState(icon: Icons.history, message: 'رویدادی ثبت نشده است');
          return FutureBuilder<List<Map<String, dynamic>>>(
            future: AppDatabase.query('tools'),
            builder: (c2, s2) {
              final names = <String, String>{for (final t in (s2.data ?? [])) t['id'] as String: t['name'] as String};
              return ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: snap.data!.length,
                itemBuilder: (c, i) {
                  final e = snap.data![i];
                  final type = (e['event_type'] as String?) ?? '';
                  final color = type == 'ضایعات' || type == 'خرابی' || type == 'مفقودی'
                      ? AppColors.danger
                      : (type == 'تعمیر' || type == 'بازگشت به انبار' ? AppColors.success : AppColors.primary);
                  final from = e['from_location'] as String?;
                  final to = e['to_location'] as String?;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: GlassCard(
                      padding: const EdgeInsets.all(12),
                      child: Row(children: [
                        Container(
                          padding: const EdgeInsets.all(9),
                          decoration: BoxDecoration(color: color.withOpacity(0.12), borderRadius: BorderRadius.circular(12)),
                          child: Icon(
                              type == 'انتقال'
                                  ? Icons.swap_horiz
                                  : (type == 'بازگشت به انبار'
                                      ? Icons.warehouse
                                      : (type == 'تعمیر' ? Icons.build : Icons.history)),
                              size: 18,
                              color: color),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text('$type${e['quantity'] != null ? ' • ${PersianUtils.toFaNum((e['quantity'] as int?) ?? 1)} عدد' : ''}',
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                            if (from != null && to != null)
                              Text('$from ← $to', style: TextStyle(fontSize: 11, color: AppColors.textSecondary(brightness))),
                            if (toolId == null)
                              Text(names[e['tool_id']] ?? 'ابزار', style: TextStyle(fontSize: 11, color: AppColors.textMuted(brightness))),
                            Text(PersianUtils.formatDate(DateTime.tryParse(e['date'] as String? ?? '') ?? DateTime.now()),
                                style: TextStyle(fontSize: 10, color: AppColors.textMuted(brightness))),
                          ]),
                        ),
                      ]),
                    ),
                  );
                },
              );
            },
          );
        },
      ),
    );
  }
}
