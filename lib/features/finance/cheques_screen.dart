import '../../core/utils/money_input.dart';
import '../../core/utils/error_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/accounting/accounting_repository.dart';
import '../../core/database/app_database.dart';
import '../../core/help/help_content.dart';
import '../../core/help/help_widgets.dart';
import '../../core/notifications/notification_engine.dart';
import '../../core/providers.dart';
import '../../core/settings/money_visibility.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/persian_utils.dart';
import '../../core/widgets/common_widgets.dart';
import '../../core/widgets/receipt_import.dart';
import '../../core/widgets/search_select.dart';

final chequesProvider = FutureProvider<List<Map<String, dynamic>>>((ref) async {
  return AppDatabase.query('cheques', orderBy: 'due_date ASC');
});

/// مدیریت چک‌های دریافتی و صادره + هشدار سررسید
class ChequesScreen extends ConsumerStatefulWidget {
  const ChequesScreen({super.key});
  @override
  ConsumerState<ChequesScreen> createState() => _ChequesScreenState();
}

class _ChequesScreenState extends ConsumerState<ChequesScreen> with SingleTickerProviderStateMixin {
  late final TabController _tab = TabController(length: 2, vsync: this);

  void _refresh() {
    ref.invalidate(chequesProvider);
    ref.invalidate(accountingProvider);
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(chequesProvider);
    return MoneyScope(child: Scaffold(
      appBar: AppBar(
        title: const Text('چک‌ها'),
        bottom: TabBar(controller: _tab, tabs: const [Tab(text: 'دریافتی'), Tab(text: 'صادره')]),
        actions: [
          const SectionHelpButton(content: HelpContent(
            title: 'چک‌ها و مطالبات',
            kind: HelpKind.info,
            points: [
              '«دریافتی» چکی است که از کسی گرفته‌اید؛ «صادره» چکی است که خودتان داده‌اید.',
              'تا زمان وصول، موجودی حساب تغییر نمی‌کند و چک به‌عنوان تعهد ثبت می‌ماند.',
              'با وصول، مبلغ به حساب انتخاب‌شده منتقل می‌شود؛ چک برگشتی تعهد را برمی‌گرداند.',
              'سررسیدهای نزدیک و گذشته در هشدارهای خانه دیده می‌شوند.',
            ],
          )),
          const MoneyVisibilityButton(),
          IconButton(icon: const Icon(Icons.refresh), onPressed: _refresh),
        ],
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text(friendlyError(e))),
        data: (all) => TabBarView(controller: _tab, children: [
          _ChequeList(cheques: all.where((c) => c['direction'] == 'دریافتی').toList(), direction: 'دریافتی', onChanged: _refresh),
          _ChequeList(cheques: all.where((c) => c['direction'] == 'صادره').toList(), direction: 'صادره', onChanged: _refresh),
        ]),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          final dir = _tab.index == 0 ? 'دریافتی' : 'صادره';
          await showChequeSheet(context, direction: dir);
          _refresh();
        },
        icon: const Icon(Icons.add),
        label: const Text('چک جدید'),
      ),
    ));
  }
}

class _ChequeList extends ConsumerWidget {
  final List<Map<String, dynamic>> cheques;
  final String direction;
  final VoidCallback onChanged;
  const _ChequeList({required this.cheques, required this.direction, required this.onChanged});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = DateTime.now();
    var dueSoon = 0;
    var overdue = 0;
    var openTotal = 0;
    for (final c in cheques) {
      final st = (c['status'] as String?) ?? '';
      if (st != 'در جریان') continue;
      openTotal += (c['amount'] as int?) ?? 0;
      final due = DateTime.tryParse((c['due_date'] as String?) ?? '');
      if (due == null) continue;
      final days = DateTime(due.year, due.month, due.day).difference(DateTime(now.year, now.month, now.day)).inDays;
      if (days < 0) {
        overdue++;
      } else if (days <= 7) {
        dueSoon++;
      }
    }

    return ListView(padding: const EdgeInsets.all(16), children: [
      Row(children: [
        Expanded(child: StatCard(title: 'در جریان', amount: openTotal, subtitle: 'تومان', icon: Icons.receipt_long, color: AppColors.primary)),
        const SizedBox(width: 10),
        Expanded(child: StatCard(title: 'نزدیک سررسید', value: PersianUtils.toFaNum(dueSoon), icon: Icons.schedule, color: AppColors.warning)),
        const SizedBox(width: 10),
        Expanded(child: StatCard(title: 'سررسید گذشته', value: PersianUtils.toFaNum(overdue), icon: Icons.error_outline, color: AppColors.danger)),
      ]),
      const SizedBox(height: 16),
      if (cheques.isEmpty) EmptyState(icon: Icons.account_balance, message: 'چک $direction ثبت نشده است'),
      ...cheques.map((c) {
        final amount = (c['amount'] as int?) ?? 0;
        final status = (c['status'] as String?) ?? 'در جریان';
        final due = DateTime.tryParse((c['due_date'] as String?) ?? '');
        final days = due == null ? null : DateTime(due.year, due.month, due.day).difference(DateTime(now.year, now.month, now.day)).inDays;
        final late = status == 'در جریان' && days != null && days < 0;
        final soon = status == 'در جریان' && days != null && days >= 0 && days <= 7;
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: GlassCard(
            padding: const EdgeInsets.all(12),
            onTap: () async {
              await showChequeSheet(context, direction: direction, existing: c);
              onChanged();
            },
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Icon(direction == 'دریافتی' ? Icons.south_west : Icons.north_east,
                    size: 18, color: direction == 'دریافتی' ? AppColors.success : AppColors.danger),
                const SizedBox(width: 8),
                Expanded(child: Text('چک ${(c['cheque_number'] as String?) ?? ''}',
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13))),
                MoneyText(amount, withToman: true, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
              ]),
              const SizedBox(height: 4),
              Text(
                '${(c['bank_name'] as String?) ?? 'بانک'} • سررسید ${due == null ? '-' : PersianUtils.formatDate(due)}'
                '${days == null ? '' : (late ? ' (${PersianUtils.toFaNum(-days)} روز گذشته)' : (days == 0 ? ' (امروز)' : ' (${PersianUtils.toFaNum(days)} روز مانده)'))}',
                style: TextStyle(fontSize: 11, color: late ? AppColors.danger : (soon ? AppColors.warning : Colors.grey.shade600)),
              ),
              const SizedBox(height: 6),
              Row(children: [
                StatusBadge(status: status),
                const Spacer(),
                if (status == 'در جریان') ...[
                  TextButton(
                    onPressed: () async {
                      final settled = await _settleSheet(context, c, direction);
                      if (settled) onChanged();
                    },
                    child: const Text('وصول شد', style: TextStyle(fontSize: 11)),
                  ),
                  TextButton(
                    onPressed: () async {
                      final ok = await showConfirmDialog(context, 'ثبت برگشت چک', 'وضعیت این چک «برگشتی» ثبت شود؟');
                      if (!ok) return;
                      await AppDatabase.update('cheques', {
                        'status': 'برگشتی',
                        'updated_at': DateTime.now().toIso8601String(),
                      }, where: 'id = ?', whereArgs: [c['id']]);
                      await AppDatabase.logAudit('cheque', c['id'] as String, 'bounced', null);
                      await NotificationEngine.sync();
                      onChanged();
                    },
                    child: const Text('برگشتی', style: TextStyle(fontSize: 11, color: AppColors.danger)),
                  ),
                ],
                IconButton(
                  icon: const Icon(Icons.delete_outline, size: 18),
                  onPressed: () async {
                    final ok = await showConfirmDialog(context, 'حذف چک', 'این چک حذف شود؟');
                    if (!ok) return;
                    await AppDatabase.delete('cheques', where: 'id = ?', whereArgs: [c['id']]);
                    await AppDatabase.logAudit('cheque', c['id'] as String, 'delete', null);
                    await NotificationEngine.sync();
                    onChanged();
                  },
                ),
              ]),
            ]),
          ),
        );
      }),
      const SizedBox(height: 30),
    ]);
  }

  /// شیت وصول چک — رسید بانکی همان وصول هم اینجا پیوست می‌شود
  Future<bool> _settleSheet(BuildContext context, Map<String, dynamic> cheque, String direction) async {
    final receipt = ReceiptCapture();
    final amount = (cheque['amount'] as int?) ?? 0;
    final result = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (c) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(c).viewInsets.bottom),
        child: StatefulBuilder(builder: (c, setState) => MoneyScope(child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('وصول چک ${(cheque['cheque_number'] ?? '')}',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
              const SizedBox(height: 4),
              MoneyValue(amount, withToman: true, prefix: 'مبلغ: ', style: const TextStyle(fontSize: 12)),
              const SizedBox(height: 4),
              Text(
                direction == 'دریافتی'
                    ? 'با وصول، این مبلغ به‌عنوان دریافت در حساب انتخاب‌شده ثبت می‌شود.'
                    : 'با وصول، این مبلغ به‌عنوان پرداخت از حساب انتخاب‌شده ثبت می‌شود.',
                style: TextStyle(fontSize: 10.5, color: AppColors.textMuted(Theme.of(c).brightness)),
              ),
              const SizedBox(height: 12),
              ReceiptImportBar(
                title: 'چسباندن رسید وصول چک',
                onImported: (res) => setState(() => receipt.apply(res)),
              ),
              if (receipt.hasReceipt) ...[
                const SizedBox(height: 8),
                Row(children: [
                  const Icon(Icons.check_circle, size: 14, color: AppColors.success),
                  const SizedBox(width: 6),
                  Expanded(child: Text('رسید پیوست شد', style: TextStyle(fontSize: 10.5, color: AppColors.textMuted(Theme.of(c).brightness)))),
                  TextButton(onPressed: () => setState(receipt.clear), child: const Text('حذف رسید', style: TextStyle(fontSize: 10.5))),
                ]),
              ],
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                height: 46,
                child: ElevatedButton(
                  onPressed: () => Navigator.pop(c, true),
                  child: const Text('ثبت وصول'),
                ),
              ),
            ]),
          ),
        ))),
      ),
    );
    if (result != true) return false;
    await _settle(cheque, receipt);
    return true;
  }

  /// وصول چک: سند نقدی متناظر ساخته می‌شود تا در حسابداری اثر داشته باشد
  Future<void> _settle(Map<String, dynamic> c, [ReceiptCapture? receipt]) async {
    final now = DateTime.now().toIso8601String();
    final amount = (c['amount'] as int?) ?? 0;
    final isIn = (c['direction'] as String?) == 'دریافتی';
    final txId = 'tx-cheque-${c['id']}';
    final existing = await AppDatabase.query('transactions', where: 'id = ?', whereArgs: [txId]);
    if (existing.isEmpty) {
      await AppDatabase.insert('transactions', {
        'id': txId,
        'type': isIn ? 'دریافت' : 'پرداخت',
        'title': 'وصول چک ${c['cheque_number']}',
        'amount': amount,
        'date': now,
        'time': PersianUtils.formatTime(DateTime.now()),
        'account_id': c['account_id'],
        'project_id': c['project_id'],
        'category': 'چک',
        'method': 'چک',
        'tracking_number': c['cheque_number'],
        'description': 'ثبت خودکار از وصول چک',
        'source': 'cheque',
        'receipt_text': receipt?.rawText,
        'receipt_path': receipt?.imagePath,
        'created_at': now,
        'updated_at': now,
      });
    }
    await AppDatabase.update('cheques', {
      'status': 'وصول‌شده',
      'settled_date': now,
      'transaction_id': txId,
      'updated_at': now,
    }, where: 'id = ?', whereArgs: [c['id']]);
    await AppDatabase.logAudit('cheque', c['id'] as String, 'settled', '$amount');
    await NotificationEngine.sync();
  }
}

/// فرم ثبت/ویرایش چک
Future<void> showChequeSheet(BuildContext context, {String direction = 'دریافتی', Map<String, dynamic>? existing}) async {
  final number = TextEditingController(text: (existing?['cheque_number'] as String?) ?? '');
  final amount = TextEditingController(text: existing == null ? '' : moneyFieldText(existing['amount']));
  final bank = TextEditingController(text: (existing?['bank_name'] as String?) ?? '');
  final issuer = TextEditingController(text: (existing?['issuer_name'] as String?) ?? '');
  final receiver = TextEditingController(text: (existing?['receiver_name'] as String?) ?? '');
  final desc = TextEditingController(text: (existing?['description'] as String?) ?? '');
  String dir = (existing?['direction'] as String?) ?? direction;
  String status = (existing?['status'] as String?) ?? 'در جریان';
  DateTime issue = DateTime.tryParse((existing?['issue_date'] as String?) ?? '') ?? DateTime.now();
  DateTime due = DateTime.tryParse((existing?['due_date'] as String?) ?? '') ?? DateTime.now().add(const Duration(days: 30));
  String? accountId = existing?['account_id'] as String?;
  String? projectId = existing?['project_id'] as String?;

  final accounts = await AppDatabase.query('accounts');
  final projects = await AppDatabase.query('projects');
  if (!context.mounted) return;

  await showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (c) => StatefulBuilder(builder: (c, setState) {
      Future<void> pick({required bool isDue}) async {
        final picked = await showDatePicker(
          context: c,
          initialDate: isDue ? due : issue,
          firstDate: DateTime(2015),
          lastDate: DateTime(2100),
          locale: const Locale('fa', 'IR'),
        );
        if (picked != null) setState(() => isDue ? due = picked : issue = picked);
      }

      return Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(c).viewInsets.bottom),
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(existing == null ? 'ثبت چک جدید' : 'ویرایش چک', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              const SizedBox(height: 12),
              Row(children: [
                Expanded(
                  child: SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(value: 'دریافتی', label: Text('دریافتی')),
                      ButtonSegment(value: 'صادره', label: Text('صادره')),
                    ],
                    selected: {dir},
                    onSelectionChanged: (v) => setState(() => dir = v.first),
                  ),
                ),
              ]),
              const SizedBox(height: 12),
              TextField(controller: number, decoration: const InputDecoration(labelText: 'شماره چک *')),
              const SizedBox(height: 10),
              TextField(controller: amount, keyboardType: TextInputType.number, inputFormatters: [MoneyInputFormatter()], decoration: const InputDecoration(labelText: 'مبلغ (تومان) *', suffixIcon: FieldHelpIcon(content: HelpBook.chequeAmount))),
              const SizedBox(height: 10),
              TextField(controller: bank, decoration: const InputDecoration(labelText: 'بانک')),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(child: TextField(controller: issuer, decoration: const InputDecoration(labelText: 'صادرکننده'))),
                const SizedBox(width: 10),
                Expanded(child: TextField(controller: receiver, decoration: const InputDecoration(labelText: 'دریافت‌کننده'))),
              ]),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(
                  child: GlassCard(
                    padding: const EdgeInsets.all(12),
                    onTap: () => pick(isDue: false),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const Text('تاریخ صدور', style: TextStyle(fontSize: 10)),
                      Text(PersianUtils.formatDate(issue), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                    ]),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: GlassCard(
                    padding: const EdgeInsets.all(12),
                    onTap: () => pick(isDue: true),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const Row(children: [
                        Text('تاریخ سررسید *', style: TextStyle(fontSize: 10)),
                        SizedBox(width: 2),
                        FieldHelpIcon(content: HelpBook.chequeDueDate, size: 16),
                      ]),
                      Text(PersianUtils.formatDate(due), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                    ]),
                  ),
                ),
              ]),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                value: accountId,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'حساب مرتبط'),
                items: accounts.map((a) => DropdownMenuItem(value: a['id'] as String, child: Text('${a['bank_name']} — ${a['title']}'))).toList(),
                onChanged: (v) => setState(() => accountId = v),
              ),
              const SizedBox(height: 10),
              SearchSelectField(
                label: 'پروژه مرتبط',
                icon: Icons.apartment,
                value: projectId,
                allowNone: true,
                noneLabel: 'بدون پروژه',
                searchHint: 'نام پروژه را تایپ کنید…',
                options: searchOptionsFromRows(
                  projects,
                  label: (p) => (p['name'] ?? '').toString(),
                  subtitle: (p) => (p['client_name'] ?? '').toString(),
                  keywords: (p) => '${p['code'] ?? ''} ${p['city'] ?? ''}',
                ),
                onChanged: (v) => setState(() => projectId = v),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                value: status,
                decoration: const InputDecoration(labelText: 'وضعیت'),
                items: const ['در جریان', 'وصول‌شده', 'برگشتی', 'باطل']
                    .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                    .toList(),
                onChanged: (v) => setState(() => status = v ?? status),
              ),
              const SizedBox(height: 10),
              TextField(controller: desc, maxLines: 2, decoration: const InputDecoration(labelText: 'توضیحات')),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  onPressed: () async {
                    final n = number.text.trim();
                    final a = parseMoney(amount.text);
                    if (n.isEmpty) {
                      showAppSnack(context, 'شماره چک الزامی است', isError: true);
                      return;
                    }
                    if (a <= 0) {
                      showAppSnack(context, 'مبلغ چک نامعتبر است', isError: true);
                      return;
                    }
                    final now = DateTime.now().toIso8601String();
                    final data = {
                      'direction': dir,
                      'cheque_number': n,
                      'amount': a,
                      'issue_date': issue.toIso8601String(),
                      'due_date': due.toIso8601String(),
                      'bank_name': bank.text.trim(),
                      'issuer_name': issuer.text.trim(),
                      'receiver_name': receiver.text.trim(),
                      'account_id': accountId,
                      'project_id': projectId,
                      'status': status,
                      'description': desc.text.trim(),
                      'updated_at': now,
                    };
                    if (existing == null) {
                      await AppDatabase.insert('cheques', {
                        ...data,
                        'id': uid('chq'),
                        'created_at': now,
                      });
                      await AppDatabase.logAudit('cheque', null, 'create', '$dir $a');
                    } else {
                      await AppDatabase.update('cheques', data, where: 'id = ?', whereArgs: [existing['id']]);
                      await AppDatabase.logAudit('cheque', existing['id'] as String, 'update', '$dir $a');
                    }
                    await NotificationEngine.sync();
                    if (c.mounted) {
                      Navigator.pop(c);
                      showAppSnack(context, 'چک ذخیره شد');
                    }
                  },
                  child: const Text('ذخیره چک'),
                ),
              ),
            ]),
          ),
        ),
      );
    }),
  );
}
