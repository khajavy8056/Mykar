import 'package:flutter/services.dart';

/// صداهای اختصاصی برنامه — هر رویداد صدای خودش را دارد و فقط پس از
/// موفقیت قطعی عملیات پخش می‌شود.
///
/// `alert` روی استریم «آلارم» پخش می‌شود؛ یعنی حتی وقتی گوشی بی‌صدا/لرزان است
/// هم صدای اختصاصی اعلان شنیده می‌شود.
///
/// تصمیم محصول: صداها **همیشه فعال** هستند و در تنظیمات قابل خاموش‌کردن نیستند؛
/// بلندی صدا ۱۰۰٪ است و اگر گوشی در حالت بی‌صدا/لرزان باشد، به‌جای صدا یک
/// لرزش کوتاهِ اختصاصی همان رویداد اجرا می‌شود.
enum AppSound { checkin, checkout, income, expense, salary, success, alert, welcome }

extension AppSoundName on AppSound {
  String get channelName => switch (this) {
        AppSound.checkin => 'checkin',
        AppSound.checkout => 'checkout',
        AppSound.income => 'income',
        AppSound.expense => 'expense',
        AppSound.salary => 'salary',
        AppSound.success => 'success',
        AppSound.alert => 'alert',
        AppSound.welcome => 'welcome',
      };

  String get label => switch (this) {
        AppSound.checkin => 'ثبت ورود کارکنان',
        AppSound.checkout => 'ثبت خروج کارکنان',
        AppSound.income => 'ثبت دریافتی',
        AppSound.expense => 'ثبت مخارج',
        AppSound.salary => 'پرداخت حقوق',
        AppSound.success => 'موفقیت عمومی',
        AppSound.alert => 'اعلان‌های برنامه',
        AppSound.welcome => 'خوش‌آمدگویی',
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

  /// آیا صدای خوش‌آمدگویی در همین اجرای برنامه پخش شده است؟
  static bool _welcomed = false;

  /// صدای کوتاه و نرم خوش‌آمدگویی — فقط یک‌بار در هر اجرای برنامه.
  /// تنظیمات ندارد و همیشه پخش می‌شود.
  static Future<void> welcome() async {
    if (_welcomed) return;
    _welcomed = true;
    await play(AppSound.welcome);
  }

  /// پخش صدا — فقط بعد از موفقیت واقعی عملیات فراخوانی شود.
  /// خروجی: آیا پخش (یا ویبره در حالت بی‌صدا) انجام شد.
  static Future<bool> play(AppSound sound) async {
    if (!shouldPlaySound(sound: sound)) return false;
    for (var attempt = 0; attempt < 2; attempt++) {
      try {
        final played = await channel.invokeMethod<bool>('playSound', {
          'name': sound.channelName,
          'volume': volume,
        });
        if (played == true) return true;
        // احتمال آماده‌نبودن نمونه در اجرای سرد: یک‌بار دیگر پیش‌گرم و تلاش
        await warmUp();
        await Future<void>.delayed(const Duration(milliseconds: 180));
      } catch (_) {
        return false;
      }
    }
    return false;
  }

  /// آماده‌سازی زودهنگام موتور صدا در لایهٔ بومی (تا اولین پخش از دست نرود)
  static Future<void> warmUp() async {
    try {
      await channel.invokeMethod('warmUpSounds');
    } catch (_) {}
  }

  static Future<void> stop() async {
    try {
      await channel.invokeMethod('stopSounds');
    } catch (_) {}
  }

  /// بارگذاری/گرم‌کردن صداها در شروع برنامه (صداها همیشه فعال‌اند؛ تنظیماتی نیست)
  static Future<void> load() => warmUp();
}
