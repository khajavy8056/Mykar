import 'dart:math';

/// اعتبارسنجی‌های مشترک ورودی‌ها و قواعد ضدتکرار.
///
/// این توابع «خالص» هستند تا مستقل از رابط کاربری و دیتابیس تست شوند؛
/// همان‌ها در فرم‌ها استفاده می‌شوند تا یک قاعده در همهٔ مسیرها یکسان اجرا شود.
class IntegrityRules {
  IntegrityRules._();

  /// سقف منطقی مبلغ (تومان) — جلوگیری از ورودی‌های غیرواقعی/تصادفی
  static const int maxAmount = 999999999999;

  /// پیام خطای مبلغ نامعتبر، یا null اگر مبلغ درست باشد
  static String? validateAmount(int amount) {
    if (amount <= 0) return 'مبلغ باید بزرگ‌تر از صفر باشد';
    if (amount > maxAmount) return 'مبلغ وارد شده غیرمنطقی است؛ مبلغ واقعی (تومان) را وارد کنید';
    return null;
  }

  /// تبدیل متن کاربر به مبلغ؛ ارقام فارسی/عربی و جداکننده‌ها پذیرفته می‌شوند
  static int parseAmount(String raw) {
    final en = raw
        .replaceAll('۰', '0')
        .replaceAll('۱', '1')
        .replaceAll('۲', '2')
        .replaceAll('۳', '3')
        .replaceAll('۴', '4')
        .replaceAll('۵', '5')
        .replaceAll('۶', '6')
        .replaceAll('۷', '7')
        .replaceAll('۸', '8')
        .replaceAll('۹', '9')
        .replaceAll('٠', '0')
        .replaceAll('١', '1')
        .replaceAll('٢', '2')
        .replaceAll('٣', '3')
        .replaceAll('٤', '4')
        .replaceAll('٥', '5')
        .replaceAll('٦', '6')
        .replaceAll('٧', '7')
        .replaceAll('٨', '8')
        .replaceAll('٩', '9');
    final digits = en.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) return 0;
    // جلوگیری از سرریز عدد بسیار بزرگ
    if (digits.length > 15) return maxAmount + 1;
    return int.tryParse(digits) ?? 0;
  }

  /// آیا دو تراکنش «مشابه» هستند (برای هشدار ثبت تکراری)؟
  static bool looksDuplicate({
    required int amount,
    required String? title,
    required String? date,
    required int? existingAmount,
    required String? existingTitle,
    required String? existingDate,
  }) {
    if (existingAmount == null) return false;
    if (existingAmount != amount) return false;
    final sameTitle = (existingTitle ?? '').trim() == (title ?? '').trim();
    final d1 = existingDate ?? '';
    final d2 = date ?? '';
    if (d2.isEmpty) return false;
    final sameDate = d1.substring(0, min(10, d1.length)) == d2.substring(0, min(10, d2.length));
    return sameTitle && sameDate;
  }

  /// دلیل رد شدن ثبت ورود یک نفر در ثبت گروهی (یا null اگر مجاز باشد)
  /// قانون چند-شیفتی: در یک روز می‌توان چند بار ورود/خروج ثبت کرد
  /// (شیفت صبح، عصر، شب). تنها چیزی که مانع ورود بعدی است، **رکورد باز**
  /// قبلی است؛ بعد از ثبت خروج، همان شخص آزاد است دوباره ورود بزند.
  static String? attendanceOpenBlockReason({required bool hasOpenRecord}) {
    if (hasOpenRecord) return 'رکورد باز — اول خروج ثبت کنید';
    return null;
  }

  /// (قاعدهٔ قدیمی — فقط برای سازگاری؛ دیگر برای «تکرار در همان روز» استفاده نمی‌شود)
  static String? attendanceBlockReason({
    required bool hasOpenRecord,
    required bool duplicateSameDay,
  }) {
    if (hasOpenRecord) return 'رکورد باز';
    if (duplicateSameDay) return 'قبلاً ثبت شده';
    return null;
  }

  /// حداقل/حداکثر زمان کارکرد معقول در یک رکورد (۲۴ ساعت منهای استراحت)
  static bool isPlausibleWorkMinutes(int minutes) => minutes > 0 && minutes <= 24 * 60;

  /// ساعت دقیقه‌ها را به «HH:mm» تبدیل می‌کند و مقادیر خارج از بازه را اصلاح می‌کند
  static String normalizeTime(int hour, int minute) {
    final h = ((hour % 24) + 24) % 24;
    final m = ((minute % 60) + 60) % 60;
    return '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}';
  }

  /// ساعت دقیقه‌های یک رشتهٔ «HH:mm» (اگر نامعتبر بود null)
  static (int, int)? parseTime(String? raw) {
    if (raw == null) return null;
    final m = RegExp(r'^(\d{1,2}):(\d{2})$').firstMatch(raw.trim());
    if (m == null) return null;
    final h = int.tryParse(m.group(1)!);
    final min = int.tryParse(m.group(2)!);
    if (h == null || min == null) return null;
    if (h > 23 || min > 59) return null;
    return (h, min);
  }

  /// جلوگیری از پرداخت حقوق بیشتر از مانده بدهی (مگر با تأیید صریح مازاد)
  static String? validateSalaryPayment(int amount, int balance, {bool allowAdvance = false}) {
    final base = validateAmount(amount);
    if (base != null) return base;
    if (!allowAdvance && balance > 0 && amount > balance) {
      return 'مبلغ از مانده بدهی این کارمند (${balance} تومان) بیشتر است؛ برای علی‌الحساب، گزینهٔ مازاد را تأیید کنید';
    }
    return null;
  }
}
