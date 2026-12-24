import '../../core/utils/money_input.dart';
import '../../core/utils/error_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/database/app_database.dart';
import '../../core/help/help_content.dart';
import '../../core/help/help_widgets.dart';
import '../../core/providers.dart';
import '../../core/settings/money_visibility.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/persian_utils.dart';
import '../../core/widgets/common_widgets.dart';
import 'sms_sync_screen.dart';

class AccountsScreen extends ConsumerWidget {
  const AccountsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final accounts = ref.watch(accountsProvider);
    return MoneyScope(child: Scaffold(
      appBar: AppBar(title: const Text('حساب‌ها'), actions: [
        const SectionHelpButton(sectionId: 'accounts'),
        const MoneyVisibilityButton(),
        IconButton(
          tooltip: 'پیامک بانکی',
          icon: const Icon(Icons.sms_outlined),
          onPressed: () async {
            await Navigator.push(context, MaterialPageRoute(builder: (_) => const SmsSyncScreen()));
            ref.invalidate(accountsProvider);
            ref.invalidate(totalBalanceProvider);
          },
        ),
        IconButton(icon: const Icon(Icons.add), onPressed: () async {
          await Navigator.push(context, MaterialPageRoute(builder: (_) => const AccountFormScreen()));
          ref.invalidate(accountsProvider);
          ref.invalidate(totalBalanceProvider);
        }),
      ]),
      body: accounts.when(
        data: (list) => ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: list.length,
          itemBuilder: (c, i) {
            final a = list[i];
            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: GlassCard(
                onTap: () async {
                  await Navigator.push(context, MaterialPageRoute(builder: (_) => AccountFormScreen(existing: a)));
                  ref.invalidate(accountsProvider);
                  ref.invalidate(totalBalanceProvider);
                },
                child: Row(children: [
                  Container(padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: AppColors.primary.withOpacity(0.1), borderRadius: BorderRadius.circular(14)), child: const Icon(Icons.account_balance, color: AppColors.primary)),
                  const SizedBox(width: 12),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${a['bank_name']} — ${a['title']}', style: const TextStyle(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 4),
                    Text((a['card_number'] as String?)?.isNotEmpty == true ? 'کارت: •••• ${a['last4'] ?? ''}' : (a['account_number'] as String?) ?? '-', style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
                  ])),
                  AccountBalance(accountId: a['id'] as String, initial: (a['initial_balance'] as int?) ?? 0),
                ]),
              ),
            );
          },
        ),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text(friendlyError(e))),
      ),
    ));
  }
}

class AccountBalance extends StatelessWidget {
  final String accountId;
  final int initial;
  const AccountBalance({super.key, required this.accountId, required this.initial});

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<int>(
      future: _balance(),
      builder: (c, snap) {
        final v = snap.data ?? initial;
        return MoneyText(v, style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.primary, fontSize: 13));
      },
    );
  }

  Future<int> _balance() async {
    final txs = await AppDatabase.query('transactions');
    var total = initial;
    for (final t in txs) {
      final amt = (t['amount'] as int?) ?? 0;
      if (t['type'] == 'دریافت' && t['account_id'] == accountId) total += amt;
      if (t['type'] == 'پرداخت' && t['account_id'] == accountId) total -= amt;
      if (t['type'] == 'انتقال' && t['account_id'] == accountId) total -= amt;
      if (t['type'] == 'انتقال' && t['to_account_id'] == accountId) total += amt;
    }
    return total;
  }
}

class AccountFormScreen extends StatefulWidget {
  final Map<String, dynamic>? existing;
  const AccountFormScreen({super.key, this.existing});
  @override
  State<AccountFormScreen> createState() => _AccountFormScreenState();
}

class _AccountFormScreenState extends State<AccountFormScreen> {
  final _bank = TextEditingController();
  final _title = TextEditingController();
  final _number = TextEditingController();
  final _card = TextEditingController();
  final _sheba = TextEditingController();
  final _owner = TextEditingController();
  final _initial = TextEditingController();
  final _smsKeywords = TextEditingController();
  bool _smsEnabled = false;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    if (e != null) {
      _bank.text = e['bank_name'] ?? '';
      _title.text = e['title'] ?? '';
      _number.text = e['account_number'] ?? '';
      _card.text = e['card_number'] ?? '';
      _sheba.text = e['sheba'] ?? '';
      _owner.text = e['owner_name'] ?? '';
      _initial.text = moneyFieldText(e['initial_balance']);
      _smsKeywords.text = (e['sms_keywords'] ?? '').toString();
      _smsEnabled = ((e['sms_enabled'] as int?) ?? 0) == 1;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.existing == null ? 'حساب جدید' : 'ویرایش حساب'),
        actions: const [SectionHelpButton(sectionId: 'accounts')],
      ),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        TextField(controller: _bank, decoration: const InputDecoration(labelText: 'نام بانک *')),
        const SizedBox(height: 12),
        TextField(controller: _title, decoration: const InputDecoration(labelText: 'عنوان حساب *')),
        const SizedBox(height: 12),
        TextField(controller: _number, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'شماره حساب')),
        const SizedBox(height: 12),
        TextField(controller: _card, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'شماره کارت'), onChanged: (_) => setState(() {})),
        if (_card.text.replaceAll(RegExp(r'\D'), '').length >= 4)
          Padding(padding: const EdgeInsets.only(top: 6), child: Text('چهار رقم پایانی: ${PersianUtils.toFa(_card.text.replaceAll(RegExp(r'\D'), '').substring(_card.text.replaceAll(RegExp(r'\D'), '').length - 4))}', style: const TextStyle(fontSize: 12, color: AppColors.secondary))),
        const SizedBox(height: 12),
        TextField(controller: _sheba, decoration: const InputDecoration(labelText: 'شماره شبا')),
        const SizedBox(height: 12),
        TextField(controller: _owner, decoration: const InputDecoration(labelText: 'نام صاحب حساب')),
        const SizedBox(height: 12),
        TextField(controller: _initial, keyboardType: TextInputType.number, inputFormatters: [MoneyInputFormatter()], decoration: const InputDecoration(labelText: 'موجودی اولیه (تومان)', suffixIcon: FieldHelpIcon(content: HelpBook.initialBalance))),
        const SizedBox(height: 8),
        SwitchListTile(
          value: _smsEnabled,
          onChanged: (v) => setState(() => _smsEnabled = v),
          title: const Text('اتصال این حساب به پیامک بانک', style: TextStyle(fontSize: 13)),
          subtitle: const Text('واریز و برداشت‌های همین حساب از پیامک‌ها خودکار ثبت می‌شود', style: TextStyle(fontSize: 10.5)),
          activeColor: AppColors.primary,
        ),
        if (_smsEnabled) ...[
          const SizedBox(height: 8),
          TextField(
            controller: _smsKeywords,
            decoration: const InputDecoration(
              labelText: 'کلیدواژه‌های پیامک (اختیاری)',
              helperText: 'اگر شمارهٔ کارت در پیامک نیست، عبارتی که تکرار می‌شود را با کاما بنویسید',
              helperMaxLines: 2,
            ),
          ),
        ],
        const SizedBox(height: 20),
        SizedBox(height: 50, child: ElevatedButton(onPressed: _save, child: const Text('ذخیره'))),
      ]),
    );
  }

  Future<void> _save() async {
    if (_bank.text.trim().isEmpty || _title.text.trim().isEmpty) {
      showAppSnack(context, 'نام بانک و عنوان الزامی است', isError: true);
      return;
    }
    final digits = _card.text.replaceAll(RegExp(r'\D'), '');
    final last4 = digits.length >= 4 ? digits.substring(digits.length - 4) : digits;
    final now = DateTime.now().toIso8601String();
    final data = {
      'bank_name': _bank.text.trim(),
      'title': _title.text.trim(),
      'account_number': _number.text.trim(),
      'card_number': digits,
      'sheba': _sheba.text.trim(),
      'owner_name': _owner.text.trim(),
      'last4': last4,
      'initial_balance': parseMoney(_initial.text),
      'sms_enabled': _smsEnabled ? 1 : 0,
      'sms_keywords': _smsKeywords.text.trim(),
      'updated_at': now,
    };
    try {
      if (widget.existing == null) {
        await AppDatabase.insert('accounts', {...data, 'id': uid('acc'), 'created_at': now});
      } else {
        await AppDatabase.update('accounts', data, where: 'id = ?', whereArgs: [widget.existing!['id']]);
      }
      if (mounted) {
        showAppSnack(context, 'حساب ذخیره شد');
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) showAppSnack(context, friendlyError(e), isError: true);
    }
  }
}
