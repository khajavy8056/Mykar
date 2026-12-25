import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:path/path.dart' as p;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';

import '../../core/export/export_paths.dart';
import '../../core/export/xlsx_writer.dart';
import '../../core/utils/persian_utils.dart';
import 'employee_report_data.dart';

// ---------------------------------------------------------------------------
// رنگ‌های سربرگ و جدول — یک‌جا تعریف می‌شوند تا PDF و اکسل هم‌خانواده باشند
// ---------------------------------------------------------------------------
const PdfColor _brand = PdfColor.fromInt(0xFF1F6FEB);
const PdfColor _brandDark = PdfColor.fromInt(0xFF123B7A);
const PdfColor _zebra = PdfColor.fromInt(0xFFEAF1FB);
const PdfColor _danger = PdfColor.fromInt(0xFFC62828);
const PdfColor _success = PdfColor.fromInt(0xFF1B7F4B);

/// متن کوتاه تاریخ+ساعت تولید گزارش — در سربرگ همهٔ صفحات
String reportStamp(DateTime at) {
  final clock = '${at.hour.toString().padLeft(2, '0')}:${at.minute.toString().padLeft(2, '0')}:'
      '${at.second.toString().padLeft(2, '0')}';
  return '${PersianUtils.formatDate(at)} — ${PersianUtils.toFa(clock)}';
}

/// بارِ تصویر آواتار کارمند (فقط فایل یا asset؛ در نبود تصویر `null`)
Future<pw.MemoryImage?> _avatarBytes(String? key) async {
  if (key == null || key.trim().isEmpty) return null;
  final value = key.trim();
  try {
    if (value.startsWith('file:') || value.startsWith('/')) {
      final file = File(value.startsWith('file:') ? value.substring(5) : value);
      if (!file.existsSync()) return null;
      return pw.MemoryImage(file.readAsBytesSync());
    }
    if (value.startsWith('http://') || value.startsWith('https://')) return null;
    final data = await rootBundle.load(value);
    return pw.MemoryImage(data.buffer.asUint8List());
  } catch (_) {
    return null;
  }
}

/// ساخت فایل PDF گزارش کارمند(ان): سربرگ، کارت مشخصات، جدول رنگی و جمع کل
Future<Uint8List> buildEmployeeReportPdf(EmployeeReport report) async {
  final base = pw.Font.ttf(await rootBundle.load('assets/fonts/Vazirmatn-Regular.ttf'));
  final bold = pw.Font.ttf(await rootBundle.load('assets/fonts/Vazirmatn-Bold.ttf'));
  pw.MemoryImage? logo;
  try {
    logo = pw.MemoryImage((await rootBundle.load('assets/branding/app_icon.png')).buffer.asUint8List());
  } catch (_) {
    logo = null;
  }

  final doc = pw.Document(
    theme: pw.ThemeData.withFont(base: base, bold: bold),
    title: 'گزارش کارمند',
    author: 'مایکار',
  );

  final avatars = <String, pw.MemoryImage?>{};
  for (final s in report.sections) {
    avatars[s.name] = await _avatarBytes(s.employee['avatar_key'] as String?);
  }

  final modeLabel = report.mode.label;

  doc.addPage(pw.MultiPage(
    pageFormat: PdfPageFormat.a4,
    margin: const pw.EdgeInsets.fromLTRB(24, 26, 24, 24),
    textDirection: pw.TextDirection.rtl,
    header: (context) => _header(context, report, modeLabel, logo),
    footer: (context) => _footer(context, report),
    build: (context) {
      final widgets = <pw.Widget>[];
      if (report.sections.isEmpty) {
        widgets.add(pw.Text('برای این فیلترها داده‌ای پیدا نشد.', style: const pw.TextStyle(fontSize: 11)));
        return widgets;
      }
      for (final section in report.sections) {
        widgets.add(_employeeCard(section, avatars[section.name]));
        if (report.mode.hasAttendance) {
          widgets.add(pw.SizedBox(height: 10));
          widgets.add(_sectionTitle('کارکرد و حضور و غیاب', '${PersianUtils.toFaNum(section.attendance.length)} ردیف'));
          widgets.add(pw.SizedBox(height: 6));
          widgets.add(section.attendance.isEmpty
              ? _emptyNote('در این بازه کارکردی ثبت نشده است.')
              : _attendanceTable(section));
        }
        if (report.mode.hasFinance) {
          widgets.add(pw.SizedBox(height: 12));
          widgets.add(_sectionTitle('واریزی‌ها، پاداش و جریمه', '${PersianUtils.toFaNum(section.finance.length)} ردیف'));
          widgets.add(pw.SizedBox(height: 6));
          widgets.add(section.finance.isEmpty
              ? _emptyNote('در این بازه سند مالی برای این کارمند ثبت نشده است.')
              : _financeTable(section));
        }
        widgets.add(pw.SizedBox(height: 12));
        widgets.add(_totalsCard(section, report.mode));
        widgets.add(pw.SizedBox(height: 18));
      }
      return widgets;
    },
  ));

  return doc.save();
}

pw.Widget _header(pw.Context context, EmployeeReport report, String modeLabel, pw.MemoryImage? logo) {
  return pw.Container(
    margin: const pw.EdgeInsets.only(bottom: 12),
    padding: const pw.EdgeInsets.only(bottom: 8),
    decoration: const pw.BoxDecoration(
      border: pw.Border(bottom: pw.BorderSide(color: _brand, width: 1.6)),
    ),
    child: pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.center,
      children: [
        if (logo != null) ...[pw.Image(logo, width: 30, height: 30), pw.SizedBox(width: 8)],
        pw.Expanded(
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text('مایکار — گزارش کارکنان',
                  style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold, color: _brandDark)),
              pw.SizedBox(height: 2),
              pw.Text(modeLabel, style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700)),
            ],
          ),
        ),
        pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.end,
          children: [
            pw.Text('بازه: ${report.rangeLabel}', style: const pw.TextStyle(fontSize: 9)),
            pw.Text('تاریخ تولید: ${reportStamp(report.generatedAt)}',
                style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700)),
          ],
        ),
      ],
    ),
  );
}

pw.Widget _footer(pw.Context context, EmployeeReport report) {
  return pw.Container(
    margin: const pw.EdgeInsets.only(top: 10),
    child: pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      children: [
        pw.Text('مایکار • گزارش رسمی کارکرد و مالی',
            style: const pw.TextStyle(fontSize: 7.5, color: PdfColors.grey600)),
        pw.Text('صفحهٔ ${PersianUtils.toFaNum(context.pageNumber)} از ${PersianUtils.toFaNum(context.pagesCount)}',
            style: const pw.TextStyle(fontSize: 7.5, color: PdfColors.grey600)),
      ],
    ),
  );
}

pw.Widget _employeeCard(EmployeeReportSection section, pw.MemoryImage? avatar) {
  final emp = section.employee;
  final details = <String>[
    if (((emp['position'] as String?) ?? '').trim().isNotEmpty) 'سمت: ${emp['position']}',
    if (((emp['specialty'] as String?) ?? '').trim().isNotEmpty) 'تخصص: ${emp['specialty']}',
    'نوع دستمزد: ${emp['wage_type'] ?? '—'}',
    if (((emp['mobile'] as String?) ?? '').trim().isNotEmpty) 'موبایل: ${PersianUtils.toFa(emp['mobile'] as String)}',
    if (((emp['hire_date'] as String?) ?? '').trim().isNotEmpty)
      'شروع همکاری: ${_dateText(emp['hire_date'] as String?)}',
  ];

  return pw.Container(
    padding: const pw.EdgeInsets.all(10),
    decoration: pw.BoxDecoration(
      color: _zebra,
      borderRadius: pw.BorderRadius.circular(8),
      border: pw.Border.all(color: _brand, width: 0.8),
    ),
    child: pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Container(
          width: 46,
          height: 46,
          decoration: pw.BoxDecoration(
            shape: pw.BoxShape.circle,
            color: PdfColors.white,
            border: pw.Border.all(color: _brand, width: 1.2),
          ),
          alignment: pw.Alignment.center,
          child: avatar != null
              ? pw.ClipOval(child: pw.Image(avatar, width: 44, height: 44, fit: pw.BoxFit.cover))
              : pw.Text(_initialOf(section.name),
                  style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold, color: _brand)),
        ),
        pw.SizedBox(width: 10),
        pw.Expanded(
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(section.name,
                  style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold, color: _brandDark)),
              pw.SizedBox(height: 3),
              pw.Text(details.join('  •  '), style: const pw.TextStyle(fontSize: 8.5)),
            ],
          ),
        ),
      ],
    ),
  );
}

pw.Widget _sectionTitle(String title, String hint) => pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      children: [
        pw.Text(title, style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold, color: _brandDark)),
        pw.Text(hint, style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700)),
      ],
    );

pw.Widget _emptyNote(String text) => pw.Container(
      width: double.infinity,
      padding: const pw.EdgeInsets.all(8),
      decoration: pw.BoxDecoration(border: pw.Border.all(color: PdfColors.grey400), borderRadius: pw.BorderRadius.circular(6)),
      child: pw.Text(text, style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700)),
    );

pw.Widget _table(List<String> headers, List<List<String>> rows) {
  return pw.Table(
    border: const pw.TableBorder(
      horizontalInside: pw.BorderSide(color: PdfColors.grey300, width: 0.4),
      verticalInside: pw.BorderSide(color: PdfColors.grey300, width: 0.4),
      top: pw.BorderSide(color: _brand, width: 0.8),
      bottom: pw.BorderSide(color: _brand, width: 0.8),
    ),
    columnWidths: {
      for (var i = 0; i < headers.length; i++)
        i: i == 0 ? const pw.FlexColumnWidth(2.2) : const pw.FlexColumnWidth(1.6),
    },
    children: [
      pw.TableRow(
        decoration: const pw.BoxDecoration(color: _brand),
        children: headers
            .map((h) => pw.Padding(
                  padding: const pw.EdgeInsets.symmetric(vertical: 4, horizontal: 3),
                  child: pw.Text(h,
                      textAlign: pw.TextAlign.center,
                      style: pw.TextStyle(
                          fontSize: 8, fontWeight: pw.FontWeight.bold, color: PdfColors.white)),
                ))
            .toList(),
      ),
      for (var i = 0; i < rows.length; i++)
        pw.TableRow(
          decoration: pw.BoxDecoration(color: i.isEven ? PdfColors.white : _zebra),
          children: rows[i]
              .map((cell) => pw.Padding(
                    padding: const pw.EdgeInsets.symmetric(vertical: 3, horizontal: 3),
                    child: pw.Text(cell,
                        textAlign: pw.TextAlign.center, style: const pw.TextStyle(fontSize: 7.6)),
                  ))
              .toList(),
        ),
    ],
  );
}

pw.Widget _attendanceTable(EmployeeReportSection section) {
  final headers = ['تاریخ', 'پروژه', 'ورود', 'خروج', 'استراحت', 'کارکرد', 'اضافه‌کاری', 'نرخ', 'مبلغ'];
  final rows = section.attendance
      .map((r) => [
            PersianUtils.formatDate(r.date),
            r.projectName,
            r.checkIn,
            r.isOpen ? 'باز' : r.checkOut,
            '${PersianUtils.toFaNum(r.breakMinutes)}′',
            _minutesText(r.workMinutes),
            _minutesText(r.overtimeMinutes),
            PersianUtils.formatMoney(r.baseRate),
            PersianUtils.formatMoney(r.amount),
          ])
      .toList();
  return _table(headers, rows);
}

pw.Widget _financeTable(EmployeeReportSection section) {
  final headers = ['تاریخ', 'ساعت', 'نوع', 'شرح', 'پروژه/حساب', 'جهت', 'مبلغ'];
  final rows = section.finance
      .map((r) => [
            PersianUtils.formatDate(r.at),
            r.clockFa,
            r.kind,
            r.title,
            [r.projectName, r.account].where((e) => e.trim().isNotEmpty).join(' / '),
            r.direction,
            PersianUtils.formatMoney(r.amount),
          ])
      .toList();
  return _table(headers, rows);
}

pw.Widget _totalsCard(EmployeeReportSection section, EmployeeReportMode mode) {
  final items = <List<String>>[
    if (mode.hasAttendance) ...[
      ['روزهای کارکرد', '${PersianUtils.toFaNum(section.documentsCount)} روز'],
      ['جمع کارکرد', _minutesText(section.totalMinutes)],
      ['اضافه‌کاری', _minutesText(section.totalOvertime)],
      ['جمع دستمزد کارکرد', PersianUtils.formatMoneyToman(section.totalEarned)],
    ],
    if (mode.hasFinance) ...[
      ['واریزی حقوق', PersianUtils.formatMoneyToman(section.totalSalary)],
      ['پاداش', PersianUtils.formatMoneyToman(section.totalBonus)],
      ['جریمه', PersianUtils.formatMoneyToman(section.totalPenalty)],
    ],
    if (mode == EmployeeReportMode.both) ['مانده', PersianUtils.formatMoneyToman(section.balance)],
  ];

  return pw.Container(
    padding: const pw.EdgeInsets.all(8),
    decoration: pw.BoxDecoration(
      border: pw.Border.all(color: _brand, width: 0.9),
      borderRadius: pw.BorderRadius.circular(8),
    ),
    child: pw.Wrap(
      spacing: 14,
      runSpacing: 6,
      children: items
          .map((item) => pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(item[0], style: const pw.TextStyle(fontSize: 7.5, color: PdfColors.grey700)),
                  pw.Text(item[1],
                      style: pw.TextStyle(
                          fontSize: 9.5,
                          fontWeight: pw.FontWeight.bold,
                          color: item[0] == 'مانده' ? (section.balance < 0 ? _danger : _success) : _brandDark)),
                ],
              ))
          .toList(),
    ),
  );
}

String _initialOf(String name) {
  final trimmed = name.trim();
  return trimmed.isEmpty ? 'ک' : String.fromCharCode(trimmed.runes.first);
}

String _minutesText(int minutes) {
  if (minutes <= 0) return '۰′';
  final h = minutes ~/ 60;
  final m = minutes % 60;
  return '${PersianUtils.toFaNum(h)}:${PersianUtils.toFa(m.toString().padLeft(2, '0'))}';
}

String _dateText(String? raw) {
  if (raw == null || raw.trim().isEmpty) return '—';
  final parsed = DateTime.tryParse(raw.trim());
  return parsed == null ? PersianUtils.toFa(raw) : PersianUtils.formatDate(parsed);
}

// ---------------------------------------------------------------------------
// اکسل — چند شیت: خلاصه + حضور + مالی برای هر کارمند
// ---------------------------------------------------------------------------
Uint8List buildEmployeeReportXlsx(EmployeeReport report) {
  final sheets = <XlsxSheet>[];
  final stamp = reportStamp(report.generatedAt);

  sheets.add(XlsxSheet(
    name: 'خلاصه',
    title: 'گزارش کارکنان — ${report.mode.label}',
    columnWidths: const [26, 18, 14, 16, 14, 16, 18, 16, 16, 14, 14, 18],
    rows: [
      ['کارمند', 'سمت', 'نوع دستمزد', 'نرخ قرارداد', 'روز کارکرد', 'ساعت کارکرد', 'جمع کارکرد',
        'واریزی حقوق', 'پاداش', 'جریمه', 'مانده', 'تاریخ تولید'],
      for (final s in report.sections)
        [
          s.name,
          (s.employee['position'] as String?) ?? '',
          (s.employee['wage_type'] as String?) ?? '',
          _rateOf(s.employee),
          s.documentsCount,
          _hoursOf(s.totalMinutes),
          s.totalEarned,
          s.totalSalary,
          s.totalBonus,
          s.totalPenalty,
          s.balance,
          stamp,
        ],
      [
        'جمع کل',
        '',
        '',
        '',
        report.sections.fold<int>(0, (a, s) => a + s.documentsCount),
        _hoursOf(report.totalMinutes),
        report.totalEarned,
        report.totalSalary,
        report.totalBonus,
        report.totalPenalty,
        report.balance,
        '',
      ],
    ],
  ));

  for (final s in report.sections) {
    if (report.mode.hasAttendance) {
      sheets.add(XlsxSheet(
        name: 'حضور ${s.name}',
        title: 'حضور و غیاب ${s.name} — ${report.rangeLabel}',
        columnWidths: const [13, 20, 9, 9, 12, 13, 15, 14, 14, 12, 15, 24],
        rows: [
          ['تاریخ', 'پروژه', 'ورود', 'خروج', 'استراحت (دقیقه)', 'کارکرد (دقیقه)', 'اضافه‌کاری (دقیقه)',
            'نرخ مبنا', 'نرخ قرارداد', 'منبع نرخ', 'مبلغ شیفت', 'توضیحات'],
          for (final r in s.attendance)
            [
              PersianUtils.formatDate(r.date),
              r.projectName,
              r.checkIn,
              r.isOpen ? 'باز' : r.checkOut,
              r.breakMinutes,
              r.workMinutes,
              r.overtimeMinutes,
              r.baseRate,
              r.contractRate,
              r.source,
              r.amount,
              r.note,
            ],
          ['جمع', '', '', '', '', s.totalMinutes, s.totalOvertime, '', '', '', s.totalEarned, ''],
        ],
      ));
    }
    if (report.mode.hasFinance) {
      sheets.add(XlsxSheet(
        name: 'مالی ${s.name}',
        title: 'واریزی/پاداش/جریمه ${s.name} — ${report.rangeLabel}',
        columnWidths: const [13, 11, 18, 28, 20, 18, 15],
        rows: [
          ['تاریخ', 'ساعت', 'نوع', 'شرح', 'پروژه / حساب', 'جهت', 'مبلغ'],
          for (final r in s.finance)
            [
              PersianUtils.formatDate(r.at),
              r.clockRaw,
              r.kind,
              r.title,
              [r.projectName, r.account].where((e) => e.trim().isNotEmpty).join(' / '),
              r.direction,
              r.amount,
            ],
          ['جمع', '', '', '', '', '', s.totalSalary + s.totalBonus + s.totalPenalty],
        ],
      ));
    }
  }

  return buildXlsx(sheets);
}

double _hoursOf(int minutes) => double.parse((minutes / 60).toStringAsFixed(2));

num _rateOf(Map<String, dynamic> employee) => (employee['wage_rate'] as int?) ?? 0;

// ---------------------------------------------------------------------------
// ذخیره و اشتراک‌گذاری فایل خروجی
// ---------------------------------------------------------------------------

/// نوع فایل خروجی گزارش
enum EmployeeReportFileKind {
  pdf('.pdf', 'application/pdf', 'PDF'),
  xlsx('.xlsx', 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet', 'اکسل');

  final String extension;
  final String mime;
  final String label;

  const EmployeeReportFileKind(this.extension, this.mime, this.label);
}

/// ساخت بایت‌های گزارش اکسل. برای دادهٔ سنگین در ایزولهٔ جداگانه اجرا می‌شود
/// تا رابط کاربری قفل نکند؛ اگر ایزوله در دسترس نبود، همان‌جا ساخته می‌شود.
Future<Uint8List> buildXlsxInBackground(EmployeeReport report) async {
  try {
    return await Isolate.run(() => buildEmployeeReportXlsx(report));
  } catch (_) {
    return buildEmployeeReportXlsx(report);
  }
}

/// ساخت و ذخیرهٔ فایل خروجی، هم داخل برنامه و هم در پوشهٔ دانلود گوشی.
///
///  - نسخهٔ داخلی: `<اسناد برنامه>/Mykar/گزارش‌ها/<نام فایل>.<پسوند>`
///  - نسخهٔ مرتب در گوشی: `Download/Mykar/<نام پروژه>/<نام فایل>.<پسوند>`
///
/// اگر فایل هم‌نام باشد، نسخهٔ شماره‌دار ساخته می‌شود و هیچ فایلی پاک نمی‌شود.
Future<SavedExport> saveEmployeeReportFile(
  EmployeeReport report,
  EmployeeReportFileKind kind, {
  String? folder,
}) async {
  final dir = await ExportPaths.reportsDirectory();
  final file = ExportPaths.uniqueFile(dir, report.fileBaseName, kind.extension);
  final bytes = kind == EmployeeReportFileKind.pdf
      ? await buildEmployeeReportPdf(report)
      : await buildXlsxInBackground(report);
  await file.writeAsBytes(bytes, flush: true);
  // کپی مرتب در پوشهٔ دانلود گوشی، داخل پوشهٔ همان پروژه
  return ExportPaths.publishToDownloads(
    file,
    folder: folder ?? ExportPaths.reportsFolder,
    mime: kind.mime,
  );
}

/// برگهٔ اشتراک‌گذاری سیستم برای فایل ساخته‌شده
Future<void> shareEmployeeReportFile(File file, EmployeeReportFileKind kind) async {
  await Share.shareXFiles([XFile(file.path, mimeType: kind.mime)], text: 'گزارش کارمند — مایکار');
}
