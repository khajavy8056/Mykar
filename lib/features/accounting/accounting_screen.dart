import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/accounting/accounting_engine.dart';
import '../../core/accounting/accounting_repository.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/persian_utils.dart';
import '../../core/widgets/common_widgets.dart';
import '../../core/widgets/expandable_row.dart';

/// مرکز حسابداری: تراز، دفتر حساب، کارت حساب کارمند، سود و زیان پروژه، سلامت داده
class AccountingScreen extends ConsumerStatefulWidget {
  const AccountingScreen({super.key});

  @override
  ConsumerState<AccountingScreen> createState() => _AccountingScreenState();
}

class _AccountingScreenState extends ConsumerState<AccountingScreen> {
  Future<AccountingEngine> _load() => AccountingRepository.load();

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 5,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('حسابداری'),
          bottom: const TabBar(
            isScrollable: true,
            tabs: [
              Tab(text: 'خلاصه'),
              Tab(text: 'تراز آزمایشی'),
              Tab(text: 'دفتر حساب'),
              Tab(text: 'کارت کارمند'),
              Tab(text: 'پروژه‌ها'),
            ],
          ),
          actions: [
            IconButton(
              tooltip: 'بررسی سلامت داده‌ها',
              icon: const Icon(Icons.health_and_safety_outlined),
              onPressed: () async {
                final engine = await _load();
                if (!context.mounted) return;
                Navigator.push(context, MaterialPageRoute(builder: (_) => _HealthScreen(engine: engine)));
              },
            ),
            IconButton(icon: const Icon(Icons.refresh), onPressed: () => setState(() {})),
          ],
        ),
        body: FutureBuilder<AccountingEngine>(
          future: _load(),
          builder: (c, snap) {
            if (snap.hasError) return Center(child: Text('خطا: ${snap.error}'));
            if (!snap.hasData) return const Center(child: CircularProgressIndicator());
            final engine = snap.data!;
            return TabBarView(children: [
              _SummaryTab(engine: engine),
              _TrialTab(engine: engine),
              _AccountLedgerTab(engine: engine),
              _EmployeeTab(engine: engine),
              _ProjectsTab(engine: engine),
            ]);
          },
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// خلاصه
// ---------------------------------------------------------------------------

class _SummaryTab extends StatelessWidget {
  final AccountingEngine engine;
  const _SummaryTab({required this.engine});

  @override
  Widget build(BuildContext context) {
    final s = engine.summary();
    final tb = engine.trialBalance();
    final findings = engine.audit();
    final errors = findings.where((f) => f.severity == 'error').length;
    final warns = findings.where((f) => f.severity == 'warn').length;

    return ListView(padding: const EdgeInsets.all(16), children: [
      GlassCard(
        gradient: AppColors.primaryGradient,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('وضعیت مالی (مبنای تعهدی)', style: TextStyle(color: Colors.white70, fontSize: 12)),
          const SizedBox(height: 6),
          Text(PersianUtils.formatMoneyToman(s.netProfit), style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold)),
          Text(s.netProfit >= 0 ? 'سود انباشته' : 'زیان انباشته', style: const TextStyle(color: Colors.white70, fontSize: 11)),
          const SizedBox(height: 12),
          Row(children: [
            _mini('درآمد', s.revenue, Colors.greenAccent),
            _mini('هزینه', s.expenses, Colors.orangeAccent),
            _mini('سرمایه', s.equity, Colors.white),
          ]),
        ]),
      ),
      const SizedBox(height: 12),
      Row(children: [
        Expanded(child: StatCard(title: 'نقد و بانک', value: PersianUtils.formatMoney(s.cashAndBank), subtitle: 'تومان', icon: Icons.account_balance_wallet, color: AppColors.primary)),
        const SizedBox(width: 10),
        Expanded(child: StatCard(title: 'مطالبات', value: PersianUtils.formatMoney(s.receivables), subtitle: 'تومان', icon: Icons.receipt_long, color: AppColors.success)),
      ]),
      const SizedBox(height: 10),
      Row(children: [
        Expanded(child: StatCard(title: 'بدهی به کارکنان', value: PersianUtils.formatMoney(s.employeePayables), subtitle: 'تومان', icon: Icons.groups, color: AppColors.danger)),
        const SizedBox(width: 10),
        Expanded(child: StatCard(title: 'ارزش موجودی+ابزار', value: PersianUtils.formatMoney(s.inventoryValue + s.toolsValue), subtitle: 'تومان', icon: Icons.inventory_2, color: AppColors.accent)),
      ]),
      const SizedBox(height: 12),
      GlassCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(tb.balanced ? Icons.verified : Icons.error_outline, color: tb.balanced ? AppColors.success : AppColors.danger, size: 20),
            const SizedBox(width: 8),
            Text(tb.balanced ? 'دفتر متوازن است' : 'دفتر نامتوازن است', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
          ]),
          const SizedBox(height: 6),
          Text('جمع بدهکار: ${PersianUtils.formatMoney(tb.totalDebit)} تومان', style: const TextStyle(fontSize: 11)),
          Text('جمع بستانکار: ${PersianUtils.formatMoney(tb.totalCredit)} تومان', style: const TextStyle(fontSize: 11)),
          if (!tb.balanced) Text('تفاوت: ${PersianUtils.formatMoney(tb.difference)} تومان', style: const TextStyle(fontSize: 11, color: AppColors.danger)),
        ]),
      ),
      const SizedBox(height: 12),
      GlassCard(
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => _HealthScreen(engine: engine))),
        child: Row(children: [
          Container(padding: const EdgeInsets.all(10), decoration: BoxDecoration(color: (errors > 0 ? AppColors.danger : AppColors.success).withOpacity(0.12), borderRadius: BorderRadius.circular(12)),
              child: Icon(errors > 0 ? Icons.error_outline : Icons.health_and_safety, color: errors > 0 ? AppColors.danger : AppColors.success)),
          const SizedBox(width: 10),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('بررسی سلامت داده‌ها', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
            Text('${PersianUtils.toFaNum(errors)} خطا • ${PersianUtils.toFaNum(warns)} هشدار • ${PersianUtils.toFaNum(findings.length)} مورد', style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
          ])),
          const Icon(Icons.chevron_left, size: 18),
        ]),
      ),
      const SizedBox(height: 16),
      const Text('مانده حساب‌های نقدی', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
      const SizedBox(height: 8),
      ...engine.accounts.map((a) {
        final bal = engine.accountBalances()[a['id']] ?? 0;
        return ListTile(
          dense: true,
          leading: const Icon(Icons.account_balance, size: 18, color: AppColors.primary),
          title: Text('${a['bank_name']} — ${a['title']}', style: const TextStyle(fontSize: 12)),
          trailing: Text(PersianUtils.formatMoney(bal), style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: bal < 0 ? AppColors.danger : null)),
        );
      }),
    ]);
  }

  Widget _mini(String label, int value, Color color) => Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: const TextStyle(color: Colors.white70, fontSize: 10)),
          Text(PersianUtils.formatMoney(value), style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.bold)),
        ]),
      );
}

// ---------------------------------------------------------------------------
// تراز آزمایشی
// ---------------------------------------------------------------------------

class _TrialTab extends StatelessWidget {
  final AccountingEngine engine;
  const _TrialTab({required this.engine});

  @override
  Widget build(BuildContext context) {
    final tb = engine.trialBalance();
    return ListView(padding: const EdgeInsets.all(16), children: [
      Row(children: [
        Expanded(child: StatCard(title: 'جمع بدهکار', value: PersianUtils.formatMoney(tb.totalDebit), icon: Icons.call_made, color: AppColors.primary)),
        const SizedBox(width: 10),
        Expanded(child: StatCard(title: 'جمع بستانکار', value: PersianUtils.formatMoney(tb.totalCredit), icon: Icons.call_received, color: AppColors.secondary)),
      ]),
      const SizedBox(height: 12),
      if (tb.lines.isEmpty) const EmptyState(icon: Icons.table_chart, message: 'هنوز سندی برای تراز وجود ندارد'),
      ...tb.lines.map((l) => Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: GlassCard(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(color: AppColors.primary.withOpacity(0.08), borderRadius: BorderRadius.circular(6)),
                  child: Text(l.code.split('-').first, style: const TextStyle(fontSize: 10, color: AppColors.primary)),
                ),
                const SizedBox(width: 8),
                Expanded(child: Text(l.title, style: const TextStyle(fontSize: 11), overflow: TextOverflow.ellipsis)),
                Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Text('بد ${PersianUtils.formatMoney(l.debit)}', style: const TextStyle(fontSize: 10, color: AppColors.success)),
                  Text('بس ${PersianUtils.formatMoney(l.credit)}', style: const TextStyle(fontSize: 10, color: AppColors.danger)),
                ]),
              ]),
            ),
          )),
    ]);
  }
}

// ---------------------------------------------------------------------------
// دفتر حساب
// ---------------------------------------------------------------------------

class _AccountLedgerTab extends StatefulWidget {
  final AccountingEngine engine;
  const _AccountLedgerTab({required this.engine});
  @override
  State<_AccountLedgerTab> createState() => _AccountLedgerTabState();
}

class _AccountLedgerTabState extends State<_AccountLedgerTab> {
  String? _code;

  @override
  Widget build(BuildContext context) {
    final engine = widget.engine;
    final codes = <String, String>{};
    for (final r in engine.journal) {
      codes.putIfAbsent(r.code, () => r.title);
    }
    final sorted = codes.entries.toList()..sort((a, b) => a.key.compareTo(b.key));
    _code ??= sorted.isNotEmpty ? sorted.first.key : null;
    final ledger = _code == null ? null : engine.accountLedger(_code!);

    return ListView(padding: const EdgeInsets.all(16), children: [
      DropdownButtonFormField<String>(
        value: _code,
        isExpanded: true,
        decoration: const InputDecoration(labelText: 'انتخاب حساب'),
        items: sorted.map((e) => DropdownMenuItem(value: e.key, child: Text('${e.key} — ${e.value}', style: const TextStyle(fontSize: 11), overflow: TextOverflow.ellipsis))).toList(),
        onChanged: (v) => setState(() => _code = v),
      ),
      const SizedBox(height: 12),
      if (ledger == null)
        const EmptyState(icon: Icons.menu_book, message: 'حسابی برای نمایش وجود ندارد')
      else ...[
        GlassCard(
          gradient: AppColors.primaryGradient,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(ledger.title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            const SizedBox(height: 6),
            Text('مانده افتتاحیه: ${PersianUtils.formatMoney(ledger.opening)}', style: const TextStyle(color: Colors.white70, fontSize: 11)),
            Text('مانده جاری: ${PersianUtils.formatMoney(ledger.closing)}', style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold)),
          ]),
        ),
        const SizedBox(height: 12),
        if (ledger.rows.isEmpty) const EmptyState(icon: Icons.receipt_long, message: 'گردشی در این حساب ثبت نشده'),
        ...ledger.rows.map((r) => Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: ExpandableRow(
                hint: 'برای جزئیات گردش ضربه بزنید',
                summary: Row(children: [
                  SizedBox(width: 64, child: Text(PersianUtils.formatDate(r.date), style: const TextStyle(fontSize: 10, color: Colors.grey))),
                  Expanded(child: Text(r.ref.isEmpty ? '—' : r.ref, style: const TextStyle(fontSize: 11), overflow: TextOverflow.ellipsis)),
                  SizedBox(width: 70, child: Text(r.debit > 0 ? PersianUtils.formatMoney(r.debit) : '—', style: const TextStyle(fontSize: 10, color: AppColors.success))),
                  SizedBox(width: 70, child: Text(r.credit > 0 ? PersianUtils.formatMoney(r.credit) : '—', style: const TextStyle(fontSize: 10, color: AppColors.danger))),
                  SizedBox(width: 76, child: Text(PersianUtils.formatMoney(r.running), textAlign: TextAlign.left, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold))),
                ]),
                details: [
                  DetailLine(label: 'تاریخ', value: PersianUtils.formatDate(r.date), icon: Icons.calendar_month),
                  DetailLine(label: 'شرح سند', value: r.ref.isEmpty ? '—' : r.ref, icon: Icons.notes),
                  DetailLine(label: 'بدهکار', value: r.debit > 0 ? PersianUtils.formatMoneyToman(r.debit) : '—', icon: Icons.arrow_downward, color: AppColors.success),
                  DetailLine(label: 'بستانکار', value: r.credit > 0 ? PersianUtils.formatMoneyToman(r.credit) : '—', icon: Icons.arrow_upward, color: AppColors.danger),
                  DetailLine(label: 'مانده تجمعی', value: PersianUtils.formatMoneyToman(r.running), icon: Icons.account_balance),
                  DetailLine(label: 'حساب', value: '${ledger.title} (${_code ?? ''})', icon: Icons.menu_book),
                ],
              ),
            )),
      ],
    ]);
  }
}

// ---------------------------------------------------------------------------
// کارت حساب کارمند
// ---------------------------------------------------------------------------

class _EmployeeTab extends StatefulWidget {
  final AccountingEngine engine;
  const _EmployeeTab({required this.engine});
  @override
  State<_EmployeeTab> createState() => _EmployeeTabState();
}

class _EmployeeTabState extends State<_EmployeeTab> {
  String? _empId;

  @override
  Widget build(BuildContext context) {
    final engine = widget.engine;
    _empId ??= engine.employees.isNotEmpty ? engine.employees.first['id'] as String : null;
    final account = _empId == null ? null : engine.employeeAccount(_empId!);

    return ListView(padding: const EdgeInsets.all(16), children: [
      DropdownButtonFormField<String>(
        value: _empId,
        isExpanded: true,
        decoration: const InputDecoration(labelText: 'انتخاب کارمند'),
        items: engine.employees
            .map((e) => DropdownMenuItem(value: e['id'] as String, child: Text('${e['first_name']} ${e['last_name']}', style: const TextStyle(fontSize: 12))))
            .toList(),
        onChanged: (v) => setState(() => _empId = v),
      ),
      const SizedBox(height: 12),
      if (account == null)
        const EmptyState(icon: Icons.groups, message: 'کارمندی ثبت نشده است')
      else ...[
        GlassCard(
          gradient: account.hasAdvance ? AppColors.dangerGradient : AppColors.primaryGradient,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(account.name, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            const SizedBox(height: 6),
            Text('دستمزد تحقق‌یافته: ${PersianUtils.formatMoney(account.accrued)}', style: const TextStyle(color: Colors.white70, fontSize: 11)),
            Text('پرداخت‌شده: ${PersianUtils.formatMoney(account.paid)}', style: const TextStyle(color: Colors.white70, fontSize: 11)),
            const SizedBox(height: 4),
            Text(
              account.balance > 0
                  ? 'بدهی مجموعه: ${PersianUtils.formatMoneyToman(account.balance)}'
                  : account.balance < 0
                      ? 'اضافه‌پرداخت (طلب مجموعه): ${PersianUtils.formatMoneyToman(-account.balance)}'
                      : 'تسویه شده',
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
            ),
          ]),
        ),
        const SizedBox(height: 12),
        if (account.rows.isEmpty) const EmptyState(icon: Icons.event_note, message: 'گردشی برای این کارمند ثبت نشده'),
        ...account.rows.reversed.map((r) => Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: GlassCard(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                child: Row(children: [
                  SizedBox(width: 64, child: Text(PersianUtils.formatDate(r.date), style: const TextStyle(fontSize: 10, color: Colors.grey))),
                  Expanded(child: Text(r.description, style: const TextStyle(fontSize: 11), overflow: TextOverflow.ellipsis)),
                  SizedBox(width: 72, child: Text(r.earned > 0 ? '+${PersianUtils.formatMoney(r.earned)}' : '', style: const TextStyle(fontSize: 10, color: AppColors.success))),
                  SizedBox(width: 72, child: Text(r.paid > 0 ? '−${PersianUtils.formatMoney(r.paid)}' : '', style: const TextStyle(fontSize: 10, color: AppColors.danger))),
                  SizedBox(width: 74, child: Text(PersianUtils.formatMoney(r.running), textAlign: TextAlign.left, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold))),
                ]),
              ),
            )),
      ],
    ]);
  }
}

// ---------------------------------------------------------------------------
// سود و زیان پروژه‌ها
// ---------------------------------------------------------------------------

class _ProjectsTab extends StatelessWidget {
  final AccountingEngine engine;
  const _ProjectsTab({required this.engine});

  @override
  Widget build(BuildContext context) {
    final list = engine.allProjectPnl();
    if (list.isEmpty) return const EmptyState(icon: Icons.apartment, message: 'پروژه‌ای برای تحلیل وجود ندارد');
    return ListView(padding: const EdgeInsets.all(16), children: [
      const Text('درآمد تعهدی = درصد پیشرفت × مبلغ قرارداد (یا کل قرارداد برای پروژه تکمیل‌شده)', style: TextStyle(fontSize: 10, color: Colors.grey)),
      const SizedBox(height: 10),
      ...list.map((p) => Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: GlassCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(child: Text(p.name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14))),
                  StatusBadge(status: p.status),
                ]),
                const SizedBox(height: 6),
                ProgressBar(value: p.progress.toDouble()),
                const SizedBox(height: 8),
                _row('مبلغ قرارداد', p.contractAmount),
                _row('درآمد شناسایی‌شده', p.recognizedRevenue, color: AppColors.success),
                _row('دریافت نقدی', p.cashIn),
                const Divider(height: 14),
                _row('هزینه مستقیم', p.directCost),
                _row('دستمزد نیرو', p.laborCost),
                _row('مصالح مصرفی', p.materialCost),
                _row('جمع هزینه', p.totalCost, color: AppColors.danger),
                const Divider(height: 14),
                _row(p.profit >= 0 ? 'سود پروژه' : 'زیان پروژه', p.profit, color: p.profit >= 0 ? AppColors.success : AppColors.danger, bold: true),
                _row('حاشیه سود', 0, suffix: '${PersianUtils.toFaNum(p.marginPercent)}٪'),
                _row('مطالبات', p.receivable),
                _row('جریان نقدی پروژه', p.cashFlow),
                if (p.costByCategory.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Wrap(spacing: 6, runSpacing: 6, children: p.costByCategory.entries
                      .map((e) => Chip(
                            visualDensity: VisualDensity.compact,
                            label: Text('${e.key}: ${PersianUtils.formatMoney(e.value)}', style: const TextStyle(fontSize: 10)),
                          ))
                      .toList()),
                ],
              ]),
            ),
          )),
    ]);
  }

  Widget _row(String label, int value, {Color? color, bool bold = false, String? suffix}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 1),
        child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text(label, style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
          Text(suffix ?? PersianUtils.formatMoneyToman(value),
              style: TextStyle(fontSize: 11, fontWeight: bold ? FontWeight.bold : FontWeight.w600, color: color)),
        ]),
      );
}

// ---------------------------------------------------------------------------
// بررسی سلامت داده
// ---------------------------------------------------------------------------

class _HealthScreen extends StatelessWidget {
  final AccountingEngine engine;
  const _HealthScreen({required this.engine});

  @override
  Widget build(BuildContext context) {
    final findings = engine.audit();
    return Scaffold(
      appBar: AppBar(title: const Text('بررسی سلامت داده‌ها')),
      body: findings.isEmpty
          ? const EmptyState(icon: Icons.verified, message: 'هیچ تناقض یا مغایرتی یافت نشد ✅')
          : ListView(padding: const EdgeInsets.all(16), children: [
              Row(children: [
                Expanded(child: StatCard(title: 'خطا', value: PersianUtils.toFaNum(findings.where((f) => f.severity == 'error').length), icon: Icons.error, color: AppColors.danger)),
                const SizedBox(width: 10),
                Expanded(child: StatCard(title: 'هشدار', value: PersianUtils.toFaNum(findings.where((f) => f.severity == 'warn').length), icon: Icons.warning_amber, color: AppColors.warning)),
                const SizedBox(width: 10),
                Expanded(child: StatCard(title: 'اطلاع', value: PersianUtils.toFaNum(findings.where((f) => f.severity == 'info').length), icon: Icons.info, color: AppColors.info)),
              ]),
              const SizedBox(height: 14),
              ...findings.map((f) {
                final color = f.severity == 'error' ? AppColors.danger : (f.severity == 'warn' ? AppColors.warning : AppColors.info);
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: GlassCard(
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Container(padding: const EdgeInsets.all(8), decoration: BoxDecoration(color: color.withOpacity(0.12), borderRadius: BorderRadius.circular(10)), child: Icon(f.severity == 'error' ? Icons.error : (f.severity == 'warn' ? Icons.warning_amber : Icons.info), color: color, size: 18)),
                      const SizedBox(width: 10),
                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(f.title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                        const SizedBox(height: 2),
                        Text(f.detail, style: TextStyle(fontSize: 11, color: Colors.grey.shade700)),
                        Text(f.code, style: TextStyle(fontSize: 9, color: Colors.grey.shade400)),
                      ])),
                    ]),
                  ),
                );
              }),
            ]),
    );
  }
}
