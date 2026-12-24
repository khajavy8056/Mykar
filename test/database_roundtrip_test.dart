import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mykar/core/database/app_database.dart';
import 'package:mykar/core/demo/demo_data.dart';
import 'package:mykar/core/utils/money_input.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// تست واقعی SQLite: ذخیره → خواندن → ویرایش → خواندن دوباره
///
/// این لایه همان چیزی است که کاربر روی گوشی تجربه می‌کند: اگر نگاشت نوع داده
/// اشتباه باشد، مبلغ در دیتابیس صفر می‌شود و فرم ویرایش خالی/صفر نشان می‌دهد.
void main() {
  late Database db;
  late Directory tmp;

  /// هر تست فایل مستقل خودش را دارد (in-memory در sqflite_common بین
  /// اتصال‌ها مشترک است و جداسازی دمو را قابل آزمایش نمی‌کند)
  Future<Database> openFresh() async {
    final path = '${tmp.path}/db-${DateTime.now().microsecondsSinceEpoch}-${_counter++}.db';
    return databaseFactoryFfi.openDatabase(path);
  }

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('mykar_db_test');
    db = await openFresh();
    await AppDatabase.createSchemaForTests(db);
    AppDatabase.attachDatabaseForTests(db);
  });

  tearDown(() async {
    AppDatabase.detachDatabaseForTests();
    await db.close();
    if (await tmp.exists()) await tmp.delete(recursive: true);
  });

  group('پروژه: مبلغ قرارداد و پیش‌پرداخت', () {
    test('ذخیره، خواندن و ویرایش مبلغ بدون صفر شدن', () async {
      final amount = parseMoney('۱٬۵۰۰٬۰۰۰');
      expect(amount, 1500000);
      await AppDatabase.insert('projects', {
        'id': 'prj-1700000000000001',
        'name': 'پروژه تست',
        'contract_amount': amount,
        'advance_amount': 300000,
        'created_at': '2026-01-01T00:00:00.000',
        'updated_at': '2026-01-01T00:00:00.000',
      });
      final rows = await AppDatabase.query('projects');
      expect(rows.length, 1);
      expect(rows.first['contract_amount'], 1500000);
      expect(rows.first['contract_amount'], isA<int>());

      // همان چیزی که فرم ویرایش نشان می‌دهد
      expect(moneyFieldText(rows.first['contract_amount']), '1٬500٬000');
      expect(parseMoney(moneyFieldText(rows.first['contract_amount'])), 1500000);

      await AppDatabase.update('projects', {'contract_amount': 2500000, 'updated_at': '2026-02-01T00:00:00.000'},
          where: 'id = ?', whereArgs: ['prj-1700000000000001']);
      final again = await AppDatabase.query('projects');
      expect(again.first['contract_amount'], 2500000);
    });

    test('مبلغ صفر و خالی هر دو صفر می‌مانند (بدون استثنا)', () async {
      await AppDatabase.insert('projects', {
        'id': 'prj-1',
        'name': 'بدون مبلغ',
        'contract_amount': parseMoney(null),
        'advance_amount': parseMoney(''),
        'created_at': '2026-01-01T00:00:00.000',
        'updated_at': '2026-01-01T00:00:00.000',
      });
      final row = (await AppDatabase.query('projects')).first;
      expect(row['contract_amount'], 0);
      expect(row['advance_amount'], 0);
    });

    test('مبلغ بزرگ تا سقف مجاز سالم ذخیره می‌شود', () async {
      const big = 1234567890123;
      await AppDatabase.insert('projects', {
        'id': 'prj-2',
        'name': 'بزرگ',
        'contract_amount': big,
        'created_at': '2026-01-01T00:00:00.000',
        'updated_at': '2026-01-01T00:00:00.000',
      });
      expect((await AppDatabase.query('projects')).first['contract_amount'], big);
    });

    test('ده بار ذخیره/بازخوانی متوالی مقدار را تغییر نمی‌دهد', () async {
      var value = 9876543;
      await AppDatabase.insert('projects', {
        'id': 'prj-3',
        'name': 'پایدار',
        'contract_amount': value,
        'created_at': '2026-01-01T00:00:00.000',
        'updated_at': '2026-01-01T00:00:00.000',
      });
      for (var i = 0; i < 10; i++) {
        final row = (await AppDatabase.query('projects', where: 'id = ?', whereArgs: ['prj-3'])).first;
        value = parseMoney(moneyFieldText(row['contract_amount']));
        await AppDatabase.update('projects', {'contract_amount': value}, where: 'id = ?', whereArgs: ['prj-3']);
      }
      expect(value, 9876543);
    });
  });

  group('حضور و غیاب: دستمزد اختصاصی شیفت', () {
    Future<void> insertEmployee() => AppDatabase.insert('employees', {
          'id': 'emp-1',
          'first_name': 'علی',
          'last_name': 'محمدی',
          'wage_type': 'روزمزد',
          'wage_rate': 1500000,
          'daily_hours': 8,
          'created_at': '2026-01-01T00:00:00.000',
          'updated_at': '2026-01-01T00:00:00.000',
        });

    Future<void> insertShift(String id, {int? shiftWage, String source = 'قرارداد', int base = 0}) => AppDatabase.insert('attendance', {
          'id': id,
          'employee_id': 'emp-1',
          'project_id': null,
          'date': '2026-03-10T00:00:00.000',
          'check_in': '08:00',
          'check_out': '16:00',
          'work_minutes': 480,
          'overtime_minutes': 0,
          'type': 'حضور',
          'status': 'بسته',
          'shift_wage': shiftWage,
          'shift_wage_source': source,
          'shift_base_rate': base,
          'created_at': '2026-03-10T00:00:00.000',
          'updated_at': '2026-03-10T00:00:00.000',
        });

    test('مبلغ اختصاصی و منبع آن دقیق ذخیره می‌شود', () async {
      await insertEmployee();
      await insertShift('att-1', shiftWage: 2000000, source: 'اختصاصی', base: 1500000);
      final row = (await AppDatabase.query('attendance')).first;
      expect(row['shift_wage'], 2000000);
      expect(row['shift_wage_source'], 'اختصاصی');
      expect(row['shift_base_rate'], 1500000);
    });

    test('شیفت عادی: shift_wage خالی و منبع «قرارداد»', () async {
      await insertEmployee();
      await insertShift('att-2');
      final row = (await AppDatabase.query('attendance')).first;
      expect(row['shift_wage'], isNull);
      expect(row['shift_wage_source'], 'قرارداد');
      expect(row['shift_base_rate'], 0);
    });

    test('مبلغ اختصاصی با ویرایش بعدی نرخ کارمند تغییر نمی‌کند', () async {
      await insertEmployee();
      await insertShift('att-3', shiftWage: 2000000, source: 'اختصاصی', base: 1500000);
      await AppDatabase.update('employees', {'wage_rate': 3000000}, where: 'id = ?', whereArgs: ['emp-1']);
      final row = (await AppDatabase.query('attendance')).first;
      expect(row['shift_wage'], 2000000, reason: 'مبلغ ثبت‌شده همان شیفت دست نمی‌خورد');
    });
  });

  group('مایگریشن نسخه ۷ → ۸', () {
    late Database legacy;

    setUp(() async {
      legacy = await openFresh();
      await legacy.execute('''CREATE TABLE attendance (
        id TEXT PRIMARY KEY,
        employee_id TEXT NOT NULL,
        project_id TEXT,
        date TEXT NOT NULL,
        check_in TEXT,
        check_out TEXT,
        break_minutes INTEGER NOT NULL DEFAULT 0,
        work_minutes INTEGER NOT NULL DEFAULT 0,
        overtime_minutes INTEGER NOT NULL DEFAULT 0,
        type TEXT NOT NULL DEFAULT 'حضور',
        status TEXT NOT NULL DEFAULT 'بسته',
        note TEXT,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )''');
      await legacy.insert('attendance', {
        'id': 'att-old-1',
        'employee_id': 'emp-old',
        'project_id': 'prj-old',
        'date': '2026-01-05T00:00:00.000',
        'check_in': '08:00',
        'check_out': '16:00',
        'work_minutes': 480,
        'overtime_minutes': 0,
        'type': 'حضور',
        'status': 'بسته',
        'created_at': '2026-01-05T00:00:00.000',
        'updated_at': '2026-01-05T00:00:00.000',
      });
    });

    tearDown(() async => legacy.close());

    test('دادهٔ قدیمی حفظ می‌شود و ستون‌های تازه اضافه می‌شوند', () async {
      await AppDatabase.migrateForTests(legacy, 7, 8);
      final info = await legacy.rawQuery('PRAGMA table_info(attendance)');
      final names = info.map((r) => r['name']).toList();
      expect(names, containsAll(['shift_wage', 'shift_wage_source', 'shift_base_rate']));

      final rows = await legacy.query('attendance');
      expect(rows.length, 1);
      expect(rows.first['id'], 'att-old-1');
      expect(rows.first['work_minutes'], 480);
      expect(rows.first['shift_wage'], isNull);
      expect(rows.first['shift_wage_source'], 'قرارداد');
      expect(rows.first['shift_base_rate'], 0);
    });

    test('بعد از مایگریشن، ثبت مبلغ اختصاصی کار می‌کند', () async {
      await AppDatabase.migrateForTests(legacy, 7, 8);
      await legacy.update('attendance', {'shift_wage': 2000000, 'shift_wage_source': 'اختصاصی'},
          where: 'id = ?', whereArgs: ['att-old-1']);
      final row = (await legacy.query('attendance')).first;
      expect(row['shift_wage'], 2000000);
    });

    test('مایگریشن دوباره اجرا شود، خطا نمی‌دهد (تکرارپذیر)', () async {
      await AppDatabase.migrateForTests(legacy, 7, 8);
      await AppDatabase.migrateForTests(legacy, 7, 8);
      final names = (await legacy.rawQuery('PRAGMA table_info(attendance)')).map((r) => r['name']).toList();
      expect(names.where((n) => n == 'shift_wage').length, 1);
    });
  });

  group('جداسازی دمو: دو دیتابیس مستقل', () {
    test('ساخت دادهٔ نمایشی روی دیتابیس دمو، دیتابیس واقعی را دست نمی‌زند', () async {
      // ۱) یک رکورد واقعی در دیتابیس «واقعی»
      await AppDatabase.insert('projects', {
        'id': 'prj-1766123456789012',
        'name': 'پروژه واقعی من',
        'contract_amount': 9000000,
        'created_at': '2026-01-01T00:00:00.000',
        'updated_at': '2026-01-01T00:00:00.000',
      });
      final realDb = db;
      final before = await AppDatabase.query('projects');
      expect(before.length, 1);

      // ۲) دیتابیس دمو جدا ساخته می‌شود
      final demoDb = await openFresh();
      await AppDatabase.createSchemaForTests(demoDb);
      AppDatabase.attachDatabaseForTests(demoDb, demo: true);
      expect(AppDatabase.isDemoMode, isTrue);

      // ۳) دادهٔ نمایشی ساخته می‌شود (روی همین دیتابیس دمو)
      final rows = await DemoData.seed();
      expect(rows, greaterThan(50));
      expect(await DemoData.exists(), isTrue);
      final demoProjects = await AppDatabase.query('projects');
      expect(demoProjects.length, greaterThan(1));

      // ۴) خروج از پیش‌نمایش
      AppDatabase.attachDatabaseForTests(realDb);
      final after = await AppDatabase.query('projects');
      expect(after.length, 1, reason: 'هیچ رکورد نمایشی وارد دیتابیس واقعی نشده است');
      expect(after.first['id'], 'prj-1766123456789012');
      expect(after.first['contract_amount'], 9000000);

      await demoDb.close();
    });

    test('پاک کردن دمو فقط رکوردهای demo- همان دیتابیس را حذف می‌کند', () async {
      final demoDb = await openFresh();
      await AppDatabase.createSchemaForTests(demoDb);
      AppDatabase.attachDatabaseForTests(demoDb, demo: true);
      await AppDatabase.insert('projects', {
        'id': 'demo-prj-1',
        'name': 'نمایشی',
        'created_at': '2026-01-01T00:00:00.000',
        'updated_at': '2026-01-01T00:00:00.000',
      });
      await AppDatabase.insert('projects', {
        'id': 'prj-1766000000000001',
        'name': 'واقعی داخل همان فایل',
        'created_at': '2026-01-01T00:00:00.000',
        'updated_at': '2026-01-01T00:00:00.000',
      });
      await DemoData.clear();
      final left = await AppDatabase.query('projects');
      expect(left.length, 1);
      expect(left.first['id'], 'prj-1766000000000001');
      await demoDb.close();
    });
  });
}

int _counter = 0;
