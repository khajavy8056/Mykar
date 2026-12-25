import '../../core/utils/money_input.dart';
import '../../core/utils/error_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/accounting/accounting_engine.dart';
import '../../core/help/help_content.dart';
import '../../core/help/help_widgets.dart';
import '../../core/accounting/accounting_repository.dart';
import '../../core/database/activity_log.dart';
import '../../core/database/app_database.dart';
import '../../core/providers.dart';
import '../../core/settings/app_sounds.dart';
import '../../core/accounting/wage_rules.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/decor.dart';
import '../../core/utils/clock_service.dart';
import '../../core/utils/list_ordering.dart';
import '../../core/utils/smart_search.dart';
import '../../core/utils/persian_utils.dart';
import '../../core/widgets/common_widgets.dart';
import '../../core/widgets/progress_editor.dart';
import '../../core/widgets/quick_actions.dart';
import '../../core/database/entity_deletion.dart';
import '../../core/widgets/entity_delete_sheet.dart';
import '../../core/widgets/expandable_row.dart';
import '../attendance/attendance_screen.dart';
import '../attendance/shift_pause.dart';
import '../finance/transaction_form_screen.dart';
import '../finance/transactions_screen.dart';
import '../../core/settings/money_visibility.dart';

class ProjectsScreen extends ConsumerStatefulWidget {
  const ProjectsScreen({super.key});
  @override
  ConsumerState<ProjectsScreen> createState() => _ProjectsScreenState();
}

class _ProjectsScreenState extends ConsumerState<ProjectsScreen> {
  String _query = '';
  String? _statusFilter;

  @override
  Widget build(BuildContext context) {
    final projects = ref.watch(projectsProvider);
    return MoneyScope(child: Scaffold(
      body: Column(
        children: [
          const GradientHeader(
            title: 'پروژه‌ها',
            subtitle: 'مدیریت کامل پرونده هر پروژه',
            trailing: Row(mainAxisSize: MainAxisSize.min, children: [
              SectionHelpButton(sectionId: 'projects', color: Colors.white),
              MoneyVisibilityButton(color: Colors.white),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: TextField(
              decoration: InputDecoration(hintText: 'جستجو در پروژه‌ها...', prefixIcon: const Icon(Icons.search)),
              onChanged: (v) => setState(() => _query = v),
            ),
          ),
          SizedBox(
            height: 40,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                _FilterChip(label: 'همه', selected: _statusFilter == null, onTap: () => setState(() => _statusFilter = null)),
                ...['فعال', 'در حال برنامه‌ریزی', 'متوقف', 'تکمیل‌شده'].map((s) => _FilterChip(label: s, selected: _statusFilter == s, onTap: () => setState(() => _statusFilter = s))),
              ],
            ),
          ),
          Expanded(
            child: projects.when(
              data: (list) {
                final matched = list.where((p) {
                  final q = _query.trim();
                  // جستجوی کلمه‌محور: «نیلوفر» یا «تجاری نیلوفر» هر دو پیدا می‌شوند
                  final matchQ = SmartSearch.anyField(
                    [p['name'], p['client_name'], p['code'], p['city'], p['province'], p['client_phone']],
                    q,
                  );
                  final matchS = _statusFilter == null || p['status'] == _statusFilter;
                  return matchQ && matchS;
                });
                // تکمیل‌شده/لغو‌شده/متوقف همیشه انتهای فهرست
                final filtered = ListOrdering.sortByRank(
                  matched,
                  (p) => ListOrdering.projectRank(p['status'] as String?),
                );
                if (filtered.isEmpty) {
                  return EmptyState(icon: Icons.apartment, message: 'پروژه‌ای یافت نشد', actionLabel: 'پروژه جدید', onAction: () => _openForm(context));
                }
                return RefreshIndicator(
                  onRefresh: () async => ref.invalidate(projectsProvider),
                  child: ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: filtered.length,
                    itemBuilder: (c, i) {
                      final p = filtered[i];
                      final progress = (p['progress'] as int?) ?? 0;
                      final closed = ListOrdering.projectRank(p['status'] as String?) > 0;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Opacity(
                          opacity: closed ? 0.62 : 1,
                          child: GlassCard(
                          onTap: () => _openDetail(context, p),
                          padding: EdgeInsets.zero,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // هدر تصویری پروژه (پس‌زمینه + آیکون + پیشرفت)
                              ClipRRect(
                                borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
                                child: Stack(
                                  children: [
                                    Image.asset(Decor.backdropOf(p['backdrop_key'] as String?),
                                        height: 86, width: double.infinity, fit: BoxFit.cover,
                                        errorBuilder: (c, e, st) => Container(height: 86, color: AppColors.primary)),
                                    Container(
                                      height: 86,
                                      decoration: BoxDecoration(
                                        gradient: LinearGradient(
                                            begin: Alignment.topCenter,
                                            end: Alignment.bottomCenter,
                                            colors: [Colors.black.withOpacity(0.1), Colors.black.withOpacity(0.55)]),
                                      ),
                                    ),
                                    Positioned.fill(
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                        child: Row(children: [
                                          Container(
                                            padding: const EdgeInsets.all(9),
                                            decoration: BoxDecoration(
                                              color: Colors.white.withOpacity(0.22),
                                              borderRadius: BorderRadius.circular(13),
                                              border: Border.all(color: Colors.white24),
                                            ),
                                            child: Icon(Decor.resolveIcon(p['icon_key'] as String?), color: Colors.white, size: 20),
                                          ),
                                          const SizedBox(width: 10),
                                          Expanded(
                                            child: Column(
                                              mainAxisAlignment: MainAxisAlignment.center,
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                Text(p['name'] as String,
                                                    maxLines: 1,
                                                    overflow: TextOverflow.ellipsis,
                                                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15)),
                                                Text('پیشرفت ${PersianUtils.percentText(progress.toDouble())}',
                                                    style: const TextStyle(color: Colors.white70, fontSize: 10)),
                                                MoneyValue(p['contract_amount'] as int? ?? 0, withToman: true,
                                                    style: const TextStyle(color: Colors.white70, fontSize: 10)),
                                              ],
                                            ),
                                          ),
                                          Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                                            Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                              decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(10)),
                                              child: Text(p['status'] as String, style: const TextStyle(color: Colors.white, fontSize: 9)),
                                            ),
                                          ]),
                                        ]),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Padding(
                                padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
                                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                  ProgressBar(value: progress.toDouble()),
                                  if ((p['client_name'] as String?)?.isNotEmpty ?? false) ...[
                                    const SizedBox(height: 8),
                                    Row(children: [
                                      Icon(Icons.person_outline, size: 13, color: AppColors.textMuted(Theme.of(context).brightness)),
                                      const SizedBox(width: 4),
                                      Text('کارفرما: ${p['client_name']}',
                                          style: TextStyle(fontSize: 11, color: AppColors.textSecondary(Theme.of(context).brightness))),
                                    ]),
                                  ],
                                ]),
                              ),
                            ],
                          ),
                          ),
                        ),
                      );
                    },
                  ),
                );
              },
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text(friendlyError(e))),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(onPressed: () => _openForm(context), icon: const Icon(Icons.add), label: const Text('پروژه جدید')),
    ));
  }

  void _openDetail(BuildContext context, Map<String, dynamic> p) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => ProjectDetailScreen(projectId: p['id'] as String)));
  }

  void _openForm(BuildContext context) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => const ProjectFormScreen()));
    ref.invalidate(projectsProvider);
  }
}

class _FilterChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _FilterChip({required this.label, required this.selected, required this.onTap});
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 8),
      child: ChoiceChip(label: Text(label), selected: selected, onSelected: (_) => onTap()),
    );
  }
}

class ProjectFormScreen extends StatefulWidget {
  final Map<String, dynamic>? existing;
  const ProjectFormScreen({super.key, this.existing});
  @override
  State<ProjectFormScreen> createState() => _ProjectFormScreenState();
}

class _ProjectFormScreenState extends State<ProjectFormScreen> {
  final _name = TextEditingController();
  final _code = TextEditingController();
  final _client = TextEditingController();
  final _phone = TextEditingController();
  final _city = TextEditingController();
  final _province = TextEditingController();
  final _address = TextEditingController();
  final _contract = TextEditingController();
  final _advance = TextEditingController();
  final _desc = TextEditingController();
  String _status = 'در حال برنامه‌ریزی';
  int _progress = 0;
  bool _saving = false;
  String? _iconKey;
  String? _backdropKey;
  String? _colorKey;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    if (e != null) {
      _name.text = e['name'] ?? '';
      _code.text = e['code'] ?? '';
      _client.text = e['client_name'] ?? '';
      _phone.text = e['client_phone'] ?? '';
      _city.text = e['city'] ?? '';
      _province.text = e['province'] ?? '';
      _address.text = e['address'] ?? '';
      // مقدار ذخیره‌شده با جداکنندهٔ سه‌رقمی و ارقام قابل ویرایش نمایش داده می‌شود
      _contract.text = moneyFieldText(e['contract_amount']);
      _advance.text = moneyFieldText(e['advance_amount']);
      _desc.text = e['description'] ?? '';
      _status = e['status'] ?? _status;
      _progress = e['progress'] ?? 0;
      _iconKey = e['icon_key'] as String?;
      _backdropKey = e['backdrop_key'] as String?;
      _colorKey = e['color_key'] as String?;
    }
    _iconKey ??= Decor.randomIconKey();
    _backdropKey ??= Decor.randomBackdrop();
    _colorKey ??= Decor.randomColorKey();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.existing == null ? 'پروژه جدید' : 'ویرایش پروژه'),
        actions: const [SectionHelpButton(sectionId: 'projects')],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // انتخاب ظاهر پروژه: پس‌زمینه + آیکون + رنگ
          GestureDetector(
            onTap: _pickBackdrop,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(22),
              child: Stack(children: [
                Image.asset(Decor.backdropOf(_backdropKey), height: 120, width: double.infinity, fit: BoxFit.cover,
                    errorBuilder: (c, e, st) => Container(height: 120, color: AppColors.primary)),
                Container(
                  height: 120,
                  decoration: BoxDecoration(
                      gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter,
                          colors: [Colors.black.withOpacity(0.05), Colors.black.withOpacity(0.6)])),
                ),
                Positioned.fill(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Row(children: [
                      GestureDetector(
                        onTap: _pickIcon,
                        child: Container(
                          padding: const EdgeInsets.all(13),
                          decoration: BoxDecoration(color: Colors.white.withOpacity(0.22), borderRadius: BorderRadius.circular(16)),
                          child: Icon(Decor.resolveIcon(_iconKey), color: Colors.white, size: 24),
                        ),
                      ),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Text('برای تغییر پس‌زمینه ضربه بزنید • آیکون را از ۵۰ گزینه انتخاب کنید',
                            style: TextStyle(color: Colors.white, fontSize: 11)),
                      ),
                    ]),
                  ),
                ),
              ]),
            ),
          ),
          const SizedBox(height: 8),
          Wrap(spacing: 8, children: Decor.palette.map((c) {
            final active = _colorKey == Decor.colorKey(c);
            return GestureDetector(
              onTap: () => setState(() => _colorKey = Decor.colorKey(c)),
              child: Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  color: c,
                  shape: BoxShape.circle,
                  border: Border.all(color: active ? Colors.white : Colors.transparent, width: 2),
                  boxShadow: [BoxShadow(color: c.withOpacity(0.35), blurRadius: 6, offset: const Offset(0, 2))],
                ),
              ),
            );
          }).toList()),
          const SizedBox(height: 12),
          TextField(controller: _name, decoration: const InputDecoration(labelText: 'نام پروژه *')),
          const SizedBox(height: 12),
          Row(children: [Expanded(child: TextField(controller: _code, decoration: const InputDecoration(labelText: 'کد اختصاصی'))), const SizedBox(width: 12), Expanded(child: TextField(controller: _client, decoration: const InputDecoration(labelText: 'نام کارفرما')))]),
          const SizedBox(height: 12),
          Row(children: [Expanded(child: TextField(controller: _phone, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'شماره تماس'))), const SizedBox(width: 12), Expanded(child: TextField(controller: _city, decoration: const InputDecoration(labelText: 'شهر')))]),
          const SizedBox(height: 12),
          TextField(controller: _province, decoration: const InputDecoration(labelText: 'استان')),
          const SizedBox(height: 12),
          TextField(controller: _address, decoration: const InputDecoration(labelText: 'آدرس')),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(child: TextField(controller: _contract, keyboardType: TextInputType.number, inputFormatters: const [MoneyInputFormatter()], decoration: InputDecoration(labelText: 'مبلغ قرارداد (تومان)', suffixIcon: const FieldHelpIcon(content: HelpBook.contractAmount)))),
            const SizedBox(width: 12),
            Expanded(child: TextField(controller: _advance, keyboardType: TextInputType.number, inputFormatters: const [MoneyInputFormatter()], decoration: InputDecoration(labelText: 'پیش‌پرداخت (تومان)', suffixIcon: const FieldHelpIcon(content: HelpBook.advanceAmount)))),
          ]),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            value: _status,
            decoration: const InputDecoration(labelText: 'وضعیت'),
            items: ['در حال برنامه‌ریزی', 'آماده شروع', 'فعال', 'متوقف', 'تکمیل‌شده', 'لغوشده'].map((s) => DropdownMenuItem(value: s, child: Text(s))).toList(),
            onChanged: (v) => setState(() => _status = v ?? _status),
          ),
          const SizedBox(height: 12),
          Text('پیشرفت: ${PersianUtils.percentText(_progress.toDouble())}'),
          Slider(value: _progress.toDouble(), min: 0, max: 100, divisions: 20, label: PersianUtils.percentText(_progress.toDouble()), onChanged: (v) => setState(() => _progress = v.round())),
          TextField(controller: _desc, maxLines: 3, decoration: const InputDecoration(labelText: 'توضیحات')),
          const SizedBox(height: 20),
          SizedBox(height: 50, child: ElevatedButton(onPressed: _saving ? null : _save, child: _saving ? const CircularProgressIndicator(color: Colors.white) : const Text('ذخیره پروژه'))),
        ],
      ),
    );
  }

  Future<void> _pickIcon() async {
    await showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (c) => IconPickerSheet(selected: _iconKey, onPick: (k) => setState(() => _iconKey = k)),
    );
  }

  Future<void> _pickBackdrop() async {
    await showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (c) => BackdropPickerSheet(selected: _backdropKey, onPick: (b) => setState(() => _backdropKey = b)),
    );
  }

  Future<void> _save() async {
    if (_name.text.trim().isEmpty) {
      showAppSnack(context, 'نام پروژه الزامی است', isError: true);
      return;
    }
    // اعتبارسنجی مبلغ‌ها پیش از ذخیره — ورودی نامعتبر هرگز بی‌صدا صفر نمی‌شود
    final contractError = moneyInputError(_contract.text);
    final advanceError = moneyInputError(_advance.text);
    if (contractError != null || advanceError != null) {
      showAppSnack(context, contractError ?? advanceError!, isError: true);
      return;
    }
    setState(() => _saving = true);
    final now = DateTime.now().toIso8601String();
    final data = {
      'name': _name.text.trim(),
      'code': _code.text.trim(),
      'client_name': _client.text.trim(),
      'client_phone': _phone.text.trim(),
      'province': _province.text.trim(),
      'city': _city.text.trim(),
      'address': _address.text.trim(),
      'contract_amount': parseMoney(_contract.text),
      'advance_amount': parseMoney(_advance.text),
      'description': _desc.text.trim(),
      'status': _status,
      'progress': _progress,
      'icon_key': _iconKey,
      'backdrop_key': _backdropKey,
      'color_key': _colorKey,
      'updated_at': now,
    };
    try {
      if (widget.existing == null) {
        await AppDatabase.insert('projects', {...data, 'id': uid('prj'), 'created_at': now});
        await AppDatabase.logAudit('project', null, 'create', _name.text.trim());
      } else {
        await AppDatabase.update('projects', data, where: 'id = ?', whereArgs: [widget.existing!['id']]);
      }
      if (mounted) {
        showAppSnack(context, 'پروژه ذخیره شد');
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) showAppSnack(context, friendlyError(e, action: 'ذخیره'), isError: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
}

class ProjectDetailScreen extends ConsumerWidget {
  final String projectId;
  const ProjectDetailScreen({super.key, required this.projectId});

  /// ثبت سریع دریافتی/هزینه از داخل پروفایل پروژه — پروژه از پیش انتخاب است
  Future<void> _quickTransaction(BuildContext context, WidgetRef ref, Map<String, dynamic> project, String type) async {
    final id = project['id'] as String;
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => TransactionFormScreen(type: type, projectId: id)),
    );
    ref.invalidate(projectDetailProvider(id));
    ref.invalidate(projectsProvider);
    ref.invalidate(accountingProvider);
    ref.invalidate(transactionsProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detail = ref.watch(projectDetailProvider(projectId));
    return MoneyScope(child: Scaffold(
      appBar: AppBar(title: const Text('جزئیات پروژه'), actions: [
        const SectionHelpButton(sectionId: 'projects'),
        const MoneyVisibilityButton(),
        IconButton(icon: const Icon(Icons.edit), onPressed: () async {
          final p = await ref.read(projectDetailProvider(projectId).future);
          if (p != null && context.mounted) {
            await Navigator.push(context, MaterialPageRoute(builder: (_) => ProjectFormScreen(existing: p)));
            ref.invalidate(projectDetailProvider(projectId));
            ref.invalidate(projectsProvider);
          }
        }),
        DeleteIconButton(
          kind: EntityKind.project,
          id: projectId,
          name: (detail.valueOrNull?['name'] as String?) ?? 'این پروژه',
          onDeleted: () async {
            ref.invalidate(projectsProvider);
            ref.invalidate(projectDetailProvider(projectId));
            ref.invalidate(accountingProvider);
            if (context.mounted) Navigator.pop(context);
          },
        ),
      ]),
      body: detail.when(
        data: (p) {
          if (p == null) return const Center(child: Text('پروژه یافت نشد'));
          return DefaultTabController(
            length: 4,
            child: Column(
              children: [
                Stack(children: [
                  Image.asset(Decor.backdropOf(p['backdrop_key'] as String?),
                      height: 130, width: double.infinity, fit: BoxFit.cover,
                      errorBuilder: (c, e, st) => Container(height: 130, color: AppColors.primary)),
                  Container(
                    height: 130,
                    decoration: BoxDecoration(
                        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter,
                            colors: [Colors.black.withOpacity(0.1), Colors.black.withOpacity(0.6)])),
                  ),
                  Positioned.fill(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(mainAxisAlignment: MainAxisAlignment.end, crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Row(children: [
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(color: Colors.white.withOpacity(0.22), borderRadius: BorderRadius.circular(14)),
                            child: Icon(Decor.resolveIcon(p['icon_key'] as String?), color: Colors.white, size: 22),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(p['name'] as String, style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
                              Text('کد: ${p['code'] ?? '-'}', style: const TextStyle(color: Colors.white70, fontSize: 11)),
                            ]),
                          ),
                          StatusBadge(status: p['status'] as String, color: Colors.white),
                        ]),
                      ]),
                    ),
                  ),
                // دو آیکون کوچک و در دسترس برای ثبت واریزی و خرج همین پروژه
                Positioned(
                  top: 8,
                  right: 10,
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    QuickActionChip(
                      icon: Icons.south_west,
                      label: 'دریافتی',
                      color: AppColors.success,
                      onTap: () => _quickTransaction(context, ref, p, 'دریافت'),
                    ),
                    const SizedBox(width: 6),
                    QuickActionChip(
                      icon: Icons.north_east,
                      label: 'هزینه',
                      color: AppColors.danger,
                      onTap: () => _quickTransaction(context, ref, p, 'پرداخت'),
                    ),
                  ]),
                ),
                ]),
                const TabBar(tabs: [Tab(text: 'خلاصه'), Tab(text: 'مالی'), Tab(text: 'نیروها'), Tab(text: 'وظایف')]),
                Expanded(
                  child: TabBarView(children: [
                    _SummaryTab(project: p),
                    _FinanceTab(projectId: projectId),
                    _StaffTab(projectId: projectId),
                    _TasksTab(projectId: projectId),
                  ]),
                ),
              ],
            ),
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text(friendlyError(e))),
      ),
    ));
  }
}

class _SummaryTab extends StatelessWidget {
  final Map<String, dynamic> project;
  const _SummaryTab({required this.project});
  @override
  Widget build(BuildContext context) {
    return ListView(padding: const EdgeInsets.all(16), children: [
      GlassCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        MoneyValue(project['contract_amount'] as int? ?? 0, withToman: true, prefix: 'قرارداد: ', style: const TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 6),
        MoneyValue(project['advance_amount'] as int? ?? 0, withToman: true, prefix: 'پیش‌پرداخت: '),
        const SizedBox(height: 6),
        Text('کارفرما: ${project['client_name'] ?? '-'} — ${project['client_phone'] ?? ''}'),
        const SizedBox(height: 6),
        Text('محل: ${project['province'] ?? ''} ${project['city'] ?? ''} ${project['address'] ?? ''}'),
        const SizedBox(height: 10),
        // پیشرفت را همین‌جا با نگه‌داشتن و کشیدن می‌شود تغییر داد (بدون فرم ویرایش)
        ProjectProgressEditor(
          projectId: project['id'] as String,
          value: ((project['progress'] as int?) ?? 0),
        ),
        if ((project['description'] as String?)?.isNotEmpty ?? false) ...[const SizedBox(height: 8), Text(project['description'] as String)],
      ])),
      const SizedBox(height: 12),
      _ProjectActivity(projectId: project['id'] as String),
    ]);
  }
}

class _FinanceTab extends ConsumerWidget {
  final String projectId;
  const _FinanceTab({required this.projectId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return FutureBuilder(
      future: AccountingRepository.load(),
      builder: (c, snap) {
        if (!snap.hasData) return const Center(child: CircularProgressIndicator());
        final engine = snap.data!;
        final project = engine.projects.where((p) => p['id'] == projectId).toList();
        if (project.isEmpty) return const EmptyState(icon: Icons.receipt_long, message: 'پروژه یافت نشد');
        final pnl = engine.projectPnlBase(project.first);

        return ListView(padding: const EdgeInsets.all(16), children: [
          Row(children: [
            Expanded(child: StatCard(title: 'دریافتی نقدی', amount: pnl.cashIn, icon: Icons.download, color: AppColors.success)),
            const SizedBox(width: 12),
            Expanded(child: StatCard(title: 'پرداختی نقدی', amount: pnl.cashOut, icon: Icons.upload, color: AppColors.danger)),
          ]),
          const SizedBox(height: 12),
          GlassCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('صورت سود و زیان پروژه (تعهدی)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
              const SizedBox(height: 8),
              _line('درآمد شناسایی‌شده (${PersianUtils.percentText(pnl.progress.toDouble())} پیشرفت)', pnl.recognizedRevenue, color: AppColors.success),
              _line('هزینه مستقیم', pnl.directCost),
              _line('دستمزد نیرو', pnl.laborCost),
              _line('مصالح مصرفی', pnl.materialCost),
              const Divider(height: 14),
              _line(pnl.profit >= 0 ? 'سود پروژه' : 'زیان پروژه', pnl.profit, color: pnl.profit >= 0 ? AppColors.success : AppColors.danger, bold: true),
              _line('مطالبات از کارفرما', pnl.receivable, color: AppColors.accent),
              _line('جریان نقدی پروژه', pnl.cashFlow),
            ]),
          ),
          if (pnl.costByCategory.isNotEmpty) ...[
            const SizedBox(height: 12),
            GlassCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('ترکیب هزینه‌ها', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                const SizedBox(height: 8),
                ...pnl.costByCategory.entries.map((e) => Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                        Text(e.key, style: TextStyle(fontSize: 11, color: Colors.grey.shade700)),
                        MoneyValue(e.value, withToman: true, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
                      ]),
                    )),
              ]),
            ),
          ],
          const SizedBox(height: 12),
          const Text('تراکنش‌های مالی این پروژه', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
          const SizedBox(height: 4),
          Text('هر ردیف را باز کنید تا جزئیات کامل (تاریخ، ساعت، روش و شماره پیگیری) را ببینید',
              style: TextStyle(fontSize: 10, color: AppColors.textMuted(Theme.of(context).brightness))),
          const SizedBox(height: 8),
          FutureBuilder<List<Map<String, dynamic>>>(
            future: AppDatabase.query('transactions', where: 'project_id = ?', whereArgs: [projectId], orderBy: 'date DESC', limit: 100),
            builder: (c2, s2) {
              final list = s2.data ?? const <Map<String, dynamic>>[];
              if (s2.connectionState != ConnectionState.done) return const LinearProgressIndicator();
              if (list.isEmpty) {
                return GlassCard(
                  padding: const EdgeInsets.all(12),
                  child: Text('هنوز تراکنشی برای این پروژه ثبت نشده است',
                      style: TextStyle(fontSize: 11, color: AppColors.textMuted(Theme.of(context).brightness))),
                );
              }
              return Column(children: list.map((t) {
                final isIn = t['type'] == 'دریافت';
                final color = isIn ? AppColors.success : AppColors.danger;
                final date = DateTime.tryParse((t['date'] ?? '') as String) ?? DateTime.now();
                return Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: ExpandableRow(
                    hint: 'جزئیات تراکنش',
                    summary: Row(children: [
                      Icon(isIn ? Icons.download : Icons.upload, size: 16, color: color),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text((t['title'] ?? '').toString(), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600), maxLines: 1, overflow: TextOverflow.ellipsis),
                          Text('${PersianUtils.formatDate(date)} • ${t['category'] ?? t['type']}', style: const TextStyle(fontSize: 10)),
                        ]),
                      ),
                      MoneyText((t['amount'] as int?) ?? 0, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: color)),
                    ]),
                    details: [
                      DetailLine(label: 'تاریخ', value: PersianUtils.formatDate(date), icon: Icons.calendar_month),
                      DetailLine(label: 'ساعت', value: (t['time'] ?? '-').toString(), icon: Icons.schedule),
                      DetailLine(label: 'مبلغ', amount: (t['amount'] as int?) ?? 0, withToman: true, icon: Icons.payments_outlined),
                      DetailLine(label: 'دسته', value: (t['category'] ?? '-').toString(), icon: Icons.label_outline),
                      DetailLine(label: 'روش', value: (t['method'] ?? '-').toString(), icon: Icons.credit_card),
                      DetailLine(label: 'پیگیری', value: (t['tracking_number'] ?? '-').toString(), icon: Icons.confirmation_number_outlined),
                      if (((t['description'] ?? '') as String).isNotEmpty)
                        DetailLine(label: 'توضیح', value: t['description'] as String, icon: Icons.notes),
                    ],
                  ),
                );
              }).toList());
            },
          ),
          const SizedBox(height: 8),
          GlassCard(
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const TransactionsScreen())),
            child: const Row(children: [
              Icon(Icons.receipt_long, color: AppColors.primary, size: 18),
              SizedBox(width: 8),
              Expanded(child: Text('مشاهده همه تراکنش‌ها', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600))),
              Icon(Icons.chevron_left, size: 18),
            ]),
          ),
        ]);
      },
    );
  }

  Widget _line(String label, int value, {Color? color, bool bold = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Expanded(child: Text(label, style: TextStyle(fontSize: 11, color: Colors.grey.shade600))),
          MoneyText(value, withToman: true,
              style: TextStyle(fontSize: 11, fontWeight: bold ? FontWeight.bold : FontWeight.w600, color: color)),
        ]),
      );
}

/// نیروی انسانی پروژه — بر پایه سوابق واقعی حضور و غیاب
/// (بخش تخصیص دستی حذف شد؛ حضور در هر پروژه، خودش سابقه فعالیت است)
class _StaffTab extends StatefulWidget {
  final String projectId;
  const _StaffTab({required this.projectId});

  @override
  State<_StaffTab> createState() => _StaffTabState();
}

class _StaffTabState extends State<_StaffTab> {
  late Future<void> _reload = Future.value();

  void _refresh() => setState(() => _reload = Future.value());

  @override
  Widget build(BuildContext context) {
    final projectId = widget.projectId;
    return FutureBuilder(
      future: Future.wait([AccountingRepository.load(), _reload]),
      builder: (c, snap) {
        if (!snap.hasData) return const Center(child: CircularProgressIndicator());
        final engine = (snap.data as List).first as AccountingEngine;
        // --- تجمیع کارکرد واقعی هر نیرو در همین پروژه
        final rows = <String, Map<String, int>>{};
        for (final a in engine.attendance) {
          if ((a['project_id'] as String?) != projectId) continue;
          final empId = a['employee_id'] as String;
          final minutes = ((a['work_minutes'] as int?) ?? 0) + ((a['overtime_minutes'] as int?) ?? 0);
          final entry = rows.putIfAbsent(empId, () => {'minutes': 0, 'cost': 0, 'days': 0});
          entry['minutes'] = entry['minutes']! + minutes;
          entry['cost'] = entry['cost']! + engine.attendanceEarning(a);
          entry['days'] = entry['days']! + 1;
        }
        // --- اعضای پروژه: قرارداد، تخصیص یا کارکرد ثبت‌شده
        final memberIds = <String>{};
        memberIds.addAll(engine.projectContracts.where((x) => (x['project_id'] as String?) == projectId).map((x) => x['employee_id'] as String));
        memberIds.addAll(rows.keys);
        for (final a in engine.attendance) {
          if ((a['project_id'] as String?) == projectId) memberIds.add(a['employee_id'] as String);
        }
        final members = engine.employees.where((e) => memberIds.contains(e['id'])).toList();
        final openByMember = <String, Map<String, dynamic>>{};
        for (final a in engine.attendance) {
          if ((a['project_id'] as String?) != projectId) continue;
          final out = (a['check_out'] as String?) ?? '';
          if (out.isEmpty) openByMember[a['employee_id'] as String] = a;
        }
        final byEmployee = <String, List<Map<String, dynamic>>>{};
        for (final a in engine.attendance) {
          if ((a['project_id'] as String?) != projectId) continue;
          byEmployee.putIfAbsent(a['employee_id'] as String, () => []).add(a);
        }
        for (final list in byEmployee.values) {
          list.sort((x, y) => ((y['date'] ?? '') as String).compareTo((x['date'] ?? '') as String));
        }
        final totalCost = rows.values.fold<int>(0, (s, r) => s + (r['cost'] ?? 0));

        return ListView(padding: const EdgeInsets.all(16), children: [
          GlassCard(
            gradient: AppColors.primaryGradient,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Row(children: [
                Icon(Icons.groups, color: Colors.white, size: 18),
                SizedBox(width: 6),
                Text('نیروی انسانی این پروژه', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12)),
              ]),
              const SizedBox(height: 6),
              MoneyText(totalCost, withToman: true, style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold)),
              const SizedBox(height: 2),
              Text('${PersianUtils.toFaNum(members.length)} نیرو • نرخ هر نفر در همین پروژه، جدا از پروژه‌های دیگر',
                  style: const TextStyle(color: Colors.white70, fontSize: 10)),
            ]),
          ),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(
              child: FilledButton.icon(
                onPressed: () => _openAddMembers(context, projectId, engine),
                icon: const Icon(Icons.person_add_alt, size: 18),
                label: const Text('افزودن نیرو', style: TextStyle(fontSize: 12)),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: members.isEmpty ? null : () => _openGroupCheckIn(context, projectId, members, openByMember),
                icon: const Icon(Icons.login, size: 18),
                label: const Text('ورود گروهی', style: TextStyle(fontSize: 12)),
              ),
            ),
          ]),
          const SizedBox(height: 12),
          if (members.isEmpty)
            const EmptyState(icon: Icons.groups, message: 'هنوز نیرویی به این پروژه اضافه نشده — با دکمهٔ «افزودن نیرو» چند نفر را هم‌زمان اضافه کنید')
          else
            ...members.map((emp) {
              final id = emp['id'] as String;
              final name = '${emp['first_name']} ${emp['last_name']}';
              final stat = rows[id] ?? const {'minutes': 0, 'cost': 0, 'days': 0};
              final contract = engine.contractAt(id, ClockService.now(), projectId: projectId);
              final history = engine.contractsOf(id, projectId: projectId);
              final rate = engine.rateAt(id, ClockService.now(), projectId: projectId);
              final type = engine.wageTypeAt(id, ClockService.now(), projectId: projectId);
              final open = openByMember[id];
              final days = byEmployee[id] ?? const <Map<String, dynamic>>[];
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: ExpandableRow(
                  hint: 'قرارداد، نرخ و روزهای حضور این نیرو در پروژه',
                  summary: Row(children: [
                    EmployeeAvatar(assetKey: emp['avatar_key'] as String?, name: name, size: 38),
                    const SizedBox(width: 10),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(name, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                      Row(children: [
                        Text('$type • ', style: TextStyle(fontSize: 10.5, color: AppColors.textMuted(Theme.of(context).brightness))),
                        MoneyValue(rate, withToman: true, suffix: type == 'ساعتی' ? ' در ساعت' : ' در روز',
                            style: TextStyle(fontSize: 10.5, color: AppColors.textMuted(Theme.of(context).brightness))),
                      ]),
                      Text('${PersianUtils.toFaNum(stat['days']!)} روز • ${PersianUtils.durationText(Duration(minutes: stat['minutes']!))}',
                          style: TextStyle(fontSize: 10, color: AppColors.textMuted(Theme.of(context).brightness))),
                    ])),
                    Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                      MoneyText(stat['cost']!, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                      if (open != null)
                        Container(
                          margin: const EdgeInsets.only(top: 4),
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(color: AppColors.warning.withOpacity(0.16), borderRadius: BorderRadius.circular(8)),
                          child: Text('از ${PersianUtils.timeText(open['check_in'] as String?)}', style: const TextStyle(fontSize: 9, color: AppColors.warning, fontWeight: FontWeight.bold)),
                        ),
                    ]),
                  ]),
                  details: [
                    DetailLine(label: 'نوع قرارداد', value: type, icon: Icons.assignment_ind),
                    DetailLine(label: 'نرخ توافق‌شده', amount: rate, withToman: true, icon: Icons.payments_outlined),
                    DetailLine(label: 'شروع اعتبار', value: contract == null ? 'ثبت نشده' : PersianUtils.formatDate(DateTime.tryParse((contract['effective_from'] ?? '') as String) ?? DateTime.now()), icon: Icons.event_available),
                    DetailLine(label: 'مجموع دستمزد این پروژه', amount: stat['cost']!, withToman: true, icon: Icons.attach_money),
                    if (history.length > 1) ...[
                      const SizedBox(height: 8),
                      const Text('تاریخچهٔ تغییر دستمزد در این پروژه:', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 4),
                      ...history.reversed.skip(1).take(5).map((h) {
                        final d = DateTime.tryParse((h['effective_from'] ?? '') as String);
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 2),
                          child: Row(children: [
                            Text('از ${d == null ? '-' : PersianUtils.formatDate(d)}: ',
                                style: TextStyle(fontSize: 10, color: AppColors.textMuted(Theme.of(context).brightness))),
                            MoneyValue((h['rate'] as int?) ?? 0, withToman: true,
                                suffix: ((h['wage_type'] ?? '').toString().contains('ساعت')) ? ' در ساعت' : ' در روز',
                                style: TextStyle(fontSize: 10, color: AppColors.textMuted(Theme.of(context).brightness))),
                          ]),
                        );
                      }),
                    ],
                    const SizedBox(height: 8),
                    const Text('روزهای حضور:', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 4),
                    if (days.isEmpty)
                      Text('کارکردی ثبت نشده است', style: TextStyle(fontSize: 10.5, color: AppColors.textMuted(Theme.of(context).brightness)))
                    else
                      ...days.take(30).map((a) {
                        final d = DateTime.tryParse((a['date'] ?? '') as String);
                        final mins = ((a['work_minutes'] as int?) ?? 0) + ((a['overtime_minutes'] as int?) ?? 0);
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 2),
                          child: Row(children: [
                            SizedBox(width: 78, child: Text(d == null ? '-' : PersianUtils.formatDate(d), style: const TextStyle(fontSize: 10))),
                            Text('${PersianUtils.timeText(a['check_in'] as String?)} → ${PersianUtils.timeText(a['check_out'] as String?)}', style: const TextStyle(fontSize: 10)),
                            const Spacer(),
                            Text(PersianUtils.durationText(Duration(minutes: mins)), style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600)),
                          ]),
                        );
                      }),
                    const SizedBox(height: 8),
                    Wrap(spacing: 8, runSpacing: 6, children: [
                      OutlinedButton.icon(
                        onPressed: () => _openContract(context, projectId, emp, contract, engine),
                        icon: const Icon(Icons.edit, size: 14),
                        label: const Text('تغییر دستمزد این پروژه', style: TextStyle(fontSize: 10.5)),
                      ),
                      if (open == null)
                        OutlinedButton.icon(
                          onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => CheckInScreen(presetEmployeeId: id, presetProjectId: projectId))).then((_) => _refresh()),
                          icon: const Icon(Icons.login, size: 14),
                          label: const Text('ثبت ورود امروز', style: TextStyle(fontSize: 10.5)),
                        )
                      else
                        OutlinedButton.icon(
                          onPressed: () => showCheckOutSheet(context, open).then((_) => _refresh()),
                          icon: const Icon(Icons.logout, size: 14),
                          label: const Text('ثبت خروج', style: TextStyle(fontSize: 10.5)),
                        ),
                      // دکمهٔ ریز استراحت — فقط برای شیفت بازِ امروز
                      if (open != null)
                        ShiftPauseButton(attendance: open, withLabel: true, onChanged: _refresh),
                    ]),
                  ],
                ),
              );
            }),
        ]);
      },
    );
  }
}

// ---------------------------------------------------------------------------
// افزودن گروهی نیرو به پروژه + تعیین دستمزد مشترک
// ---------------------------------------------------------------------------
Future<void> _openAddMembers(BuildContext context, String projectId, AccountingEngine engine) async {
  final existing = engine.projectContracts.where((c) => (c['project_id'] as String?) == projectId).map((c) => c['employee_id']).toSet();
  final candidates = engine.employees.where((e) => !existing.contains(e['id']) && (e['status'] ?? 'فعال') != 'غیرفعال').toList();
  if (candidates.isEmpty) {
    _toast(context, 'همهٔ کارکنان فعال، قبلاً به این پروژه اضافه شده‌اند');
    return;
  }
  final selected = <String>{};
  var memberQuery = '';
  var type = 'روزمزد';
  final rate = TextEditingController(text: moneyFieldText(1500000));
  final effective = TextEditingController(text: PersianUtils.todayJalali());
  final note = TextEditingController();

  await showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (c) => StatefulBuilder(builder: (c, setSheet) {
      return Padding(
        padding: EdgeInsets.fromLTRB(16, 0, 16, MediaQuery.of(c).viewInsets.bottom + 16),
        child: SingleChildScrollView(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            const Text('افزودن نیرو به پروژه', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
            const SizedBox(height: 4),
            Text('چند نفر را تیک بزنید؛ دستمزد مشترک برای همه ثبت می‌شود و بعداً برای هر نفر جداگانه قابل تغییر است',
                style: TextStyle(fontSize: 11, color: AppColors.textMuted(Theme.of(c).brightness))),
            const SizedBox(height: 8),
            TextField(
              decoration: const InputDecoration(
                isDense: true,
                hintText: 'جستجوی نیرو: نام، سمت یا موبایل…',
                prefixIcon: Icon(Icons.search, size: 20),
              ),
              onChanged: (v) => setSheet(() => memberQuery = v.trim()),
            ),
            const SizedBox(height: 4),
            ...candidates
                .where((e) => SmartSearch.anyField(
                      [e['first_name'], e['last_name'], e['position'], e['specialty'], e['mobile']],
                      memberQuery,
                    ))
                .map((e) {
              final id = e['id'] as String;
              final name = '${e['first_name']} ${e['last_name']}';
              return CheckboxListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                value: selected.contains(id),
                onChanged: (v) => setSheet(() => v == true ? selected.add(id) : selected.remove(id)),
                secondary: EmployeeAvatar(assetKey: e['avatar_key'] as String?, name: name, size: 34),
                title: Text(name, style: const TextStyle(fontSize: 12.5)),
                subtitle: Text('${e['position'] ?? ''} • ${e['wage_type'] ?? ''}', style: const TextStyle(fontSize: 10)),
              );
            }),
            const Divider(height: 20),
            Row(children: [
              Expanded(
                child: DropdownButtonFormField<String>(
                  value: type,
                  decoration: const InputDecoration(labelText: 'نوع دستمزد'),
                  items: const [
                    DropdownMenuItem(value: 'روزمزد', child: Text('روزمزد', style: TextStyle(fontSize: 12))),
                    DropdownMenuItem(value: 'ساعتی', child: Text('ساعتی', style: TextStyle(fontSize: 12))),
                  ],
                  onChanged: (v) => setSheet(() => type = v ?? 'روزمزد'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: rate,
                  keyboardType: TextInputType.number, inputFormatters: [MoneyInputFormatter()],
                  decoration: const InputDecoration(labelText: 'مبلغ (تومان)', suffixIcon: FieldHelpIcon(content: HelpBook.contractRate)),
                ),
              ),
            ]),
            const SizedBox(height: 8),
            TextField(controller: effective, decoration: const InputDecoration(labelText: 'تاریخ شروع اعتبار (شمسی)', suffixIcon: FieldHelpIcon(content: HelpBook.effectiveFrom))),
            const SizedBox(height: 8),
            TextField(controller: note, decoration: const InputDecoration(labelText: 'توضیح (اختیاری)')),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: selected.isEmpty
                  ? null
                  : () async {
                      final amount = parseMoney(rate.text);
                      if (amount <= 0) {
                        _toast(context, 'مبلغ دستمزد را درست وارد کنید');
                        return;
                      }
                      final requested = PersianUtils.parseJalali(effective.text);
                      // نرخ جدید فقط از امروز/آینده معتبر است؛ گذشته بازمحاسبه نمی‌شود
                      final from = WageRules.effectiveFrom(requested);
                      final iso = WageRules.dayKey(from);
                      if (WageRules.wasClamped(requested) && context.mounted) {
                        _toast(context, WageRules.clampMessage);
                      }
                      final now = DateTime.now().toIso8601String();
                      for (final id in selected) {
                        final contractId = 'ctr-${DateTime.now().microsecondsSinceEpoch}-$id';
                        await AppDatabase.insert('project_contracts', {
                          'id': contractId,
                          'employee_id': id,
                          'project_id': projectId,
                          'wage_type': type,
                          'rate': amount,
                          'daily_hours': 8,
                          'overtime_rate': 0,
                          'effective_from': iso,
                          'status': 'فعال',
                          'note': note.text.trim(),
                          'created_at': now,
                        });
                        await AppDatabase.insert('project_assignments', {
                          'id': 'pa-${DateTime.now().microsecondsSinceEpoch}-$id',
                          'employee_id': id,
                          'project_id': projectId,
                          'role': null,
                          'start_date': iso,
                          'end_date': null,
                          'custom_rate': amount,
                          'description': 'افزودن گروهی به پروژه',
                          'created_at': now,
                        });
                        final emp = engine.employees.firstWhere((e) => e['id'] == id, orElse: () => {});
                        await ActivityLog.add(
                          entityType: 'project',
                          entityId: projectId,
                          projectId: projectId,
                          employeeId: id,
                          action: 'افزودن نیرو به پروژه',
                          after: '$type — ${PersianUtils.formatMoneyToman(amount)} از $iso',
                          note: '${emp['first_name'] ?? ''} ${emp['last_name'] ?? ''}',
                        );
                      }
                      await AppSounds.play(AppSound.success);
                      if (context.mounted) Navigator.pop(context);
                      _toast(context, '${PersianUtils.toFaNum(selected.length)} نیرو به پروژه اضافه شد');
                    },
              icon: const Icon(Icons.check, size: 18),
              label: Text('افزودن ${selected.isEmpty ? '' : '${PersianUtils.toFaNum(selected.length)} نفر'}', style: const TextStyle(fontSize: 12)),
            ),
            const SizedBox(height: 8),
          ]),
        ),
      );
    }),
  );
}

// ---------------------------------------------------------------------------
// تغییر دستمزد یک نیرو در همین پروژه (بدون دست زدن به محاسبات گذشته)
// ---------------------------------------------------------------------------
Future<void> _openContract(BuildContext context, String projectId, Map<String, dynamic> emp, Map<String, dynamic>? current, AccountingEngine engine) async {
  final id = emp['id'] as String;
  final name = '${emp['first_name']} ${emp['last_name']}';
  var type = current == null ? engine.wageTypeOf(id) : ((current['wage_type'] ?? '').toString().contains('ساعت') ? 'ساعتی' : 'روزمزد');
  final rate = TextEditingController(text: current == null ? '' : moneyFieldText(current['rate']));
  final effective = TextEditingController(text: PersianUtils.todayJalali());
  final note = TextEditingController();

  await showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (c) => Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, MediaQuery.of(c).viewInsets.bottom + 16),
      child: StatefulBuilder(builder: (c, setSheet) {
        return SingleChildScrollView(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text('قرارداد $name در این پروژه', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
            const SizedBox(height: 4),
            Text('دستمزد جدید از تاریخ انتخاب‌شده معتبر می‌شود؛ کارکرد و پرداخت‌های گذشته بازنویسی نمی‌شوند',
                style: TextStyle(fontSize: 11, color: AppColors.textMuted(Theme.of(c).brightness))),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              value: type,
              decoration: const InputDecoration(labelText: 'نوع دستمزد', suffixIcon: FieldHelpIcon(content: HelpBook.wageType)),
              items: const [
                DropdownMenuItem(value: 'روزمزد', child: Text('روزمزد', style: TextStyle(fontSize: 12))),
                DropdownMenuItem(value: 'ساعتی', child: Text('ساعتی', style: TextStyle(fontSize: 12))),
              ],
              onChanged: (v) => setSheet(() => type = v ?? 'روزمزد'),
            ),
            const SizedBox(height: 8),
            TextField(controller: rate, keyboardType: TextInputType.number, inputFormatters: [MoneyInputFormatter()], decoration: const InputDecoration(labelText: 'مبلغ توافق‌شده (تومان)', suffixIcon: FieldHelpIcon(content: HelpBook.contractRate))),
            const SizedBox(height: 8),
            TextField(controller: effective, decoration: const InputDecoration(labelText: 'معتبر از تاریخ (شمسی)', suffixIcon: FieldHelpIcon(content: HelpBook.effectiveFrom))),
            const SizedBox(height: 8),
            TextField(controller: note, decoration: const InputDecoration(labelText: 'دلیل/توضیح تغییر')),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: () async {
                final amount = parseMoney(rate.text);
                if (amount <= 0) {
                  _toast(context, 'مبلغ را درست وارد کنید');
                  return;
                }
                final requested = PersianUtils.parseJalali(effective.text);
                final from = WageRules.effectiveFrom(requested);
                final iso = WageRules.dayKey(from);
                if (WageRules.wasClamped(requested) && context.mounted) {
                  _toast(context, WageRules.clampMessage);
                }
                await AppDatabase.insert('project_contracts', {
                  'id': 'ctr-${DateTime.now().microsecondsSinceEpoch}-$id',
                  'employee_id': id,
                  'project_id': projectId,
                  'wage_type': type,
                  'rate': amount,
                  'daily_hours': 8,
                  'overtime_rate': 0,
                  'effective_from': iso,
                  'status': 'فعال',
                  'note': note.text.trim(),
                  'created_at': DateTime.now().toIso8601String(),
                });
                await ActivityLog.add(
                  entityType: 'contract',
                  entityId: id,
                  projectId: projectId,
                  employeeId: id,
                  action: 'تغییر دستمزد در پروژه',
                  before: current == null ? 'بدون قرارداد' : '${current['wage_type']} — ${PersianUtils.formatMoneyToman((current['rate'] as int?) ?? 0)}',
                  after: '$type — ${PersianUtils.formatMoneyToman(amount)} از $iso',
                  note: note.text.trim(),
                );
                if (context.mounted) Navigator.pop(context);
                _toast(context, 'قرارداد جدید ثبت شد — محاسبات گذشته تغییری نکرد');
              },
              icon: const Icon(Icons.save, size: 18),
              label: const Text('ثبت قرارداد جدید', style: TextStyle(fontSize: 12)),
            ),
            const SizedBox(height: 8),
          ]),
        );
      }),
    ),
  );
}

// ---------------------------------------------------------------------------
// ثبت گروهی ورود برای چند نیروی همان پروژه با یک زمان مشترک
// ---------------------------------------------------------------------------
Future<void> _openGroupCheckIn(BuildContext context, String projectId, List<Map<String, dynamic>> members, Map<String, Map<String, dynamic>> openByMember) async {
  final available = members.where((m) => !openByMember.containsKey(m['id'])).toList();
  if (available.isEmpty) {
    _toast(context, 'همهٔ نیروهای این پروژه، حضور باز دارند — ابتدا خروج ثبت کنید');
    return;
  }
  final selected = <String>{};
  var time = TimeOfDay.fromDateTime(ClockService.now());
  final date = TextEditingController(text: PersianUtils.todayJalali());

  await showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (c) => StatefulBuilder(builder: (c, setSheet) {
      return Padding(
        padding: EdgeInsets.fromLTRB(16, 0, 16, MediaQuery.of(c).viewInsets.bottom + 16),
        child: SingleChildScrollView(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            const Text('ثبت گروهی ورود', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
            Text('همه با یک ساعت مشترک ثبت می‌شوند؛ خروج هر نفر جداگانه ثبت می‌شود',
                style: TextStyle(fontSize: 11, color: AppColors.textMuted(Theme.of(c).brightness))),
            const SizedBox(height: 6),
            Wrap(spacing: 8, children: [
              OutlinedButton.icon(
                onPressed: () async {
                  final picked = await showTimePicker(context: context, initialTime: time);
                  if (picked != null) setSheet(() => time = picked);
                },
                icon: const Icon(Icons.schedule, size: 16),
                label: Text(PersianUtils.toFa('${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}')),
              ),
              SizedBox(
                width: 130,
                child: TextField(controller: date, decoration: const InputDecoration(labelText: 'تاریخ', isDense: true)),
              ),
            ]),
            const SizedBox(height: 6),
            ...available.map((m) {
              final id = m['id'] as String;
              final name = '${m['first_name']} ${m['last_name']}';
              return CheckboxListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                value: selected.contains(id),
                onChanged: (v) => setSheet(() => v == true ? selected.add(id) : selected.remove(id)),
                secondary: EmployeeAvatar(assetKey: m['avatar_key'] as String?, name: name, size: 32),
                title: Text(name, style: const TextStyle(fontSize: 12.5)),
              );
            }),
            const SizedBox(height: 10),
            FilledButton.icon(
              onPressed: selected.isEmpty
                  ? null
                  : () async {
                      final day = PersianUtils.parseJalali(date.text);
                      final isoDay = day.toIso8601String().substring(0, 10);
                      final hh = time.hour.toString().padLeft(2, '0');
                      final mm = time.minute.toString().padLeft(2, '0');
                      final now = DateTime.now().toIso8601String();
                      for (final id in selected) {
                        await AppDatabase.insert('attendance', {
                          'id': 'att-${DateTime.now().microsecondsSinceEpoch}-$id',
                          'employee_id': id,
                          'project_id': projectId,
                          'date': isoDay,
                          'check_in': '$hh:$mm',
                          'check_out': null,
                          'break_minutes': 0,
                          'work_minutes': 0,
                          'overtime_minutes': 0,
                          'type': 'حضور',
                          'status': 'باز',
                          'note': 'ثبت گروهی ورود',
                          'created_at': now,
                          'updated_at': now,
                        });
                        await ActivityLog.add(
                          entityType: 'attendance',
                          entityId: projectId,
                          projectId: projectId,
                          employeeId: id,
                          action: 'ثبت ورود گروهی',
                          after: '$isoDay $hh:$mm',
                        );
                      }
                      await AppSounds.play(AppSound.checkin);
                      if (context.mounted) Navigator.pop(context);
                      _toast(context, 'ورود ${PersianUtils.toFaNum(selected.length)} نفر ثبت شد');
                    },
              icon: const Icon(Icons.login, size: 18),
              label: Text('ثبت ورود ${selected.isEmpty ? '' : '${PersianUtils.toFaNum(selected.length)} نفر'}', style: const TextStyle(fontSize: 12)),
            ),
            const SizedBox(height: 8),
          ]),
        ),
      );
    }),
  );
}

void _toast(BuildContext context, String message) {
  if (!context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message, style: const TextStyle(fontSize: 12))));
}

class _TasksTab extends StatelessWidget {
  final String projectId;
  const _TasksTab({required this.projectId});
  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: AppDatabase.query('tasks', where: 'project_id = ?', whereArgs: [projectId], orderBy: 'created_at DESC'),
      builder: (c, snap) {
        if (!snap.hasData) return const Center(child: CircularProgressIndicator());
        final list = snap.data!;
        if (list.isEmpty) return const EmptyState(icon: Icons.task, message: 'وظیفه‌ای ثبت نشده است');
        return ListView.builder(padding: const EdgeInsets.all(16), itemCount: list.length, itemBuilder: (c, i) {
          final t = list[i];
          return ListTile(leading: Icon(t['status'] == 'تکمیل‌شده' ? Icons.check_circle : Icons.radio_button_unchecked, color: t['status'] == 'تکمیل‌شده' ? AppColors.success : Colors.grey), title: Text(t['title'] as String), subtitle: Text('وضعیت: ${t['status']} — مهلت: ${t['due_date'] ?? '-'}'));
        });
      },
    );
  }
}

/// تاریخچهٔ فعالیت‌های پروژه — افزودن نیرو، تغییر دستمزد، ورود/خروج و پرداخت
class _ProjectActivity extends StatelessWidget {
  final String projectId;
  const _ProjectActivity({required this.projectId});

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: ActivityLog.query(projectId: projectId, limit: 40),
      builder: (c, snap) {
        final rows = snap.data ?? const <Map<String, dynamic>>[];
        if (snap.connectionState != ConnectionState.done) return const SizedBox.shrink();
        final muted = AppColors.textMuted(Theme.of(context).brightness);
        return GlassCard(
          padding: const EdgeInsets.all(12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              const Icon(Icons.history, size: 16, color: AppColors.secondary),
              const SizedBox(width: 6),
              const Expanded(child: Text('تاریخچهٔ فعالیت‌های پروژه', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5))),
              Text('${PersianUtils.toFaNum(rows.length)} رویداد', style: TextStyle(fontSize: 10, color: muted)),
            ]),
            const SizedBox(height: 6),
            if (rows.isEmpty)
              Text('رویدادی ثبت نشده است — افزودن نیرو و تغییر دستمزد از این پس اینجا ثبت می‌شود',
                  style: TextStyle(fontSize: 10.5, color: muted))
            else
              ...rows.take(12).map((r) {
                final d = DateTime.tryParse((r['created_at'] ?? '') as String);
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Icon(Icons.circle, size: 6, color: AppColors.secondary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text((r['action'] ?? '').toString(), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
                        if (((r['after_value'] ?? '') as String).isNotEmpty)
                          Text((r['after_value'] ?? '').toString(), style: TextStyle(fontSize: 10, color: muted)),
                      ]),
                    ),
                    Text(d == null ? '' : PersianUtils.formatDate(d), style: TextStyle(fontSize: 9, color: muted)),
                  ]),
                );
              }),
          ]),
        );
      },
    );
  }
}
