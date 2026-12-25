import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mykar/core/widgets/progress_editor.dart';

/// پیشرفت پروژه باید از خود پروفایل، با **نگه‌داشتن و کشیدن** روی نوار عوض شود
/// (بدون رفتن به فرم ویرایش)، دقیق تا ۱ درصد و در بازهٔ ۰ تا ۱۰۰.
void main() {
  Widget host(Widget child, {double width = 240}) => ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: Align(
              alignment: Alignment.topCenter,
              child: SizedBox(width: width, child: child),
            ),
          ),
        ),
      );

  group('محاسبهٔ درصد از موقعیت انگشت', () {
    test('۰٪ در ابتدا، ۵۰٪ در وسط، ۱۰۰٪ در انتها', () {
      expect(progressPercentFromDx(0, 200), 0);
      expect(progressPercentFromDx(100, 200), 50);
      expect(progressPercentFromDx(200, 200), 100);
    });

    test('بیرون از نوار به بازهٔ ۰..۱۰۰ محدود می‌شود', () {
      expect(progressPercentFromDx(-40, 200), 0);
      expect(progressPercentFromDx(320, 200), 100);
    });

    test('عرض صفر خطا نمی‌دهد', () {
      expect(progressPercentFromDx(50, 0), 0);
    });

    test('دقت یک درصدی دارد', () {
      expect(progressPercentFromDx(199, 200), 100);
      expect(progressPercentFromDx(1, 200), 1);
      expect(progressPercentFromDx(74, 200), 37);
      expect(progressPercentFromDx(2, 200), 1);
      expect(progressPercentFromDx(102, 200), 51);
    });
  });

  group('نمایش', () {
    testWidgets('درصد فعلی و راهنمای «نگه دار و بکش» نمایش داده می‌شود', (t) async {
      await t.pumpWidget(host(const ProjectProgressEditor(projectId: 'p1', value: 40)));
      await t.pumpAndSettle();
      expect(find.text('پیشرفت پروژه'), findsOneWidget);
      expect(find.textContaining('نگه دار و بکش'), findsOneWidget);
      expect(find.textContaining('۴۰'), findsWidgets);
    });

    testWidgets('دکمه‌های − و + کنار عدد هستند', (t) async {
      await t.pumpWidget(host(const ProjectProgressEditor(projectId: 'p1', value: 40)));
      await t.pumpAndSettle();
      expect(find.byIcon(Icons.add), findsOneWidget);
      expect(find.byIcon(Icons.remove), findsOneWidget);
    });
  });

  group('تنظیم دقیق یک‌درصدی با − / +', () {
    testWidgets('دکمهٔ + یک درصد اضافه می‌کند و ذخیره می‌کند', (t) async {
      final saved = <int>[];
      await t.pumpWidget(host(
        ProjectProgressEditor(projectId: 'p1', value: 40, onSave: (v) async => saved.add(v)),
      ));
      await t.pumpAndSettle();
      await t.tap(find.byIcon(Icons.add));
      await t.pumpAndSettle();
      expect(saved, [41]);
      expect(find.textContaining('۴۱'), findsWidgets);
    });

    testWidgets('دکمهٔ − یک درصد کم می‌کند', (t) async {
      final saved = <int>[];
      await t.pumpWidget(host(
        ProjectProgressEditor(projectId: 'p1', value: 40, onSave: (v) async => saved.add(v)),
      ));
      await t.pumpAndSettle();
      await t.tap(find.byIcon(Icons.remove));
      await t.pumpAndSettle();
      expect(saved, [39]);
    });

    testWidgets('روی ۱۰۰ و ۰ از بازه بیرون نمی‌زند', (t) async {
      final saved = <int>[];
      await t.pumpWidget(host(
        ProjectProgressEditor(projectId: 'p1', value: 100, onSave: (v) async => saved.add(v)),
      ));
      await t.pumpAndSettle();
      await t.tap(find.byIcon(Icons.add));
      await t.pumpAndSettle();
      expect(saved, isEmpty, reason: 'بالاتر از ۱۰۰ نباید برود');
    });
  });

  group('کشیدن روی نوار', () {
    testWidgets('نگه‌داشتن و کشیدن تا‌‌انتهای راست ۱۰۰٪ و تا انتهای چپ ۰٪ می‌دهد', (t) async {
      final saved = <int>[];
      await t.pumpWidget(host(
        ProjectProgressEditor(projectId: 'p1', value: 50, onSave: (v) async => saved.add(v)),
      ));
      await t.pumpAndSettle();

      final drag = t.getRect(find.byKey(progressDragAreaKey));
      final y = drag.center.dy;

      var g = await t.startGesture(Offset(drag.left + 10, y));
      await t.pump(const Duration(milliseconds: 700));
      expect(find.textContaining('رها کن تا ذخیره شود'), findsOneWidget,
          reason: 'پس از نگه‌داشتن باید در حالت کشیدن باشد');
      await g.moveTo(Offset(drag.right + 40, y)); // بیرون از نوار → ۱۰۰
      await t.pump();
      await g.up();
      await t.pumpAndSettle();

      g = await t.startGesture(Offset(drag.right - 10, y));
      await t.pump(const Duration(milliseconds: 700));
      await g.moveTo(Offset(drag.left - 40, y)); // بیرون از نوار → ۰
      await t.pump();
      await g.up();
      await t.pumpAndSettle();

      expect(saved.first, 100);
      expect(saved.last, 0);
    });

    testWidgets('کشیدن به وسط نوار، درصد وسط را می‌دهد', (t) async {
      final saved = <int>[];
      await t.pumpWidget(host(
        ProjectProgressEditor(projectId: 'p1', value: 10, onSave: (v) async => saved.add(v)),
      ));
      await t.pumpAndSettle();

      final drag = t.getRect(find.byKey(progressDragAreaKey));
      final g = await t.startGesture(drag.center);
      await t.pump(const Duration(milliseconds: 700));
      await g.moveTo(drag.center + const Offset(1, 0));
      await t.pump();
      await g.up();
      await t.pumpAndSettle();

      expect(saved.single, closeTo(50, 2));
    });
  });

  group('اتصال به پروفایل پروژه', () {
    test('صفحهٔ جزئیات پروژه از همین ویرایشگر استفاده می‌کند', () {
      final src = File('lib/features/projects/projects_screen.dart').readAsStringSync();
      expect(src.contains('ProjectProgressEditor'), isTrue);
      expect(src.contains("projectId: project['id'] as String"), isTrue);
      expect(src.contains('progress_editor.dart'), isTrue);
    });

    test('ذخیره در دیتابیس و ثبت در تاریخچه انجام می‌شود', () {
      final src = File('lib/core/widgets/progress_editor.dart').readAsStringSync();
      expect(src.contains("'progress': _percent"), isTrue);
      expect(src.contains("logAudit('projects'"), isTrue);
      expect(src.contains('onLongPressStart'), isTrue);
      expect(src.contains('onLongPressMoveUpdate'), isTrue);
      expect(src.contains('onLongPressEnd'), isTrue);
    });
  });
}
