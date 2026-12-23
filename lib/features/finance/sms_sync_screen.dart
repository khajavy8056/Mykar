import 'package:flutter/material.dart';

import '../../core/database/app_database.dart';
import '../../core/settings/app_settings.dart';
import '../../core/sms/bank_sms_service.dart';
import '../../core/settings/money_visibility.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/persian_utils.dart';
import '../../core/widgets/common_widgets.dart';

/// اتصال پیامک‌های بانکی به حساب‌ها: همگام‌سازی، تطبیق حساب و دسته‌بندی
class SmsSyncScreen extends StatefulWidget {
  const SmsSyncScreen({super.key});

  @override
  State<SmsSyncScreen> createState() => _SmsSyncScreenState();
}

class _SmsSyncScreenState extends State<SmsSyncScreen> {
  bool _loading = true;
  bool _syncing = false;
  bool _hasPermission = false;
  List<Map<String, dynamic>> _accounts = const [];
  List<Map<String, dynamic>> _recent = const [];
  String? _message;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final perm = await BankSmsService.hasPermission();
    final accounts = await AppDatabase.query('accounts', orderBy: 'created_at');
    final recent = await BankSmsService.recent(limit: 80);
    if (!mounted) return;
    setState(() {
      _hasPermission = perm;
      _accounts = accounts;
      _recent = recent;
      _loading = false;
    });
  }

  Future<void> _enablePermission() async {
    await BankSmsService.requestPermission();
    // کاربر ممکن است چند لحظه در دیالوگ سیستم بماند
    await Future<void>.delayed(const Duration(seconds: 2));
    await _load();
    if (!mounted) return;
    if (!_hasPermission) {
      showAppSnack(context, 'اجازه خواندن پیامک داده نشد — از تنظیمات اندروید فعال کنید', isError: true);
    }
  }

  Future<void> _sync() async {
    setState(() {
      _syncing = true;
      _message = null;
    });
    final res = await BankSmsService.sync();
    await _load();
    if (!mounted) return;
    setState(() {
      _syncing = false;
      _message = res.message;
    });
    showAppSnack(context, res.message, isError: !res.ok);
  }

  Future<void> _toggleAccount(Map<String, dynamic> account, bool value) async {
    await AppDatabase.update(
      'accounts',
      {
        'sms_enabled': value ? 1 : 0,
        'updated_at': DateTime.now().toIso8601String(),
      },
      where: 'id = ?',
      whereArgs: [account['id']],
    );
    await _load();
  }

  Future<void> _editKeywords(Map<String, dynamic> account) async {
    final ctrl = TextEditingController(text: (account['sms_keywords'] ?? '').toString());
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('کلیدواژه‌های این حساب'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text(
            'اگر پیامک بانک شمارهٔ کارت را نمی‌نویسد، عبارتی که در پیامک تکرار می‌شود را وارد کنید (با کاما جدا کنید).',
            style: TextStyle(fontSize: 11, height: 1.7),
          ),
          const SizedBox(height: 10),
          TextField(controller: ctrl, maxLines: 2, decoration: const InputDecoration(labelText: 'مثلاً: پایانه ۱۲۳۴، جاری شرکت')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('انصراف')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('ذخیره')),
        ],
      ),
    );
    if (ok == true) {
      await AppDatabase.update(
        'accounts',
        {'sms_keywords': ctrl.text.trim(), 'updated_at': DateTime.now().toIso8601String()},
        where: 'id = ?',
        whereArgs: [account['id']],
      );
      await _load();
    }
  }

  Future<void> _attach(Map<String, dynamic> sms) async {
    final enabled = _accounts;
    if (enabled.isEmpty) {
      showAppSnack(context, 'اول یک حساب بانکی بسازید', isError: true);
      return;
    }
    final chosen = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Padding(
            padding: EdgeInsets.all(12),
            child: Text('این تراکنش به کدام حساب مربوط است؟', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
          ...enabled.map((a) => ListTile(
                leading: const Icon(Icons.account_balance, color: AppColors.primary),
                title: Text('${a['bank_name']} — ${a['title']}', style: const TextStyle(fontSize: 12.5)),
                subtitle: Text('•••• ${a['last4'] ?? ''}', style: const TextStyle(fontSize: 10.5)),
                onTap: () => Navigator.pop(c, a),
              )),
        ]),
      ),
    );
    if (chosen == null) return;
    final ok = await BankSmsService.attachToAccount(sms['id'] as String, chosen['id'] as String);
    await _load();
    if (!mounted) return;
    showAppSnack(context, ok ? 'تراکنش ثبت شد' : 'ثبت انجام نشد', isError: !ok);
  }

  @override
  Widget build(BuildContext context) {
    final muted = AppColors.textMuted(Theme.of(context).brightness);
    final enabledAccounts = _accounts.where((a) => ((a['sms_enabled'] as int?) ?? 0) == 1).toList();
    final pending = _recent.where((r) => r['status'] == 'نیازمند بررسی').toList();
    return MoneyScope(child: Scaffold(
      appBar: AppBar(
        title: const Text('پیامک بانکی'),
        actions: [const MoneyVisibilityButton(), IconButton(onPressed: _loading ? null : _load, icon: const Icon(Icons.refresh))],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(padding: const EdgeInsets.all(16), children: [
              GlassCard(
                gradient: AppColors.primaryGradient,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Icon(_hasPermission ? Icons.mark_email_read : Icons.sms_failed_outlined, color: Colors.white, size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _hasPermission ? 'دسترسی پیامک فعال است' : 'برای شروع، دسترسی پیامک لازم است',
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                      ),
                    ),
                  ]),
                  const SizedBox(height: 6),
                  const Text(
                    'پیامک‌ها فقط روی همین گوشی خوانده و تحلیل می‌شوند؛ هیچ متنی به سرور فرستاده نمی‌شود.',
                    style: TextStyle(color: Colors.white70, fontSize: 10.5, height: 1.7),
                  ),
                  const SizedBox(height: 12),
                  Row(children: [
                    if (!_hasPermission)
                      Expanded(
                        child: SizedBox(
                          height: 44,
                          child: ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(backgroundColor: Colors.white, foregroundColor: AppColors.primary),
                            onPressed: _enablePermission,
                            icon: const Icon(Icons.shield_outlined, size: 18),
                            label: const Text('فعال‌سازی دسترسی', style: TextStyle(fontSize: 12)),
                          ),
                        ),
                      )
                    else
                      Expanded(
                        child: SizedBox(
                          height: 44,
                          child: ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(backgroundColor: Colors.white, foregroundColor: AppColors.primary),
                            onPressed: _syncing || enabledAccounts.isEmpty ? null : _sync,
                            icon: _syncing
                                ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                                : const Icon(Icons.sync, size: 18),
                            label: Text(_syncing ? 'در حال همگام‌سازی…' : 'همگام‌سازی پیامک‌ها', style: const TextStyle(fontSize: 12)),
                          ),
                        ),
                      ),
                  ]),
                  if (_message != null) ...[
                    const SizedBox(height: 8),
                    Text(_message!, style: const TextStyle(color: Colors.white, fontSize: 11)),
                  ],
                ]),
              ),
              const SizedBox(height: 14),
              Text('حساب‌های متصل', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: muted)),
              const SizedBox(height: 8),
              if (_accounts.isEmpty)
                GlassCard(child: Text('هنوز حسابی ثبت نشده است.', style: TextStyle(fontSize: 11.5, color: muted)))
              else
                ..._accounts.map((a) {
                  final on = ((a['sms_enabled'] as int?) ?? 0) == 1;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: GlassCard(
                      padding: const EdgeInsets.all(10),
                      child: Row(children: [
                        const Icon(Icons.account_balance, color: AppColors.primary, size: 18),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text('${a['bank_name']} — ${a['title']}', style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                            Text(
                              '•••• ${a['last4'] ?? '-'}${(a['sms_keywords'] ?? '').toString().isEmpty ? '' : ' • کلیدواژه: ${a['sms_keywords']}'}',
                              style: TextStyle(fontSize: 10, color: muted),
                            ),
                          ]),
                        ),
                        IconButton(
                          tooltip: 'کلیدواژه‌ها',
                          onPressed: () => _editKeywords(a),
                          icon: const Icon(Icons.tune, size: 17),
                        ),
                        Switch(value: on, onChanged: (v) => _toggleAccount(a, v)),
                      ]),
                    ),
                  );
                }),
              const SizedBox(height: 10),
              SwitchListTile(
                value: AppSettings.getBool(AppSettings.smsReminder, fallback: true),
                onChanged: (v) async {
                  await AppSettings.setBool(AppSettings.smsReminder, v);
                  setState(() {});
                },
                title: const Text('اعلان با صداي اختصاصی برنامه', style: TextStyle(fontSize: 12.5)),
                subtitle: const Text('وقتی تراکنش تازه‌ای از پیامک ثبت شد', style: TextStyle(fontSize: 10.5)),
                activeColor: AppColors.primary,
              ),
              const SizedBox(height: 8),
              if (pending.isNotEmpty) ...[
                Text('نیازمند بررسی (${PersianUtils.toFaNum(pending.length)})',
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.accent)),
                const SizedBox(height: 8),
                ...pending.map(_smsTile),
                const SizedBox(height: 10),
              ],
              Text('آخرین پیامک‌های تحلیل‌شده', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: muted)),
              const SizedBox(height: 8),
              if (_recent.isEmpty)
                GlassCard(
                  child: Text(
                    'هنوز پیامکی تحلیل نشده است. بعد از فعال‌سازی دسترسی و همگام‌سازی، تراکنش‌ها همین‌جا فهرست می‌شوند.',
                    style: TextStyle(fontSize: 11.5, height: 1.7, color: muted),
                  ),
                )
              else
                ..._recent.take(40).map(_smsTile),
              const SizedBox(height: 40),
            ]),
    ));
  }

  Widget _smsTile(Map<String, dynamic> sms) {
    final status = (sms['status'] ?? '') as String;
    final direction = (sms['direction'] ?? '') as String;
    final amount = (sms['amount'] as int?) ?? 0;
    final color = direction == 'دریافت' ? AppColors.success : AppColors.danger;
    final received = DateTime.tryParse((sms['received_at'] ?? '') as String) ?? DateTime.now();
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: GlassCard(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(direction == 'دریافت' ? Icons.south_west : Icons.north_east, color: color, size: 16),
            const SizedBox(width: 6),
            Expanded(
              child: MoneyValue(
                amount,
                withToman: true,
                suffix: ' • ${sms['category'] ?? ''}',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: color),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: (status == 'ثبت‌شده' ? AppColors.success : status == 'نیازمند بررسی' ? AppColors.accent : Colors.grey).withOpacity(0.14),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(status, style: const TextStyle(fontSize: 9.5)),
            ),
          ]),
          const SizedBox(height: 4),
          Text(
            (sms['body'] ?? '').toString(),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 10, height: 1.6, color: AppColors.textMuted(Theme.of(context).brightness)),
          ),
          const SizedBox(height: 4),
          Row(children: [
            Text('${sms['sender'] ?? ''} • ${PersianUtils.formatDateTime(received)}',
                style: TextStyle(fontSize: 9.5, color: AppColors.textMuted(Theme.of(context).brightness))),
            const Spacer(),
            if (status == 'نیازمند بررسی') ...[
              TextButton(
                onPressed: () => _attach(sms),
                child: const Text('انتخاب حساب', style: TextStyle(fontSize: 11)),
              ),
              TextButton(
                onPressed: () async {
                  await BankSmsService.dismiss(sms['id'] as String);
                  await _load();
                },
                child: Text('نادیده بگیر',
                    style: TextStyle(fontSize: 11, color: AppColors.textMuted(Theme.of(context).brightness))),
              ),
            ],
          ]),
        ]),
      ),
    );
  }
}
