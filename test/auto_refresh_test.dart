import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mykar/core/database/app_database.dart';
import 'package:mykar/core/providers.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// به‌روزرسانی خودکار بدون رفرش دستی:
/// ۱) هر نوشتن در دیتابیس سیگنال می‌دهد و Providerها خودشان تازه می‌شوند.
/// ۲) پرداخت حقوق از پروفایل کارمند هم سند تراکنش می‌سازد، پس در
///    «آخرین تراکنش‌ها»ی بخش مالی و در گزارش‌ها دیده می‌شود.
void main() {
  late Database db;
  late Directory tmp;
  var counter = 0;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    tmp = await Directory.systemTemp.createTemp('mykar_auto_refresh');
    final path = '${tmp.path}/db-${counter++}.db';
    db = await databaseFactoryFfi.openDatabase(path);
    await AppDatabase.createSchemaForTests(db);
    await db.execute('PRAGMA foreign_keys = ON');
    AppDatabase.attachDatabaseForTests(db);
  });

  tearDown(() async {
    AppDatabase.detachDatabaseForTests();
    await db.close();
    if (await tmp.exists()) await tmp.delete(recursive: true);
  });

  group('سیگنال تغییر دیتابیس', () {
    test('درج، ویرایش و حذف، جدول را اعلام می‌کنند', () async {
      final seen = <String>[];
      final sub = AppDatabase.changes.listen(seen.add);
      await AppDatabase.insert('accounts', {
        'id': 'a1',
        'bank_name': 'بانک',
        'title': 'جاری',
        'initial_balance': 1000000,
        'created_at': DateTime.now().toIso8601String(),
        'updated_at': DateTime.now().toIso8601String(),
      });
      await AppDatabase.update('accounts', {'title': 'جاری ۲'}, where: 'id = ?', whereArgs: ['a1']);
      await AppDatabase.delete('accounts', where: 'id = ?', whereArgs: ['a1']);
      await Future.delayed(const Duration(milliseconds: 50));
      await sub.cancel();
      expect(seen.where((t) => t == 'accounts').length, 3);
    });

    test('تراکنش داخل یک تراکنش دیتابیسی هم اعلام می‌شود', () async {
      final seen = <String>[];
      final sub = AppDatabase.changes.listen(seen.add);
      await AppDatabase.transaction((txn) async {
        await txn.insert('accounts', {
          'id': 'a2',
          'bank_name': 'بانک',
          'title': 'پس‌انداز',
          'initial_balance': 0,
          'created_at': DateTime.now().toIso8601String(),
          'updated_at': DateTime.now().toIso8601String(),
        });
      });
      await Future.delayed(const Duration(milliseconds: 50));
      await sub.cancel();
      expect(seen.contains('*'), isTrue);
    });
  });

  group('Providerها خودشان تازه می‌شوند', () {
    test('ثبت تراکنش جدید بدون invalidate دستی در فهرست دیده می‌شود', () async {
      await AppDatabase.insert('accounts', {
        'id': 'a1',
        'bank_name': 'بانک',
        'title': 'جاری',
        'initial_balance': 50000000,
        'created_at': DateTime.now().toIso8601String(),
        'updated_at': DateTime.now().toIso8601String(),
      });

      final container = ProviderContainer();
      addTearDown(container.dispose);
      container.listen(transactionsProvider, (_, __) {});

      final before = await container.read(transactionsProvider.future);
      expect(before, isEmpty);

      await AppDatabase.insert('transactions', {
        'id': 'tx-auto',
        'type': 'پرداخت',
        'title': 'پرداخت حقوق علی',
        'amount': 2000000,
        'date': '2026-06-30T10:00:00.000',
        'time': '۱۰:۰۰',
        'account_id': 'a1',
        'project_id': null,
        'employee_id': null,
        'source': 'salary',
        'category': 'حقوق و دستمزد',
        'created_at': DateTime.now().toIso8601String(),
        'updated_at': DateTime.now().toIso8601String(),
      });

      // فقط منتظر سیگنال خودکار می‌مانیم — هیچ invalidate صدا زده نمی‌شود
      await Future.delayed(const Duration(milliseconds: 900));
      final after = await container.read(transactionsProvider.future);
      expect(after.map((t) => t['id']), contains('tx-auto'));
    });
  });

  group('پرداخت حقوق در «آخرین تراکنش‌ها»', () {
    String read(String p) => File(p).readAsStringSync();

    test('فرم حقوق سند تراکنش می‌سازد و آن را در جدول تراکنش‌ها ذخیره می‌کند', () {
      final src = read('lib/features/employees/salary_payment_sheet.dart');
      expect(src.contains("insert('transactions'"), isTrue);
      expect(src.contains("'source': 'salary'"), isTrue);
      expect(src.contains("'category': 'حقوق و دستمزد'"), isTrue);
    });

    test('بخش مالی «آخرین تراکنش‌ها» از همان منبع می‌خواند', () {
      final src = read('lib/features/finance/finance_screen.dart');
      expect(src.contains('آخرین تراکنش‌ها'), isTrue);
      expect(src.contains('watch(transactionsProvider)'), isTrue);
      expect(src.contains('RefreshIndicator'), isTrue);
    });

    test('تازه‌سازی خودکار به بازگشت برنامه و رفرش دستی وصل است', () {
      final shell = read('lib/features/shell/main_shell.dart');
      expect(shell.contains('refreshAllDataOf'), isTrue);
      expect(shell.contains('AppLifecycleState.resumed'), isTrue);
      final revision = read('lib/core/data_revision.dart');
      expect(revision.contains('AppDatabase.changes'), isTrue);
      expect(revision.contains('dataRevisionProvider'), isTrue);
    });

    test('Providerهای اصلی به شمارندهٔ تغییر وابسته‌اند', () {
      final providers = read('lib/core/providers.dart');
      for (final name in ['transactionsProvider', 'accountsProvider', 'projectsProvider', 'employeesProvider', 'dashboardStatsProvider']) {
        final idx = providers.indexOf('final $name =');
        expect(idx, greaterThan(-1), reason: name);
        final body = providers.substring(idx, (idx + 900).clamp(0, providers.length));
        expect(body.contains('ref.watch(dataRevisionProvider)'), isTrue, reason: '$name باید به شمارنده وابسته باشد');
      }
      final repo = read('lib/core/accounting/accounting_repository.dart');
      expect(repo.contains('ref.watch(dataRevisionProvider)'), isTrue);
    });
  });
}
