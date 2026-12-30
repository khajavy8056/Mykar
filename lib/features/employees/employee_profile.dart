import 'package:flutter/material.dart';

import '../../core/accounting/accounting_engine.dart';
import '../../core/accounting/accounting_repository.dart';
import '../../core/database/activity_log.dart';
import '../../core/database/app_database.dart';
import '../../core/settings/money_visibility.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/decor.dart';
import '../../core/utils/persian_utils.dart';
import '../../core/widgets/common_widgets.dart';
import '../../core/widgets/expandable_row.dart';
import '../attendance/shift_pause.dart';
import '../reports/employee_report_screen.dart';
import '../reports/payroll_report_screen.dart';

/// پروفایل کاری و مالی یک کارمند:
///  - خلاصه کارکرد (روز، ساعت، اضافه‌کاری، دستمزد)
///  - کارکرد به تفکیک پروژه؛ با باز شدن هر پروژه، ساعت ورود/خروج و مدت هر روز
///  - حقوق‌ها و پرداخت‌های واریزی
///  - دفتر حساب کارمند (کارکرد/پاداش/جریمه/پرداخت با مانده جاری)
class EmployeeWorkAndFinance extends StatefulWidget {
  final String employeeId;
  const EmployeeWorkAndFinance({super.key, required this.employeeId});

  @override
  State<EmployeeWorkAndFinance> createState() => _EmployeeWorkAndFinanceState();
}

class _EmployeeWorkAndFinanceState extends State<EmployeeWorkAndFinance> {
  late Future<_ProfileData> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  @override
  void didUpdateWidget(covariant EmployeeWorkAndFinance oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.employeeId != widget.employeeId) _future = _load();
  }

  Future<_ProfileData> _load() async {
    final id = widget.employeeId;
    final attendance = await AppDatabase.query('attendance', where: 'employee_id = ?', whereArgs: [id], orderBy: 'date DESC');
    final projects = await AppDatabase.query('projects');
    final payments = await AppDatabase.query('salary_payments', where: 'employee_id = ?', whereArgs: [id], orderBy: 'date DESC');
    final periods = await AppDatabase.query('salary_periods');
    final adjustments = await AppDatabase.query('employee_adjustments', where: 'employee_id = ?', whereArgs: [id], orderBy: 'date DESC');
    final transactions = await AppDatabase.query('transactions', where: 'employee_id = ?', whereArgs: [id], orderBy: 'date DESC');
    final engine = await AccountingRepository.load();
    return _ProfileData(
      employeeId: id,
      attendance: attendance,
      projects: {for (final p in projects) (p['id'] as String): p},
      payments: payments,
      periodTitles: {for (final p in periods) (p['id'] as String): (p['title'] as String? ?? '')},
      adjustments: adjustments,
      transactions: transactions,
      engine: engine,
    );
  }

  void _reload() => setState(() => _future = _load());

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<_ProfileData>(
      future: _future,
      builder: (c, snap) {
        if (!snap.hasData) {
          return const Padding(padding: EdgeInsets.symmetric(vertical: 24), child: Center(child: CircularProgressIndicator()));
        }
        final data = snap.data!;
        final account = data.engine.employeeAccount(widget.employeeId);
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _SummaryCard(data: data, account: account),
          if (account.balance < 0) ...[
            const SizedBox(height: 12),
            _ExcessCard(data: data, account: account),
          ],
          const SizedBox(height: 18),
          Row(children: [
            const Icon(Icons.apartment, size: 18, color: AppColors.primary),
            const SizedBox(width: 6),
            const Expanded(child: Text('کارکرد به تفکیک پروژه', style: TextStyle(fontWeight: FontWeight.bold))),
            Text('${PersianUtils.toFaNum(data.groups.length)} پروژه', style: TextStyle(fontSize: 11, color: AppColors.textMuted(Theme.of(context).brightness))),
          ]),
          const SizedBox(height: 4),
          Text('برای دیدن ساعت ورود و خروج هر روز، روی پروژه بزنید',
              style: TextStyle(fontSize: 10.5, color: AppColors.textMuted(Theme.of(context).brightness))),
          const SizedBox(height: 10),
          if (data.groups.isEmpty)
            GlassCard(
              padding: const EdgeInsets.all(14),
              child: Row(children: [
                const Icon(Icons.hourglass_empty, color: AppColors.accent, size: 18),
                const SizedBox(width: 8),
                Expanded(child: Text('هنوز کارکردی برای این کارمند ثبت نشده است', style: TextStyle(fontSize: 12, color: AppColors.textMuted(Theme.of(context).brightness)))),
              ]),
            )
          else
            ...data.groups.map((g) => _ProjectWorkCard(
                  group: g,
                  engine: data.engine,
                  adjustments: data.adjustments,
                  transactions: data.transactions,
                )),
          const SizedBox(height: 18),
          _PaymentsSection(data: data, account: account),
          const SizedBox(height: 18),
          _LedgerSection(account: account),
          const SizedBox(height: 18),
          _ActivityHistory(employeeId: widget.employeeId),
          const SizedBox(height: 8),
          // گزارش کامل این کارمند: کارکرد روزانه + همهٔ واریزی/پاداش/جریمه با خروجی اکسل و PDF
          SizedBox(
            width: double.infinity,
            height: 46,
            child: ElevatedButton.icon(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => EmployeeReportScreen(initialEmployeeIds: [widget.employeeId]),
                ),
              ),
              icon: const Icon(Icons.assessment_outlined, size: 18),
              label: const Text('گزارش کامل این کارمند (اکسل و PDF)', style: TextStyle(fontSize: 12)),
            ),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => PayrollReportScreen(employeeId: widget.employeeId)),
              ),
              icon: const Icon(Icons.history, size: 16),
              label: const Text('تاریخچهٔ دستمزد و تغییر نرخ این کارمند', style: TextStyle(fontSize: 11)),
            ),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: _reload,
              icon: const Icon(Icons.refresh, size: 16),
              label: const Text('به‌روزرسانی اطلاعات', style: TextStyle(fontSize: 11)),
            ),
          ),
        ]);
      },
    );
  }
}

// ---------------------------------------------------------------------------
// داده‌های تجمیعی
// ---------------------------------------------------------------------------
class _ProfileData {
  final String employeeId;
  final List<Map<String, dynamic>> attendance;
  final Map<String, Map<String, dynamic>> projects;
  final List<Map<String, dynamic>> payments;
  final Map<String, String> periodTitles;
  final List<Map<String, dynamic>> adjustments;
  final List<Map<String, dynamic>> transactions;
  final AccountingEngine engine;

  _ProfileData({
    required this.employeeId,
    required this.attendance,
    required this.projects,
    required this.payments,
    required this.periodTitles,
    required this.adjustments,
    required this.transactions,
    required this.engine,
  });

  int get totalDays => attendance.where((a) => (a['type'] as String?) != 'غیبت').length;

  int get totalMinutes => attendance.fold<int>(0, (s, a) => s + ((a['work_minutes'] as int?) ?? 0));
  int get totalOvertime => attendance.fold<int>(0, (s, a) => s + ((a['overtime_minutes'] as int?) ?? 0));
  int get earned => attendance.fold<int>(0, (s, a) => s + engine.attendanceEarning(a));
  int get openCount => attendance.where((a) => (a['check_out'] as String?)?.isNotEmpty != true).length;

  /// معادل کارکردی یک مبلغ (برای نمایش «مازاد دریافتی معادل چند روز کاری»)
  /// روزمزد → روز کاری، ساعتی → ساعت کاری — با نرخ معتبر امروز همان کارمند.
  String equivalentWorkText(int amount) {
    if (amount <= 0) return '';
    final rate = engine.rateAt(employeeId, DateTime.now());
    if (rate <= 0) return '';
    if (engine.wageTypeOf(employeeId) == 'ساعتی') {
      final hours = amount / rate;
      return '${PersianUtils.toFa(hours.toStringAsFixed(1))} ساعت کاری';
    }
    final days = amount / rate;
    return '${PersianUtils.toFa(days.toStringAsFixed(1))} روز کاری';
  }

  /// گروه‌بندی کارکرد بر اساس پروژه (پرشمارترین/پردرآمدترین اول)
  List<_ProjectGroup> get groups {
    final map = <String, _ProjectGroup>{};
    for (final a in attendance) {
      final pid = (a['project_id'] as String?) ?? '';
      final key = pid.isEmpty ? 'no-project' : pid;
      final g = map.putIfAbsent(key, () {
        final p = projects[pid];
        return _ProjectGroup(
          id: key,
          name: p == null ? 'بدون پروژه' : (p['name'] as String? ?? 'بدون پروژه'),
          code: (p?['code'] as String?) ?? '',
          iconKey: (p?['icon_key'] as String?) ?? (p?['iconKey'] as String?),
          colorKey: (p?['color_key'] as String?) ?? (p?['colorKey'] as String?),
          status: (p?['status'] as String?) ?? '',
        );
      });
      g.rows.add(a);
      g.minutes += (a['work_minutes'] as int?) ?? 0;
      g.overtime += (a['overtime_minutes'] as int?) ?? 0;
      g.earned += engine.attendanceEarning(a);
      if ((a['type'] as String?) != 'غیبت') g.days += 1;
    }
    final list = map.values.toList()..sort((a, b) => b.earned.compareTo(a.earned));
    for (final g in list) {
      g.rows.sort((a, b) => ((b['date'] as String?) ?? '').compareTo((a['date'] as String?) ?? ''));
    }
    return list;
  }

  int get paidTotal => payments.fold<int>(0, (s, p) => s + ((p['amount'] as int?) ?? 0));
}

class _ProjectGroup {
  final String id;
  final String name;
  final String code;
  final String? iconKey;
  final String? colorKey;
  final String status;
  final List<Map<String, dynamic>> rows = [];
  int minutes = 0;
  int overtime = 0;
  int earned = 0;
  int days = 0;

  _ProjectGroup({required this.id, required this.name, required this.code, this.iconKey, this.colorKey, this.status = ''});
}


/// کارت «مازاد دریافتی» — وقتی کارمند بیشتر از کارکردش پول گرفته است
/// مبلغ مازاد در همان کارت با معادل روز/ساعت کاری در پرانتز نمایش داده می‌شود.
class _ExcessCard extends StatelessWidget {
  final _ProfileData data;
  final EmployeeAccountView account;
  const _ExcessCard({required this.data, required this.account});

  @override
  Widget build(BuildContext context) {
    final excess = account.balance.abs();
    final equiv = data.equivalentWorkText(excess);
    final isHourly = data.engine.wageTypeOf(data.employeeId) == 'ساعتی';
    return GlassCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(Icons.trending_down, size: 18, color: AppColors.danger),
          const SizedBox(width: 6),
          const Expanded(child: Text('مازاد دریافتی (طلب مجموعه از این کارمند)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13))),
          MoneyText(excess, withToman: true, compact: true, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.danger)),
        ]),
        const SizedBox(height: 6),
        Text(
          equiv.isEmpty
              ? 'این مبلغ بیش از دستمزد تحقق‌یافتهٔ اوست و باید در کارکرد آینده جبران شود'
              : 'یعنی معادل ${equiv} که باید در ${isHourly ? 'ساعت‌های' : 'روزهای'} کاری آینده جبران شود',
          style: TextStyle(fontSize: 11.5, color: AppColors.textMuted(Theme.of(context).brightness)),
        ),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(child: _line(context, 'دستمزد تحقق‌یافته', account.accrued, AppColors.success)),
          const SizedBox(width: 8),
          Expanded(child: _line(context, 'پرداخت‌شده', account.paid, AppColors.primary)),
        ]),
        const SizedBox(height: 6),
        MoneyValue(
          data.engine.rateAt(data.employeeId, DateTime.now()),
          withToman: true,
          prefix: 'نرخ معتبر امروز: ',
          suffix: isHourly ? ' در ساعت' : ' در روز',
          style: TextStyle(fontSize: 10.5, color: AppColors.textMuted(Theme.of(context).brightness)),
        ),
      ]),
    );
  }

  Widget _line(BuildContext context, String title, int amount, Color color) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: TextStyle(fontSize: 10, color: AppColors.textMuted(Theme.of(context).brightness))),
        MoneyText(amount, withToman: true, compact: true, style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: color)),
      ]);
}

// ---------------------------------------------------------------------------
// خلاصه
// ---------------------------------------------------------------------------
class _SummaryCard extends StatelessWidget {
  final _ProfileData data;
  final EmployeeAccountView account;
  const _SummaryCard({required this.data, required this.account});

  @override
  Widget build(BuildContext context) {
    final muted = AppColors.textMuted(Theme.of(context).brightness);
    return GlassCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(Icons.insights, size: 18, color: AppColors.secondary),
          const SizedBox(width: 6),
          const Text('خلاصه کارکرد و حساب', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
          const Spacer(),
          if (data.openCount > 0)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(color: AppColors.warning.withOpacity(0.14), borderRadius: BorderRadius.circular(20)),
              child: Text('${PersianUtils.toFaNum(data.openCount)} رکورد باز', style: const TextStyle(fontSize: 10, color: AppColors.warning, fontWeight: FontWeight.bold)),
            ),
        ]),
        const SizedBox(height: 12),
        Row(children: [
          _stat(context, 'روز کارکرد', PersianUtils.toFaNum(data.totalDays), Icons.event_available, AppColors.primary),
          _stat(context, 'ساعت کارکرد', PersianUtils.toFaNum((data.totalMinutes / 60).round()), Icons.schedule, AppColors.secondary),
          _stat(context, 'اضافه‌کاری', PersianUtils.toFaNum((data.totalOvertime / 60).round()), Icons.more_time, AppColors.accent),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          _stat(context, 'دستمزد تحقق‌یافته', null, Icons.workspace_premium, AppColors.info, amount: data.earned),
          _stat(context, 'مانده حساب', null, account.balance < 0 ? Icons.south_west : Icons.north_east,
              account.balance > 0 ? AppColors.success : (account.balance < 0 ? AppColors.danger : Colors.grey),
              amount: account.balance.abs()),
        ]),
        const SizedBox(height: 8),
        Text(
          account.balance > 0
              ? 'مجموعه به این کارمند بدهکار است'
              : (account.balance < 0
                  ? 'اضافه‌پرداخت — طلب مجموعه از کارمند (معادل ${data.equivalentWorkText(account.balance.abs())})'
                  : 'حساب تسویه است — هیچ طلب یا بدهی باقی نمانده'),
          style: TextStyle(fontSize: 11, color: muted),
        ),
      ]),
    );
  }

  Widget _stat(BuildContext context, String title, String? value, IconData icon, Color color, {int? amount}) {
    return Expanded(
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 3),
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
        decoration: BoxDecoration(
          color: color.withOpacity(0.08),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: color.withOpacity(0.16)),
        ),
        child: Column(children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(height: 4),
          FittedBox(
            child: amount != null
                ? MoneyText(amount, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: color))
                : Text(value ?? '', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: color)),
          ),
          const SizedBox(height: 2),
          Text(title, textAlign: TextAlign.center, style: TextStyle(fontSize: 9, color: AppColors.textMuted(Theme.of(context).brightness))),
        ]),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// کارت پروژه با جزئیات روزانه
// ---------------------------------------------------------------------------
class _ProjectWorkCard extends StatelessWidget {
  final _ProjectGroup group;
  final AccountingEngine engine;
  final List<Map<String, dynamic>> adjustments;
  final List<Map<String, dynamic>> transactions;
  const _ProjectWorkCard({required this.group, required this.engine, required this.adjustments, required this.transactions});

  @override
  Widget build(BuildContext context) {
    final color = Decor.resolveColor(group.colorKey, fallback: AppColors.primary);
    final muted = AppColors.textMuted(Theme.of(context).brightness);
    final projectAdjustments = adjustments.where((a) => (a['project_id'] as String?) == group.id).toList();
    final projectTransactions = transactions.where((t) => (t['project_id'] as String?) == group.id).toList();

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Container(
        decoration: BoxDecoration(
          color: Theme.of(context).brightness == Brightness.dark ? AppColors.cardDark : AppColors.cardLight,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: color.withOpacity(0.18)),
          boxShadow: [BoxShadow(color: color.withOpacity(0.08), blurRadius: 14, offset: const Offset(0, 6))],
        ),
        child: Theme(
          data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
          child: ExpansionTile(
            tilePadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            shape: const Border(),
            collapsedShape: const Border(),
            leading: Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(gradient: Decor.gradientOf(group.colorKey), borderRadius: BorderRadius.circular(12)),
              child: Icon(Decor.resolveIcon(group.iconKey), color: Colors.white, size: 20),
            ),
            title: Text(group.name, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
            subtitle: Text(
              '${PersianUtils.toFaNum(group.days)} روز • ${PersianUtils.durationText(Duration(minutes: group.minutes + group.overtime))}${group.status.isEmpty ? '' : ' • ${group.status}'}',
              style: TextStyle(fontSize: 10.5, color: muted),
            ),
            trailing: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
              MoneyText(group.earned, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: color)),
              Text('دستمزد پروژه', style: TextStyle(fontSize: 9, color: muted)),
            ]),
            children: [
              const Divider(height: 12),
              ...group.rows.map((a) => _WorkRow(attendance: a, engine: engine)),
              if (group.overtime > 0)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text('جمع اضافه‌کاری این پروژه: ${PersianUtils.durationText(Duration(minutes: group.overtime))}',
                      style: TextStyle(fontSize: 10.5, color: AppColors.accent, fontWeight: FontWeight.bold)),
                ),
              if (projectAdjustments.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text('پاداش/جریمه مرتبط با این پروژه', style: TextStyle(fontSize: 10.5, color: muted, fontWeight: FontWeight.bold)),
                ...projectAdjustments.map((r) {
                  final isBonus = r['kind'] == 'پاداش';
                  return Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Row(children: [
                      Icon(isBonus ? Icons.card_giftcard : Icons.gavel, size: 14, color: isBonus ? AppColors.success : AppColors.danger),
                      const SizedBox(width: 6),
                      Expanded(child: Text('${r['kind']}${(r['reason'] as String?)?.isNotEmpty == true ? ' — ${r['reason']}' : ''}', style: const TextStyle(fontSize: 10.5))),
                      MoneyText(r['amount'] as int? ?? 0, style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold)),
                    ]),
                  );
                }),
              ],
              if (projectTransactions.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text('واریز/برداشت مرتبط با این پروژه', style: TextStyle(fontSize: 10.5, color: muted, fontWeight: FontWeight.bold)),
                ...projectTransactions.map((t) => Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Row(children: [
                        Icon(t['type'] == 'دریافت' ? Icons.south_west : Icons.north_east, size: 14, color: t['type'] == 'دریافت' ? AppColors.success : AppColors.danger),
                        const SizedBox(width: 6),
                        Expanded(child: Text('${t['title']} • ${_shortDate(t['date'])}', style: const TextStyle(fontSize: 10.5))),
                        MoneyText(t['amount'] as int? ?? 0, style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold)),
                      ]),
                    )),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// یک ردیف کارکرد روزانه: تاریخ + ساعت ورود/خروج + مدت + اضافه‌کاری
class _WorkRow extends StatelessWidget {
  final Map<String, dynamic> attendance;
  final AccountingEngine engine;
  const _WorkRow({required this.attendance, required this.engine});

  @override
  Widget build(BuildContext context) {
    final muted = AppColors.textMuted(Theme.of(context).brightness);
    final work = (attendance['work_minutes'] as int?) ?? 0;
    final overtime = (attendance['overtime_minutes'] as int?) ?? 0;
    final inText = PersianUtils.timeText(attendance['check_in'] as String?);
    final outRaw = attendance['check_out'] as String?;
    final isOpen = outRaw == null || outRaw.isEmpty;
    final outText = isOpen ? 'باز' : PersianUtils.timeText(outRaw);
    final type = (attendance['type'] as String?) ?? 'حضور';
    final date = DateTime.tryParse((attendance['date'] as String?) ?? '');
    // دستمزد همین روز — با منبع نرخ (قرارداد یا اختصاصی همین شیفت)
    final earning = engine.earningDetail(attendance);

    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      child: ExpandableRow(
        hint: 'ساعت‌ها و محاسبهٔ دقیق این روز',
        details: [
          DetailLine(label: 'تاریخ', value: date == null ? '-' : PersianUtils.formatDate(date), icon: Icons.calendar_month),
          DetailLine(label: 'ساعت ورود', value: inText, icon: Icons.login),
          DetailLine(label: 'ساعت خروج', value: isOpen ? 'ثبت نشده (رکورد باز)' : outText, icon: Icons.logout),
          DetailLine(
            label: 'استراحت',
            value: PersianUtils.durationText(Duration(
                minutes: ShiftBreak.isLive(attendance)
                    ? ShiftBreak.totalBreakMinutes(attendance)
                    : ((attendance['break_minutes'] as int?) ?? 0))),
            icon: Icons.free_breakfast_outlined,
          ),
          DetailLine(label: 'کارکرد', value: PersianUtils.durationText(Duration(minutes: work)), icon: Icons.timelapse),
          DetailLine(label: 'اضافه‌کاری', value: PersianUtils.durationText(Duration(minutes: overtime)), icon: Icons.more_time),
          DetailLine(label: 'نوع رکورد', value: type, icon: Icons.category_outlined),
          DetailLine(label: 'نوع دستمزد این روز', value: earning.wageType, icon: Icons.payments_outlined),
          DetailLine(
              label: earning.isCustom ? 'دستمزد اختصاصی این شیفت' : 'نرخ قرارداد در این روز',
              amount: earning.baseRate,
              withToman: true,
              icon: Icons.price_change_outlined,
              color: earning.isCustom ? AppColors.warning : null),
          if (earning.isCustom)
            DetailLine(label: 'نرخ قرارداد همان روز', amount: earning.contractRate, withToman: true, icon: Icons.receipt_long_outlined),
          DetailLine(label: 'مبلغ کارکرد عادی', amount: earning.baseAmount, withToman: true, icon: Icons.work_outline),
          if (earning.overtimePay > 0)
            DetailLine(label: 'مبلغ اضافه‌کاری', amount: earning.overtimePay, withToman: true, icon: Icons.more_time, color: AppColors.accent),
          if (earning.roundingAdjustment != 0)
            DetailLine(
                label: 'مبلغ دقیق پیش از گرد کردن',
                amount: earning.exactAmount,
                withToman: true,
                icon: Icons.calculate_outlined,
                color: AppColors.textMuted(Theme.of(context).brightness)),
          if (earning.roundingAdjustment != 0)
            DetailLine(
                label: 'گرد شدن به ۵۰ هزار',
                value: earning.roundingLabel,
                icon: Icons.straighten,
                color: earning.roundingAdjustment > 0 ? AppColors.success : AppColors.warning),
          DetailLine(label: 'مبلغ نهایی این شیفت', amount: earning.amount, withToman: true, icon: Icons.summarize_outlined, color: AppColors.primary),
          if (((attendance['note'] ?? '') as String).isNotEmpty)
            DetailLine(label: 'توضیح', value: attendance['note'] as String, icon: Icons.notes),
        ],
        summary: Row(children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
          decoration: BoxDecoration(color: AppColors.primary.withOpacity(0.1), borderRadius: BorderRadius.circular(8)),
          child: Text(date == null ? '-' : PersianUtils.formatDate(date),
              style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold)),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              const Icon(Icons.login, size: 12, color: AppColors.secondary),
              const SizedBox(width: 3),
              Text(inText, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
              const SizedBox(width: 8),
              const Icon(Icons.logout, size: 12, color: AppColors.accent),
              const SizedBox(width: 3),
              Text(outText, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: isOpen ? AppColors.warning : null)),
              if (type != 'حضور') ...[
                const SizedBox(width: 8),
                Text(type, style: const TextStyle(fontSize: 9.5, color: AppColors.danger)),
              ],
            ]),
            const SizedBox(height: 2),
            Text(
              isOpen ? 'رکورد باز — خروج ثبت نشده' : PersianUtils.durationText(Duration(minutes: work)),
              style: TextStyle(fontSize: 10, color: muted),
            ),
            if (!isOpen && earning.amount > 0)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Row(children: [
                  MoneyText(earning.amount, withToman: true,
                      style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: AppColors.success)),
                  if (earning.isCustom) ...[
                    const SizedBox(width: 5),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                      decoration: BoxDecoration(color: AppColors.warning.withOpacity(0.16), borderRadius: BorderRadius.circular(6)),
                      child: const Text('اختصاصی این شیفت', style: TextStyle(fontSize: 8.5, color: AppColors.warning, fontWeight: FontWeight.bold)),
                    ),
                  ],
                ]),
              ),
          ]),
        ),
        if (overtime > 0)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(color: AppColors.accent.withOpacity(0.14), borderRadius: BorderRadius.circular(8)),
            child: Text('+${PersianUtils.durationText(Duration(minutes: overtime))}', style: const TextStyle(fontSize: 9.5, color: AppColors.accent, fontWeight: FontWeight.bold)),
          ),
        ]),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// حقوق و پرداخت‌ها
// ---------------------------------------------------------------------------
/// «• ثبت ۱۴:۳۲» از created_at
String _registeredAtText(Map<String, dynamic> p) {
  final raw = (p['created_at'] as String?) ?? '';
  final dt = DateTime.tryParse(raw);
  if (dt == null) return '';
  return ' • ثبت ${PersianUtils.timeText(raw)}';
}

/// تاریخ و ساعت کامل ثبت رکورد
String _registeredFullText(Map<String, dynamic> p) {
  final raw = (p['created_at'] as String?) ?? '';
  final dt = DateTime.tryParse(raw);
  if (dt == null) return '-';
  return '${PersianUtils.formatDate(dt)} — ${PersianUtils.timeText(raw)}';
}

class _PaymentsSection extends StatelessWidget {
  final _ProfileData data;
  final EmployeeAccountView account;
  const _PaymentsSection({required this.data, required this.account});

  @override
  Widget build(BuildContext context) {
    final muted = AppColors.textMuted(Theme.of(context).brightness);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        const Icon(Icons.payments, size: 18, color: AppColors.secondary),
        const SizedBox(width: 6),
        const Expanded(child: Text('واریزها و پرداخت‌ها', style: TextStyle(fontWeight: FontWeight.bold))),
        MoneyValue(data.paidTotal, withToman: true, prefix: 'جمع: ', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.success)),
      ]),
      const SizedBox(height: 8),
      GlassCard(
        padding: const EdgeInsets.all(12),
        child: Column(children: [
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            _cell(context, 'دستمزد تحقق‌یافته', null, AppColors.info, amount: account.accrued),
            _cell(context, 'پرداخت‌شده', null, AppColors.success, amount: account.paid),
            _cell(context, 'مانده', null, account.balance >= 0 ? AppColors.primary : AppColors.danger, amount: account.balance.abs()),
          ]),
          if (data.payments.isEmpty) ...[
            const SizedBox(height: 10),
            Text('هنوز واریزی برای این کارمند ثبت نشده است', style: TextStyle(fontSize: 11, color: muted)),
          ] else ...[
            const Divider(height: 18),
            ...data.payments.take(12).map((p) {
              final period = data.periodTitles[p['period_id'] as String? ?? ''] ?? '';
              final date = DateTime.tryParse((p['date'] as String?) ?? '');
              return Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: ExpandableRow(
                  hint: 'جزئیات این واریز',
                  summary: Row(children: [
                    Container(
                      width: 30,
                      height: 30,
                      decoration: BoxDecoration(color: AppColors.success.withOpacity(0.12), borderRadius: BorderRadius.circular(10)),
                      child: const Icon(Icons.south_west, size: 15, color: AppColors.success),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('واریز دستمزد${period.isEmpty ? '' : ' — $period'}', style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600), maxLines: 1, overflow: TextOverflow.ellipsis),
                        Text('${date == null ? '' : PersianUtils.formatDate(date)} • ساعت واریز ${PersianUtils.timeText((p['time'] as String?) ?? '')}'
                            '${_registeredAtText(p)}', style: TextStyle(fontSize: 10, color: muted)),
                      ]),
                    ),
                    if (((p['receipt_text'] ?? '') as String).trim().isNotEmpty) ...[
                      const Icon(Icons.receipt_long, size: 13, color: AppColors.info),
                      const SizedBox(width: 5),
                    ],
                    MoneyText(p['amount'] as int? ?? 0, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: AppColors.success)),
                  ]),
                  details: [
                    DetailLine(label: 'مبلغ', amount: p['amount'] as int? ?? 0, withToman: true, icon: Icons.payments_outlined, color: AppColors.success),
                    DetailLine(label: 'تاریخ واریز', value: date == null ? '-' : PersianUtils.formatDate(date), icon: Icons.calendar_month),
                    DetailLine(label: 'ساعت واریز', value: PersianUtils.timeText((p['time'] as String?) ?? ''), icon: Icons.schedule),
                    DetailLine(label: 'ثبت رکورد', value: _registeredFullText(p), icon: Icons.fact_check_outlined),
                    DetailLine(label: 'روش پرداخت', value: (p['method'] ?? 'واریز').toString(), icon: Icons.credit_card),
                    DetailLine(label: 'توضیح', value: ((p['description'] ?? p['note'] ?? '') as String).isEmpty ? '—' : (p['description'] ?? p['note']).toString(), icon: Icons.notes),
                    if (((p['receipt_text'] ?? '') as String).trim().isNotEmpty)
                      DetailLine(
                        label: 'رسید بانکی',
                        value: (p['receipt_text'] as String).trim(),
                        icon: Icons.receipt_long_outlined,
                        color: AppColors.info,
                      ),
                  ],
                ),
              );
            }),
            if (data.payments.length > 12)
              Text('و ${PersianUtils.toFaNum(data.payments.length - 12)} واریز قدیمی‌تر', style: TextStyle(fontSize: 10, color: muted)),
          ],
        ]),
      ),
    ]);
  }

  Widget _cell(BuildContext context, String t, String? v, Color color, {int? amount}) => Column(children: [
        Text(t, style: TextStyle(fontSize: 9.5, color: AppColors.textMuted(Theme.of(context).brightness))),
        const SizedBox(height: 2),
        FittedBox(
          child: amount != null
              ? MoneyText(amount, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11.5, color: color))
              : Text(v ?? '', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11.5, color: color)),
        ),
      ]);
}

// ---------------------------------------------------------------------------
// دفتر حساب کارمند
// ---------------------------------------------------------------------------
class _LedgerSection extends StatelessWidget {
  final EmployeeAccountView account;
  const _LedgerSection({required this.account});

  @override
  Widget build(BuildContext context) {
    final rows = account.rows.reversed.toList();
    final muted = AppColors.textMuted(Theme.of(context).brightness);
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).brightness == Brightness.dark ? AppColors.cardDark : AppColors.cardLight,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.primary.withOpacity(0.12)),
      ),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          tilePadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
          childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
          shape: const Border(),
          collapsedShape: const Border(),
          leading: const Icon(Icons.receipt_long, color: AppColors.primary),
          title: const Text('دفتر حساب کارمند', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
          subtitle: Text('${PersianUtils.toFaNum(account.rows.length)} رویداد — کارکرد، پاداش/جریمه و پرداخت', style: TextStyle(fontSize: 10.5, color: muted)),
          children: [
            if (rows.isEmpty)
              Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: Text('رویدادی ثبت نشده است', style: TextStyle(fontSize: 11, color: muted)))
            else
              ...rows.take(30).map((r) {
                final isPaid = r.paid > 0;
                final isNegative = r.earned < 0;
                final color = isPaid ? AppColors.success : (isNegative ? AppColors.danger : AppColors.primary);
                return Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: ExpandableRow(
                    hint: 'جزئیات این رویداد',
                    summary: Row(children: [
                      Icon(isPaid ? Icons.south_west : (isNegative ? Icons.gavel : Icons.handyman), size: 14, color: color),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(r.description, style: const TextStyle(fontSize: 11), maxLines: 1, overflow: TextOverflow.ellipsis),
                          Text(PersianUtils.formatDate(r.date), style: TextStyle(fontSize: 9.5, color: muted)),
                        ]),
                      ),
                      Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                        isPaid
                            ? MoneyText(r.paid, style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: color))
                            : MoneyValue(r.earned.abs(), prefix: r.earned >= 0 ? '+ ' : '- ', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: color)),
                        MoneyValue(r.running, prefix: 'مانده ', style: TextStyle(fontSize: 9, color: muted)),
                      ]),
                    ]),
                    details: [
                      DetailLine(label: 'شرح رویداد', value: r.description, icon: Icons.notes),
                      DetailLine(label: 'تاریخ', value: PersianUtils.formatDate(r.date), icon: Icons.calendar_month),
                      DetailLine(label: 'دستمزد تحقق‌یافته', amount: r.earned, withToman: true, icon: Icons.trending_up, color: r.earned < 0 ? AppColors.danger : AppColors.primary),
                      DetailLine(label: 'پرداخت‌شده', amount: r.paid, withToman: true, icon: Icons.south_west, color: AppColors.success),
                      DetailLine(label: 'مانده حساب پس از رویداد', amount: r.running, withToman: true, icon: Icons.account_balance_wallet),
                    ],
                  ),
                );
              }),
            if (account.rows.length > 30)
              Text('فقط ۳۰ رویداد آخر نمایش داده می‌شود؛ همهٔ آن‌ها در همین پروفایل ثبت شده‌اند', style: TextStyle(fontSize: 10, color: muted)),
          ],
        ),
      ),
    );
  }
}

String _shortDate(Object? raw) {
  final d = DateTime.tryParse((raw ?? '').toString());
  if (d == null) return '';
  return PersianUtils.formatDate(d);
}

/// تاریخچهٔ فعالیت‌های این کارمند — تغییر دستمزد، افزودن به پروژه، حضور، پرداخت
class _ActivityHistory extends StatelessWidget {
  final String employeeId;
  const _ActivityHistory({required this.employeeId});

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: ActivityLog.query(employeeId: employeeId, limit: 40),
      builder: (c, snap) {
        final rows = snap.data ?? const <Map<String, dynamic>>[];
        if (snap.connectionState != ConnectionState.done) return const SizedBox.shrink();
        if (rows.isEmpty) return const SizedBox.shrink();
        final muted = AppColors.textMuted(Theme.of(context).brightness);
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Icon(Icons.history, size: 18, color: AppColors.secondary),
            const SizedBox(width: 6),
            const Expanded(child: Text('تاریخچهٔ فعالیت‌های این کارمند', style: TextStyle(fontWeight: FontWeight.bold))),
            Text('${PersianUtils.toFaNum(rows.length)} رویداد', style: TextStyle(fontSize: 10.5, color: muted)),
          ]),
          const SizedBox(height: 6),
          GlassCard(
            padding: const EdgeInsets.all(12),
            child: Column(children: rows.take(15).map((r) {
              final d = DateTime.tryParse((r['created_at'] ?? '') as String);
              return Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Icon(Icons.circle, size: 7, color: AppColors.secondary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text((r['action'] ?? '').toString(), style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600)),
                      if (((r['after_value'] ?? '') as String).isNotEmpty)
                        Text((r['after_value'] ?? '').toString(), style: TextStyle(fontSize: 10.5, color: muted)),
                      if (((r['note'] ?? '') as String).isNotEmpty)
                        Text((r['note'] ?? '').toString(), style: TextStyle(fontSize: 10, color: muted)),
                    ]),
                  ),
                  Text(d == null ? '' : PersianUtils.formatDate(d), style: TextStyle(fontSize: 9.5, color: muted)),
                ]),
              );
            }).toList()),
          ),
        ]);
      },
    );
  }
}
