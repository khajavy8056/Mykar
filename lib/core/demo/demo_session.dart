import '../database/app_database.dart';
import 'demo_data.dart';

/// مدیریت «پیش‌نمایش» با دیتابیس کاملاً مستقل.
///
/// دیتابیس واقعی کاربر: `mykar.db`
/// دیتابیس نمایشی: `mykar-demo.db`
///
/// ورود و خروج از پیش‌نمایش فقط اتصال را عوض می‌کند؛ هیچ کوئری‌ای (ساخت، حذف،
/// بازیابی یا به‌روزرسانی دمو) روی فایل واقعی اجرا نمی‌شود. اگر برنامه بسته و
/// باز شود، دوباره با اطلاعات واقعی بالا می‌آید (حالت پیش‌نمایش ذخیره نمی‌شود)
/// تا کاربر هیچ‌وقت گم نشود.
class DemoSession {
  DemoSession._();

  static bool get isActive => AppDatabase.isDemoMode;

  /// ورود به پیش‌نمایش: ساخت دیتابیس دمو (اگر نبود) و پر کردن آن با دادهٔ نمونه
  static Future<int> enter() async {
    await AppDatabase.enterDemoMode();
    if (await DemoData.exists()) return 0;
    return DemoData.seed();
  }

  /// خروج از پیش‌نمایش و بازگشت به دیتابیس واقعی
  static Future<void> exit() async {
    await AppDatabase.exitDemoMode();
  }

  /// پاک کردن کامل دادهٔ نمایشی (فایل دمو حفظ می‌شود، فقط رکوردها می‌روند)
  static Future<void> clearDemoData() async {
    if (!AppDatabase.isDemoMode) return;
    await DemoData.clear();
  }

  /// حذف کامل فایل دیتابیس دمو
  static Future<bool> deleteDemoDatabase() => AppDatabase.deleteDemoDatabase();
}
