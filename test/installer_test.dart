import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mykar/core/update/apk_installer.dart';

String read(String p) => File(p).readAsStringSync();

void main() {
  group('مسیر دانلود فایل نصب', () {
    test('APK در پوشهٔ cache ذخیره می‌شود (مسیر مجاز FileProvider)', () {
      final src = read('lib/core/update/update_service.dart');
      expect(src.contains('getTemporaryDirectory()'), isTrue,
          reason: 'پوشهٔ app_flutter زیر مسیرهای FileProvider نیست و نصب شکست می‌خورد');
      expect(src.contains('getApplicationDocumentsDirectory()'), isFalse);
    });

    test('نسخه‌های قدیمی APK پاک می‌شوند', () {
      final src = read('lib/core/update/update_service.dart');
      expect(src.contains("endsWith('.apk')"), isTrue);
    });
  });

  group('کانال بومی نصب', () {
    final kotlin = read('android/app/src/main/kotlin/com/mykar/app/MainActivity.kt');

    test('هر دو مسیر نصب و گرنت خواندن URI پیاده شده است', () {
      expect(kotlin.contains('Intent.ACTION_INSTALL_PACKAGE'), isTrue);
      expect(kotlin.contains('Intent.ACTION_VIEW'), isTrue);
      expect(kotlin.contains('FLAG_GRANT_READ_URI_PERMISSION'), isTrue);
      expect(kotlin.contains('ClipData.newRawUri'), isTrue, reason: 'بعضی دستگاه‌ها بدون ClipData اجازهٔ خواندن نمی‌دهند');
    });

    test('اجازهٔ نصب بررسی و صفحهٔ تنظیمات باز می‌شود', () {
      expect(kotlin.contains('canRequestPackageInstalls'), isTrue);
      expect(kotlin.contains('ACTION_MANAGE_UNKNOWN_APP_SOURCES'), isTrue);
      expect(kotlin.contains('permission_required'), isTrue);
    });

    test('در صورت مسیر غیرمجاز، فایل به cache کپی می‌شود', () {
      expect(kotlin.contains('providerUriFor'), isTrue);
      expect(kotlin.contains('catch (e: IllegalArgumentException)'), isTrue);
      expect(kotlin.contains('mykar-update.apk'), isTrue);
    });
  });

  group('مانیفست', () {
    final manifest = read('android/app/src/main/AndroidManifest.xml');

    test('مجوز نصب بسته و FileProvider اعلام شده', () {
      expect(manifest.contains('android.permission.REQUEST_INSTALL_PACKAGES'), isTrue);
      expect(manifest.contains('androidx.core.content.FileProvider'), isTrue);
      expect(manifest.contains('.fileprovider'), isTrue);
    });

    test('queries برای دیدن نصب‌کنندهٔ APK وجود دارد', () {
      expect(manifest.contains('application/vnd.android.package-archive'), isTrue);
      expect(manifest.contains('<queries>'), isTrue);
    });

    test('مسیرهای FileProvider شامل cache و files است', () {
      final paths = read('android/app/src/main/res/xml/file_paths.xml');
      expect(paths.contains('cache-path'), isTrue);
      expect(paths.contains('files-path'), isTrue);
    });
  });

  group('رفتار Dart', () {
    test('نتیجهٔ نصب کد و پیام فارسی دارد', () {
      expect(const InstallResult(ok: true, code: 'started').userMessage.contains('پنجرهٔ نصب باز شد'), isTrue);
      expect(const InstallResult(ok: false, code: 'permission_required').needsPermission, isTrue);
      expect(const InstallResult(ok: false, code: 'permission_required').userMessage.contains('نصب برنامه‌های ناشناس'), isTrue);
      expect(const InstallResult(ok: false, code: 'no_installer').userMessage.contains('نصب‌کنندهٔ برنامه'), isTrue);
      expect(const InstallResult(ok: false, code: 'file_missing').userMessage.contains('دوباره دانلود'), isTrue);
    });

    test('صفحهٔ به‌روزرسانی پس از برگشت از تنظیمات دوباره تلاش می‌کند', () {
      final src = read('lib/features/settings/update_screen.dart');
      expect(src.contains('WidgetsBindingObserver'), isTrue);
      expect(src.contains('didChangeAppLifecycleState'), isTrue);
      expect(src.contains('_awaitingPermission'), isTrue);
      expect(src.contains('ApkInstaller.openSettings()'), isTrue);
      expect(src.contains("'نصب به‌روزرسانی ناموفق'"), isTrue, reason: 'خطای نصب باید در تاریخچه ثبت شود');
    });

    test('هیچ متن خام خطای فنی به کاربر نمایش داده نمی‌شود', () {
      final src = read('lib/core/update/apk_installer.dart');
      expect(src.contains('InstallResult'), isTrue);
      expect(src.contains('PlatformException'), isTrue);
      final screen = read('lib/features/settings/update_screen.dart');
      expect(screen.contains("'\$e'"), isFalse);
    });
  });
}
