import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';

/// یک شیت اکسل: سطر اول «سرستون‌ها»، بقیه داده.
///
/// هر سطر یک `List<Object?>` است؛ `String` متن، `int`/`double` عدد.
/// [title] در سطر بالای جدول به‌عنوان عنوان گزارش نوشته می‌شود.
class XlsxSheet {
  final String name;
  final List<List<Object?>> rows;
  final List<double> columnWidths;
  final String? title;

  const XlsxSheet({
    required this.name,
    required this.rows,
    this.columnWidths = const [],
    this.title,
  });
}

/// ساخت یک فایل اکسل واقعی (`.xlsx`) بدون وابستگی خارجی.
///
/// فقط بخش‌های لازم OOXML ساخته می‌شود: workbook + styles + یک worksheet برای
/// هر شیت با `rightToLeft` روشن، سرستون رنگی، قالب هزارگان و پهنای ستون‌ها.
Uint8List buildXlsx(List<XlsxSheet> sheets) {
  final archive = Archive();
  void addText(String path, String content) {
    final bytes = Uint8List.fromList(utf8.encode(content));
    archive.addFile(ArchiveFile(path, bytes.length, bytes));
  }

  final contentTypes = StringBuffer()
    ..write('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>')
    ..write('<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">')
    ..write('<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>')
    ..write('<Default Extension="xml" ContentType="application/xml"/>')
    ..write('<Override PartName="/xl/workbook.xml" '
        'ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/>')
    ..write('<Override PartName="/xl/styles.xml" '
        'ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml"/>');

  final workbookRels = StringBuffer()
    ..write('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>')
    ..write('<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">');

  final workbookSheets = StringBuffer();

  for (var i = 0; i < sheets.length; i++) {
    final index = i + 1;
    contentTypes.write('<Override PartName="/xl/worksheets/sheet$index.xml" '
        'ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>');
    workbookRels.write('<Relationship Id="rId$index" '
        'Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" '
        'Target="worksheets/sheet$index.xml"/>');
    workbookSheets.write('<sheet name="${_xmlEscape(_sheetName(sheets[i].name))}" '
        'sheetId="$index" r:id="rId$index"/>');
    addText('xl/worksheets/sheet$index.xml', _sheetXml(sheets[i]));
  }
  workbookRels
    ..write('<Relationship Id="rId${sheets.length + 1}" '
        'Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" '
        'Target="styles.xml"/>')
    ..write('</Relationships>');

  addText('[Content_Types].xml', '$contentTypes</Types>');
  addText('_rels/.rels',
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
      '<Relationship Id="rId1" '
      'Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" '
      'Target="xl/workbook.xml"/></Relationships>');
  addText('xl/_rels/workbook.xml.rels', '$workbookRels');
  addText('xl/workbook.xml',
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" '
      'xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">'
      '<bookViews><workbookView/></bookViews><sheets>$workbookSheets</sheets></workbook>');
  addText('xl/styles.xml', _stylesXml);

  final encoded = ZipEncoder().encode(archive);
  if (encoded == null) throw StateError('ساخت فایل اکسل ناموفق بود');
  return Uint8List.fromList(encoded);
}

/// نام شیت طبق محدودیت اکسل: حداکثر ۳۱ کاراکتر و بدون `[]:*?/\`
String _sheetName(String raw) {
  var name = raw.replaceAll(RegExp(r'[\[\]\:\*\?\/\\]'), ' ').trim();
  if (name.isEmpty) name = 'گزارش';
  if (name.length > 31) name = name.substring(0, 31).trim();
  return name;
}

String _sheetXml(XlsxSheet sheet) {
  final rows = sheet.rows;
  final columnCount = rows.fold<int>(0, (m, r) => r.length > m ? r.length : m);
  final buffer = StringBuffer()
    ..write('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>')
    ..write('<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">')
    ..write('<dimension ref="A1:${_col(columnCount)}${rows.length + 2}"/>')
    ..write('<sheetViews><sheetView rightToLeft="1" workbookViewId="0"/></sheetViews>')
    ..write('<sheetFormatPr defaultRowHeight="18"/>');

  if (sheet.columnWidths.isNotEmpty) {
    buffer.write('<cols>');
    for (var i = 0; i < sheet.columnWidths.length; i++) {
      buffer.write('<col min="${i + 1}" max="${i + 1}" width="${sheet.columnWidths[i]}" customWidth="1"/>');
    }
    buffer.write('</cols>');
  }

  buffer.write('<sheetData>');
  var rowNumber = 0;
  if (sheet.title != null && sheet.title!.trim().isNotEmpty) {
    rowNumber++;
    buffer.write('<row r="$rowNumber" ht="28" customHeight="1">'
        '<c r="A$rowNumber" s="4" t="inlineStr"><is><t xml:space="preserve">'
        '${_xmlEscape(sheet.title!.trim())}</t></is></c></row>');
  }

  for (var r = 0; r < rows.length; r++) {
    rowNumber++;
    final isHeader = r == 0;
    final isTotal = !isHeader && r == rows.length - 1 && rows.length > 2 && _looksTotal(rows[r]);
    buffer.write('<row r="$rowNumber"${isHeader ? ' ht="24" customHeight="1"' : ''}>');
    final row = rows[r];
    for (var c = 0; c < row.length; c++) {
      final ref = '${_col(c + 1)}$rowNumber';
      final value = row[c];
      if (value == null) continue;
      if (value is num) {
        final style = isHeader ? 1 : (isTotal ? 5 : 3);
        buffer.write('<c r="$ref" s="$style"><v>$value</v></c>');
      } else {
        final text = value.toString();
        if (text.isEmpty) continue;
        final style = isHeader ? 1 : (isTotal ? 6 : 2);
        buffer.write('<c r="$ref" s="$style" t="inlineStr"><is><t xml:space="preserve">'
            '${_xmlEscape(text)}</t></is></c>');
      }
    }
    buffer.write('</row>');
  }

  buffer.write('</sheetData></worksheet>');
  return buffer.toString();
}

/// سطر جمع کل با اولین خانهٔ «جمع/مجموع» شناخته می‌شود تا بولد شود
bool _looksTotal(List<Object?> row) {
  if (row.isEmpty) return false;
  final first = row.first?.toString() ?? '';
  return first.contains('جمع') || first.contains('مجموع') || first.contains('مانده');
}

String _col(int index) {
  var n = index;
  final out = StringBuffer();
  while (n > 0) {
    final rem = (n - 1) % 26;
    out.write(String.fromCharCode(65 + rem));
    n = (n - 1) ~/ 26;
  }
  final text = out.toString();
  return String.fromCharCodes(text.codeUnits.reversed);
}

String _xmlEscape(String input) {
  final cleaned = input.replaceAll(RegExp(r'[\x00-\x08\x0B\x0C\x0E-\x1F]'), ' ');
  return cleaned
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;')
      .replaceAll('"', '&quot;')
      .replaceAll("'", '&apos;');
}

const String _stylesXml = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
    '<styleSheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">'
    '<numFmts count="1"><numFmt numFmtId="164" formatCode="#,##0"/></numFmts>'
    '<fonts count="4">'
    '<font><sz val="11"/><name val="Calibri"/><family val="2"/></font>'
    '<font><b/><sz val="11"/><name val="Calibri"/><family val="2"/></font>'
    '<font><b/><sz val="11"/><color rgb="FFFFFFFF"/><name val="Calibri"/><family val="2"/></font>'
    '<font><b/><sz val="14"/><color rgb="FF1F6FEB"/><name val="Calibri"/><family val="2"/></font>'
    '</fonts>'
    '<fills count="4">'
    '<fill><patternFill patternType="none"/></fill>'
    '<fill><patternFill patternType="gray125"/></fill>'
    '<fill><patternFill patternType="solid"><fgColor rgb="FF1F6FEB"/><bgColor indexed="64"/></patternFill></fill>'
    '<fill><patternFill patternType="solid"><fgColor rgb="FFEAF1FB"/><bgColor indexed="64"/></patternFill></fill>'
    '</fills>'
    '<borders count="2">'
    '<border><left/><right/><top/><bottom/><diagonal/></border>'
    '<border>'
    '<left style="thin"><color rgb="FFB7C4D1"/></left>'
    '<right style="thin"><color rgb="FFB7C4D1"/></right>'
    '<top style="thin"><color rgb="FFB7C4D1"/></top>'
    '<bottom style="thin"><color rgb="FFB7C4D1"/></bottom>'
    '<diagonal/></border>'
    '</borders>'
    '<cellStyleXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0"/></cellStyleXfs>'
    '<cellXfs count="7">'
    '<xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0"/>'
    '<xf numFmtId="0" fontId="2" fillId="2" borderId="1" xfId="0" applyFont="1" applyFill="1" applyBorder="1" applyAlignment="1">'
    '<alignment horizontal="center" vertical="center" wrapText="1"/></xf>'
    '<xf numFmtId="0" fontId="0" fillId="0" borderId="1" xfId="0" applyBorder="1" applyAlignment="1">'
    '<alignment horizontal="right" vertical="center" wrapText="1"/></xf>'
    '<xf numFmtId="164" fontId="0" fillId="0" borderId="1" xfId="0" applyNumberFormat="1" applyBorder="1" applyAlignment="1">'
    '<alignment horizontal="left" vertical="center"/></xf>'
    '<xf numFmtId="0" fontId="3" fillId="0" borderId="0" xfId="0" applyFont="1" applyAlignment="1">'
    '<alignment horizontal="right" vertical="center"/></xf>'
    '<xf numFmtId="164" fontId="1" fillId="3" borderId="1" xfId="0" applyNumberFormat="1" applyFont="1" applyFill="1" applyBorder="1">'
    '<alignment horizontal="left"/></xf>'
    '<xf numFmtId="0" fontId="1" fillId="3" borderId="1" xfId="0" applyFont="1" applyFill="1" applyBorder="1">'
    '<alignment horizontal="right"/></xf>'
    '</cellXfs>'
    '<cellStyles count="1"><cellStyle name="Normal" xfId="0" builtinId="0"/></cellStyles>'
    '</styleSheet>';
