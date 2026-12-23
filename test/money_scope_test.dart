import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mykar/core/settings/money_visibility.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// یک صفحهٔ ساده که مثل صفحه‌های واقعی، چشم و مبلغ دارد
class _Page extends StatelessWidget {
  final String title;
  const _Page(this.title, {super.key});

  @override
  Widget build(BuildContext context) => MoneyScope(
        child: Scaffold(
          appBar: AppBar(title: Text(title), actions: const [MoneyVisibilityButton()]),
          body: const Center(child: MoneyText(1250000, withToman: true)),
        ),
      );
}

Widget _twoPages() => ProviderScope(
      child: MaterialApp(
        home: Scaffold(
          body: Column(
            children: const [
              SizedBox(height: 300, child: _Page('خانه')),
              SizedBox(height: 300, child: _Page('کارمند')),
            ],
          ),
        ),
      ),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('ستاره‌بودن پیش‌فرض و دکمهٔ چشم در هر صفحه', () {
    testWidgets('در شروع، مبلغ صفحه ستاره است و دکمهٔ چشم وجود دارد', (t) async {
      await t.pumpWidget(const ProviderScope(
        child: MaterialApp(home: SizedBox(height: 600, child: _Page('خانه'))),
      ));
      await t.pumpAndSettle();
      expect(find.text('••••••'), findsOneWidget);
      expect(find.byType(MoneyVisibilityButton), findsOneWidget);
      expect(find.textContaining('۱٬۲۵۰٬۰۰۰'), findsNothing);
    });

    testWidgets('چشم یک صفحه فقط همان صفحه را نمایان می‌کند', (t) async {
      await t.pumpWidget(_twoPages());
      await t.pumpAndSettle();
      expect(find.text('••••••'), findsNWidgets(2));

      // صفحهٔ اول (خانه) را نمایان می‌کنیم
      await t.tap(find.byType(MoneyVisibilityButton).first);
      await t.pumpAndSettle();

      expect(find.textContaining('۱٬۲۵۰٬۰۰۰'), findsOneWidget,
          reason: 'فقط صفحهٔ کلیک‌شده باید مبلغ را نشان دهد');
      expect(find.text('••••••'), findsOneWidget,
          reason: 'صفحهٔ دیگر باید ستاره بماند');
    });

    testWidgets('ورود دوباره به صفحه، ستاره را برمی‌گرداند', (t) async {
      await t.pumpWidget(const ProviderScope(
        child: MaterialApp(home: SizedBox(height: 600, child: _Page('تنها'))),
      ));
      await t.pumpAndSettle();
      await t.tap(find.byType(MoneyVisibilityButton));
      await t.pumpAndSettle();
      expect(find.text('••••••'), findsNothing);

      // صفحهٔ تازه (مثل خروج و ورود دوباره)
      await t.pumpWidget(const ProviderScope(
        child: MaterialApp(
          home: SizedBox(height: 600, child: _Page('تنها', key: ValueKey('new'))),
        ),
      ));
      await t.pumpAndSettle();
      expect(find.text('••••••'), findsOneWidget);
    });

    testWidgets('وضعیت چشم در حافظه ذخیره نمی‌شود (مخصوص صفحه)', (t) async {
      await t.pumpWidget(const ProviderScope(
        child: MaterialApp(home: SizedBox(height: 600, child: _Page('خانه'))),
      ));
      await t.pumpAndSettle();
      await t.tap(find.byType(MoneyVisibilityButton));
      await t.pumpAndSettle();
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool('money_hidden'), isNull,
          reason: 'چشمِ صفحه‌ای نباید ترجیح سراسری را عوض کند');
    });
  });

  group('پوشش صفحه‌ها', () {
    const moneyPages = [
      'lib/features/dashboard/dashboard_screen.dart',
      'lib/features/finance/finance_screen.dart',
      'lib/features/finance/accounts_screen.dart',
      'lib/features/finance/cheques_screen.dart',
      'lib/features/finance/debts_screen.dart',
      'lib/features/finance/transactions_screen.dart',
      'lib/features/finance/sms_sync_screen.dart',
      'lib/features/employees/employees_screen.dart',
      'lib/features/projects/projects_screen.dart',
      'lib/features/attendance/attendance_screen.dart',
      'lib/features/reports/reports_screen.dart',
      'lib/features/reports/payroll_report_screen.dart',
    ];

    test('هر صفحه‌ای که مبلغ نشان می‌دهد هم دامنهٔ صفحه‌ای دارد و هم دکمهٔ چشم', () {
      final missing = <String>[];
      for (final path in moneyPages) {
        final src = File(path).readAsStringSync();
        if (!src.contains('MoneyScope')) missing.add('$path → MoneyScope');
        if (!src.contains('MoneyVisibilityButton')) missing.add('$path → MoneyVisibilityButton');
      }
      expect(missing, isEmpty, reason: missing.join('\n'));
    });

    test('ویجت‌های مبلغ، دامنهٔ صفحه‌ای را ترجیح می‌دهند و در نبود آن به تنظیم سراسری برمی‌گردند', () {
      final src = File('lib/core/settings/money_visibility.dart').readAsStringSync();
      expect(src.contains('class MoneyScope'), isTrue);
      expect(src.contains('maybeOf('), isTrue);
      expect(src.contains('ValueListenableBuilder<bool>'), isTrue);
      expect(src.contains('moneyVisibilityProvider'), isTrue);
    });
  });
}
