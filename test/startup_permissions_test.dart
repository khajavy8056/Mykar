import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mykar/core/settings/startup_permissions.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('اجازه‌های اولیه', () {
    test('در اجرای اول پرسیده نشده حساب می‌شود', () async {
      expect(await StartupPermissions.wasAsked(), isFalse);
    });

    test('پس از پرسیدن، دیگر تکرار نمی‌شود', () async {
      await StartupPermissions.markAsked();
      expect(await StartupPermissions.wasAsked(), isTrue);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool('startup_permissions_asked'), isTrue);
    });

    test('در نبود پلاگین بومی، درخواست‌ها بدون خطا رد می‌شوند', () async {
      await StartupPermissions.requestNotifications();
      await StartupPermissions.requestBatteryExemption();
      expect(await StartupPermissions.isBatteryExempt(), isTrue);
    });
  });

  group('اتصال به برنامه و اندروید', () {
    test('اولین اجرا (پایان راه‌اندازی) پنجرهٔ اجازه‌ها را نشان می‌دهد', () {
      final src = File('lib/features/onboarding/onboarding_screen.dart').readAsStringSync();
      expect(src, contains('showStartupPermissionsDialog'));
      expect(src, contains('firstRun: true'));
    });

    test('کارت پشتیبان‌گیری دکمهٔ فعال‌سازی اجازه‌ها دارد', () {
      final src = File('lib/features/backup/backup_screen.dart').readAsStringSync();
      expect(src, contains('showStartupPermissionsDialog'));
    });

    test('مجوزهای اعلان، لرزش و باتری در AndroidManifest ثبت شده‌اند', () {
      final m = File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
      expect(m, contains('android.permission.POST_NOTIFICATIONS'));
      expect(m, contains('android.permission.VIBRATE'));
      expect(m, contains('android.permission.REQUEST_IGNORE_BATTERY_OPTIMIZATIONS'));
    });

    test('کانال بومی متدهای لازم را دارد', () {
      final k = File('android/app/src/main/kotlin/com/mykar/app/MainActivity.kt').readAsStringSync();
      for (final method in const [
        'playSound',
        'openUrl',
        'requestNotificationPermission',
        'isIgnoringBatteryOptimizations',
        'requestIgnoreBatteryOptimizations',
      ]) {
        expect(k, contains('"$method"'), reason: 'متد $method در کانال بومی نیست');
      }
      // در حالت بی‌صدا باید ویبره بزند، نه اینکه صدا را قطع کند
      expect(k, contains('vibrateFor(name)'));
      expect(k, contains('RINGER_MODE_NORMAL'));
    });
  });
}
