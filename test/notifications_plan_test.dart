import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mykar/core/notifications/local_notifications.dart';
import 'package:mykar/core/notifications/notification_plan.dart';

/// اعلان‌ها باید **ریشه‌ای** کار کنند: هم در برنامهٔ باز، هم بسته.
/// این تست منطق زمان‌بندی و سیم‌کشی سیستم‌عامل را نگه می‌دارد.
void main() {
  final now = DateTime(2026, 6, 10, 8, 0); // ۱۰ خرداد ۰۸:۰۰

  Map<String, String> settings({bool enabled = true, bool sound = true}) => {
        'enabled': enabled ? '1' : '0',
        'sound': sound ? '1' : '0',
        'notif_cat_system': '1',
        'notif_cat_finance': '1',
        'notif_cat_project': '1',
        'notif_cat_attendance': '1',
        'notif_cat_inventory': '1',
        'notif_cat_tool': '1',
      };

  group('شناسهٔ پایدار', () {
    test('همیشه یک عدد ثابت برای یک کلید می‌دهد', () {
      expect(stableNoticeId('cheque:c1:1'), stableNoticeId('cheque:c1:1'));
      expect(stableNoticeId('cheque:c1:1'), isNot(stableNoticeId('cheque:c1:3')));
      expect(stableNoticeId('x') >= 0, isTrue);
    });
  });

  group('چک‌ها', () {
    test('۳ روز قبل، ۱ روز قبل و روز سررسید، ساعت ۹ صبح', () {
      final plan = planNotifications(
        cheques: [
          {
            'id': 'c1',
            'direction': 'دریافتی',
            'cheque_number': '123456',
            'amount': 25000000,
            'due_date': '2026-06-20',
            'issuer_name': 'آقای رضایی',
            'status': 'در جریان',
          }
        ],
        tasks: const [],
        attendance: const [],
        settings: settings(),
        employeeNames: const {},
        now: now,
      );
      final cheque = plan.where((n) => n.payload == 'cheques').toList();
      expect(cheque.length, 3);
      expect(cheque.map((n) => '${n.when.month}-${n.when.day}'), containsAll(['6-17', '6-19', '6-20']));
      expect(cheque.every((n) => n.when.hour == 9), isTrue);
      expect(cheque.any((n) => n.title.contains('امروز سررسید')), isTrue);
      expect(cheque.first.body.contains('رضایی'), isTrue);
    });

    test('چک تسویه‌شده یا سررسید گذشته یادآوری ندارد', () {
      final plan = planNotifications(
        cheques: [
          {'id': 'c1', 'amount': 1, 'due_date': '2026-06-01', 'status': 'در جریان'},
          {'id': 'c2', 'amount': 1, 'due_date': '2026-06-25', 'status': 'تسویه‌شده'},
        ],
        tasks: const [],
        attendance: const [],
        settings: settings(),
        employeeNames: const {},
        now: now,
      );
      expect(plan.where((n) => n.payload == 'cheques'), isEmpty);
    });
  });

  group('وظیفه‌ها', () {
    test('یک روز قبل و روز سررسید یادآوری می‌شود', () {
      final plan = planNotifications(
        cheques: const [],
        tasks: [
          {'id': 't1', 'title': 'تحویل پنل‌ها', 'due_date': '2026-06-12', 'status': 'در حال انجام'},
          {'id': 't2', 'title': 'کار تمام‌شده', 'due_date': '2026-06-12', 'status': 'انجام‌شده'},
        ],
        attendance: const [],
        settings: settings(),
        employeeNames: const {},
        now: now,
      );
      final taskNotices = plan.where((n) => n.payload == 'tasks').toList();
      expect(taskNotices.length, 2);
      expect(taskNotices.any((n) => n.body.contains('پنل‌ها')), isTrue);
      expect(taskNotices.any((n) => n.body.contains('تمام‌شده')), isFalse);
    });
  });

  group('حضور باز', () {
    test('نیم‌ساعت بعد از پایان شیفت استاندارد یادآوری می‌شود', () {
      final plan = planNotifications(
        cheques: const [],
        tasks: const [],
        attendance: [
          {
            'id': 'a1',
            'employee_id': 'e1',
            'date': '2026-06-10',
            'check_in': '08:00',
            'check_out': null,
            'status': 'باز',
          }
        ],
        settings: settings(),
        employeeNames: const {'e1': 'علی محمدی'},
        now: now,
      );
      final att = plan.where((n) => n.payload == 'attendance').toList();
      expect(att.length, 1);
      expect(att.first.when, DateTime(2026, 6, 10, 16, 30));
      expect(att.first.body.contains('علی محمدی'), isTrue);
    });
  });

  group('خلاصهٔ روزانه و ترتیب', () {
    test('خلاصهٔ روزانه تکرارشونده است و آیتم‌ها زمان‌مرتب‌اند', () {
      final plan = planNotifications(
        cheques: [
          {'id': 'c1', 'amount': 1000, 'due_date': '2026-06-30', 'status': 'در جریان'},
        ],
        tasks: const [],
        attendance: const [],
        settings: settings(),
        employeeNames: const {},
        now: now,
      );
      expect(plan.any((n) => n.repeatDaily && n.payload == 'notifications'), isTrue);
      for (var i = 1; i < plan.length; i++) {
        expect(plan[i].when.isBefore(plan[i - 1].when), isFalse);
      }
    });

    test('حداکثر تعداد آیتم‌ها رعایت می‌شود', () {
      final cheques = List.generate(40, (i) => {
            'id': 'c$i',
            'amount': 1000 + i,
            'due_date': '2026-06-${(11 + i % 15).toString().padLeft(2, '0')}',
            'status': 'در جریان',
          });
      final plan = planNotifications(
        cheques: cheques,
        tasks: const [],
        attendance: const [],
        settings: settings(),
        employeeNames: const {},
        now: now,
        maxItems: 5,
      );
      expect(plan.length, 5);
    });

    test('دستهٔ خاموش، اعلان نمی‌سازد', () {
      final plan = planNotifications(
        cheques: [
          {'id': 'c1', 'amount': 1, 'due_date': '2026-06-20', 'status': 'در جریان'},
        ],
        tasks: const [],
        attendance: const [],
        settings: {
          'notif_cat_finance': '0',
          'notif_cat_system': '0',
          'notif_cat_project': '0',
          'notif_cat_attendance': '0',
        },
        employeeNames: const {},
        now: now,
      );
      expect(plan, isEmpty);
    });

    test('اعلان‌های خاموش یعنی هیچ زمان‌بندی‌ای ساخته نشود', () {
      final plan = planNotifications(
        cheques: [
          {'id': 'c1', 'amount': 1, 'due_date': '2026-06-20', 'status': 'در جریان'},
        ],
        tasks: const [],
        attendance: const [],
        settings: settings(enabled: false),
        employeeNames: const {},
        now: now,
      );
      expect(plan, isEmpty);
    });
  });

  group('سیم‌کشی سیستم‌عامل و برنامه', () {
    String read(String p) => File(p).readAsStringSync();

    test('کانال اختصاصی با صدای خودش ساخته می‌شود', () {
      expect(LocalNotifications.soundChannelId.isNotEmpty, isTrue);
      final src = read('lib/core/notifications/local_notifications.dart');
      expect(src.contains('createNotificationChannel'), isTrue);
      expect(src.contains('RawResourceAndroidNotificationSound'), isTrue);
      expect(src.contains("soundRawName = 'mykar_chime'"), isTrue);
      expect(File('android/app/src/main/res/raw/mykar_chime.wav').existsSync(), isTrue);
    });

    test('manifest مجوز اعلان/بوت و receiverهای زمان‌بندی را دارد', () {
      final manifest = read('android/app/src/main/AndroidManifest.xml');
      expect(manifest.contains('android.permission.POST_NOTIFICATIONS'), isTrue);
      expect(manifest.contains('android.permission.RECEIVE_BOOT_COMPLETED'), isTrue);
      expect(manifest.contains('ScheduledNotificationReceiver'), isTrue);
      expect(manifest.contains('ScheduledNotificationBootReceiver'), isTrue);
    });

    test('هنگام شروع برنامه و بازگشت از پس‌زمینه همگام می‌شود', () {
      final main = read('lib/main.dart');
      expect(main.contains('NotificationBootstrap.refresh'), isTrue);
      expect(main.contains('requestPermission: true'), isTrue);
      final shell = read('lib/features/shell/main_shell.dart');
      expect(shell.contains('NotificationBootstrap.refresh'), isTrue);
      expect(shell.contains('Timer.periodic'), isTrue);
    });

    test('اعلان تازه همان لحظه در سیستم‌عامل با صدا نمایش داده می‌شود', () {
      final engine = read('lib/core/notifications/notification_engine.dart');
      expect(engine.contains('LocalNotifications.show'), isTrue);
      expect(engine.contains("'sound'"), isTrue);
      final bootstrap = read('lib/core/notifications/notification_bootstrap.dart');
      expect(bootstrap.contains('LocalNotifications.zoned'), isTrue);
      expect(bootstrap.contains('NotificationEngine.sync'), isTrue);
    });

    test('تنظیمات: صدا تنظیم جدا ندارد و اعلان آزمایشی وجود دارد', () {
      final src = read('lib/features/settings/settings_screen.dart');
      expect(src.contains('اعلان آزمایشی'), isTrue);
      // تصمیم محصول: صدای اعلان پیش‌فرض و غیرقابل تنظیم است
      expect(src.contains('صدای اعلان‌ها'), isFalse);
      expect(src.contains('NotificationEngine.setSound'), isFalse);
      final bootstrap = read('lib/core/notifications/notification_bootstrap.dart');
      expect(bootstrap.contains('setSoundEnabled(true)'), isTrue);
    });

    test('صدای اعلان با usage=alarm می‌آید و کانال‌های بی‌صدای قبلی پاک می‌شوند', () {
      final src = read('lib/core/notifications/local_notifications.dart');
      expect(src.contains("soundChannelId = 'mykar_alerts_sound_v4'"), isTrue);
      expect(src.contains('AudioAttributesUsage.alarm'), isTrue);
      expect(src.contains('deleteNotificationChannel'), isTrue);
      expect(src.contains('prepareAlertChannel'), isTrue);
      final k = read('android/app/src/main/kotlin/com/mykar/app/MainActivity.kt');
      expect(k.contains('USAGE_ALARM'), isTrue);
      expect(k.contains('mykar_alerts_sound_v4'), isTrue);
    });
  });
}
