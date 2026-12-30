import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mykar/core/export/export_paths.dart';
import 'package:mykar/core/notifications/local_notifications.dart';
import 'package:mykar/core/settings/app_sounds.dart';

/// تست‌های دور ۲۶:
///  - باز کردن فایل گزارش با فهرست برنامه‌ها (و fallback اشتراک‌گذاری)
///  - ذخیرهٔ خروجی‌ها در پوشهٔ پروژه داخل «دانلود» گوشی
///  - صدای اختصاصی اعلان در هر شرایطی (usage=alarm) و بدون تنظیم
///  - صدای خوش‌آمدگویی نرم هنگام باز شدن برنامه
///  - هدر صفحهٔ اصلی، دکمهٔ سبز «ثبت دریافتی» و حالت فول‌اسکرین
void main() {
  String read(String path) => File(path).readAsStringSync();

  final native = read('android/app/src/main/kotlin/com/mykar/app/MainActivity.kt');

  group('نام پوشهٔ گزارش در گوشی', () {
    test('نام پروژه با کاراکترهای غیرمجاز تمیز می‌شود', () {
      expect(ExportPaths.sanitizeFolder('پروژه/الف'), 'پروژه الف');
      expect(ExportPaths.sanitizeFolder('  برج  ۲  '), 'برج ۲');
      expect(ExportPaths.sanitizeFolder('..ویرایش'), 'ویرایش');
      expect(ExportPaths.sanitizeFolder(''), ExportPaths.reportsFolder);
      expect(ExportPaths.sanitizeFolder(null), ExportPaths.reportsFolder);
      expect(ExportPaths.sanitizeFolder('a' * 120).length, lessThanOrEqualTo(60));
    });

    test('مسیر نمایشی دانلود درست ساخته می‌شود', () {
      expect(
        ExportPaths.downloadsDisplayPath('پروژه الف', 'گزارش.xlsx'),
        'Download/Mykar/پروژه الف/گزارش.xlsx',
      );
      expect(ExportPaths.downloadsRoot, 'Download/Mykar');
    });

    test('کد بومی فایل را در Download/Mykar/<پوشه> می‌نویسد', () {
      expect(native.contains('"saveToDownloads"'), isTrue);
      expect(native.contains('MediaStore.Downloads.EXTERNAL_CONTENT_URI'), isTrue);
      expect(native.contains('RELATIVE_PATH'), isTrue);
      expect(native.contains('Environment.DIRECTORY_DOWNLOADS + "/Mykar/" + folder'), isTrue);
      expect(native.contains('MediaScannerConnection.scanFile'), isTrue, reason: 'نسخه‌های قدیمی اندروید');
      expect(native.contains('IS_PENDING'), isTrue);
    });

    test('ذخیره‌سازی هیچ‌وقت باعث خطای برنامه نمی‌شود', () {
      final src = read('lib/core/export/export_paths.dart');
      expect(src.contains('publishToDownloads'), isTrue);
      expect(src.contains('MissingPluginException'), isTrue);
      expect(src.contains('failureCode'), isTrue);
      expect(src.contains('folderForProject'), isTrue);
    });
  });

  group('باز کردن گزارش با فهرست برنامه‌ها', () {
    test('قبل از باز کردن، برنامه‌های قابل استفاده بررسی می‌شوند', () {
      expect(native.contains('private fun openWithFallback'), isTrue);
      expect(native.contains('queryIntentActivities'), isTrue);
      expect(native.contains('Intent.createChooser'), isTrue);
      expect(native.contains('"openUri"'), isTrue);
      expect(native.contains('"openFile"'), isTrue);
    });

    test('اگر برنامه‌ای نبود، برگهٔ اشتراک‌گذاری باز می‌شود', () {
      expect(native.contains('private fun openShareSheet'), isTrue);
      expect(native.contains('Intent.ACTION_SEND'), isTrue);
      expect(native.contains('"share_sheet"'), isTrue);
      expect(native.contains('"chooser"'), isTrue);
    });

    test('سمت دارت هم فایل دانلودشده را با uri باز می‌کند', () {
      final opener = read('lib/core/export/file_opener.dart');
      expect(opener.contains("_invoke('openUri'"), isTrue);
      expect(opener.contains("case 'share_sheet'"), isTrue);
      expect(opener.contains("case 'chooser'"), isTrue);
      final screen = read('lib/features/reports/employee_report_screen.dart');
      expect(screen.contains('FileOpener.openUri'), isTrue);
      expect(screen.contains('folderForProject'), isTrue);
      expect(screen.contains('saved.displayPath'), isTrue);
      final dialog = read('lib/core/export/export_result_dialog.dart');
      expect(dialog.contains('displayPath'), isTrue);
      expect(dialog.contains('note'), isTrue);
    });
  });

  group('صدای اعلان — اختصاصی و در هر شرایطی', () {
    test('کانال صدادار با usage=alarm ساخته می‌شود', () {
      expect(LocalNotifications.soundChannelId, 'mykar_alerts_sound_v4');
      final src = read('lib/core/notifications/local_notifications.dart');
      expect(src.contains('AudioAttributesUsage.alarm'), isTrue);
      expect(src.contains('Importance.max'), isTrue);
      expect(src.contains('deleteNotificationChannel'), isTrue);
    });

    test('کانال بومی v4 با استریم آلارم ساخته/ترمیم می‌شود', () {
      expect(native.contains('"mykar_alerts_sound_v4"'), isTrue);
      expect(native.contains('AudioAttributes.USAGE_ALARM'), isTrue);
      expect(native.contains('prepareAlertChannel'), isTrue);
      expect(native.contains('IMPORTANCE_HIGH'), isTrue);
    });

    test('اگر کانال گوشی بی‌صدا بود، خود برنامه صدا می‌زند', () {
      final src = read('lib/core/notifications/local_notifications.dart');
      expect(src.contains('!_channelHasSound'), isTrue);
      expect(src.contains('AppSounds.play(AppSound.alert)'), isTrue);
      expect(native.contains('"alert"'), isTrue);
    });

    test('صدای اعلان تنظیم جداگانه ندارد و همیشه روشن است', () {
      final settings = read('lib/features/settings/settings_screen.dart');
      expect(settings.contains('صدای اعلان‌ها'), isFalse);
      expect(settings.contains('NotificationEngine.setSound'), isFalse);
      expect(settings.contains('تنظیم جدا ندارد'), isTrue);
      final bootstrap = read('lib/core/notifications/notification_bootstrap.dart');
      expect(bootstrap.contains('setSoundEnabled(true)'), isTrue);
    });
  });

  group('صدای خوش‌آمدگویی', () {
    test('صدای welcome تعریف شده و فایل صوتی‌اش هست', () {
      expect(AppSound.values, contains(AppSound.welcome));
      expect(AppSound.welcome.channelName, 'welcome');
      final file = File('android/app/src/main/res/raw/snd_welcome.wav');
      expect(file.existsSync(), isTrue);
      expect(file.lengthSync(), greaterThan(20000));
      expect(native.contains('"welcome" to R.raw.snd_welcome'), isTrue);
    });

    test('فقط یک‌بار در هر اجرای برنامه پخش می‌شود', () {
      final src = read('lib/core/settings/app_sounds.dart');
      expect(src.contains('static Future<void> welcome()'), isTrue);
      expect(src.contains('_welcomed'), isTrue);
      final shell = read('lib/features/shell/main_shell.dart');
      expect(shell.contains('AppSounds.welcome()'), isTrue);
    });

    test('صداهای عملیات دست‌نخورده ماندند', () {
      final names = AppSound.values.map((s) => s.channelName).toSet();
      expect(names, containsAll(['checkin', 'checkout', 'income', 'expense', 'salary', 'success']));
      expect(names.length, AppSound.values.length);
    });
  });

  group('هدر صفحهٔ اصلی و فول‌اسکرین', () {
    test('سلام تمام‌عرض و تا دو خط نمایش داده می‌شود', () {
      final src = read('lib/features/dashboard/dashboard_screen.dart');
      expect(src.contains('const _GreetingHeader()'), isTrue);
      expect(src.contains('maxLines: 2'), isTrue);
      // ابزارها بالاتر از سلام قرار گرفتند
      final iconsRow = src.indexOf('const SectionHelpButton(sectionId: \'dashboard\'');
      final greeting = src.indexOf('const _GreetingHeader()');
      expect(iconsRow, greaterThan(0));
      expect(greeting, greaterThan(iconsRow), reason: 'سلام باید بعد از ردیف ابزارها بیاید');
    });

    test('دکمهٔ ثبت دریافتی سبز است', () {
      final src = read('lib/features/dashboard/dashboard_screen.dart');
      final receive = src.indexOf("label: 'ثبت دریافتی'");
      expect(receive, greaterThan(0));
      expect(src.substring(receive, receive + 220).contains('0xFF16A34A'), isTrue);
    });

    test('برنامه فول‌اسکرین باز می‌شود', () {
      final main = read('lib/main.dart');
      expect(main.contains('FullScreenMode.enable()'), isTrue);
      final fs = read('lib/core/system/full_screen.dart');
      expect(fs.contains('SystemUiMode.immersiveSticky'), isTrue);
      final shell = read('lib/features/shell/main_shell.dart');
      expect(shell.contains('FullScreenMode.enable()'), isTrue);
    });
  });

  group('نسخه و انتشار', () {
    test('نسخه ۱.۱۵.۱۰ هماهنگ است', () {
      expect(read('pubspec.yaml').contains('version: 1.15.10+20'), isTrue);
      expect(read('lib/core/app_info.dart').contains("version = '1.15.10'"), isTrue);
      expect(read('test/about_links_test.dart').contains('version: 1.15.10+20'), isTrue);
    });

    test('یادداشت‌های انتشار همهٔ تغییرات این دور را دارند', () {
      final notes = read('docs/RELEASE_NOTES.md');
      expect(notes.contains('نسخهٔ ۱.۱۵.۱۰'), isTrue);
      expect(notes.contains('mykar-universal-release.apk'), isTrue);
      final changelog = read('docs/CHANGELOG.md');
      expect(changelog.contains('Download/Mykar'), isTrue);
      expect(changelog.contains('خوش‌آمدگویی'), isTrue);
      expect(changelog.contains('فول‌اسکرین'), isTrue);
    });
  });
}
