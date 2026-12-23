import 'persian_utils.dart';

/// همه محاسبات زمانی حضور از این کلاس می‌گذرند تا هیچ‌جا
/// «فاصله با نیمه‌شب» به‌جای «فاصله با لحظه ورود» حساب نشود.
///
/// قاعده‌ها:
///  - لحظه شروع = تاریخ رکورد (qw) + ساعت ورود
///  - لحظه پایان = تاریخ خروج + ساعت خروج؛ اگر از شروع بزرگ‌تر نبود، یک روز بعد (شیفت شبانه)
///  - کارکرد = پایان − شروع − استراحت (هرگز منفی)
class AttendanceTime {
  /// تاریخ رکورد به‌صورت DateTime (بدون ساعت)؛ در صورت نبود، `fallback`
  static DateTime dateOf(Map<String, dynamic> a, {DateTime? fallback}) {
    final raw = (a['date'] as String?) ?? '';
    final parsed = DateTime.tryParse(PersianUtils.toEnDigits(raw));
    final base = parsed ?? fallback ?? DateTime.now();
    return DateTime(base.year, base.month, base.day);
  }

  /// لحظه دقیق ورود؛ اگر ساعت ورود نامعتبر باشد null
  static DateTime? startOf(Map<String, dynamic> a, {DateTime? fallback}) {
    final inMin = PersianUtils.parseMinutes(a['check_in'] as String?);
    if (inMin == null) return null;
    final d = dateOf(a, fallback: fallback);
    return DateTime(d.year, d.month, d.day, inMin ~/ 60, inMin % 60);
  }

  /// لحظه دقیق خروج: تاریخ مرجع = روزی که خروج ثبت می‌شود (پیش‌فرض: همان روز ورود)
  static DateTime endOf({
    required DateTime start,
    required int outHour,
    required int outMinute,
    DateTime? outDate,
  }) {
    final base = outDate ?? start;
    var end = DateTime(base.year, base.month, base.day, outHour, outMinute);
    if (!end.isAfter(start)) end = end.add(const Duration(days: 1));
    return end;
  }

  /// دقایق بین دو لحظه با کسر استراحت — هرگز منفی نمی‌شود
  static int minutesBetween(DateTime start, DateTime end, {int breakMinutes = 0}) {
    final raw = end.difference(start).inMinutes - breakMinutes;
    return raw < 0 ? 0 : raw;
  }

  /// دقایق سپری‌شده از لحظه ورود تا `now` (چندروزه و شیفت شبانه هم درست است)
  static int elapsedMinutes(Map<String, dynamic> a, {DateTime? nowInput, DateTime? fallbackDate}) {
    final start = startOf(a, fallback: fallbackDate);
    if (start == null) return 0;
    final now = nowInput ?? DateTime.now();
    final diff = now.difference(start).inMinutes;
    return diff < 0 ? 0 : diff;
  }

  /// تفکیک کارکرد عادی و اضافه‌کاری بر پایه ساعت کاری روزانه کارمند
  static ({int work, int overtime}) split({required int minutes, required int dailyHours}) {
    final hours = dailyHours <= 0 ? 8 : dailyHours;
    final standard = hours * 60;
    if (minutes <= standard) return (work: minutes, overtime: 0);
    return (work: standard, overtime: minutes - standard);
  }
}
