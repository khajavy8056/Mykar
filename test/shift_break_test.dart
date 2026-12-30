import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mykar/core/database/app_database.dart';
import 'package:mykar/core/help/help_content.dart';
import 'package:mykar/core/utils/attendance_time.dart';
import 'package:mykar/features/attendance/group_checkout.dart';
import 'package:mykar/features/attendance/shift_pause.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// تست‌های «چند شیفت در یک روز» و «دکمهٔ ریز استراحت میان شیفت»
///
/// قاعده‌ها:
///  - فقط رکورد باز مانع ورود بعدی است؛ شیفت بستهٔ همان روز مانع نیست.
///  - استراحت شیفت را نمی‌بندد و از (خروج − ورود) کم می‌شود.
///  - استراحت فقط برای شیفت بازِ امروز فعال است.
void main() {
  Map<String, dynamic> row({
    String id = 'a1',
    String date = '2026-05-10T00:00:00.000',
    String? checkOut,
    String status = 'باز',
    int breakMinutes = 0,
    String? breakStartedAt,
  }) =>
      {
        'id': id,
        'employee_id': 'e1',
        'project_id': 'p1',
        'date': date,
        'check_in': '08:00',
        'check_out': checkOut,
        'break_minutes': breakMinutes,
        'break_started_at': breakStartedAt,
        'status': status,
        'type': 'حضور',
      };

  group('چند شیفت در یک روز', () {
    test('شیفت بسته مانع ثبت شیفت دوم نیست', () {
      // در فرم ورود فقط رکورد باز بررسی می‌شود؛ این تست قاعده را در کد تأیید می‌کند
      final src = File('lib/features/attendance/attendance_screen.dart').readAsStringSync();
      expect(src.contains("status = 'باز' OR check_out IS NULL OR check_out = ''"), isTrue);
      expect(src.contains('// چند شیفت در یک روز مجاز است — بررسی «تکرار همان روز» حذف شد.'), isTrue);
      expect(src.contains('duplicateSameDay'), isFalse);
    });

    test('شمارش شیفت‌های امروز در فهرست ثبت ورود نمایش داده می‌شود', () {
      final src = File('lib/features/attendance/attendance_screen.dart').readAsStringSync();
      expect(src.contains('_shiftCounts'), isTrue);
      expect(src.contains('شیفت'), isTrue);
      expect(src.contains('رکورد باز'), isTrue);
    });

    test('ثبت خروج گروهی هم چک «رکورد دیگر همان روز» ندارد', () {
      final src = File('lib/features/attendance/group_checkout.dart').readAsStringSync();
      expect(src.contains('در این تاریخ رکورد دیگری دارد'), isFalse);
      expect(src.contains('چند شیفت در یک روز مجاز است'), isTrue);
    });
  });

  group('استراحت شیفت — منطق خالص', () {
    test('شیفت باز و بسته', () {
      expect(ShiftBreak.isOpen(row()), isTrue);
      expect(ShiftBreak.isOpen(row(checkOut: '', status: 'باز')), isTrue);
      expect(ShiftBreak.isOpen(row(checkOut: '16:00', status: 'بسته')), isFalse);
    });

    test('فقط شیفت بازِ امروز «لایو» است', () {
      final now = DateTime(2026, 5, 10, 12);
      expect(ShiftBreak.isLive(row(), now: now), isTrue);
      expect(ShiftBreak.isLive(row(date: '2026-05-09T00:00:00.000'), now: now), isFalse);
      // شیفت گذشته/بسته هرگز لایو نیست
      expect(ShiftBreak.isLive(row(checkOut: '16:00', status: 'بسته'), now: now), isFalse);
    });

    test('مدت استراحت در جریان و جمع آن', () {
      final now = DateTime(2026, 5, 10, 12, 0);
      final paused = row(breakMinutes: 10, breakStartedAt: DateTime(2026, 5, 10, 11, 30).toIso8601String());
      expect(ShiftBreak.isPaused(paused), isTrue);
      expect(ShiftBreak.runningMinutes(paused, now: now), 30);
      expect(ShiftBreak.totalBreakMinutes(paused, now: now), 40);
      // استراحت منفی نمی‌شود (ساعت گوشی عقب رفته باشد)
      final future = row(breakStartedAt: DateTime(2026, 5, 10, 13).toIso8601String());
      expect(ShiftBreak.runningMinutes(future, now: now), 0);
    });

    test('استراحت در جریان فقط برای شیفت لایو در خروج گروهی لحاظ می‌شود', () {
      final now = DateTime(2026, 5, 10, 12, 0);
      final live = row(breakStartedAt: DateTime(2026, 5, 10, 11, 45).toIso8601String());
      expect(pausedMinutesOf(live, now: now), 15);
      final old = row(date: '2026-05-01T00:00:00.000', breakStartedAt: '2026-05-01T10:00:00.000');
      expect(pausedMinutesOf(old, now: now), 0);
    });
  });

  group('استراحت در محاسبهٔ کارکرد', () {
    test('کارکرد = خروج − ورود − استراحت', () {
      final att = row();
      final withBreak = AttendanceTime.windowFor(att,
          outHour: 16, outMinute: 0, breakMinutes: 45, dateOverride: DateTime(2026, 5, 10));
      expect(withBreak.minutes, 7 * 60 + 15);
      final without = AttendanceTime.windowFor(att,
          outHour: 16, outMinute: 0, breakMinutes: 0, dateOverride: DateTime(2026, 5, 10));
      expect(without.minutes, 8 * 60);
      expect(without.minutes - withBreak.minutes, 45);
    });

    test('خروج، استراحت در جریان را می‌بندد و کارکرد را کم می‌کند', () {
      final f = checkoutFieldsFor(
        record: row(checkOut: null),
        date: DateTime(2026, 5, 10),
        outHour: 16,
        outMinute: 0,
        breakMinutes: 60,
        dailyHours: 8,
        contractRate: 300000,
        updatedAt: DateTime(2026, 5, 10, 16),
      );
      expect(f['break_minutes'], 60);
      expect(f['break_started_at'], isNull);
      expect(f['work_minutes'], 7 * 60);
      expect(f['status'], 'بسته');
    });

    test('استراحت بیشتر از کارکرد، کارکرد منفی نمی‌سازد', () {
      final f = checkoutFieldsFor(
        record: row(),
        date: DateTime(2026, 5, 10),
        outHour: 9,
        outMinute: 0,
        breakMinutes: 90,
        dailyHours: 8,
        contractRate: 300000,
        updatedAt: DateTime(2026, 5, 10, 9),
      );
      expect(f['work_minutes'], 0);
      expect(f['overtime_minutes'], 0);
    });
  });

  group('دکمهٔ ریز استراحت در رابط کاربری', () {
    test('دکمه آیکونی و کوچک است، نه دکمهٔ بزرگ', () {
      final src = File('lib/features/attendance/shift_pause.dart').readAsStringSync();
      expect(src.contains('class ShiftPauseButton'), isTrue);
      expect(src.contains('Icon(icon, size: 16'), isTrue);
      expect(src.contains('Icons.pause_rounded'), isTrue);
      expect(src.contains('Icons.play_arrow_rounded'), isTrue);
      expect(src.contains('FilledButton'), isFalse, reason: 'نباید دکمهٔ بزرگ باشد');
      expect(src.contains('ElevatedButton'), isFalse);
    });

    test('کنار ثبت خروج در داشبورد، حضور و پروژه‌ها هست', () {
      for (final path in [
        'lib/features/dashboard/dashboard_screen.dart',
        'lib/features/attendance/attendance_screen.dart',
        'lib/features/projects/projects_screen.dart',
      ]) {
        final src = File(path).readAsStringSync();
        expect(src.contains('ShiftPauseButton'), isTrue, reason: '$path بدون دکمهٔ استراحت است');
      }
    });

    test('برای شیفت گذشته دکمه ساخته نمی‌شود (بدون خطا)', () {
      final src = File('lib/features/attendance/shift_pause.dart').readAsStringSync();
      expect(src.contains('if (!live) return const SizedBox.shrink();'), isTrue);
      expect(src.contains('استراحت فقط برای شیفت بازِ امروز قابل ثبت است'), isTrue);
    });

    test('فرم خروج جمع استراحت و راهنمای آن را نشان می‌دهد', () {
      final src = File('lib/features/attendance/attendance_screen.dart').readAsStringSync();
      expect(src.contains('ShiftBreak.totalBreakMinutes(widget.attendance)'), isTrue);
      expect(src.contains('شیفت در استراحت است'), isTrue);
      expect(src.contains('HelpBook.shiftBreak'), isTrue);
    });
  });

  group('راهنما و نسخه', () {
    test('راهنمای استراحت و چندشیفتی به‌روز است', () {
      expect(HelpBook.shiftBreak.points.any((p) => p.contains('استراحت')), isTrue);
      expect(HelpBook.shiftBreak.points.any((p) => p.contains('ادامه')), isTrue);
      expect(HelpBook.shiftBreak.points.any((p) => p.contains('کم می‌شود')), isTrue);
      expect(HelpBook.attendanceDate.points.any((p) => p.contains('چند شیفت')), isTrue);
      expect(HelpBook.attendanceDate.points.any((p) => p.contains('جلوگیری')), isFalse);
    });

    test('نسخهٔ دیتابیس و برنامه هماهنگ‌اند', () {
      expect(AppDatabase.dbVersion, 10);
      final pubspec = File('pubspec.yaml').readAsStringSync();
      expect(pubspec.contains('version: 1.15.10+20'), isTrue);
      final notes = File('docs/RELEASE_NOTES.md').readAsStringSync();
      expect(notes.contains('نسخهٔ ۱.۱۵.۱۰'), isTrue);
      final changelog = File('docs/CHANGELOG.md').readAsStringSync();
      expect(changelog.contains('۱.۱۵.۶'), isTrue);
      expect(changelog.contains('استراحت'), isTrue);
    });
  });

  group('ذخیره‌سازی واقعی روی SQLite', () {
    late Database db;
    late Directory tmp;
    var counter = 0;

    setUpAll(() {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    });

    setUp(() async {
      tmp = await Directory.systemTemp.createTemp('mykar_break_test');
      final path = '${tmp.path}/db-${DateTime.now().microsecondsSinceEpoch}-${counter++}.db';
      db = await databaseFactoryFfi.openDatabase(path);
      await db.execute('PRAGMA foreign_keys = ON');
      await AppDatabase.createSchemaForTests(db);
      AppDatabase.attachDatabaseForTests(db);
      await AppDatabase.insert('employees', {
        'id': 'e1',
        'first_name': 'سارا',
        'last_name': 'احمدی',
        'wage_type': 'روزمزد',
        'wage_rate': 300000,
        'daily_hours': 8,
        'created_at': '2026-05-10T00:00:00.000',
        'updated_at': '2026-05-10T00:00:00.000',
      });
      await AppDatabase.insert('attendance', {
        'id': 'a1',
        'employee_id': 'e1',
        'project_id': null,
        'date': '2026-05-10T00:00:00.000',
        'check_in': '08:00',
        'work_minutes': 0,
        'overtime_minutes': 0,
        'type': 'حضور',
        'status': 'باز',
        'break_minutes': 0,
        'created_at': '2026-05-10T08:00:00.000',
        'updated_at': '2026-05-10T08:00:00.000',
      });
    });

    tearDown(() async {
      AppDatabase.detachDatabaseForTests();
      await db.close();
      if (await tmp.exists()) await tmp.delete(recursive: true);
    });

    Future<Map<String, dynamic>> read([String id = 'a1']) async {
      final rows = await AppDatabase.query('attendance');
      return rows.firstWhere((r) => r['id'] == id);
    }

    test('شروع استراحت فقط زمان شروع را ذخیره می‌کند و شیفت باز می‌ماند', () async {
      final at = DateTime(2026, 5, 10, 10, 0);
      await ShiftBreak.pause('a1', at: at);
      final r = await read();
      expect(ShiftBreak.isPaused(r), isTrue);
      expect(ShiftBreak.isOpen(r), isTrue, reason: 'شیفت نباید بسته شود');
      expect(r['check_out'], isNull);
      expect(DateTime.parse(r['break_started_at'] as String), at);
    });

    test('پایان استراحت مدت را به جمع استراحت اضافه و شروع را پاک می‌کند', () async {
      await ShiftBreak.pause('a1', at: DateTime(2026, 5, 10, 10, 0));
      final paused = await read();
      final added = await ShiftBreak.resume(paused, at: DateTime(2026, 5, 10, 10, 25));
      expect(added, 25);
      final after = await read();
      expect(after['break_minutes'], 25);
      expect(ShiftBreak.isPaused(after), isFalse);
      expect(ShiftBreak.isOpen(after), isTrue);

      // استراحت دوم روی همان شیفت جمع می‌شود
      await ShiftBreak.pause('a1', at: DateTime(2026, 5, 10, 13, 0));
      await ShiftBreak.resume(await read(), at: DateTime(2026, 5, 10, 13, 15));
      expect((await read())['break_minutes'], 40);
    });

    test('شیفت‌های چندگانهٔ یک روز هر کدام استراحت خودشان را دارند', () async {
      await ShiftBreak.pause('a1', at: DateTime(2026, 5, 10, 10, 0));
      await ShiftBreak.resume(await read(), at: DateTime(2026, 5, 10, 10, 30));
      // خروج شیفت اول
      await AppDatabase.update('attendance', {
        'check_out': '16:00',
        'status': 'بسته',
        'work_minutes': 450,
        'updated_at': '2026-05-10T16:00:00.000',
      }, where: 'id = ?', whereArgs: ['a1']);
      // شیفت دوم همان روز در همان پروژه
      await AppDatabase.insert('attendance', {
        'id': 'a2',
        'employee_id': 'e1',
        'project_id': null,
        'date': '2026-05-10T00:00:00.000',
        'check_in': '17:00',
        'work_minutes': 0,
        'overtime_minutes': 0,
        'type': 'حضور',
        'status': 'باز',
        'break_minutes': 0,
        'created_at': '2026-05-10T17:00:00.000',
        'updated_at': '2026-05-10T17:00:00.000',
      });
      final rows = await AppDatabase.query('attendance');
      expect(rows.length, 2);
      final first = rows.firstWhere((r) => r['id'] == 'a1');
      final second = rows.firstWhere((r) => r['id'] == 'a2');
      expect(first['break_minutes'], 30);
      expect(ShiftBreak.isOpen(first), isFalse);
      expect(second['break_minutes'], 0);
      expect(ShiftBreak.isOpen(second), isTrue);
    });
  });
}
