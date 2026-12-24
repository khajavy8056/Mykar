import 'package:flutter/material.dart' show TimeOfDay;
import 'package:intl/intl.dart';
import 'package:shamsi_date/shamsi_date.dart';

/// ابزارهای فارسی‌سازی: اعداد، تاریخ شمسی، مبلغ تومان
class PersianUtils {
  static const List<String> _faDigits = ['۰', '۱', '۲', '۳', '۴', '۵', '۶', '۷', '۸', '۹'];

  static String toFa(String input) {
    return input.replaceAllMapped(RegExp(r'[0-9]'), (m) => _faDigits[int.parse(m.group(0)!)]);
  }

  static String toFaNum(num n) => toFa(n.toString());

  /// تبدیل ارقام فارسی/عربی به لاتین — برای ذخیره و محاسبه یکسان
  static String toEnDigits(String input) {
    var out = input.replaceAllMapped(RegExp(r'[۰-۹]'), (m) => '${_faDigits.indexOf(m.group(0)!)}');
    out = out.replaceAllMapped(RegExp(r'[٠-٩]'), (m) => '${m.group(0)!.codeUnitAt(0) - 0x0660}');
    return out;
  }

  /// ساعت به قالب ماشینی `HH:mm` (لاتین) — همین قالب در دیتابیس ذخیره می‌شود
  static String formatTimeRaw(DateTime date) {
    final time = TimeOfDay.fromDateTime(date);
    return '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
  }

  /// تبدیل رشته ساعت (HH:mm یا ISO) به دقیقه از نیمه‌شب — تحمل ارقام فارسی
  static int? parseMinutes(String? raw) {
    if (raw == null) return null;
    final value = toEnDigits(raw.trim());
    if (value.isEmpty) return null;
    if (value.contains('T')) {
      final iso = DateTime.tryParse(value);
      if (iso != null) return iso.hour * 60 + iso.minute;
    }
    final parts = value.split(':');
    if (parts.length < 2) return null;
    final h = int.tryParse(parts[0].trim());
    final m = int.tryParse(parts[1].trim());
    if (h == null || m == null) return null;
    return h * 60 + m;
  }

  /// نمایش ساعت برای کاربر (ارقام فارسی)
  static String timeText(String? raw) {
    final minutes = parseMinutes(raw);
    if (minutes == null) return (raw ?? '').isEmpty ? '-' : raw!;
    return toFa('${(minutes ~/ 60).toString().padLeft(2, '0')}:${(minutes % 60).toString().padLeft(2, '0')}');
  }

  static String formatMoney(num amount) {
    final f = NumberFormat('#,###');
    return toFa(f.format(amount));
  }

  static String formatMoneyToman(num amount) => '${formatMoney(amount)} تومان';

  static String formatDate(DateTime date) {
    final jalali = Jalali.fromDateTime(date);
    return toFa('${jalali.year}/${jalali.month.toString().padLeft(2, '0')}/${jalali.day.toString().padLeft(2, '0')}');
  }

  static String formatDateTime(DateTime date) {
    final time = TimeOfDay.fromDateTime(date);
    return '${formatDate(date)} — ${toFa('${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}')}';
  }

  static String formatTime(DateTime date) {
    final time = TimeOfDay.fromDateTime(date);
    return toFa('${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}');
  }

  /// ساعت و دقیقهٔ انتخابی کاربر (TimeOfDay) با ارقام فارسی — مثل «۱۴:۳۲»
  static String formatClock(TimeOfDay time) =>
      toFa('${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}');

  /// ساعت و دقیقه از رشتهٔ ذخیره‌شده (``HH:mm`` یا ISO) — بدون ثانیه
  static String clockText(String? raw) => timeText(raw);

  static String todayJalali() => formatDate(DateTime.now());

  static DateTime parseJalali(String input) {
    // ورودی مثل ۱۴۰۵/۰۹/۲۸ یا 1405/09/28
    final en = input.replaceAllMapped(RegExp(r'[۰-۹]'), (m) => _faDigits.indexOf(m.group(0)!).toString());
    final parts = en.split(RegExp(r'[/\-]'));
    if (parts.length != 3) throw FormatException('فرمت تاریخ نامعتبر است: $input');
    final y = int.parse(parts[0].trim());
    final m = int.parse(parts[1].trim());
    final d = int.parse(parts[2].trim());
    return Jalali(y, m, d).toDateTime();
  }

  /// آیا متن ورودی یک تاریخ شمسی معتبر است؟ (مثل ۱۴۰۵/۱۰/۰۲)
  ///
  /// با تبدیل رفت‌وبرگشت بررسی می‌شود تا ماه ۱۳ یا روز ۳۲ به‌جای تبدیل بی‌صدا
  /// به تاریخ دیگری، نامعتبر اعلام شود.
  static bool isValidJalali(String? input) {
    if (input == null) return false;
    final parts = toEnDigits(input.trim()).replaceAll('-', '/').split('/');
    if (parts.length != 3) return false;
    final typed = parts.map(int.tryParse).toList();
    if (typed.any((v) => v == null)) return false;
    try {
      final d = parseJalali(input);
      final round = toEnDigits(formatDate(d)).split('/').map(int.tryParse).toList();
      return round.length == 3 && round[0] == typed[0] && round[1] == typed[1] && round[2] == typed[2];
    } catch (_) {
      return false;
    }
  }

  /// تاریخ شمسی ورودی را به «YYYY-MM-DD» میلادی تبدیل می‌کند و در صورت
  /// نامعتبر بودن، به‌جای پرتاب استثنا `null` برمی‌گرداند.
  static String? parseJalaliSafe(String? input) {
    if (input == null || input.trim().isEmpty) return null;
    try {
      final d = parseJalali(input);
      return '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
    } catch (_) {
      return null;
    }
  }

  static String relativeTime(DateTime date) {
    final diff = DateTime.now().difference(date);
    if (diff.inMinutes < 1) return 'همین الان';
    if (diff.inMinutes < 60) return '${toFaNum(diff.inMinutes)} دقیقه پیش';
    if (diff.inHours < 24) return '${toFaNum(diff.inHours)} ساعت پیش';
    if (diff.inDays < 30) return '${toFaNum(diff.inDays)} روز پیش';
    return formatDate(date);
  }

  static String durationText(Duration d) {
    final h = d.inHours;
    final m = d.inMinutes % 60;
    if (h == 0) return '${toFaNum(m)} دقیقه';
    if (m == 0) return '${toFaNum(h)} ساعت';
    return '${toFaNum(h)} ساعت و ${toFaNum(m)} دقیقه';
  }

  static String percentText(double v) => '${toFaNum(v.round())}٪';

  static String numberWithUnit(num n, String unit) => '${formatMoney(n)} $unit';
}
