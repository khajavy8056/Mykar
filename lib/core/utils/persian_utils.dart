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
    final jalali = Jalali.fromDateTime(date);
    final time = TimeOfDay.fromDateTime(date);
    return '${formatDate(date)} — ${toFa('${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}')}';
  }

  static String formatTime(DateTime date) {
    final time = TimeOfDay.fromDateTime(date);
    return toFa('${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}');
  }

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
