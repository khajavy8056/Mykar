import '../utils/attendance_time.dart';

/// یک اعلان زمان‌بندی‌شده که سیستم‌عامل حتی وقتی برنامه بسته است آن را می‌آورد.
class ScheduledNotice {
  final int id;
  final DateTime when;
  final String title;
  final String body;
  final String? payload;
  final bool repeatDaily;

  const ScheduledNotice({
    required this.id,
    required this.when,
    required this.title,
    required this.body,
    this.payload,
    this.repeatDaily = false,
  });
}

/// شناسهٔ پایدار از یک رشته (تا زمان‌بندی دوباره، اعلان تکراری نسازد)
int stableNoticeId(String key) {
  var hash = 17;
  for (final unit in key.codeUnits) {
    hash = (hash * 31 + unit) & 0x3fffffff;
  }
  return hash;
}

/// ساخت فهرست یادآوری‌های آینده از دادهٔ واقعی — **تابع خالص** و قابل تست.
///
/// قاعده‌ها:
/// - چک‌های در جریان: ۳ روز قبل، ۱ روز قبل و روز سررسید، ساعت ۹ صبح
/// - وظیفه‌های باز: ۱ روز قبل و روز سررسید، ساعت ۹ صبح
/// - حضور باز: نیم‌ساعت بعد از پایان شیفت استاندارد، «ثبت خروج یادت نره»
/// - خلاصهٔ روزانه: هر روز ساعت ۹ صبح (تکرارشونده)
List<ScheduledNotice> planNotifications({
  required List<Map<String, dynamic>> cheques,
  required List<Map<String, dynamic>> tasks,
  required List<Map<String, dynamic>> attendance,
  required Map<String, String> settings,
  required Map<String, String> employeeNames,
  required DateTime now,
  int maxItems = 48,
}) {
  final out = <ScheduledNotice>[];
  if (settings['enabled'] == '0') return out;
  bool catOn(String key) => (settings['notif_cat_$key'] ?? '1') != '0';

  String money(int amount) {
    final s = amount.toString();
    final buf = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) buf.write('،');
      buf.write(s[i]);
    }
    return buf.toString();
  }

  DateTime atNine(DateTime day) => DateTime(day.year, day.month, day.day, 9);

  // ---------- ۱) خلاصهٔ روزانه ----------
  if (catOn('system')) {
    final today = DateTime(now.year, now.month, now.day, 9);
    final when = today.isAfter(now) ? today : today.add(const Duration(days: 1));
    out.add(ScheduledNotice(
      id: stableNoticeId('daily-summary'),
      when: when,
      title: 'کار من — خلاصهٔ امروز',
      body: 'چک‌ها، وظیفه‌ها، حضور باز و هشدارهای مالی امروز را ببینید.',
      payload: 'notifications',
      repeatDaily: true,
    ));
  }

  // ---------- ۲) چک‌ها ----------
  if (catOn('finance')) {
    for (final c in cheques) {
      final status = (c['status'] ?? '').toString();
      if (status == 'تسویه‌شده' || status == 'برگشتی' || status == 'وصول‌شده') continue;
      final due = DateTime.tryParse((c['due_date'] ?? '').toString());
      if (due == null) continue;
      final direction = (c['direction'] ?? '').toString().isEmpty ? 'چک' : (c['direction'] as String);
      final amount = (c['amount'] as int?) ?? 0;
      final party = ((c['issuer_name'] ?? c['receiver_name'] ?? '') as String).trim();
      final number = (c['cheque_number'] ?? '').toString();
      for (final offset in const [3, 1, 0]) {
        final day = DateTime(due.year, due.month, due.day).subtract(Duration(days: offset));
        final when = atNine(day);
        if (!when.isAfter(now)) continue;
        out.add(ScheduledNotice(
          id: stableNoticeId('cheque:${c['id']}:$offset'),
          when: when,
          title: offset == 0 ? 'چک امروز سررسید است' : 'چک نزدیک سررسید',
          body: '$direction ${money(amount)} تومان — سررسید ${_faDate(due)}'
              '${party.isEmpty ? '' : ' • $party'}${number.isEmpty ? '' : ' • شماره $number'}',
          payload: 'cheques',
        ));
      }
    }
  }

  // ---------- ۳) وظیفه‌ها ----------
  if (catOn('project')) {
    for (final t in tasks) {
      final status = (t['status'] ?? '').toString();
      if (status == 'انجام‌شده' || status == 'لغوشده') continue;
      final due = DateTime.tryParse((t['due_date'] ?? '').toString());
      if (due == null) continue;
      final title = (t['title'] ?? '').toString();
      for (final offset in const [1, 0]) {
        final day = DateTime(due.year, due.month, due.day).subtract(Duration(days: offset));
        final when = atNine(day);
        if (!when.isAfter(now)) continue;
        out.add(ScheduledNotice(
          id: stableNoticeId('task:${t['id']}:$offset'),
          when: when,
          title: offset == 0 ? 'وظیفهٔ امروز' : 'یادآوری وظیفهٔ فردا',
          body: '$title${offset == 0 ? ' — سررسید امروز' : ' — سررسید ${_faDate(due)}'}',
          payload: 'tasks',
        ));
      }
    }
  }

  // ---------- ۴) حضور باز ----------
  if (catOn('attendance')) {
    final todayKey = '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    for (final a in attendance) {
      final checkOut = (a['check_out'] ?? '').toString();
      if (checkOut.isNotEmpty) continue;
      final date = (a['date'] ?? '').toString();
      if (!date.startsWith(todayKey)) continue;
      final employeeId = (a['employee_id'] ?? '').toString();
      final name = employeeNames[employeeId] ?? 'کارمند';
      final shiftMinutes = 8 * 60;
      final start = AttendanceTime.startOf(a, fallback: now);
      final when = (start ?? now).add(Duration(minutes: shiftMinutes + 30));
      if (!when.isAfter(now)) continue;
      out.add(ScheduledNotice(
        id: stableNoticeId('att-open:${a['id']}'),
        when: when,
        title: 'ثبت خروج یادت نره',
        body: '$name هنوز خروج ثبت نکرده است — پایان شیفت گذشته.',
        payload: 'attendance',
      ));
    }
  }

  out.sort((a, b) => a.when.compareTo(b.when));
  return out.length <= maxItems ? out : out.sublist(0, maxItems);
}

String _faDate(DateTime d) {
  final y = d.year;
  final m = d.month.toString().padLeft(2, '0');
  final day = d.day.toString().padLeft(2, '0');
  return '$y-$m-$day';
}
