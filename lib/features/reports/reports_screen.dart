import '../../core/utils/error_text.dart';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';
import '../../core/database/app_database.dart';
import '../../core/theme/app_colors.dart';
import '../../core/help/help_content.dart';
import '../../core/help/help_widgets.dart';
import '../../core/utils/persian_utils.dart';
import '../../core/widgets/common_widgets.dart';
import 'employee_report_screen.dart';
import 'payroll_report_screen.dart';
import '../../core/settings/money_visibility.dart';

/// گزارش‌گیری با فیلتر بازه زمانی + خروجی PDF / CSV / اشتراک‌گذاری
class ReportsScreen extends ConsumerStatefulWidget {
  const ReportsScreen({super.key});
  @override
  ConsumerState<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends ConsumerState<ReportsScreen> {
  final _from = TextEditingController();
  final _to = TextEditingController();
  String _report = 'گزارش مالی (درآمد و هزینه)';

  final List<String> _reports = [
    'گزارش مالی (درآمد و هزینه)',
    'گزارش دریافتی‌ها',
    'گزارش هزینه‌ها',
    'گزارش پرداخت کارکنان',
    'گزارش حضور و غیاب',
    'گزارش ابزارها',
    'گزارش خرابی‌ها',
    'گزارش قطعات و انبار',
    'گزارش وظایف',
    'گزارش اسناد',
  ];

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _from.text = PersianUtils.formatDate(DateTime(now.year, now.month, 1));
    _to.text = PersianUtils.todayJalali();
  }

  @override
  Widget build(BuildContext context) {
    return MoneyScope(child: Scaffold(
      appBar: AppBar(title: const Text('گزارش‌ها'), actions: const [SectionHelpButton(sectionId: 'reports'), MoneyVisibilityButton()]),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        GlassCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('فیلتر گزارش', style: TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            value: _report,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'نوع گزارش'),
            items: _reports.map((r) => DropdownMenuItem(value: r, child: Text(r, style: const TextStyle(fontSize: 12)))).toList(),
            onChanged: (v) => setState(() => _report = v ?? _report),
          ),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(child: TextField(controller: _from, decoration: const InputDecoration(labelText: 'از تاریخ', prefixIcon: Icon(Icons.calendar_today, size: 18), suffixIcon: FieldHelpIcon(content: HelpBook.reportRange)))),
            const SizedBox(width: 10),
            Expanded(child: TextField(controller: _to, decoration: const InputDecoration(labelText: 'تا تاریخ'))),
          ]),
        ])),
        const SizedBox(height: 10),
        GlassCard(
          padding: const EdgeInsets.all(12),
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const EmployeeReportScreen())),
          child: Row(children: [
            const Icon(Icons.groups_2_outlined, color: AppColors.primary, size: 18),
            const SizedBox(width: 8),
            const Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('گزارش جامع کارکنان', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                Text('یک یا چند نفر را انتخاب کنید؛ کارکرد روزانه + واریزی/پاداش/جریمه — خروجی اکسل چندشیتی و PDF با سربرگ',
                    style: TextStyle(fontSize: 10)),
              ]),
            ),
            const Icon(Icons.chevron_left, size: 18),
          ]),
        ),
        const SizedBox(height: 10),
        GlassCard(
          padding: const EdgeInsets.all(12),
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const PayrollReportScreen())),
          child: Row(children: [
            const Icon(Icons.verified_outlined, color: AppColors.success, size: 18),
            const SizedBox(width: 8),
            const Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('تاریخچهٔ دستمزد و تغییر نرخ', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                Text('نرخ هر نفر در هر پروژه با تاریخ اعتبار — تغییر نرخ فقط از همان تاریخ به بعد اثر دارد',
                    style: TextStyle(fontSize: 10)),
              ]),
            ),
            const Icon(Icons.chevron_left, size: 18),
          ]),
        ),
        const SizedBox(height: 16),
        SizedBox(height: 50, child: ElevatedButton.icon(onPressed: _run, icon: const Icon(Icons.search), label: const Text('مشاهده گزارش'))),
        const SizedBox(height: 16),
        Align(
          alignment: Alignment.centerRight,
          child: Text('گزارش‌های سریع', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.grey.shade700)),
        ),
        const SizedBox(height: 10),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 2.1,
          children: _reports.take(8).map((r) => GlassCard(
            padding: const EdgeInsets.all(10),
            onTap: () { setState(() => _report = r); _run(); },
            child: Row(children: [
              const Icon(Icons.bar_chart, color: AppColors.secondary, size: 18),
              const SizedBox(width: 8),
              Expanded(child: Text(r.replaceAll('گزارش ', ''), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600))),
            ]),
          )).toList(),
        ),
      ]),
    ));
  }

  Future<void> _run() async {
    DateTime from, to;
    try {
      from = PersianUtils.parseJalali(_from.text);
      to = PersianUtils.parseJalali(_to.text).add(const Duration(days: 1));
    } catch (_) {
      showAppSnack(context, 'بازه تاریخ نامعتبر است', isError: true);
      return;
    }
    final rows = await _queryReport(_report, from, to);
    if (!mounted) return;
    if (rows.isEmpty) { showAppSnack(context, 'داده‌ای در این بازه یافت نشد'); return; }
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (c) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.85,
        builder: (c, scroll) => Column(children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(children: [
              Expanded(child: Text(_report, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15))),
              IconButton(icon: const Icon(Icons.picture_as_pdf, color: AppColors.danger), tooltip: 'PDF', onPressed: () => _exportPdf(rows, _report)),
              IconButton(icon: const Icon(Icons.table_chart, color: AppColors.success), tooltip: 'Excel/CSV', onPressed: () => _exportCsv(rows, _report)),
              IconButton(icon: const Icon(Icons.share, color: AppColors.primary), tooltip: 'اشتراک‌گذاری', onPressed: () => _exportCsv(rows, _report, share: true)),
            ]),
          ),
          Expanded(child: ListView.separated(
            controller: scroll,
            padding: const EdgeInsets.all(16),
            itemCount: rows.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (c, i) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: rows[i].entries.map((e) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 1),
                child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                  Text(e.key, style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
                  Flexible(child: Text(e.value, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600), textAlign: TextAlign.left)),
                ]),
              )).toList()),
            ),
          )),
        ]),
      ),
    );
  }

  Future<List<Map<String, String>>> _queryReport(String report, DateTime from, DateTime to) async {
    final rows = <Map<String, String>>[];
    final fromS = from.toIso8601String();
    final toS = to.toIso8601String();

    switch (report) {
      case 'گزارش مالی (درآمد و هزینه)':
        final txs = await AppDatabase.query('transactions', where: 'date >= ? AND date < ?', whereArgs: [fromS, toS], orderBy: 'date DESC');
        for (final t in txs) {
          rows.add({'نوع': t['type'] as String, 'عنوان': t['title'] as String, 'مبلغ': PersianUtils.formatMoneyToman(t['amount'] as int? ?? 0), 'تاریخ': PersianUtils.formatDate(DateTime.tryParse(t['date'] as String) ?? DateTime.now()), 'دسته': (t['category'] ?? '-').toString()});
        }
        break;
      case 'گزارش دریافتی‌ها':
        final txs = await AppDatabase.query('transactions', where: "type = 'دریافت' AND date >= ? AND date < ?", whereArgs: [fromS, toS], orderBy: 'date DESC');
        for (final t in txs) {
          rows.add({'عنوان': t['title'] as String, 'مبلغ': PersianUtils.formatMoneyToman(t['amount'] as int? ?? 0), 'تاریخ': PersianUtils.formatDate(DateTime.tryParse(t['date'] as String) ?? DateTime.now()), 'طرف حساب': (t['person_name'] ?? '-').toString()});
        }
        break;
      case 'گزارش هزینه‌ها':
        final txs = await AppDatabase.query('transactions', where: "type = 'پرداخت' AND date >= ? AND date < ?", whereArgs: [fromS, toS], orderBy: 'date DESC');
        for (final t in txs) {
          rows.add({'عنوان': t['title'] as String, 'مبلغ': PersianUtils.formatMoneyToman(t['amount'] as int? ?? 0), 'تاریخ': PersianUtils.formatDate(DateTime.tryParse(t['date'] as String) ?? DateTime.now()), 'دسته': (t['category'] ?? '-').toString()});
        }
        break;
      case 'گزارش پرداخت کارکنان':
        final pays = await AppDatabase.query('salary_payments', where: 'date >= ? AND date < ?', whereArgs: [fromS, toS], orderBy: 'date DESC');
        for (final s in pays) {
          final emp = await AppDatabase.query('employees', where: 'id = ?', whereArgs: [s['employee_id']]);
          final name = emp.isNotEmpty ? '${emp.first['first_name']} ${emp.first['last_name']}' : '—';
          rows.add({'کارمند': name, 'مبلغ': PersianUtils.formatMoneyToman(s['amount'] as int? ?? 0), 'تاریخ': PersianUtils.formatDate(DateTime.tryParse(s['date'] as String) ?? DateTime.now()), 'روش': (s['method'] ?? '-').toString()});
        }
        break;
      case 'گزارش حضور و غیاب':
        final atts = await AppDatabase.query('attendance', where: 'date >= ? AND date < ?', whereArgs: [fromS, toS], orderBy: 'date DESC');
        for (final a in atts) {
          final emp = await AppDatabase.query('employees', where: 'id = ?', whereArgs: [a['employee_id']]);
          final name = emp.isNotEmpty ? '${emp.first['first_name']} ${emp.first['last_name']}' : '—';
          rows.add({'کارمند': name, 'تاریخ': PersianUtils.formatDate(DateTime.tryParse(a['date'] as String) ?? DateTime.now()), 'ورود': (a['check_in'] ?? '-').toString(), 'خروج': (a['check_out'] ?? '-').toString(), 'کارکرد': PersianUtils.durationText(Duration(minutes: (a['work_minutes'] as int?) ?? 0))});
        }
        break;
      case 'گزارش ابزارها':
        final tools = await AppDatabase.query('tools', orderBy: 'name');
        for (final t in tools) {
          rows.add({'نام': t['name'] as String, 'کد': (t['code'] ?? '-').toString(), 'وضعیت': t['health_status'] as String, 'محل': (t['location'] ?? '-').toString(), 'تعداد': PersianUtils.toFaNum(t['quantity'] ?? 1)});
        }
        break;
      case 'گزارش خرابی‌ها':
        final evs = await AppDatabase.query('tool_events', where: "event_type IN ('خرابی','تعمیر','مفقودی','اسقاط') AND date >= ? AND date < ?", whereArgs: [fromS, toS], orderBy: 'date DESC');
        for (final e in evs) {
          final tool = await AppDatabase.query('tools', where: 'id = ?', whereArgs: [e['tool_id']]);
          rows.add({'ابزار': tool.isNotEmpty ? tool.first['name'] as String : '—', 'نوع': e['event_type'] as String, 'تاریخ': PersianUtils.formatDate(DateTime.tryParse(e['date'] as String) ?? DateTime.now()), 'هزینه': e['cost'] != null ? PersianUtils.formatMoney(e['cost'] as int) : '-'});
        }
        break;
      case 'گزارش قطعات و انبار':
        final items = await AppDatabase.query('inventory_items', orderBy: 'name');
        for (final i in items) {
          rows.add({'نام': i['name'] as String, 'کد': (i['code'] ?? '-').toString(), 'موجودی': PersianUtils.toFaNum(i['stock'] ?? 0), 'در پروژه': PersianUtils.toFaNum(i['project_stock'] ?? 0), 'حداقل': PersianUtils.toFaNum(i['min_stock'] ?? 0)});
        }
        break;
      case 'گزارش وظایف':
        final tasks = await AppDatabase.query('tasks', where: 'created_at >= ? AND created_at < ?', whereArgs: [fromS, toS], orderBy: 'created_at DESC');
        for (final t in tasks) {
          rows.add({'عنوان': t['title'] as String, 'وضعیت': t['status'] as String, 'اولویت': t['priority'] as String, 'مهلت': t['due_date'] != null ? PersianUtils.formatDate(DateTime.tryParse(t['due_date'] as String) ?? DateTime.now()) : '-'});
        }
        break;
      case 'گزارش اسناد':
        final docs = await AppDatabase.query('documents', where: 'created_at >= ? AND created_at < ?', whereArgs: [fromS, toS], orderBy: 'created_at DESC');
        for (final d in docs) {
          rows.add({'عنوان': d['title'] as String, 'نوع': d['type'] as String, 'تاریخ': PersianUtils.formatDate(DateTime.tryParse(d['created_at'] as String) ?? DateTime.now())});
        }
        break;
    }
    return rows;
  }

  Future<void> _exportCsv(List<Map<String, String>> rows, String title, {bool share = false}) async {
    try {
      final buffer = StringBuffer('\uFEFF'); // BOM برای اکسل فارسی
      final headers = rows.first.keys.toList();
      buffer.writeln(headers.join(','));
      for (final r in rows) {
        buffer.writeln(headers.map((h) => '"${(r[h] ?? '').replaceAll('"', '""')}"').join(','));
      }
      final dir = await getTemporaryDirectory();
      final file = File(p.join(dir.path, 'report_${DateTime.now().millisecondsSinceEpoch}.csv'));
      await file.writeAsString(buffer.toString());
      if (share && mounted) {
        await Share.shareXFiles([XFile(file.path)], text: title);
      } else if (mounted) {
        showAppSnack(context, 'فایل CSV در ${file.path} ذخیره شد');
      }
    } catch (e) {
      if (mounted) showAppSnack(context, friendlyError(e, action: 'خروجی'), isError: true);
    }
  }

  Future<void> _exportPdf(List<Map<String, String>> rows, String title) async {
    try {
      // فونت فارسی باندل‌شده — بدون نیاز به اینترنت
      final fontData = await rootBundle.load('assets/fonts/Vazirmatn-Regular.ttf');
      final font = pw.Font.ttf(fontData);
      final doc = pw.Document(theme: pw.ThemeData.withFont(base: font, bold: font));
      final headers = rows.first.keys.toList();
      doc.addPage(pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        textDirection: pw.TextDirection.rtl,
        build: (c) => [
          pw.Header(level: 0, text: title),
          pw.Text('تاریخ تولید: ${PersianUtils.formatDateTime(DateTime.now())}', style: const pw.TextStyle(fontSize: 9)),
          pw.SizedBox(height: 10),
          pw.TableHelper.fromTextArray(
            headers: headers,
            data: rows.map((r) => headers.map((h) => r[h] ?? '').toList()).toList(),
            headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 9),
            cellStyle: const pw.TextStyle(fontSize: 8),
            headerDecoration: const pw.BoxDecoration(color: PdfColors.blueGrey100),
            cellAlignment: pw.Alignment.centerRight,
          ),
        ],
      ));
      await Printing.layoutPdf(onLayout: (format) async => doc.save(), name: title);
    } catch (e) {
      if (mounted) showAppSnack(context, friendlyError(e, action: 'PDF'), isError: true);
    }
  }
}
