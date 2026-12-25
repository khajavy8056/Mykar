import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mykar/core/settings/money_visibility.dart';
import 'package:mykar/core/utils/integrity_rules.dart';
import 'package:mykar/core/widgets/common_widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

String read(String p) => File(p).readAsStringSync();

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('صفحهٔ خانه', () {
    test('کارت درآمد شناسایی‌شده/هزینه تحقق‌یافته و عدد سود حذف شده', () {
      final src = read('lib/features/dashboard/dashboard_screen.dart');
      expect(src.contains('درآمد شناسایی‌شده'), isFalse, reason: 'کارت درآمد باید از خانه حذف شود');
      expect(src.contains('هزینه تحقق‌یافته'), isFalse, reason: 'کارت هزینه باید از خانه حذف شود');
      expect(src.contains('سود واقعی'), isFalse, reason: 'عدد سود نباید در خانه نمایش داده شود');
    });

    test('ورود به مرکز حسابداری و دکمه‌های اصلی خانه سرجای خود هستند', () {
      final src = read('lib/features/dashboard/dashboard_screen.dart');
      expect(src.contains('مرکز حسابداری'), isTrue);
      expect(src.contains("TransactionFormScreen(type: 'دریافت')"), isTrue);
      expect(src.contains("TransactionFormScreen(type: 'پرداخت')"), isTrue);
      expect(src.contains('CheckInScreen()'), isTrue, reason: 'مسیر اصلی ثبت ورود باید از خانه باز شود');
    });
  });

  group('ثبت ورود گروهی از مسیر اصلی', () {
    final src = read('lib/features/attendance/attendance_screen.dart');

    test('انتخاب چندگانه و ثبت حلقه‌ای پیاده‌سازی شده است', () {
      expect(src.contains('final Set<String> _selected'), isTrue);
      expect(src.contains('void _toggleEmployee('), isTrue);
      expect(src.contains('for (final empId in targets)'), isTrue);
      expect(src.contains("'انتخاب همه ("), isTrue);
      expect(src.contains(r'ورود ${PersianUtils.toFaNum(added.length)} نفر ثبت شد'), isTrue);
    });

    test('حداقل یک کارمند الزامی است و ورود گروهی صدا را یک‌بار پخش می‌کند', () {
      expect(src.contains("'حداقل یک کارمند را انتخاب کنید'"), isTrue);
      final playCount = 'AppSounds.play(AppSound.checkin)'.allMatches(src).length;
      expect(playCount, 1, reason: 'برای گروه نباید به‌ازای هر نفر صدا پخش شود');
      // صدا بعد از حلقهٔ ثبت می‌آید
      expect(src.indexOf('AppSounds.play(AppSound.checkin)'), greaterThan(src.indexOf('for (final empId in targets)')));
    });

    test('در حالت ویرایش فقط یک نفر انتخاب می‌شود', () {
      expect(src.contains('bool get _isEdit => widget.edit != null;'), isTrue);
      expect(src.contains('// ---------- حالت ویرایش: یک رکورد، یک نفر ----------'), isTrue);
    });
  });

  group('قاعدهٔ رد ثبت ورود', () {
    test('رکورد باز و ثبت تکراری دلیل مشخص دارند', () {
      expect(IntegrityRules.attendanceBlockReason(hasOpenRecord: true, duplicateSameDay: false), 'رکورد باز');
      expect(IntegrityRules.attendanceBlockReason(hasOpenRecord: false, duplicateSameDay: true), 'قبلاً ثبت شده');
    });

    test('ثبت مجاز دلیل ندارد', () {
      expect(IntegrityRules.attendanceBlockReason(hasOpenRecord: false, duplicateSameDay: false), isNull);
    });

    test('چند شیفتی: فقط رکورد باز مانع است، نه شیفت بستهٔ همان روز', () {
      expect(IntegrityRules.attendanceOpenBlockReason(hasOpenRecord: true), contains('رکورد باز'));
      expect(IntegrityRules.attendanceOpenBlockReason(hasOpenRecord: false), isNull,
          reason: 'بعد از ثبت خروج، ورود دوباره باید آزاد باشد');
    });
  });

  group('مخفی‌بودن پیش‌فرض مبالغ', () {
    testWidgets('MoneyText در حالت پیش‌فرض ستاره نشان می‌دهد', (tester) async {
      SharedPreferences.setMockInitialValues({});
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(home: Scaffold(body: MoneyText(1234567, withToman: true))),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('••••••'), findsOneWidget);
      expect(find.textContaining('۱٬۲۳۴'), findsNothing);
    });

    testWidgets('پس از روشن‌کردن چشم، مبلغ واقعی دیده می‌شود', (tester) async {
      SharedPreferences.setMockInitialValues({});
      await tester.pumpWidget(
        ProviderScope(
          overrides: [moneyVisibilityProvider.overrideWith((ref) => MoneyVisibility(initial: false))],
          child: MaterialApp(home: Scaffold(body: MoneyText(1234567, withToman: true))),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('••••••'), findsNothing);
      expect(find.textContaining('۱,۲۳۴,۵۶۷'), findsOneWidget);
    });

    testWidgets('StatCard با amount از همان قاعدهٔ چشم استفاده می‌کند', (tester) async {
      SharedPreferences.setMockInitialValues({});
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: Scaffold(
              body: StatCard(title: 'بدهی کارکنان', amount: 9000000, subtitle: 'تومان', icon: Icons.groups, color: Colors.red),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('••••••'), findsOneWidget);
      expect(find.text('بدهی کارکنان'), findsOneWidget);
    });
  });
}
