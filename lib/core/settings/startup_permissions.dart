import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../theme/app_colors.dart';

/// اجازه‌های لازم برای «پشتیبان‌گیری خودکار» و «یادآوری‌ها».
///
/// چون اندروید برای اجرای خودکار کارهای روزانه به دو اجازه نیاز دارد
/// (اعلان‌ها و معافیت از بهینه‌سازی باتری)، همین ابتدای نصب و در یک پنجرهٔ
/// ساده و فارسی از کاربر خواسته می‌شود.
class StartupPermissions {
  StartupPermissions._();

  static const MethodChannel _channel = MethodChannel('com.mykar.app/native');
  static const String _askedKey = 'startup_permissions_asked';

  static Future<void> requestNotifications() async {
    try {
      await _channel.invokeMethod('requestNotificationPermission');
    } catch (_) {}
  }

  static Future<void> requestBatteryExemption() async {
    try {
      await _channel.invokeMethod('requestIgnoreBatteryOptimizations');
    } catch (_) {}
  }

  static Future<bool> isBatteryExempt() async {
    try {
      final v = await _channel.invokeMethod<bool>('isIgnoringBatteryOptimizations');
      return v ?? true;
    } catch (_) {
      return true;
    }
  }

  static Future<bool> wasAsked() async {
    try {
      final p = await SharedPreferences.getInstance();
      return p.getBool(_askedKey) ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> markAsked() async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setBool(_askedKey, true);
    } catch (_) {}
  }
}

/// پنجرهٔ ساده و فارسی اجازه‌ها — در نصب اول و از تنظیمات پشتیبان‌گیری باز می‌شود
Future<void> showStartupPermissionsDialog(BuildContext context, {bool firstRun = false}) async {
  await showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (c) => AlertDialog(
      icon: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: AppColors.primary.withOpacity(0.12), shape: BoxShape.circle),
        child: const Icon(Icons.shield_moon_outlined, color: AppColors.primary, size: 26),
      ),
      title: Text(firstRun ? 'دو اجازهٔ کوچک، یک خیال راحت' : 'اجازه‌های لازم برای خودکارسازی',
          textAlign: TextAlign.center, style: const TextStyle(fontSize: 14)),
      content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text(
          'برای اینکه نسخهٔ پشتیبان هر روز خودش ساخته شود و یادآوری‌ها به شما برسد، اندروید دو اجازه می‌خواهد. '
          'هیچ‌کدام از این‌ها به اینترنت یا حریم خصوصی شما دسترسی اضافه نمی‌دهد.',
          style: TextStyle(fontSize: 11, height: 1.8),
        ),
        const SizedBox(height: 10),
        _row(c, Icons.notifications_active_outlined, 'اجازهٔ اعلان',
            'برای یادآوری ثبت خروج، کارهای عقب‌افتاده و نتیجهٔ پشتیبان‌گیری.'),
        _row(c, Icons.battery_saver_outlined, 'معافیت از بهینه‌سازی باتری',
            'تا اندروید برنامه را در نیمه‌شب نبندد و بکاپ روزانه انجام شود.'),
      ]),
      actions: [
        TextButton(
          onPressed: () async {
            await StartupPermissions.markAsked();
            if (c.mounted) Navigator.pop(c);
          },
          child: const Text('بعداً', style: TextStyle(fontSize: 12)),
        ),
        FilledButton(
          onPressed: () async {
            await StartupPermissions.requestNotifications();
            await StartupPermissions.requestBatteryExemption();
            await StartupPermissions.markAsked();
            if (c.mounted) Navigator.pop(c);
          },
          child: const Text('اجازه می‌دهم', style: TextStyle(fontSize: 12)),
        ),
      ],
    ),
  );
}

Widget _row(BuildContext c, IconData icon, String title, String body) => Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, size: 16, color: AppColors.secondary),
        const SizedBox(width: 8),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold)),
            Text(body, style: TextStyle(fontSize: 10.5, height: 1.6, color: AppColors.textMuted(Theme.of(c).brightness))),
          ]),
        ),
      ]),
    );
