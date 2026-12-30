import '../../core/utils/money_input.dart';
import '../../core/utils/error_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/database/app_database.dart';
import '../../core/accounting/accounting_repository.dart';
import '../../core/data_revision.dart';
import '../../core/providers.dart';
import '../../core/settings/money_visibility.dart';
import '../../core/theme/app_colors.dart';
import '../../core/help/help_content.dart';
import '../../core/help/help_widgets.dart';
import '../../core/utils/persian_utils.dart';
import '../../core/utils/smart_search.dart';
import '../../core/widgets/common_widgets.dart';
import '../../core/widgets/expandable_row.dart';
import '../../core/widgets/receipt_import.dart';
import 'transaction_form_screen.dart';

class TransactionsScreen extends ConsumerStatefulWidget {
  const TransactionsScreen({super.key});
  @override
  ConsumerState<TransactionsScreen> createState() => _TransactionsScreenState();
}

class _TransactionsScreenState extends ConsumerState<TransactionsScreen> {
  String _query = '';
  String? _typeFilter;

  @override
  Widget build(BuildContext context) {
    final txs = ref.watch(transactionsProvider);
    return MoneyScope(child: Scaffold(
      appBar: AppBar(title: const Text('تراکنش‌ها'), actions: const [SectionHelpButton(sectionId: 'income_expense'), MoneyVisibilityButton()]),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: TextField(decoration: const InputDecoration(hintText: 'جستجو در تراکنش‌ها...', prefixIcon: Icon(Icons.search)), onChanged: (v) => setState(() => _query = v)),
        ),
        SizedBox(height: 40, child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 16), children: [
          _chip('همه', _typeFilter == null, () => setState(() => _typeFilter = null)),
          _chip('دریافت', _typeFilter == 'دریافت', () => setState(() => _typeFilter = 'دریافت')),
          _chip('پرداخت', _typeFilter == 'پرداخت', () => setState(() => _typeFilter = 'پرداخت')),
          _chip('انتقال', _typeFilter == 'انتقال', () => setState(() => _typeFilter = 'انتقال')),
        ])),
        Expanded(child: RefreshIndicator(
          onRefresh: () async {
            refreshAllData(ref);
            await ref.read(transactionsProvider.future);
          },
          child: txs.when(
          data: (list) {
            final filtered = list.where((t) {
              final matchQ = SmartSearch.anyField(
                [t['title'], t['description'], t['tracking_number'], t['person_name'], t['category']],
                _query,
              );
              return matchQ && (_typeFilter == null || t['type'] == _typeFilter);
            }).toList();
            if (filtered.isEmpty) return ListView(children: const [EmptyState(icon: Icons.receipt_long, message: 'تراکنشی یافت نشد')]);
            return ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              itemCount: filtered.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (c, i) {
                final t = filtered[i];
                final isIn = t['type'] == 'دریافت';
                final isTransfer = t['type'] == 'انتقال';
                final color = isTransfer ? AppColors.primary : (isIn ? AppColors.success : AppColors.danger);
                final dateVal = DateTime.tryParse(t['date'] as String? ?? '') ?? DateTime.now();
                return Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: ExpandableRow(
                    hint: 'برای جزئیات کامل تراکنش ضربه بزنید',
                    summary: Row(children: [
                      CircleAvatar(radius: 16, backgroundColor: color.withOpacity(0.12), child: Icon(isTransfer ? Icons.swap_horiz : (isIn ? Icons.arrow_downward : Icons.arrow_upward), color: color, size: 17)),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(t['title'] as String, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600), maxLines: 1, overflow: TextOverflow.ellipsis),
                          Text('${PersianUtils.formatDate(dateVal)} • ${t['category'] ?? t['type']}', style: const TextStyle(fontSize: 10.5)),
                        ]),
                      ),
                      MoneyText(t['amount'] as int? ?? 0, style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 12)),
                    ]),
                    details: [
                      DetailLine(label: 'نوع', value: (t['type'] ?? '').toString(), icon: Icons.swap_vert),
                      DetailLine(label: 'تاریخ', value: PersianUtils.formatDate(dateVal), icon: Icons.calendar_month),
                      DetailLine(label: 'ساعت ثبت', value: (t['time'] ?? '-').toString(), icon: Icons.schedule),
                      DetailLine(label: 'دسته', value: (t['category'] ?? '-').toString(), icon: Icons.label_outline),
                      DetailLine(label: 'روش', value: (t['method'] ?? '-').toString(), icon: Icons.credit_card),
                      DetailLine(label: 'شماره پیگیری', value: (t['tracking_number'] ?? '-').toString(), icon: Icons.confirmation_number_outlined),
                      DetailLine(label: 'شماره سند', value: (t['reference_number'] ?? '-').toString(), icon: Icons.tag),
                      if (((t['description'] ?? '') as String).isNotEmpty)
                        DetailLine(label: 'توضیحات', value: t['description'] as String, icon: Icons.notes),
                      const SizedBox(height: 6),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton.icon(
                          onPressed: () => _showDetail(context, t),
                          icon: const Icon(Icons.edit, size: 14),
                          label: const Text('جزئیات و ویرایش', style: TextStyle(fontSize: 11)),
                        ),
                      ),
                    ],
                  ),
                );
              },
            );
          },
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(child: Text(friendlyError(e))),
        ))),
      ]),
      floatingActionButton: FloatingActionButton(
        onPressed: () => showModalBottomSheet(context: context, showDragHandle: true, builder: (c) => SafeArea(child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(leading: const Icon(Icons.download, color: AppColors.success), title: const Text('ثبت دریافتی'), onTap: () { Navigator.pop(c); _open(context, 'دریافت'); }),
          ListTile(leading: const Icon(Icons.upload, color: AppColors.danger), title: const Text('ثبت هزینه'), onTap: () { Navigator.pop(c); _open(context, 'پرداخت'); }),
        ]))),
        child: const Icon(Icons.add),
      ),
    ));
  }

  Widget _chip(String label, bool sel, VoidCallback onTap) => Padding(padding: const EdgeInsets.only(left: 8), child: ChoiceChip(label: Text(label), selected: sel, onSelected: (_) => onTap()));

  Future<void> _open(BuildContext context, String type) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => TransactionFormScreen(type: type)));
    ref.invalidate(transactionsProvider);
  }

  void _showDetail(BuildContext context, Map<String, dynamic> t) {
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (c) => StatefulBuilder(builder: (c, setSheet) {
        final receiptText = ((t['receipt_text'] ?? '') as String).trim();
        return SafeArea(child: SingleChildScrollView(padding: const EdgeInsets.all(20), child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(t['title'] as String, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 12),
        _row('نوع', t['type'] as String),
        _rowMoney('مبلغ', t['amount'] as int? ?? 0),
        _row('تاریخ', PersianUtils.formatDate(DateTime.tryParse(t['date'] as String? ?? '') ?? DateTime.now())),
        _row('دسته', (t['category'] ?? '-').toString()),
        _row('روش', (t['method'] ?? '-').toString()),
        if ((t['tracking_number'] as String?)?.isNotEmpty == true) _row('پیگیری', PersianUtils.toFa(t['tracking_number'] as String)),
        if ((t['description'] as String?)?.isNotEmpty == true) _row('توضیحات', t['description'] as String),
        if (receiptText.isNotEmpty) ...[
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppColors.info.withOpacity(0.08),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.info.withOpacity(0.2)),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                const Icon(Icons.receipt_long, size: 14, color: AppColors.info),
                const SizedBox(width: 6),
                Text('رسید بانکی', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: AppColors.info)),
              ]),
              const SizedBox(height: 4),
              Text(receiptText, style: const TextStyle(fontSize: 10.5, height: 1.7)),
            ]),
          ),
        ],
        const SizedBox(height: 12),
        // رسید را می‌توان بعد از ثبت هم به هر تراکنشی اضافه یا اصلاح کرد
        ReceiptImportBar(
          title: receiptText.isEmpty ? 'افزودن رسید به این تراکنش' : 'تغییر رسید این تراکنش',
          onImported: (res) async {
            final capture = ReceiptCapture()..apply(res);
            if (!capture.hasReceipt) return;
            await AppDatabase.update('transactions', capture.columns,
                where: 'id = ?', whereArgs: [t['id']]);
            t['receipt_text'] = capture.rawText;
            t['receipt_path'] = capture.imagePath;
            await AppDatabase.logAudit('transaction', t['id'] as String, 'receipt', null);
            ref.invalidate(transactionsProvider);
            if (c.mounted) {
              setSheet(() {});
              showAppSnack(c, 'رسید به این تراکنش پیوست شد');
            }
          },
        ),
        const SizedBox(height: 16),
        SizedBox(width: double.infinity, height: 46, child: OutlinedButton.icon(
          onPressed: () async {
            final ok = await showConfirmDialog(context, 'حذف تراکنش', 'آیا از حذف این تراکنش مطمئن هستید؟ این عملیات در تاریخچه ثبت می‌شود.');
            if (ok) {
              await AppDatabase.delete('transactions', where: 'id = ?', whereArgs: [t['id']]);
              await AppDatabase.logAudit('transaction', t['id'] as String, 'delete', t['title'] as String?);
              ref.invalidate(transactionsProvider);
              ref.invalidate(totalBalanceProvider);
              if (context.mounted) Navigator.pop(c);
            }
          },
          style: OutlinedButton.styleFrom(foregroundColor: AppColors.danger),
          icon: const Icon(Icons.delete_outline),
          label: const Text('حذف تراکنش'),
        )),
        ])));
      }),
    );
  }

  Widget _row(String l, String v) => Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text(l, style: TextStyle(color: Colors.grey.shade600, fontSize: 13)), Flexible(child: Text(v, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13), textAlign: TextAlign.left))]));

  Widget _rowMoney(String l, int amount) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text(l, style: TextStyle(color: Colors.grey.shade600, fontSize: 13)),
          MoneyText(amount, withToman: true, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
        ]),
      );
}

/// انتقال بین حساب‌ها — نه درآمد، نه هزینه
class TransferScreen extends ConsumerStatefulWidget {
  const TransferScreen({super.key});
  @override
  ConsumerState<TransferScreen> createState() => _TransferScreenState();
}

class _TransferScreenState extends ConsumerState<TransferScreen> {
  final _amount = TextEditingController();
  final _tracking = TextEditingController();
  final _desc = TextEditingController();
  final _receipt = ReceiptCapture();
  String? _from;
  String? _to;
  bool _saving = false;

  @override
  Widget build(BuildContext context) {
    final accounts = ref.watch(accountsProvider);
    return MoneyScope(child: Scaffold(
      appBar: AppBar(title: const Text('انتقال بین حساب‌ها'), actions: const [SectionHelpButton(sectionId: 'transfer'), MoneyVisibilityButton()]),
      body: accounts.when(
        data: (list) => ListView(padding: const EdgeInsets.all(16), children: [
          GlassCard(
            gradient: AppColors.primaryGradient,
            child: const Row(children: [
              Icon(Icons.info_outline, color: Colors.white),
              SizedBox(width: 10),
              Expanded(child: Text('انتقال بین حساب‌های خودتان درآمد یا هزینه محسوب نمی‌شود و فقط موجودی دو حساب را تغییر می‌دهد.', style: TextStyle(color: Colors.white, fontSize: 12))),
            ]),
          ),
          const SizedBox(height: 16),
          ReceiptImportBar(
            title: 'چسباندن رسید انتقال',
            onImported: (res) => setState(() {
              _receipt.apply(res);
              final r = res.parsed;
              if (r?.amount != null && r!.amount! > 0 && parseMoney(_amount.text) == 0) {
                _amount.text = r.amount!.toString();
              }
              if ((r?.trackingNumber ?? '').isNotEmpty && _tracking.text.trim().isEmpty) {
                _tracking.text = r!.trackingNumber!;
              }
            }),
          ),
          const SizedBox(height: 16),
          DropdownButtonFormField<String>(
            value: _from,
            decoration: const InputDecoration(labelText: 'از حساب (مبدأ) *'),
            items: list.map((a) => DropdownMenuItem(value: a['id'] as String, child: Text('${a['bank_name']} — ${a['title']}'))).toList(),
            onChanged: (v) => setState(() => _from = v),
          ),
          const SizedBox(height: 12),
          Center(child: Icon(Icons.arrow_downward, color: AppColors.primary.withOpacity(0.5))),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            value: _to,
            decoration: const InputDecoration(labelText: 'به حساب (مقصد) *'),
            items: list.where((a) => a['id'] != _from).map((a) => DropdownMenuItem(value: a['id'] as String, child: Text('${a['bank_name']} — ${a['title']}'))).toList(),
            onChanged: (v) => setState(() => _to = v),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _amount,
            keyboardType: TextInputType.number,
            inputFormatters: const [MoneyInputFormatter()],
            decoration: InputDecoration(
              labelText: 'مبلغ (تومان) *',
              suffixIcon: const FieldHelpIcon(content: HelpBook.transferBetweenAccounts),
              helperText: _amount.text.isEmpty ? null : PersianUtils.formatMoneyToman(parseMoney(_amount.text)),
            ),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 12),
          TextField(controller: _tracking, decoration: const InputDecoration(labelText: 'شماره پیگیری')),
          const SizedBox(height: 12),
          TextField(controller: _desc, decoration: const InputDecoration(labelText: 'توضیحات')),
          const SizedBox(height: 20),
          SizedBox(height: 50, child: ElevatedButton(onPressed: _saving ? null : _save, child: _saving ? const CircularProgressIndicator(color: Colors.white) : const Text('ثبت انتقال'))),
        ]),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text(friendlyError(e))),
      ),
    ));
  }

  Future<void> _save() async {
    final amount = parseMoney(_amount.text);
    if (_from == null || _to == null) { showAppSnack(context, 'حساب مبدأ و مقصد را انتخاب کنید', isError: true); return; }
    if (_from == _to) { showAppSnack(context, 'حساب مبدأ و مقصد نباید یکی باشند', isError: true); return; }
    if (amount <= 0) { showAppSnack(context, 'مبلغ نامعتبر است', isError: true); return; }
    setState(() => _saving = true);
    try {
      final now = DateTime.now().toIso8601String();
      await AppDatabase.insert('transactions', {
        'id': uid('tx'), 'type': 'انتقال', 'title': 'انتقال بین حساب‌ها', 'amount': amount,
        'date': now, 'time': PersianUtils.formatTime(DateTime.now()), 'account_id': _from, 'to_account_id': _to,
        'method': 'انتقال داخلی', 'tracking_number': _tracking.text.trim(), 'description': _desc.text.trim(),
        ..._receipt.columns,
        'created_at': now, 'updated_at': now,
      });
      await AppDatabase.logAudit('transfer', null, 'create', '$amount');
      ref.invalidate(transactionsProvider);
      ref.invalidate(totalBalanceProvider);
      ref.invalidate(accountingProvider);
      if (mounted) { showAppSnack(context, 'انتقال ثبت شد'); Navigator.pop(context); }
    } catch (e) {
      if (mounted) showAppSnack(context, friendlyError(e), isError: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
}
