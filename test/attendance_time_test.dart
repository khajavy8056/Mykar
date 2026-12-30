import 'package:flutter_test/flutter_test.dart';
import 'package:mykar/core/accounting/accounting_engine.dart';
import 'package:mykar/core/notifications/notification_engine.dart';
import 'package:mykar/core/utils/attendance_time.dart';
import 'package:mykar/core/utils/clock_service.dart';
import 'package:mykar/core/utils/persian_utils.dart';

/// تست‌های زمان حضور — سناریوی واقعی «۱۳ ساعت کارکرد در حالی که تازه وارد شده»
/// و همه ترکیب‌های مرزی: شیفت شبانه، رکورد روز قبل، ارقام فارسی، تفکیک اضافه‌کاری.

Map<String, dynamic> att({
  String? id,
  String date = '2026-12-23T00:00:00.000',
  String? checkIn = '13:28',
  String? checkOut,
  int work = 0,
  int overtime = 0,
  String status = 'باز',
  String type = 'حضور',
  String project = 'p1',
  String employee = 'e1',
}) =>
    {
      'id': id ?? 'a1',
      'employee_id': employee,
      'project_id': project,
      'date': date,
      'check_in': checkIn,
      'check_out': checkOut,
      'work_minutes': work,
      'overtime_minutes': overtime,
      'status': status,
      'type': type,
    };

Map<String, dynamic> emp({String type = 'روزمزد', int rate = 1800000, int overtime = 320000, int dailyHours = 8}) => {
      'id': 'e1',
      'first_name': 'حسین',
      'last_name': 'کجینی',
      'wage_type': type,
      'wage_rate': rate,
      'overtime_rate': overtime,
      'daily_hours': dailyHours,
      'status': 'فعال',
    };

AccountingEngine engine({List<Map<String, dynamic>> attendance = const [], int rate = 1800000}) => AccountingEngine(
      accounts: const [],
      transactions: const [],
      employees: [emp(rate: rate)],
      rates: const [],
      attendance: attendance,
      salaryPayments: const [],
      projects: const [],
      inventoryItems: const [],
      inventoryMovements: const [],
      tools: const [],
      toolEvents: const [],
    );

void main() {
  group('زمان سپری‌شده از لحظه ورود (باگ ۱۳ ساعت)', () {
    test('ورود ۱۳:۲۸ و ساعت ۱۳:۳۰ فقط ۲ دقیقه است', () {
      final a = att(checkIn: '13:28', date: '2026-12-23T00:00:00.000');
      final now = DateTime(2026, 12, 23, 13, 30);
      expect(AttendanceTime.elapsedMinutes(a, nowInput: now), 2);
    });

    test('ساعت ذخیره‌شده با ارقام فارسی هم درست خوانده می‌شود', () {
      final a = att(checkIn: '۱۳:۲۸');
      final now = DateTime(2026, 12, 23, 13, 30);
      expect(AttendanceTime.elapsedMinutes(a, nowInput: now), 2);
      expect(AttendanceTime.elapsedMinutes(a, nowInput: now), isNot(greaterThan(5)));
    });

    test('ورود ۰۷:۴۰ و ساعت ۱۳:۳۰ برابر ۵ ساعت و ۵۰ دقیقه است', () {
      final a = att(checkIn: '07:40');
      final now = DateTime(2026, 12, 23, 13, 30);
      expect(AttendanceTime.elapsedMinutes(a, nowInput: now), 5 * 60 + 50);
    });

    test('رکورد بازِ دیروز: ورود ۲۲:۰۰ دیروز تا ۰۱:۰۰ امروز = ۱۸۰ دقیقه', () {
      final a = att(date: '2026-12-22T00:00:00.000', checkIn: '22:00');
      final now = DateTime(2026, 12, 23, 1, 0);
      expect(AttendanceTime.elapsedMinutes(a, nowInput: now), 180);
    });

    test('ساعت گوشی عقب‌تر از ورود: منفی نمی‌شود', () {
      final a = att(checkIn: '14:00');
      final now = DateTime(2026, 12, 23, 13, 30);
      expect(AttendanceTime.elapsedMinutes(a, nowInput: now), 0);
    });

    test('ساعت ورود خالی یا نامعتبر → صفر (نه ساعت ساختگی)', () {
      expect(AttendanceTime.elapsedMinutes(att(checkIn: null), nowInput: DateTime(2026, 12, 23, 18)), 0);
      expect(AttendanceTime.elapsedMinutes(att(checkIn: '---'), nowInput: DateTime(2026, 12, 23, 18)), 0);
    });
  });

  group('کارکرد روزانه و شیفت شبانه', () {
    test('ورود ۰۸:۰۰ و خروج ۱۶:۰۰ با ۳۰ دقیقه استراحت = ۴۵۰ دقیقه', () {
      final start = DateTime(2026, 12, 23, 8, 0);
      final end = AttendanceTime.endOf(start: start, outHour: 16, outMinute: 0);
      expect(AttendanceTime.minutesBetween(start, end, breakMinutes: 30), 450);
    });

    test('شیفت شبانه: ورود ۲۳:۳۰ و خروج ۰۱:۰۰ = ۹۰ دقیقه', () {
      final a = att(checkIn: '23:30', date: '2026-12-23T00:00:00.000');
      final start = AttendanceTime.startOf(a)!;
      final end = AttendanceTime.endOf(start: start, outHour: 1, outMinute: 0);
      expect(end.day, 24); // روز بعد
      expect(AttendanceTime.minutesBetween(start, end), 90);
    });

    test('خروجی که هنگام ثبت از تاریخ ورود استفاده می‌کند', () {
      final a = att(checkIn: '23:30', date: '2026-12-22T00:00:00.000');
      final start = AttendanceTime.startOf(a)!;
      final outDate = DateTime(2026, 12, 23, 6, 0); // خروج صبح روز بعد
      final end = AttendanceTime.endOf(start: start, outHour: 0, outMinute: 30, outDate: outDate);
      expect(AttendanceTime.minutesBetween(start, end), 60);
    });

    test('استراحت بیشتر از کارکرد → صفر (نه منفی)', () {
      final start = DateTime(2026, 12, 23, 8, 0);
      final end = DateTime(2026, 12, 23, 8, 10);
      expect(AttendanceTime.minutesBetween(start, end, breakMinutes: 30), 0);
    });

    test('تفکیک کارکرد عادی و اضافه‌کاری', () {
      expect(AttendanceTime.split(minutes: 480, dailyHours: 8), (work: 480, overtime: 0));
      expect(AttendanceTime.split(minutes: 570, dailyHours: 8), (work: 480, overtime: 90));
      expect(AttendanceTime.split(minutes: 420, dailyHours: 7), (work: 420, overtime: 0));
      expect(AttendanceTime.split(minutes: 540, dailyHours: 7), (work: 420, overtime: 120));
      expect(AttendanceTime.split(minutes: 300, dailyHours: 0), (work: 300, overtime: 0)); // ساعت کاری صفر → ۸
    });

    test('تاریخ رکورد با ارقام فارسی هم خوانده می‌شود', () {
      final d = AttendanceTime.dateOf({'date': '۲۰۲۶-۱۲-۲۳T00:00:00.000'});
      expect(d.year, 2026);
      expect(d.month, 12);
      expect(d.day, 23);
    });
  });

  group('دستمزد روز به روز (روزمزد و ساعتی)', () {
    test('شش روز کار: ۵ روز ۸ ساعته و ۱ روز ۹.۵ ساعته', () {
      final rows = <Map<String, dynamic>>[];
      for (var i = 1; i <= 5; i++) {
        rows.add(att(
          id: 'd$i',
          date: '2026-12-0${i}T00:00:00.000',
          checkIn: '08:00',
          checkOut: '16:00',
          work: 480,
          overtime: 0,
          status: 'بسته',
        ));
      }
      rows.add(att(
        id: 'd6',
        date: '2026-12-06T00:00:00.000',
        checkIn: '08:00',
        checkOut: '17:30',
        work: 480,
        overtime: 90,
        status: 'بسته',
      ));
      final acc = engine(attendance: rows).employeeAccount('e1');
      // ۵ روز کامل + یک روز با ۹۰ دقیقه اضافه‌کاری (۳۲۰٫۰۰۰ در ساعت)
      // مبلغ آن روز ۲٬۲۸۰٬۰۰۰ است و به ۲٬۳۰۰٬۰۰۰ گرد می‌شود
      expect(acc.accrued, 5 * 1800000 + 2300000);
      expect(acc.paid, 0);
      expect(acc.balance, acc.accrued);
      expect(acc.rows.length, 6);
    });

    test('کارمند ساعتی: کارکرد × نرخ ساعت', () {
      final rows = [
        att(checkIn: '09:00', checkOut: '13:00', work: 240, status: 'بسته'),
      ];
      final acc = AccountingEngine(
        accounts: const [],
        transactions: const [],
        employees: [
          {'id': 'e1', 'first_name': 'مریم', 'last_name': 'رضایی', 'wage_type': 'ساعتی', 'wage_rate': 300000, 'overtime_rate': 0, 'daily_hours': 8, 'status': 'فعال'}
        ],
        rates: const [],
        attendance: rows,
        salaryPayments: const [],
        projects: const [],
        inventoryItems: const [],
        inventoryMovements: const [],
        tools: const [],
        toolEvents: const [],
      ).employeeAccount('e1');
      expect(acc.accrued, 4 * 300000);
    });

    test('روز غیبت دستمزد نمی‌سازد', () {
      final acc = engine(attendance: [
        att(type: 'غیبت', work: 0, status: 'بسته'),
        att(id: 'ok', work: 480, status: 'بسته'),
      ]).employeeAccount('e1');
      expect(acc.accrued, 1800000);
    });
  });

  group('اعلان رکورد باز بر پایه لحظه ورود', () {
    test('رکورد باز دیروز، اعلان با ساعت واقعی سپری‌شده', () {
      final e = engine(attendance: [
        att(date: '2026-12-22T00:00:00.000', checkIn: '08:00', checkOut: null, status: 'باز'),
      ]);
      final list = NotificationEngine.compute(
        accounting: e,
        cheques: const [],
        notificationsHistory: const [],
        settings: const {},
        nowInput: DateTime(2026, 12, 23, 9, 0),
      );
      final open = list.where((c) => c.ruleKey == 'ATT_OPEN').toList();
      expect(open, isNotEmpty);
      expect(open.first.body, contains('۲۵'));
    });

    test('ورود دو دقیقه پیش، هشدار معمولی است نه بحرانی', () {
      final e = engine(attendance: [
        att(checkIn: '08:58', checkOut: null, status: 'باز'),
      ]);
      final list = NotificationEngine.compute(
        accounting: e,
        cheques: const [],
        notificationsHistory: const [],
        settings: const {},
        nowInput: DateTime(2026, 12, 23, 9, 0),
      );
      final open = list.where((c) => c.ruleKey == 'ATT_OPEN').toList();
      expect(open, isNotEmpty);
      expect(open.first.severity, NotificationSeverity.warning);
      expect(open.first.body, isNot(contains('ساعت کارکرد')));
    });
  });

  group('ساعت قابل اعتماد', () {
    test('اختلاف ساعت اینترنت روی ساعت برنامه اعمال می‌شود', () {
      ClockService.debugSetOffset(const Duration(minutes: 12));
      final diff = ClockService.now().difference(DateTime.now()).inMinutes;
      expect(diff, inInclusiveRange(11, 13));
      ClockService.debugSetOffset(Duration.zero);
    });

    test('نمایش ساعت با ارقام فارسی و لاتین', () {
      expect(PersianUtils.timeText('07:40'), PersianUtils.toFa('07:40'));
      expect(PersianUtils.timeText('۱۳:۲۸'), PersianUtils.toFa('13:28'));
    });
  });
}
