import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:mykar/core/export/export_paths.dart';
import 'package:mykar/core/export/export_result_dialog.dart';
import 'package:mykar/core/accounting/accounting_engine.dart';
import 'package:mykar/core/export/xlsx_writer.dart';
import 'package:mykar/core/help/help_content.dart';
import 'package:mykar/features/reports/employee_report_data.dart';
import 'package:mykar/features/reports/employee_report_export.dart';

ShiftEarning _shift({
  required int amount,
  int baseRate = 300000,
  int contractRate = 300000,
  String source = shiftWageSourceContract,
  String wageType = 'روزمزد',
  int normalMinutes = 480,
  int overtimeMinutes = 0,
}) =>
    ShiftEarning(
      amount: amount,
      baseAmount: amount,
      overtimePay: 0,
      baseRate: baseRate,
      source: source,
      contractRate: contractRate,
      wageType: wageType,
      normalMinutes: normalMinutes,
      overtimeMinutes: overtimeMinutes,
    );

Map<String, dynamic> _attendance({
  String id = 'a1',
  String date = '2026-01-10T00:00:00.000',
  String? projectId = 'p1',
  String checkIn = '08:00',
  String? checkOut = '17:00',
  int work = 480,
  int overtime = 60,
  int breakMinutes = 30,
  String note = '',
}) =>
    {
      'id': id,
      'employee_id': 'e1',
      'project_id': projectId,
      'date': date,
      'check_in': checkIn,
      'check_out': checkOut,
      'work_minutes': work,
      'overtime_minutes': overtime,
      'break_minutes': breakMinutes,
      'note': note,
    };

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('ردیف‌های حضور', () {
    test('هر شیفت یک ردیف با تاریخ/ساعت/نرخ/مبلغ می‌شود', () {
      final rows = buildAttendanceRows(
        [
          _attendance(date: '2026-01-10T00:00:00.000'),
          _attendance(id: 'a2', date: '2026-01-12T00:00:00.000', projectId: 'p2'),
        ],
        projectNames: {'p1': 'برج نگین', 'p2': 'مجتمع پارس'},
        detail: (a) => _shift(amount: 350000, baseRate: 300000, contractRate: 300000),
      );
      expect(rows.length, 2);
      // جدیدترین اول
      expect(rows.first.projectName, 'مجتمع پارس');
      expect(rows.first.amount, 350000);
      expect(rows.first.baseRate, 300000);
      expect(rows.first.contractRate, 300000);
      expect(rows.last.checkIn, '۰۸:۰۰');
      expect(rows.last.checkOut, '۱۷:۰۰');
      expect(rows.last.workMinutes, 480);
      expect(rows.last.overtimeMinutes, 60);
      expect(rows.last.source, shiftWageSourceContract);
    });

    test('رکورد باز با خروج خالی مشخص می‌شود', () {
      final rows = buildAttendanceRows(
        [_attendance(checkOut: null)],
        projectNames: const {},
        detail: (a) => _shift(amount: 0),
      );
      expect(rows.single.isOpen, isTrue);
      expect(rows.single.checkOut, '');
    });

    test('فیلتر بازه و پروژه دقیقاً اعمال می‌شود', () {
      final data = [
        _attendance(id: 'a1', date: '2026-01-05T00:00:00.000'),
        _attendance(id: 'a2', date: '2026-01-10T00:00:00.000'),
        _attendance(id: 'a3', date: '2026-01-15T00:00:00.000', projectId: 'p2'),
      ];
      final inRange = buildAttendanceRows(
        data,
        projectNames: const {},
        detail: (a) => _shift(amount: 1),
        from: DateTime(2026, 1, 8),
        to: DateTime(2026, 1, 12),
      );
      expect(inRange.length, 1);
      expect(inRange.single.projectName, 'بدون پروژه');

      final onlyP2 = buildAttendanceRows(
        data,
        projectNames: {'p2': 'پارس'},
        detail: (a) => _shift(amount: 1),
        projectId: 'p2',
      );
      expect(onlyP2.length, 1);
      expect(onlyP2.single.projectName, 'پارس');
    });
  });

  group('ردیف‌های مالی', () {
    test('پرداخت حقوق و پاداش و جریمه با ساعت و ثانیه می‌آید', () {
      final rows = buildFinanceRows(
        transactions: const [],
        payments: [
          {
            'id': 'pay1',
            'employee_id': 'e1',
            'amount': 2500000,
            'date': '2026-01-10',
            'time': '14:05',
            'created_at': '2026-01-10T14:05:37.000',
            'description': 'علی‌الحساب',
            'project_id': 'p1',
          }
        ],
        adjustments: [
          {
            'id': 'adj1',
            'employee_id': 'e1',
            'kind': 'پاداش',
            'amount': 500000,
            'date': '2026-01-11T09:00:00.000',
            'reason': 'پاداش تحویل سریع',
            'created_at': '2026-01-11T09:00:12.000',
          },
          {
            'id': 'adj2',
            'employee_id': 'e1',
            'kind': 'جریمه',
            'amount': 200000,
            'date': '2026-01-12T10:00:00.000',
            'reason': 'تأخیر',
            'created_at': '2026-01-12T10:00:05.000',
          },
        ],
        projectNames: {'p1': 'برج نگین'},
        accountNames: const {},
      );
      expect(rows.length, 3);
      final salary = rows.firstWhere((r) => r.kind == 'حقوق');
      expect(salary.amount, 2500000);
      expect(salary.clockRaw, '14:05:37', reason: 'ثانیهٔ ثبت باید از created_at بیاید');
      expect(salary.clockFa.contains('۱۴:۰۵:۳۷'), isTrue);
      expect(salary.projectName, 'برج نگین');
      final bonus = rows.firstWhere((r) => r.kind == 'پاداش');
      expect(bonus.direction, 'افزایش طلب کارمند');
      final penalty = rows.firstWhere((r) => r.kind == 'جریمه');
      expect(penalty.direction, 'کاهش طلب کارمند');
      // مرتب بر اساس تاریخ نزولی
      expect(rows.first.kind, 'جریمه');
    });

    test('تراکنش سند حقوق دوباره شمرده نمی‌شود (بدون دوباره‌شماری)', () {
      final rows = buildFinanceRows(
        transactions: [
          {
            'id': 'tx1',
            'employee_id': 'e1',
            'type': 'پرداخت',
            'title': 'پرداخت حقوق علی',
            'amount': 2500000,
            'date': '2026-01-10 14:05:00',
            'time': '14:05',
            'source': 'salary',
            'created_at': '2026-01-10T14:05:37.000',
          },
          {
            'id': 'tx2',
            'employee_id': 'e1',
            'type': 'دریافت',
            'title': 'بازگشت علی‌الحساب',
            'amount': 100000,
            'date': '2026-01-13',
            'time': '11:20',
            'created_at': '2026-01-13T11:20:41.000',
          },
        ],
        payments: [
          {
            'id': 'pay1',
            'employee_id': 'e1',
            'amount': 2500000,
            'date': '2026-01-10',
            'time': '14:05',
            'created_at': '2026-01-10T14:05:37.000',
          }
        ],
        adjustments: const [],
        projectNames: const {},
        accountNames: const {},
      );
      expect(rows.where((r) => r.kind == 'حقوق').length, 1);
      expect(rows.where((r) => r.title == 'پرداخت حقوق علی').isEmpty, isTrue,
          reason: 'سند نقدیِ همان حقوق نباید ردیف دوم بسازد');
      final receipt = rows.firstWhere((r) => r.kind == 'دریافت از کارمند');
      expect(receipt.direction, 'دریافت از کارمند');
      expect(receipt.clockRaw, '11:20:41');
    });

    test('فیلتر بازه روی مالی هم اثر می‌گذارد', () {
      final rows = buildFinanceRows(
        transactions: const [],
        payments: [
          {'amount': 1000, 'date': '2026-01-01', 'time': '10:00', 'created_at': '2026-01-01T10:00:00.000'},
          {'amount': 2000, 'date': '2026-02-01', 'time': '10:00', 'created_at': '2026-02-01T10:00:00.000'},
        ],
        adjustments: const [],
        projectNames: const {},
        accountNames: const {},
        from: DateTime(2026, 1, 20),
      );
      expect(rows.length, 1);
      expect(rows.single.amount, 2000);
    });
  });

  group('جمع‌ها و مانده', () {
    test('مانده = کارکرد + پاداش − جریمه − حقوق', () {
      final section = EmployeeReportSection(
        employee: {'first_name': 'علی', 'last_name': 'رضایی'},
        attendance: [
          EmployeeAttendanceRow(
            date: DateTime(2026, 1, 10),
            projectName: 'پروژه',
            checkIn: '۰۸:۰۰',
            checkOut: '۱۷:۰۰',
            breakMinutes: 30,
            workMinutes: 480,
            overtimeMinutes: 60,
            baseRate: 300000,
            contractRate: 300000,
            amount: 500000,
            source: shiftWageSourceContract,
            wageType: 'روزمزد',
          ),
        ],
        finance: [
          EmployeeFinanceRow(
            at: DateTime(2026, 1, 11, 10),
            kind: 'حقوق',
            title: 'واریز',
            amount: 200000,
            direction: 'واریز به کارمند',
          ),
          EmployeeFinanceRow(
            at: DateTime(2026, 1, 12, 10),
            kind: 'پاداش',
            title: 'پاداش',
            amount: 50000,
            direction: 'افزایش طلب کارمند',
          ),
          EmployeeFinanceRow(
            at: DateTime(2026, 1, 13, 10),
            kind: 'جریمه',
            title: 'جریمه',
            amount: 20000,
            direction: 'کاهش طلب کارمند',
          ),
        ],
      );
      expect(section.name, 'علی رضایی');
      expect(section.totalMinutes, 480);
      expect(section.totalOvertime, 60);
      expect(section.totalEarned, 500000);
      expect(section.totalSalary, 200000);
      expect(section.totalBonus, 50000);
      expect(section.totalPenalty, 20000);
      // ۵۰۰٬۰۰۰ + ۵۰٬۰۰۰ − ۲۰٬۰۰۰ − ۲۰۰٬۰۰۰
      expect(section.balance, 330000);
    });

    test('گزارش با چند کارمند جمع کل درست می‌دهد', () {
      EmployeeReportSection make(int amount) => EmployeeReportSection(
            employee: {'first_name': 'ک', 'last_name': 'ا'},
            attendance: [
              EmployeeAttendanceRow(
                date: DateTime(2026, 1, 1),
                projectName: 'p',
                checkIn: '۰۸:۰۰',
                checkOut: '۱۶:۰۰',
                breakMinutes: 0,
                workMinutes: 480,
                overtimeMinutes: 0,
                baseRate: 1,
                contractRate: 1,
                amount: amount,
                source: shiftWageSourceContract,
                wageType: 'روزمزد',
              ),
            ],
            finance: const [],
          );
      final report = EmployeeReport(
        generatedAt: DateTime(2026, 1, 20, 12, 30, 15),
        mode: EmployeeReportMode.both,
        from: DateTime(2026, 1, 1),
        to: DateTime(2026, 1, 20),
        projectId: null,
        projectName: '',
        sections: [make(100000), make(250000)],
      );
      expect(report.totalEarned, 350000);
      expect(report.totalMinutes, 960);
      expect(report.fileBaseName.startsWith('گزارش-۲-نفر-'), isTrue);
      expect(report.rangeLabel.contains('تا'), isTrue);
    });
  });

  group('خروجی اکسل', () {
    EmployeeReport sample() => EmployeeReport(
          generatedAt: DateTime(2026, 1, 20, 12, 30, 5),
          mode: EmployeeReportMode.both,
          from: DateTime(2026, 1, 1),
          to: DateTime(2026, 1, 20),
          projectId: null,
          projectName: '',
          sections: [
            EmployeeReportSection(
              employee: const {'first_name': 'علی', 'last_name': 'رضایی', 'wage_type': 'روزمزد', 'position': 'نصاب'},
              attendance: [
                EmployeeAttendanceRow(
                  date: DateTime(2026, 1, 10),
                  projectName: 'برج نگین',
                  checkIn: '۰۸:۰۰',
                  checkOut: '۱۷:۰۰',
                  breakMinutes: 30,
                  workMinutes: 480,
                  overtimeMinutes: 60,
                  baseRate: 300000,
                  contractRate: 300000,
                  amount: 500000,
                  source: shiftWageSourceContract,
                  wageType: 'روز‌مزد',
                ),
              ],
              finance: [
                EmployeeFinanceRow(
                  at: DateTime(2026, 1, 11, 14, 5),
                  kind: 'حقوق',
                  title: 'علی‌الحساب',
                  amount: 200000,
                  direction: 'واریز به کارمند',
                  second: 37,
                ),
              ],
            ),
          ],
        );

    Archive archiveOf(Uint8List bytes) => ZipDecoder().decodeBytes(bytes);
    String readFrom(Archive archive, String path) =>
        utf8.decode(archive.files.firstWhere((f) => f.name == path).content as List<int>);

    test('بستهٔ xlsx همهٔ بخش‌های لازم را دارد', () {
      final names = archiveOf(buildEmployeeReportXlsx(sample())).files.map((f) => f.name).toList();
      expect(names.contains('[Content_Types].xml'), isTrue, reason: names.join(','));
      expect(names.contains('xl/workbook.xml'), isTrue, reason: names.join(','));
      expect(names.contains('xl/styles.xml'), isTrue, reason: names.join(','));
      expect(names.where((n) => n.startsWith('xl/worksheets/sheet')).length, 3);
    });

    test('نام شیت‌ها شامل خلاصه و نام کارمند است', () {
      final workbook = readFrom(archiveOf(buildEmployeeReportXlsx(sample())), 'xl/workbook.xml');
      expect(workbook.contains('خلاصه'), isTrue, reason: workbook);
      expect(workbook.contains('علی رضایی'), isTrue, reason: workbook);
      expect(workbook.contains('حضور'), isTrue, reason: workbook);
      expect(workbook.contains('مالی'), isTrue, reason: workbook);
    });

    test('شیت حضور راست‌به‌چپ با مبلغ عددی و نام پروژه است', () {
      final sheet2 = readFrom(archiveOf(buildEmployeeReportXlsx(sample())), 'xl/worksheets/sheet2.xml');
      expect(sheet2.contains('rightToLeft="1"'), isTrue, reason: sheet2.substring(0, 400));
      expect(sheet2.contains('<v>500000</v>'), isTrue, reason: sheet2);
      expect(sheet2.contains('برج نگین'), isTrue, reason: sheet2);
    });

    test('شیت مالی ساعت با ثانیه را دارد', () {
      final sheet3 = readFrom(archiveOf(buildEmployeeReportXlsx(sample())), 'xl/worksheets/sheet3.xml');
      expect(sheet3.contains('14:05:37'), isTrue, reason: sheet3);
    });

    test('نام شیت بیش از ۳۱ کاراکتر بریده می‌شود', () {
      final longName = 'ک' * 40;
      final bytes = buildXlsx([
        XlsxSheet(name: longName, rows: [
          ['سرستون', 'مقدار'],
          ['الف', 1],
        ]),
      ]);
      final archive = ZipDecoder().decodeBytes(bytes);
      final workbook = utf8.decode(
          archive.files.firstWhere((f) => f.name == 'xl/workbook.xml').content as List<int>);
      final match = RegExp(r'name="([^"]+)"').firstMatch(workbook);
      expect(match, isNotNull);
      expect(match!.group(1)!.length, lessThanOrEqualTo(31));
    });

    test('کاراکترهای غیرمجاز XML در متن‌ها امن می‌شوند', () {
      final bytes = buildXlsx([
        XlsxSheet(name: 'تست', rows: [
          ['عنوان'],
          ['A & B < C > D'],
        ]),
      ]);
      final archive = ZipDecoder().decodeBytes(bytes);
      final sheet = utf8.decode(
          archive.files.firstWhere((f) => f.name == 'xl/worksheets/sheet1.xml').content as List<int>);
      expect(sheet.contains('A &amp; B &lt; C &gt; D'), isTrue);
    });
  });

  group('مسیر و اندازهٔ فایل خروجی', () {
    test('مسیر نمایشی کوتاه و اندازهٔ خوانا', () {
      expect(ExportPaths.displayPath('/data/user/0/com.mykar.app/app_flutter/Mykar/گزارش‌ها/فایل.xlsx'),
          '…/Mykar/گزارش‌ها/فایل.xlsx');
      expect(ExportPaths.sizeText(512).contains('بایت'), isTrue);
      expect(ExportPaths.sizeText(20480).contains('کیلوبایت'), isTrue);
      expect(ExportPaths.sizeText(3 * 1024 * 1024).contains('مگابایت'), isTrue);
    });

    test('نام فایل تکراری بازنویسی نمی‌شود', () async {
      final dir = await Directory.systemTemp.createTemp('mykar-export-paths');
      final first = ExportPaths.uniqueFile(dir, 'گزارش', '.xlsx');
      first.writeAsBytesSync([1]);
      final second = ExportPaths.uniqueFile(dir, 'گزارش', '.xlsx');
      expect(second.path, isNot(first.path));
      expect(second.path.contains('(2)'), isTrue);
    });
  });

  group('خروجی PDF', () {
    test('PDF با فونت فارسی و سربرگ ساخته می‌شود', () async {
      final report = EmployeeReport(
        generatedAt: DateTime(2026, 1, 20, 12, 30, 5),
        mode: EmployeeReportMode.both,
        from: DateTime(2026, 1, 1),
        to: DateTime(2026, 1, 20),
        projectId: null,
        projectName: '',
        sections: [
          EmployeeReportSection(
            employee: const {'first_name': 'علی', 'last_name': 'رضایی', 'wage_type': 'روزمزد'},
            attendance: [
              EmployeeAttendanceRow(
                date: DateTime(2026, 1, 10),
                projectName: 'برج نگین',
                checkIn: '۰۸:۰۰',
                checkOut: '۱۷:۰۰',
                breakMinutes: 30,
                workMinutes: 480,
                overtimeMinutes: 60,
                baseRate: 300000,
                contractRate: 300000,
                amount: 500000,
                source: shiftWageSourceContract,
                wageType: 'روزمزد',
              ),
            ],
            finance: const [],
          ),
        ],
      );
      final bytes = await buildEmployeeReportPdf(report);
      expect(bytes.length, greaterThan(1000));
      expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
    });
  });

  group('اتصال صفحه‌ها و راهنما', () {
    String read(String path) => File(path).readAsStringSync();

    test('پروفایل کارمند دکمهٔ گزارش کامل دارد', () {
      final src = read('lib/features/employees/employee_profile.dart');
      expect(src.contains('EmployeeReportScreen'), isTrue);
      expect(src.contains('گزارش کامل این کارمند'), isTrue);
    });

    test('بخش گزارش‌ها به گزارش جامع کارکنان وصل است', () {
      final src = read('lib/features/reports/reports_screen.dart');
      expect(src.contains('EmployeeReportScreen'), isTrue);
      expect(src.contains('گزارش جامع کارکنان'), isTrue);
    });

    test('صفحهٔ گزارش دکمهٔ چشم و فیلتر کارمند/بازه/پروژه/نوع دارد', () {
      final src = read('lib/features/reports/employee_report_screen.dart');
      expect(src.contains('MoneyVisibilityButton'), isTrue);
      expect(src.contains('MoneyScope'), isTrue);
      expect(src.contains('EmployeeReportMode.values'), isTrue);
      expect(src.contains('projectId'), isTrue);
      expect(src.contains('saveEmployeeReportFile'), isTrue);
      expect(src.contains('showExportResultDialog'), isTrue);
      expect(src.contains('kPreviewRowLimit'), isTrue, reason: 'پیش‌نمایش باید سقف داشته باشد');
    });

    test('ذخیرهٔ فایل در پوشهٔ خود برنامه انجام می‌شود و اکسل در پس‌زمینه ساخته می‌شود', () {
      final src = read('lib/features/reports/employee_report_export.dart');
      expect(src.contains('ExportPaths.reportsDirectory()'), isTrue);
      expect(src.contains('Isolate.run'), isTrue, reason: 'ساخت اکسل سنگین نباید رابط را قفل کند');
      expect(src.contains('shareEmployeeReportFile'), isTrue);
      final paths = read('lib/core/export/export_paths.dart');
      expect(paths.contains("appFolder = 'Mykar'"), isTrue);
      expect(paths.contains("reportsFolder = 'گزارش‌ها'"), isTrue);
    });

    testWidgets('پیام پایان خروجی سه گزینهٔ باز کردن/اشتراک‌گذاری/بستن دارد', (tester) async {
      // ساخت فایل به‌صورت همگام تا در محیط تست (fake async) معلق نماند
      final path = p.join(Directory.systemTemp.path, 'mykar-report-dialog-${DateTime.now().microsecondsSinceEpoch}.xlsx');
      final file = File(path)..writeAsBytesSync(List<int>.filled(2048, 7));
      addTearDown(() {
        try {
          file.deleteSync();
        } catch (_) {}
      });
      var opened = 0;
      var shared = 0;
      await tester.pumpWidget(MaterialApp(
        home: Builder(
          builder: (c) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () => showExportResultDialog(
                  c,
                  file: file,
                  title: 'گزارش اکسل ساخته شد',
                  sizeBytes: 2048,
                  onOpen: () async {
                    opened++;
                    return true;
                  },
                  onShare: () async {
                    shared++;
                  },
                ),
                child: const Text('نمایش'),
              ),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('نمایش'));
      await tester.pumpAndSettle();

      expect(find.text('گزارش اکسل ساخته شد'), findsOneWidget);
      expect(find.textContaining('مسیر ذخیره'), findsOneWidget);
      expect(find.text('باز کردن'), findsOneWidget);
      expect(find.text('اشتراک‌گذاری'), findsOneWidget);
      expect(find.text('بستن'), findsOneWidget);

      await tester.tap(find.text('باز کردن'));
      await tester.pumpAndSettle();
      expect(opened, 1);
      await tester.tap(find.text('اشتراک‌گذاری'));
      await tester.pumpAndSettle();
      expect(shared, 1);
      await tester.tap(find.text('بستن'));
      await tester.pumpAndSettle();
      expect(find.text('بستن'), findsNothing, reason: 'بستن باید پیام را ببندد');
    });

    test('راهنمای گزارش کارمند و مبلغ مشترک شیفت وجود دارد', () {
      final filter = HelpBook.employeeReportFilter.searchable;
      expect(filter.contains('اکسل'), isTrue);
      expect(filter.contains('PDF'), isTrue);
      final wage = HelpBook.groupShiftWage.searchable;
      expect(wage.contains('خالی'), isTrue);
      expect(wage.contains('قرارداد'), isTrue);
      expect(wage.contains('ساعتی'), isTrue);
    });
  });
}
