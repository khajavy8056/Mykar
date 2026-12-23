import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mykar/core/widgets/expandable_row.dart';

void main() {
  Future<void> pump(WidgetTester tester, {bool expanded = false}) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: ListView(children: [
          ExpandableRow(
            initiallyExpanded: expanded,
            hint: 'برای جزئیات ضربه بزنید',
            summary: const Text('تراکنش نمونه'),
            details: const [
              DetailLine(label: 'تاریخ', value: '۱۴۰۵/۰۵/۱۲'),
              DetailLine(label: 'مبلغ', value: '۱٬۲۵۰٬۰۰۰ تومان'),
            ],
          ),
        ]),
      ),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('خلاصه دیده می‌شود و جزئیات بسته است', (tester) async {
    await pump(tester);
    expect(find.text('تراکنش نمونه'), findsOneWidget);
    expect(find.text('برای جزئیات ضربه بزنید'), findsOneWidget);
    expect(find.text('تاریخ'), findsNothing);
  });

  testWidgets('با ضربه، جزئیات باز می‌شود و با ضربهٔ دوم بسته می‌شود', (tester) async {
    await pump(tester);
    await tester.tap(find.text('تراکنش نمونه'));
    await tester.pumpAndSettle();
    expect(find.text('تاریخ'), findsOneWidget);
    expect(find.text('۱۴۰۵/۰۵/۱۲'), findsOneWidget);
    expect(find.text('مبلغ'), findsOneWidget);

    await tester.tap(find.text('تراکنش نمونه'));
    await tester.pumpAndSettle();
    expect(find.text('تاریخ'), findsNothing);
  });

  testWidgets('حالت باز از ابتدا', (tester) async {
    await pump(tester, expanded: true);
    expect(find.text('مبلغ'), findsOneWidget);
    expect(find.text('برای جزئیات ضربه بزنید'), findsNothing);
  });
}
