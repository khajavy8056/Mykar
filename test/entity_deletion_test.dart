import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mykar/core/database/app_database.dart';
import 'package:mykar/core/database/entity_deletion.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// تست واقعی «حذف» روی SQLite:
///  - شمارش وابستگی‌ها درست باشد
///  - بدون تأیید، حذف انجام نشود
///  - با تأیید، رکوردهای وابسته پاک شوند و سوابق مالی فقط از پروژه/کارمند جدا شوند
///  - هیچ دادهٔ موجودیت دیگری بی‌دلیل پاک نشود
void main() {
  late Database db;
  late Directory tmp;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('mykar_delete_test');
    db = await databaseFactoryFfi
        .openDatabase('${tmp.path}/db-${DateTime.now().microsecondsSinceEpoch}.db');
    await AppDatabase.createSchemaForTests(db);
    // مثل برنامهٔ واقعی: کلیدهای خارجی فعال باشند تا ترتیب حذف هم آزمایش شود
    await db.execute('PRAGMA foreign_keys = ON');
    AppDatabase.attachDatabaseForTests(db);
  });

  tearDown(() async {
    AppDatabase.detachDatabaseForTests();
    await db.close();
    if (await tmp.exists()) await tmp.delete(recursive: true);
  });

  const projectId = 'prj-1';
  const employeeId = 'emp-1';
  const toolId = 'tool-1';
  const itemId = 'item-1';

  Future<void> seedProjectTree() async {
    await AppDatabase.insert('projects', {
      'id': projectId,
      'name': 'پروژهٔ تست',
      'status': 'فعال',
      'created_at': '2026-01-01T00:00:00.000',
      'updated_at': '2026-01-01T00:00:00.000',
    });
    await AppDatabase.insert('employees', {
      'id': employeeId,
      'first_name': 'علی',
      'last_name': 'رضایی',
      'status': 'فعال',
      'created_at': '2026-01-01T00:00:00.000',
      'updated_at': '2026-01-01T00:00:00.000',
    });
    await AppDatabase.insert('attendance', {
      'id': 'att-1',
      'employee_id': employeeId,
      'project_id': projectId,
      'date': '2026-01-10T00:00:00.000',
      'check_in': '08:00',
      'check_out': '17:00',
      'work_minutes': 480,
      'overtime_minutes': 60,
      'created_at': '2026-01-10T00:00:00.000',
      'updated_at': '2026-01-10T00:00:00.000',
    });
    await AppDatabase.insert('transactions', {
      'id': 'tx-1',
      'type': 'هزینه',
      'title': 'خرید مصالح پروژه',
      'amount': 500000,
      'date': '2026-01-12T00:00:00.000',
      'project_id': projectId,
      'employee_id': employeeId,
      'created_at': '2026-01-12T00:00:00.000',
      'updated_at': '2026-01-12T00:00:00.000',
    });
    await AppDatabase.insert('tasks', {
      'id': 'task-1',
      'title': 'کار پروژه',
      'project_id': projectId,
      'created_at': '2026-01-12T00:00:00.000',
      'updated_at': '2026-01-12T00:00:00.000',
    });
    await AppDatabase.insert('documents', {
      'id': 'doc-1',
      'title': 'قرارداد',
      'type': 'قرارداد',
      'project_id': projectId,
      'employee_id': employeeId,
      'created_at': '2026-01-12T00:00:00.000',
    });
  }

  group('پروژه', () {
    test('وابستگی‌ها شمرده می‌شوند و حذف بدون تأیید جلویش گرفته می‌شود', () async {
      await seedProjectTree();
      final impact = await EntityDeletion.inspect(EntityKind.project, projectId);
      expect(impact.hasDependencies, isTrue);
      final attendanceLine = impact.present.firstWhere((l) => l.label.contains('حضور'));
      expect(attendanceLine.count, 1);
      expect(impact.deletedRows, greaterThan(0));

      await expectLater(
        EntityDeletion.delete(EntityKind.project, projectId),
        throwsA(isA<StateError>()),
      );
      expect((await AppDatabase.query('projects')).length, 1, reason: 'پروژه نباید حذف شده باشد');
    });

    test('حذف با تأیید: پروژه/حضور/وظیفه پاک و تراکنش مالی فقط جدا می‌شود', () async {
      await seedProjectTree();
      await EntityDeletion.delete(EntityKind.project, projectId, confirmedWithHistory: true);

      expect((await AppDatabase.query('projects')).isEmpty, isTrue);
      expect((await AppDatabase.query('attendance')).isEmpty, isTrue);
      expect((await AppDatabase.query('tasks')).isEmpty, isTrue);

      final tx = (await AppDatabase.query('transactions')).single;
      expect(tx['project_id'], isNull, reason: 'تراکنش مالی نباید پاک شود، فقط پیوندش قطع می‌شود');

      final doc = (await AppDatabase.query('documents')).single;
      expect(doc['project_id'], isNull);
      expect(doc['employee_id'], employeeId, reason: 'پیوند کارمند نباید دست بخورد');

      final log = await AppDatabase.query('audit_log', where: "action = 'delete'", whereArgs: const []);
      expect(log.isNotEmpty, isTrue, reason: 'حذف باید در تاریخچه ثبت شود');
    });

    test('حذف کامل: سوابق مالی هم پاک می‌شوند و در حساب‌ها نمی‌مانند', () async {
      await seedProjectTree();
      final impact = await EntityDeletion.inspect(EntityKind.project, projectId);
      expect(impact.hasFinancial, isTrue, reason: 'تراکنش/سند پروژه باید مالی شمرده شوند');
      expect(impact.completeRows, greaterThanOrEqualTo(impact.deletedRows));

      await EntityDeletion.delete(
        EntityKind.project,
        projectId,
        scope: DeleteScope.complete,
        confirmedWithHistory: true,
      );

      expect((await AppDatabase.query('projects')).isEmpty, isTrue);
      expect((await AppDatabase.query('attendance')).isEmpty, isTrue);
      expect((await AppDatabase.query('tasks')).isEmpty, isTrue);
      expect((await AppDatabase.query('transactions')).isEmpty, isTrue,
          reason: 'در حذف کامل، تراکنش پروژه هم پاک می‌شود');
      expect((await AppDatabase.query('documents')).isEmpty, isTrue);
      expect((await AppDatabase.query('employees')).length, 1,
          reason: 'کارمند به‌خاطر حذف پروژه نباید پاک شود');
    });

    test('پروژهٔ بدون سابقه: حذف ساده', () async {
      await AppDatabase.insert('projects', {
        'id': 'prj-empty',
        'name': 'پروژه خالی',
        'created_at': '2026-01-01T00:00:00.000',
        'updated_at': '2026-01-01T00:00:00.000',
      });
      final impact = await EntityDeletion.inspect(EntityKind.project, 'prj-empty');
      expect(impact.hasDependencies, isFalse);
      await EntityDeletion.delete(EntityKind.project, 'prj-empty');
      expect((await AppDatabase.query('projects')).isEmpty, isTrue);
    });
  });

  group('کارمند', () {
    test('حذف کارمند: سوابق حضور پاک، تراکنش مالی می‌ماند و پیوندش قطع می‌شود', () async {
      await seedProjectTree();
      final impact = await EntityDeletion.inspect(EntityKind.employee, employeeId);
      expect(impact.hasDependencies, isTrue);

      await EntityDeletion.delete(EntityKind.employee, employeeId, confirmedWithHistory: true);
      expect((await AppDatabase.query('employees')).isEmpty, isTrue);
      expect((await AppDatabase.query('attendance')).isEmpty, isTrue);
      final tx = (await AppDatabase.query('transactions')).single;
      expect(tx['employee_id'], isNull);
      expect(tx['amount'], 500000, reason: 'مبلغ تراکنش نباید تغییر کند');
      expect((await AppDatabase.query('projects')).length, 1, reason: 'پروژه نباید پاک شود');
    });

    test('بایگانی کارمند به‌جای حذف: وضعیت غیرفعال می‌شود و داده‌ها می‌مانند', () async {
      await seedProjectTree();
      await EntityDeletion.archive(EntityKind.employee, employeeId);
      final emp = (await AppDatabase.query('employees')).single;
      expect(emp['status'], 'غیرفعال');
      expect((await AppDatabase.query('attendance')).length, 1);
    });

    test('حذف کامل کارمند: تراکنش و سندِ خودش هم پاک می‌شود، تراکنش پروژه می‌ماند', () async {
      await seedProjectTree();
      await AppDatabase.insert('transactions', {
        'id': 'tx-project-only',
        'type': 'دریافت',
        'title': 'دریافت از کارفرما',
        'amount': 900000,
        'date': '2026-01-15T00:00:00.000',
        'project_id': projectId,
        'created_at': '2026-01-15T00:00:00.000',
        'updated_at': '2026-01-15T00:00:00.000',
      });

      await EntityDeletion.delete(
        EntityKind.employee,
        employeeId,
        scope: DeleteScope.complete,
        confirmedWithHistory: true,
      );

      final txs = await AppDatabase.query('transactions');
      expect(txs.length, 1, reason: 'فقط تراکنشِ خود کارمند پاک می‌شود');
      expect(txs.single['id'], 'tx-project-only');
      expect((await AppDatabase.query('documents')).isEmpty, isTrue);
    });
  });

  group('ابزار و کالا', () {
    test('حذف ابزار: رویدادها و موجودی پاک می‌شود و سند جدا می‌ماند', () async {
      await AppDatabase.insert('tools', {
        'id': toolId,
        'name': 'دریل',
        'created_at': '2026-01-01T00:00:00.000',
        'updated_at': '2026-01-01T00:00:00.000',
      });
      await AppDatabase.insert('tool_events', {
        'id': 'tev-1',
        'tool_id': toolId,
        'event_type': 'خرید',
        'date': '2026-01-05T00:00:00.000',
        'created_at': '2026-01-05T00:00:00.000',
      });
      await AppDatabase.insert('tool_stock', {
        'id': 'ts-1',
        'tool_id': toolId,
        'location_type': 'انبار',
        'quantity': 1,
        'updated_at': '2026-01-05T00:00:00.000',
      });
      await AppDatabase.insert('documents', {
        'id': 'doc-tool',
        'title': 'فاکتور دریل',
        'type': 'فاکتور',
        'tool_id': toolId,
        'created_at': '2026-01-05T00:00:00.000',
      });

      final impact = await EntityDeletion.inspect(EntityKind.tool, toolId);
      expect(impact.present.map((l) => l.label).join(' ').contains('رویداد'), isTrue);

      await EntityDeletion.delete(EntityKind.tool, toolId, confirmedWithHistory: true);
      expect((await AppDatabase.query('tools')).isEmpty, isTrue);
      expect((await AppDatabase.query('tool_events')).isEmpty, isTrue);
      expect((await AppDatabase.query('tool_stock')).isEmpty, isTrue);
      final doc = (await AppDatabase.query('documents')).single;
      expect(doc['tool_id'], isNull);
      expect(doc['title'], 'فاکتور دریل');
    });

    test('حذف کالا: گردش کالا پاک می‌شود', () async {
      await AppDatabase.insert('inventory_items', {
        'id': itemId,
        'name': 'کابل',
        'created_at': '2026-01-01T00:00:00.000',
        'updated_at': '2026-01-01T00:00:00.000',
      });
      await AppDatabase.insert('inventory_movements', {
        'id': 'mov-1',
        'item_id': itemId,
        'movement_type': 'خرید',
        'quantity': 10,
        'date': '2026-01-05T00:00:00.000',
        'created_at': '2026-01-05T00:00:00.000',
      });
      final impact = await EntityDeletion.inspect(EntityKind.inventoryItem, itemId);
      expect(impact.hasDependencies, isTrue);

      await EntityDeletion.delete(EntityKind.inventoryItem, itemId, confirmedWithHistory: true);
      expect((await AppDatabase.query('inventory_items')).isEmpty, isTrue);
      expect((await AppDatabase.query('inventory_movements')).isEmpty, isTrue);
    });
  });

  group('اتصال صفحه‌ها و تأیید سخت', () {
    String read(String path) => File(path).readAsStringSync();

    test('حذف با آیکون کوچک کنار مداد در نوار بالای صفحه است', () {
      for (final path in [
        'lib/features/projects/projects_screen.dart',
        'lib/features/employees/employees_screen.dart',
        'lib/features/tools/tools_screen.dart',
      ]) {
        final src = read(path);
        expect(src.contains('DeleteIconButton'), isTrue, reason: '$path → آیکون حذف');
        expect(src.contains('DangerDeleteSection'), isFalse,
            reason: '$path → بخش بزرگ حذف نباید بماند');
        // آیکون حذف باید بعد از مدادِ ویرایش در همان actions بیاید
        final editAt = src.indexOf('Icons.edit');
        final deleteAt = src.indexOf('DeleteIconButton(');
        expect(editAt, greaterThan(0), reason: '$path → مداد ویرایش');
        expect(deleteAt, greaterThan(editAt), reason: '$path → حذف کنار مداد و بعد از آن');
      }
      final wh = read('lib/features/warehouse/warehouse_screen.dart');
      expect(wh.contains('showEntityDeleteSheet'), isTrue, reason: 'انبار → حذف کالا از منوی کارت');
      expect(wh.contains('حذف کامل کالا'), isTrue);
    });

    test('آیکون حذف، صفحهٔ تأیید را باز می‌کند (نه حذف فوری)', () {
      final sheet = read('lib/core/widgets/entity_delete_sheet.dart');
      expect(sheet.contains('class DeleteIconButton'), isTrue);
      final btStart = sheet.indexOf('class DeleteIconButton');
      final body = sheet.substring(btStart, sheet.indexOf('class _DeleteSheet'));
      expect(body.contains('showEntityDeleteSheet'), isTrue,
          reason: 'آیکون فقط صفحهٔ تأیید را باز می‌کند');
      expect(body.contains('EntityDeletion.delete'), isFalse,
          reason: 'حذف مستقیم از آیکون ممنوع است');
      expect(body.contains("tooltip: 'حذف"), isTrue);
    });

    test('تأیید حذف: تیک آگاهی + تایپ کلمهٔ «حذف» + پرسش نهایی', () {
      final src = read('lib/core/widgets/entity_delete_sheet.dart');
      expect(src.contains("const String kDeleteConfirmWord = 'حذف'"), isTrue);
      expect(src.contains('برای فعال شدن دکمه، کلمهٔ'), isTrue);
      expect(src.contains('آیا مطمئن هستید؟'), isTrue);
      expect(src.contains('این عمل قابل بازگشت نیست'), isTrue);
      expect(src.contains('می‌دانم این اطلاعات برای همیشه پاک می‌شود'), isTrue);
      // دو حالت حذف، جدا از «غیرفعال/توقف»
      expect(src.contains('حذف کامل برای همیشه'), isTrue);
      expect(src.contains('به‌جای حذف'), isTrue);
      expect(src.contains('canDelete ? _askFinal : null'), isTrue,
          reason: 'دکمهٔ حذف تا تکمیل تأییدها غیرفعال باشد');
    });
  });
}
