import 'package:flutter/services.dart';

import 'persian_utils.dart';

/// بزرگ‌ترین مبلغ مجاز (۱۰ تریلیون تومان) — جلوی سرریز عددی و اشتباه تایپی را می‌گیرد
const int kMaxMoney = 9999999999999;

/// قالب‌بندی مبلغ در حین تایپ: ارقام با جداکنندهٔ سه‌رقمی («٬») گروه می‌شوند.
///
/// - فقط رقم (لاتین/فارسی/عربی) پذیرفته می‌شود؛ کاراکترهای دیگر حذف می‌شوند.
/// - مکان‌نما همیشه در انتهای عدد قرار می‌گیرد تا هنگام تایپ به‌هم نریزد.
/// - خروجی برای همهٔ تجزیه‌کننده‌ها بی‌خطر است، چون آن‌ها ابتدا ارقام را جدا می‌کنند.
class MoneyInputFormatter extends TextInputFormatter {
  static const String separator = '٬';

  const MoneyInputFormatter();

  /// جداسازی سه‌رقمی یک رشتهٔ عددی (بدون تغییر نوع ارقام)
  static String group(String input) {
    final digits = input.replaceAll(RegExp(r'[^0-9۰-۹٠-٩]'), '');
    if (digits.isEmpty) return '';
    // حذف صفرهای ابتدایی اضافی (۰۱۲۳ → ۱۲۳) برای جلوگیری از عدد بی‌معنا
    var trimmed = digits.replaceFirst(RegExp(r'^[0۰٠]+(?=.)'), '');
    final buffer = StringBuffer();
    final len = trimmed.length;
    for (var i = 0; i < len; i++) {
      if (i > 0 && (len - i) % 3 == 0) buffer.write(separator);
      buffer.write(trimmed[i]);
    }
    return buffer.toString();
  }

  /// فقط ارقام (برای ذخیره در دیتابیس)
  static String digitsOnly(String input) => input.replaceAll(RegExp(r'[^0-9۰-۹٠-٩]'), '');

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final formatted = group(newValue.text);
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}

/// ارقام لاتینِ خالص از هر ورودی (فارسی/عربی/لاتین + جداکننده‌ها)
String digitsToAscii(String input) =>
    PersianUtils.toEnDigits(input).replaceAll(RegExp(r'[^0-9]'), '');

/// تبدیل امن «هر چیزی» به مبلغ صحیح.
///
/// قاعدهٔ طلایی: اگر ورودی نامعتبر باشد `null` برمی‌گردد و **هرگز** به‌صورت
/// پنهانی صفر نمی‌شود؛ فراخوان باید خودش تصمیم بگیرد (پیام خطا یا مقدار پیش‌فرض).
/// - ارقام فارسی (۱۲۳)، عربی (١٢٣) و لاتین (123) پشتیبانی می‌شوند.
/// - جداکننده‌های سه‌رقمی «٬» «,» «٫» و فاصله حذف می‌شوند.
/// - مقدار بزرگ‌تر از [kMaxMoney] نامعتبر است (جلوگیری از سرریز).
int? parseMoneyOrNull(Object? value) {
  if (value == null) return null;
  if (value is int) return value >= 0 && value <= kMaxMoney ? value : null;
  if (value is double) {
    if (!value.isFinite) return null;
    final rounded = value.round();
    return rounded >= 0 && rounded <= kMaxMoney ? rounded : null;
  }
  final raw = value.toString().trim();
  // مبلغ مالی منفی نداریم؛ علامت منفی نشانهٔ ورودی اشتباه است
  if (raw.startsWith('-') || raw.startsWith('−') || raw.startsWith('－')) return null;
  final digits = digitsToAscii(raw);
  if (digits.isEmpty) return null;
  // بیش از ۱۵ رقم قطعاً سرریز/اشتباه است
  if (digits.length > 15) return null;
  final parsed = int.tryParse(digits);
  if (parsed == null || parsed < 0 || parsed > kMaxMoney) return null;
  return parsed;
}

/// مثل [parseMoneyOrNull] ولی در صورت نامعتبر بودن، مقدار [fallback] می‌دهد.
/// برای فیلدهای اختیاری که خالی‌بودن‌شان معنی صفر دارد.
int parseMoney(Object? value, {int fallback = 0}) => parseMoneyOrNull(value) ?? fallback;

/// پیام خطای فارسی برای یک ورودی مبلغ (یا null اگر معتبر/خالی باشد)
String? moneyInputError(String? text) {
  if (text == null || text.trim().isEmpty) return null;
  return parseMoneyOrNull(text) == null ? 'مبلغ وارد‌شده معتبر نیست — فقط عدد بنویسید' : null;
}

/// مبلغ آمادهٔ نمایش در فیلد ورودی (مثلاً مقدار اولیهٔ ویرایش)
String moneyFieldText(Object? value) {
  if (value == null) return '';
  final text = value.toString();
  if (text.trim().isEmpty) return '';
  final digits = MoneyInputFormatter.digitsOnly(text);
  if (digits.isEmpty) return '';
  return MoneyInputFormatter.group(digits);
}
