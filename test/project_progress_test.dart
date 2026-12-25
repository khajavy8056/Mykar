import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mykar/core/widgets/progress_editor.dart';

/// پیشرفت پروژه باید از خود پروفایل، با **نگه‌داشتن و کشیدن** روی نوار عوض شود
/// (بدون رفتن به فرم ویرایش).
void main() {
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

    test('درصدها گِرد می‌شوند', () {
      expect(progressPercentFromDx(199, 200), 100);
      expect(progressPercentFromDx(1, 200), 1);
      expect(progressPercentFromDx(74, 200), 37);
    });
  });

  group('نوار پیشرفت تعاملی', () {
    testWidgets('درصد فعلی و راهنمای «نگه دار و بکش» نمایش داده می‌شود', (t) async {
      await t.pumpWidget(const ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: SizedBox(width: 300, child: ProjectProgressEditor(projectId: 'p1', value: 40)),
          ),
        ),
      ));
      await t.pumpAndSettle();
      expect(find.text('پیشرفت پروژه'), findsOneWidget);
      expect(find.textContaining('نگه دار و بکش'), findsOneWidget);
    });

    testWidgets('لمس طولانی + کشیدن، درصد را عوض می‌کند و رها کردن ذخیره می‌کند', (t) async {
      int? saved;
      await t.pumpWidget(ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 200,
              child: ProjectProgressEditor(
                projectId: 'p1',
                value: 10,
                onSave: (v) async => saved = v,
              ),
            ),
          ),
        ),
      ));
      await t.pumpAndSettle();

      final center = t.getCenter(find.byType(ProjectProgressEditor));
      final gesture = await t.startGesture(center);
      await t.pump(const Duration(milliseconds: 600)); // فعال شدن لمس طولانی
      await gesture.moveTo(center + const Offset(60, 0));
      await t.pump();
      expect(find.textContaining('رها کن تا ذخیره شود'), findsOneWidget);

      await gesture.up();
      await t.pumpAndSettle();
      expect(saved, isNotNull, reason: 'رها کردن باید ذخیره کند');
      expect(saved!, greaterThan(10), reason: 'پیشرفت باید بیشتر شده باشد');
    });
  });

  group('تنظیم دقیق یک‌درصدی', () {
    testWidgets('دکمهٔ + یک درصد اضافه می‌کند و ذخیره می‌کند', (t) async {
      final saved = <int>[];
      await t.pumpWidget(ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 300,
              child: ProjectProgressEditor(projectId: 'p1', value: 40, onSave: (v) async => saved.add(v)),
            ),
          ),
        ),
      ));
      await t.pumpAndSettle();
      await t.tap(find.byIcon(Icons.add));
      await t.pumpAndSettle();
      expect(saved, [41]);
      expect(find.textContaining('۴۱'), findsWidgets);
    });

    testWidgets('دکمهٔ − یک درصد کم می‌کند', (t) async {
      final saved = <int>[];
      await t.pumpWidget(ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 300,
              child: ProjectProgressEditor(projectId: 'p1', value: 40, onSave: (v) async => saved.add(v)),
            ),
          ),
        ),
      ));
      await t.pumpAndSettle();
      await t.tap(find.byIcon(Icons.remove));
      await t.pumpAndSettle();
      expect(saved, [39]);
    });

    testWidgets('کشیدن تا انتهای راست ۱۰۰٪ و تا انتهای چپ ۰٪ می‌دهد', (t) async {
      final saved = <int>[];
      await t.pumpWidget(ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 240,
                child: ProjectProgressEditor(projectId: 'p1', value: 50, onSave: (v) async => saved.add(v)),
              ),
            ),
          ),
        ),
      ));
      await t.pumpAndSettle();
      final bar = t.getRect(find.byType(ProjectProgressEditor));
      final y = bar.center.dy;

      var g = await t.startGesture(Offset(bar.left + 20, y));
      await t.pump(const Duration(milliseconds: 600));
      await g.moveTo(Offset(bar.right + 40, y)); // بیرون از نوار → باید ۱۰۰ شود
      await t.pump();
      await g.up();
      await t.pumpAndSettle();

      g = await t.startGesture(Offset(bar.right - 20, y));
      await t.pump(const Duration(milliseconds: 600));
      await g.moveTo(Offset(bar.left - 40, y)); // بیرون از نوار → باید ۰ شود
      await t.pump();
      await g.up();
      await t.pumpAndSettle();

      expect(saved.first, 100);
      expect(saved.last, 0);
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
