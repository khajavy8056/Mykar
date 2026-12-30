import '../utils/persian_utils.dart';

/// گرد کردن مبالغ دستمزد کارکنان به نزدیک‌ترین ۵۰٬۰۰۰ تومان.
///
/// قاعدهٔ محصول: هیچ مبلغ دستمزدی «ریز» نباشد. هر مبلغ محاسبه‌شده برای یک شیفت
/// و همچنین مبلغ پیشنهادی/ثبت‌شدهٔ پرداخت به کارمند، به نزدیک‌ترین مضرب
/// [step] گرد می‌شود. در حالت نیمه (مثلاً ۱٬۲۲۵٬۰۰۰) به سمت بالا گرد می‌شود تا
/// کارمند ضرر نکند. این قاعده فقط برای پول کارکنان است؛ درآمد و هزینهٔ پروژه،
/// چک و سایر تراکنش‌ها دست‌نخورده می‌مانند.
class WageRounding {
  WageRounding._();

  /// گام گرد کردن: ۵۰ هزار تومان
  static const int step = 50000;

  /// متن فارسی گام، برای نمایش در توضیح‌ها
  static const String stepLabel = '۵۰٬۰۰۰ تومان';

  /// گرد کردن یک مبلغ به نزدیک‌ترین مضرب [step].
  ///
  /// صفر و مبالغ کوچک‌تر از نصف گام، صفر می‌شوند؛ مقادیر منفی با همان قاعده و
  /// به سمت دورتر از صفر گرد می‌شوند.
  static int round(int amount) {
    if (amount == 0) return 0;
    final sign = amount < 0 ? -1 : 1;
    final abs = amount.abs();
    final units = (abs + step ~/ 2) ~/ step;
    return sign * units * step;
  }

  /// تفاضل مبلغ گردشده با مبلغ دقیق (مثبت: به نفع کارمند، منفی: به نفع مجموعه)
  static int adjustment(int amount) => round(amount) - amount;

  /// آیا مبلغ همین حالا مضرب گام است؟
  static bool isRounded(int amount) => amount % step == 0;

  /// نشانهٔ گرد شدن برای نمایش در توضیح محاسبه، مثلاً «+۱۵٬۰۰۰ تومان»
  static String adjustmentLabel(int amount) {
    final diff = adjustment(amount);
    if (diff == 0) return 'بدون تغییر';
    final sign = diff > 0 ? '+' : '−';
    return '$sign${PersianUtils.formatMoneyToman(diff.abs())}';
  }
}
