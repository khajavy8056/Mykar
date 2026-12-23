/// تبدیل خطاهای فنی (دیتابیس/فایل/شبکه) به پیام فارسی کوتاه و قابل‌فهم.
///
/// قاعده: هرگز متن خام استثنا، نام جدول/ستون یا مسیر فایل به کاربر نشان داده نمی‌شود؛
/// جزئیات کامل فقط در `logAudit`/لاگ ذخیره می‌شود.
library;

String friendlyError(Object? error, {String? action}) {
  final raw = (error ?? '').toString();
  final lower = raw.toLowerCase();
  final what = action == null ? 'عملیات' : action;

  String prefix() => '$what انجام نشد';

  if (lower.contains('unique constraint') || lower.contains('unique')) {
    return '$what انجام نشد؛ این مورد قبلاً ثبت شده است. رکورد موجود را ویرایش کنید.';
  }
  if (lower.contains('foreign key') || lower.contains('constraint')) {
    return '$what انجام نشد؛ این مورد به داده‌های دیگر وابسته است و قابل حذف/تغییر نیست.';
  }
  if (lower.contains('no such table') || lower.contains('no such column') || lower.contains('has no column')) {
    return '$what انجام نشد؛ ساختار دیتابیس کامل نیست. یک‌بار بکاپ بگیرید و برنامه را ببندید و باز کنید.';
  }
  if (lower.contains('database is locked') || lower.contains('database_closed') || lower.contains('locked')) {
    return '$what انجام نشد؛ پایگاه داده مشغول است. چند ثانیه بعد دوباره تلاش کنید.';
  }
  if (lower.contains('disk') || lower.contains('no space') || lower.contains('enospc')) {
    return '$what انجام نشد؛ فضای ذخیره‌سازی کافی نیست. فضا را آزاد کنید و دوباره تلاش کنید.';
  }
  if (lower.contains('socket') || lower.contains('host') || lower.contains('network') ||
      lower.contains('timeout') || lower.contains('connection') || lower.contains('http')) {
    return '$what انجام نشد؛ اتصال اینترنت برقرار نیست یا سرور پاسخ نداد. اتصال را بررسی و دوباره تلاش کنید.';
  }
  if (lower.contains('permission') || lower.contains('access denied') || lower.contains('denied')) {
    return '$what انجام نشد؛ دسترسی لازم به فایل/حافظه وجود ندارد. اجازهٔ دسترسی را در تنظیمات اندروید فعال کنید.';
  }
  if (lower.contains('format') || lower.contains('parse') || lower.contains('invalid')) {
    return '$what انجام نشد؛ مقدار وارد‌شده معتبر نیست. ورودی‌ها را بررسی کنید.';
  }
  if (lower.contains('not found') || lower.contains('404') || lower.contains('missing')) {
    return '$what انجام نشد؛ مورد موردنظر پیدا نشد. ممکن است حذف شده باشد.';
  }
  return '${prefix()}؛ دوباره تلاش کنید. اگر تکرار شد، برنامه را ببندید و باز کنید.';
}
