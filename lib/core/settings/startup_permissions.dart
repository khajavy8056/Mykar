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

  /// آیا اعلان‌های برنامه در تنظیمات گوشی روشن است؟
  static Future<bool> notificationsEnabled() async {
    try {
      final v = await _channel.invokeMethod<bool>('notificationsEnabled');
      return v ?? true;
    } catch (_) {
      return true;
    }
  }

  /// باز کردن صفحهٔ اعلان‌های همین برنامه در تنظیمات اندروید
  static Future<bool> openNotificationSettings() async {
    try {
      final v = await _channel.invokeMethod<bool>('openNotificationSettings');
      return v ?? false;
    } catch (_) {
      return false;
    }
  }

  /// باز کردن صفحهٔ معافیت باتری در تنظیمات اندروید
  static Future<bool> openBatterySettings() async {
    try {
      final v = await _channel.invokeMethod<bool>('openBatterySettings');
      return v ?? false;
    } catch (_) {
      return false;
    }
  }

  /// وضعیت هر دو اجازه + شمارهٔ نسخهٔ اندروید
  static Future<({bool notifications, bool battery, int sdk})> status() async {
    try {
      final m = await _channel.invokeMapMethod<String, dynamic>('permissionStatus');
      if (m == null) return (notifications: true, battery: true, sdk: 0);
      return (
        notifications: (m['notifications'] as bool?) ?? true,
        battery: (m['battery'] as bool?) ?? true,
        sdk: (m['sdk'] as int?) ?? 0,
      );
    } catch (_) {
      return (notifications: true, battery: true, sdk: 0);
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

/// پنجرهٔ ساده و فارسی اجازه‌ها — در نصب اول و از تنظیمات پشتیبان‌گیری باز می‌شود.
///
/// وقتی کاربر «اجازه می‌دهم» را بزند، نتیجهٔ واقعی (فعال/غیرفعال) همان‌جا نمایش
/// داده می‌شود و اگر اندروید پنجره را نشان نداده باشد، دکمهٔ مستقیم «تنظیمات»
/// باز می‌شود؛ قبلاً این دکمه هیچ بازخوردی نداشت و همین باعث سردرگمی بود.
Future<void> showStartupPermissionsDialog(BuildContext context, {bool firstRun = false}) async {
  final st = await StartupPermissions.status();
  var notifications = st.notifications;
  var battery = st.battery;
  var working = false;
  var message = '';
  if (!context.mounted) return;
  await showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (c) => StatefulBuilder(
      builder: (c, setLocal) => AlertDialog(
        icon: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: AppColors.primary.withOpacity(0.12), shape: BoxShape.circle),
          child: const Icon(Icons.shield_moon_outlined, color: AppColors.primary, size: 26),
        ),
        title: Text(firstRun ? 'دو اجازهٔ کوچک، یک خیال راحت' : 'اجازه‌های لازم برای خودکارسازی',
            textAlign: TextAlign.center, style: const TextStyle(fontSize: 14)),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text(
              'برای اینکه نسخهٔ پشتیبان هر روز خودش ساخته شود و یادآوری‌ها به شما برسد، اندروید دو اجازه می‌خواهد. '
              'هیچ‌کدام از این‌ها به اینترنت یا حریم خصوصی شما دسترسی اضافه نمی‌دهد.',
              style: TextStyle(fontSize: 11, height: 1.8),
            ),
            const SizedBox(height: 10),
            _row(c, Icons.notifications_active_outlined, 'اجازهٔ اعلان',
                'برای یادآوری ثبت خروج، کارهای عقب‌افتاده و نتیجهٔ پشتیبان‌گیری.'),
            _stateRow('وضعیت اعلان', notifications, c,
                onOpen: working ? null : () async => StartupPermissions.openNotificationSettings()),
            const SizedBox(height: 6),
            _row(c, Icons.battery_saver_outlined, 'معافیت از بهینه‌سازی باتری',
                'تا اندروید برنامه را در نیمه‌شب نبندد و بکاپ روزانه انجام شود.'),
            _stateRow('وضعیت باتری', battery, c,
                onOpen: working ? null : () async => StartupPermissions.openBatterySettings()),
            if (message.isNotEmpty) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(color: AppColors.warning.withOpacity(0.12), borderRadius: BorderRadius.circular(9)),
                child: Text(message, style: const TextStyle(fontSize: 10.5, height: 1.7)),
              ),
            ],
            if (working) ...[
              const SizedBox(height: 10),
              const Row(children: [
                SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2)),
                SizedBox(width: 8),
                Text('در حال گرفتن اجازه...', style: TextStyle(fontSize: 10.5)),
              ]),
            ],
          ]),
        ),
        actions: [
          TextButton(
            onPressed: working
                ? null
                : () async {
                    await StartupPermissions.markAsked();
                    if (c.mounted) Navigator.pop(c);
                  },
            child: const Text('بعداً', style: TextStyle(fontSize: 12)),
          ),
          FilledButton(
            onPressed: working
                ? null
                : () async {
                    setLocal(() {
                      working = true;
                      message = '';
                    });
                    await StartupPermissions.requestNotifications();
                    await StartupPermissions.requestBatteryExemption();
                    await StartupPermissions.markAsked();
                    final now = await StartupPermissions.status();
                    if (!c.mounted) return;
                    setLocal(() {
                      working = false;
                      notifications = now.notifications;
                      battery = now.battery;
                      message = (notifications && battery)
                          ? 'هر دو اجازه فعال است — پشتیبان‌گیری خودکار انجام می‌شود.'
                          : 'اندروید پنجرهٔ اجازه را نشان نداد یا رد شد. یکی‌یکی از دکمه‌های «تنظیمات» '
                              'کنار هر مورد استفاده کنید و کلید آن را روشن کنید؛ پس از بازگشت، وضعیت به‌روز می‌شود.';
                    });
                  },
            child: const Text('اجازه می‌دهم', style: TextStyle(fontSize: 12)),
          ),
        ],
      ),
    ),
  );
}

Widget _stateRow(String label, bool ok, BuildContext c, {VoidCallback? onOpen}) => Padding(
      padding: const EdgeInsets.only(bottom: 8, right: 24),
      child: Row(children: [
        Icon(ok ? Icons.check_circle : Icons.error_outline, size: 14, color: ok ? AppColors.success : AppColors.warning),
        const SizedBox(width: 5),
        Expanded(
          child: Text('$label: ${ok ? 'فعال' : 'غیرفعال'}',
              style: TextStyle(fontSize: 10.5, color: ok ? AppColors.success : AppColors.warning, fontWeight: FontWeight.bold)),
        ),
        TextButton(
          onPressed: onOpen,
          style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 6), minimumSize: const Size(0, 26)),
          child: const Text('تنظیمات', style: TextStyle(fontSize: 10.5)),
        ),
      ]),
    );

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
