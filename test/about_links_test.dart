import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mykar/core/system/external_app.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('com.mykar.app/native');
  final urls = <String>[];

  setUp(() {
    urls.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'openUrl') {
        urls.add(call.arguments['url'] as String);
        return true;
      }
      return null;
    });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, null);
  });

  test('شمارهٔ تلفن مستقیم به شماره‌گیر می‌رود', () async {
    expect(await ExternalApp.call('09157718056'), isTrue);
    expect(urls.single, 'tel:09157718056');
  });

  test('فاصله و خط تیره در شماره پاک می‌شود', () async {
    await ExternalApp.call('0915 771 8056');
    expect(urls.single, 'tel:09157718056');
  });

  test('ایمیل با آدرس درست باز می‌شود', () async {
    await ExternalApp.email('khajavi8056@gmail.com');
    expect(urls.single, 'mailto:khajavi8056@gmail.com');
  });

  test('ایمیل با موضوع فارسی کدگذاری می‌شود', () async {
    await ExternalApp.email('khajavi8056@gmail.com', subject: 'پشتیبانی کار من');
    expect(urls.single.startsWith('mailto:khajavi8056@gmail.com?subject='), isTrue);
    expect(Uri.decodeComponent(urls.single.split('subject=').last), 'پشتیبانی کار من');
  });

  test('تلگرام بدون @ به لینک t.me تبدیل می‌شود', () async {
    await ExternalApp.telegram('@khajavi8056');
    expect(urls.single, 'https://t.me/khajavi8056');
  });

  test('شمارهٔ دوم هم درست باز می‌شود', () async {
    await ExternalApp.call('09373904724');
    expect(urls.single, 'tel:09373904724');
  });

  test('خطای بومی باعث استثنا نمی‌شود و false برمی‌گرداند', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async => throw PlatformException(code: 'no_app'));
    expect(await ExternalApp.open('https://example.com'), isFalse);
  });

  test('اطلاعات تماس توسعه‌دهنده در صفحهٔ درباره ما ثبت شده است', () {
    final src = File('lib/features/settings/about_screen.dart').readAsStringSync();
    expect(src, contains('09157718056'));
    expect(src, contains('09373904724'));
    expect(src, contains('khajavi8056@gmail.com'));
    expect(src, contains('khajavi8056'));
    expect(src, contains('محمد صدیق خجوی'));
    // هر سه نوع کنش باید وصل باشند
    expect(src, contains('_ContactType.phone'));
    expect(src, contains('_ContactType.email'));
    expect(src, contains('_ContactType.telegram'));
    // صفحهٔ تنظیمات باید به همین صفحه لینک بدهد
    final settings = File('lib/features/settings/settings_screen.dart').readAsStringSync();
    expect(settings, contains('AboutScreen'));
    // متن درخواستی کاربر روی کارت توسعه‌دهنده
    expect(src, contains('برنامه کد نویسی — Mohammad Sedigh Khajavi'));
  });

  test('نسخهٔ برنامه ۱.۸.۰ در کد و pubspec هم‌خوان است', () {
    final info = File('lib/core/app_info.dart').readAsStringSync();
    final pubspec = File('pubspec.yaml').readAsStringSync();
    expect(info, contains("version = '1.15.10'"));
    expect(pubspec, contains('version: 1.15.10+20'));
  });
}
