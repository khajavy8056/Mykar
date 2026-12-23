import 'package:flutter/services.dart';

/// صداهای اختصاصی برنامه — هر رویداد صدای خودش را دارد و فقط پس از
/// موفقیت قطعی عملیات پخش می‌شود.
///
/// تصمیم محصول: صداها **همیشه فعال** هستند و در تنظیمات قابل خاموش‌کردن نیستند؛
/// بلندی صدا ۱۰۰٪ است و اگر گوشی در حالت بی‌صدا/لرزان باشد، به‌جای صدا یک
/// لرزش کوتاهِ اختصاصی همان رویداد اجرا می‌شود.
enum AppSound { checkin, checkout, income, expense, salary, success }

extension AppSoundName on AppSound {
  String get channelName => switch (this) {
        AppSound.checkin => 'checkin',
        AppSound.checkout => 'checkout',
        AppSound.income => 'income',
        AppSound.expense => 'expense',
        AppSound.salary => 'salary',
        AppSound.success => 'success',
      };

  String get label => switch (this) {
        AppSound.checkin => 'ثبت ورود کارکنان',
        AppSound.checkout => 'ثبت خروج کارکنان',
        AppSound.income => 'ثبت دریافتی',
        AppSound.expense => 'ثبت مخارج',
        AppSound.salary => 'پرداخت حقوق',
        AppSound.success => 'موفقیت عمومی',
      };
}

/// قاعدهٔ ثابت پخش: همیشه پخش می‌شود (حالت بی‌صدا در لایهٔ بومی به ویبره تبدیل می‌شود)
bool shouldPlaySound({required AppSound sound}) => true;

class AppSounds {
  AppSounds._();

  /// کانال بومی (عمومی است تا تست بتواند آن را mock کند)
  static const MethodChannel channel = MethodChannel('com.mykar.app/native');

  /// بلندی ثابت ۱۰۰٪ طبق تنظیم پیش‌فرض محصول
  static const double volume = 1.0;

  /// پخش صدا — فقط بعد از موفقیت واقعی عملیات فراخوانی شود.
  /// خروجی: آیا پخش (یا ویبره در حالت بی‌صدا) انجام شد.
  static Future<bool> play(AppSound sound) async {
    if (!shouldPlaySound(sound: sound)) return false;
    try {
      final played = await channel.invokeMethod<bool>('playSound', {
        'name': sound.channelName,
        'volume': volume,
      });
      return played ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> stop() async {
    try {
      await channel.invokeMethod('stopSounds');
    } catch (_) {}
  }

  /// سازگاری با نسخه‌های قبل: بارگذاری تنظیمات لازم نیست (صداها همیشه فعال‌اند)
  static Future<void> load() async {}
}
