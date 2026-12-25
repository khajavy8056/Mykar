import 'dart:async';

import '../accounting/accounting_repository.dart';
import '../database/app_database.dart';
import '../utils/clock_service.dart';
import 'local_notifications.dart';
import 'notification_engine.dart';
import 'notification_plan.dart';

/// راه‌انداز اعلان‌ها: پلاگین را آماده می‌کند، اعلان‌های لازم را می‌سازد،
/// تازه‌ها را همان لحظه با صدا نشان می‌دهد و یادآوری‌های آینده را در سیستم‌عامل
/// زمان‌بندی می‌کند تا **وقتی برنامه بسته است** هم بیایند.
class NotificationBootstrap {
  static bool _running = false;
  static DateTime? _lastRun;

  /// آخرین وضعیت (برای نمایش در تنظیمات)
  static DateTime? get lastRun => _lastRun;
  static int scheduledCount = 0;

  /// همگام‌سازی اعلان‌ها + زمان‌بندی آینده
  ///
  /// [force] محدودیت «حداکثر یک‌بار در ۱۵ ثانیه» را دور می‌زند.
  /// [requestPermission] اجازهٔ اعلان را از کاربر می‌گیرد (فقط در شروع برنامه
  /// و از دکمهٔ تنظیمات).
  static Future<void> refresh({bool force = false, bool requestPermission = false}) async {
    if (_running) return;
    final now = DateTime.now();
    if (!force && _lastRun != null && now.difference(_lastRun!) < const Duration(seconds: 15)) return;
    _running = true;
    try {
      await LocalNotifications.init(requestPermission: requestPermission);
      final settings = await NotificationEngine.settings();
      // صدا همیشه روشن است؛ تنظیم جداگانه ندارد
      LocalNotifications.setSoundEnabled(true);

      if (settings['enabled'] == '0') {
        await LocalNotifications.cancelAll();
        scheduledCount = 0;
        _lastRun = DateTime.now();
        return;
      }

      // ۱) اعلان‌های تازه/به‌روز (خودِ sync اعلان فوری با صدا نشان می‌دهد)
      await NotificationEngine.sync();

      // ۲) یادآوری‌های آینده — سیستم‌عامل حتی با برنامهٔ بسته هم می‌آورد
      await _scheduleUpcoming(settings);
      _lastRun = DateTime.now();
    } catch (e) {
      await AppDatabase.logStartupError('NOTIFICATION_BOOTSTRAP: $e');
    } finally {
      _running = false;
    }
  }

  static Future<void> _scheduleUpcoming(Map<String, String> settings) async {
    final engine = await AccountingRepository.load();
    final cheques = await AppDatabase.query('cheques');
    final tasks = await AppDatabase.query('tasks');
    final attendance = await AppDatabase.query('attendance', orderBy: 'date DESC', limit: 100);
    final names = <String, String>{
      for (final e in engine.employees)
        (e['id'] as String): '${e['first_name'] ?? ''} ${e['last_name'] ?? ''}'.trim(),
    };
    final plan = planNotifications(
      cheques: cheques,
      tasks: tasks,
      attendance: attendance,
      settings: settings,
      employeeNames: names,
      now: ClockService.now(),
    );
    await LocalNotifications.cancelAll();
    if (plan.isEmpty) {
      scheduledCount = 0;
      return;
    }
    for (final n in plan) {
      await LocalNotifications.zoned(
        id: n.id,
        when: n.when,
        title: n.title,
        body: n.body,
        payload: n.payload,
        repeatDaily: n.repeatDaily,
      );
    }
    scheduledCount = plan.length;
  }

  /// آیا اعلان‌ها در گوشی اجازه دارند؟
  static Future<bool> systemEnabled() async {
    await LocalNotifications.init();
    return LocalNotifications.areEnabled();
  }
}
