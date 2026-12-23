import 'package:flutter/services.dart';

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

/// مبلغ آمادهٔ نمایش در فیلد ورودی (مثلاً مقدار اولیهٔ ویرایش)
String moneyFieldText(Object? value) {
  if (value == null) return '';
  final text = value.toString();
  if (text.trim().isEmpty) return '';
  final digits = MoneyInputFormatter.digitsOnly(text);
  if (digits.isEmpty) return '';
  return MoneyInputFormatter.group(digits);
}
