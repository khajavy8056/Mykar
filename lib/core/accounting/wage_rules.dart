/// قاعدهٔ «تغییر نرخ دستمزد» — تصمیم محصول نسخهٔ ۱.۸
///
/// هر روز کاری همان لحظه که ثبت می‌شود قطعی است. اگر نرخ عوض شود، نرخ جدید
/// **از همان لحظه به بعد** در محاسبات استفاده می‌شود و هیچ روز گذشته‌ای
/// بازمحاسبه نمی‌شود. بنابراین «تاریخ اعتبار» نمی‌تواند به گذشته برگردد؛
/// اگر کاربر تاریخی قبل از امروز وارد کند، به امروز اصلاح می‌شود.
class WageRules {
  WageRules._();

  static const String clampMessage =
      'تاریخ اعتبار نمی‌تواند قبل از امروز باشد — نرخ جدید از امروز به بعد حساب می‌شود (گذشته تغییر نمی‌کند).';

  static DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

  /// تاریخ اعتبار مجاز: هرچه کاربر خواسته، اما نه قبل از امروز
  static DateTime effectiveFrom(DateTime requested, {DateTime? now}) {
    final today = _day(now ?? DateTime.now());
    final want = _day(requested);
    return want.isBefore(today) ? today : want;
  }

  /// آیا تاریخ درخواستی اصلاح شد؟
  static bool wasClamped(DateTime requested, {DateTime? now}) {
    final today = _day(now ?? DateTime.now());
    return _day(requested).isBefore(today);
  }

  /// کلید یک‌روزه برای ذخیره در دیتابیس (yyyy-MM-dd)
  static String dayKey(DateTime d) {
    final s = _day(d);
    return '${s.year.toString().padLeft(4, '0')}-${s.month.toString().padLeft(2, '0')}-${s.day.toString().padLeft(2, '0')}';
  }
}
