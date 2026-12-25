import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mykar/core/utils/list_ordering.dart';
import 'package:mykar/core/widgets/search_select.dart';

/// انتخاب پروژه/کارمند باید با **تایپ** فیلتر شود و پروژه‌های بسته در
/// انتخاب‌های کاری (مثل ثبت حضور) اصلاً نیایند.
void main() {
  Widget host(Widget child) => MaterialApp(
        home: Scaffold(body: Padding(padding: const EdgeInsets.all(16), child: child)),
      );

  final options = [
    const SearchOption(id: 'p1', label: 'برج آفتاب', subtitle: 'آقای رضایی'),
    const SearchOption(id: 'p2', label: 'مجتمع نیلوفر', subtitle: 'خانم کریمی'),
    const SearchOption(id: 'p3', label: 'ویلا آفتاب‌گرد', subtitle: 'آقای محمدی'),
  ];

  group('فیلد انتخاب جستجو‌دار', () {
    testWidgets('با لمس باز می‌شود و با تایپ فیلتر می‌شود و انتخاب برمی‌گردد', (t) async {
      String? picked;
      await t.pumpWidget(host(SearchSelectField(
        label: 'پروژه',
        options: options,
        value: null,
        onChanged: (v) => picked = v,
      )));

      expect(find.text('انتخاب کنید…'), findsOneWidget);
      await t.tap(find.byType(SearchSelectField));
      await t.pumpAndSettle();

      // همهٔ گزینه‌ها در شیت دیده می‌شوند
      expect(find.text('برج آفتاب'), findsOneWidget);
      expect(find.text('مجتمع نیلوفر'), findsOneWidget);
      expect(find.text('ویلا آفتاب‌گرد'), findsOneWidget);

      // تایپ «آفتاب» فهرست را همان‌جا فیلتر می‌کند
      await t.enterText(find.byType(TextField).last, 'آفتاب');
      await t.pumpAndSettle();
      expect(find.text('مجتمع نیلوفر'), findsNothing, reason: 'موارد نامرتبط باید فیلتر شوند');
      expect(find.text('برج آفتاب'), findsOneWidget);
      expect(find.text('ویلا آفتاب‌گرد'), findsOneWidget);

      await t.tap(find.text('برج آفتاب'));
      await t.pumpAndSettle();
      expect(picked, 'p1');
    });

    testWidgets('گزینهٔ «بدون انتخاب» مقدار null می‌دهد', (t) async {
      String? picked = 'x';
      await t.pumpWidget(host(SearchSelectField(
        label: 'پروژه',
        options: options,
        value: 'p1',
        allowNone: true,
        noneLabel: 'بدون پروژه',
        onChanged: (v) => picked = v,
      )));
      await t.tap(find.byType(SearchSelectField));
      await t.pumpAndSettle();
      await t.tap(find.text('بدون پروژه').last);
      await t.pumpAndSettle();
      expect(picked, isNull);
    });

    testWidgets('جستجو در زیرنویس/کلیدواژه هم می‌گردد', (t) async {
      await t.pumpWidget(host(SearchSelectField(
        label: 'پروژه',
        options: const [
          SearchOption(id: 'a', label: 'پروژه اول', keywords: 'کد ۱۲۳'),
          SearchOption(id: 'b', label: 'پروژه دوم', keywords: 'کد ۴۵۶'),
        ],
        value: null,
        onChanged: (_) {},
      )));
      await t.tap(find.byType(SearchSelectField));
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextField).last, '۴۵۶');
      await t.pumpAndSettle();
      expect(find.text('پروژه اول'), findsNothing);
      expect(find.text('پروژه دوم'), findsOneWidget);
    });
  });

  group('پروژه‌های قابل انتخاب', () {
    test('تکمیل‌شده/لغوشده/متوقف در انتخاب کاری نمی‌آیند، جاری‌ها می‌آیند', () {
      final projects = <Map<String, dynamic>>[
        {'id': '1', 'status': 'فعال'},
        {'id': '2', 'status': 'تکمیل‌شده'},
        {'id': '3', 'status': 'در حال برنامه‌ریزی'},
        {'id': '4', 'status': 'لغوشده'},
        {'id': '5', 'status': 'متوقف'},
        {'id': '6', 'status': 'آماده شروع'},
      ];
      final open = ListOrdering.openProjects(projects).map((p) => p['id']).toList();
      expect(open, ['1', '3', '6']);
    });

    test('کارمند غیرفعال/پایان همکاری در انتخاب‌ها نمی‌آید', () {
      final employees = <Map<String, dynamic>>[
        {'id': 'a', 'status': 'فعال'},
        {'id': 'b', 'status': 'غیرفعال'},
        {'id': 'c', 'status': 'پایان همکاری'},
        {'id': 'd', 'status': 'فعال'},
      ];
      expect(ListOrdering.activeEmployees(employees).map((e) => e['id']).toList(), ['a', 'd']);
    });
  });

  group('اتصال به فرم‌ها', () {
    String read(String p) => File(p).readAsStringSync();

    test('انتخاب پروژه در فرم‌های اصلی جستجو‌دار است', () {
      for (final path in [
        'lib/features/attendance/attendance_screen.dart',
        'lib/features/finance/transaction_form_screen.dart',
        'lib/features/finance/cheques_screen.dart',
        'lib/features/documents/documents_screen.dart',
        'lib/features/tasks/tasks_screen.dart',
        'lib/features/warehouse/warehouse_screen.dart',
        'lib/features/tools/tools_screen.dart',
        'lib/features/reports/employee_report_screen.dart',
      ]) {
        final src = read(path);
        expect(src.contains('SearchSelectField'), isTrue, reason: '$path → فیلد جستجو‌دار');
      }
    });

    test('فرم پرداخت حقوق عمداً انتخاب پروژه ندارد (حقوق مال شخص است)', () {
      final src = read('lib/features/employees/salary_payment_sheet.dart');
      expect(src.contains('SearchSelectField'), isFalse);
      expect(src.contains('تخصیص این پرداخت به پروژه'), isFalse);
    });

    test('ثبت حضور فقط پروژه‌های جاری را نشان می‌دهد', () {
      final src = read('lib/features/attendance/attendance_screen.dart');
      expect(src.contains('ListOrdering.openProjects'), isTrue);
      expect(src.contains("label: '۱) پروژه محل فعالیت *'"), isTrue);
      // دیگر لیست بازشوندهٔ قدیمی پروژه در فرم حضور نیست
      expect(src.contains('labelText: \'۱) پروژه محل فعالیت *\''), isFalse);
    });

    test('انتخاب کارمند در حضور/حسابداری/تراکنش جستجو‌دار است', () {
      for (final path in [
        'lib/features/attendance/attendance_screen.dart',
        'lib/features/accounting/accounting_screen.dart',
        'lib/features/finance/transaction_form_screen.dart',
      ]) {
        final src = read(path);
        expect(src.contains('SearchSelectField'), isTrue, reason: path);
        expect(src.contains('searchOptionsFromRows'), isTrue, reason: path);
      }
    });

    test('افزودن نیرو به پروژه هم کادر جستجو دارد', () {
      final src = read('lib/features/projects/projects_screen.dart');
      expect(src.contains('جستجوی نیرو'), isTrue);
    });
  });
}
