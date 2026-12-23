import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mykar/core/settings/app_sounds.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('صداها همیشه فعال هستند', () {
    test('برای همهٔ رویدادها shouldPlaySound درست است', () {
      for (final sound in AppSound.values) {
        expect(shouldPlaySound(sound: sound), isTrue, reason: 'رویداد ${sound.channelName}');
      }
    });

    test('ولوم ثابت ۱۰۰٪ است', () {
      expect(AppSounds.volume, 1.0);
    });

    test('همهٔ رویدادها نام کانال یکتا دارند', () {
      final names = AppSound.values.map((s) => s.channelName).toSet();
      expect(names.length, AppSound.values.length);
      expect(names, containsAll(['checkin', 'checkout', 'income', 'expense', 'salary', 'success']));
    });

    test('برچسب فارسی هر رویداد خالی نیست', () {
      for (final sound in AppSound.values) {
        expect(sound.label.trim(), isNotEmpty);
      }
    });

    test('play با ولوم ۱ و نام کانال درست به کانال بومی می‌رود', () async {
      final calls = <MethodCall>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(AppSounds.channel, (call) async {
        calls.add(call);
        return true;
      });
      final ok = await AppSounds.play(AppSound.income);
      expect(ok, isTrue);
      expect(calls.single.method, 'playSound');
      expect(calls.single.arguments['name'], 'income');
      expect(calls.single.arguments['volume'], 1.0);
    });

    test('خطای بومی باعث استثنا نمی‌شود', () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(AppSounds.channel, (call) async => throw PlatformException(code: 'x'));
      expect(await AppSounds.play(AppSound.success), isFalse);
    });
  });

  group('بخش صدا از تنظیمات حذف شده است', () {
    test('هیچ کلاس تنظیمات صدایی با گزینهٔ خاموش‌کردن باقی نمانده', () {
      final src = File('lib/core/settings/app_sounds.dart').readAsStringSync();
      expect(src.contains('SoundSettings'), isFalse);
      expect(src.contains('mutedNames'), isFalse);
      expect(src.contains('silentMode'), isFalse);
      expect(src.contains('force:'), isFalse);
    });

    test('صفحهٔ تنظیمات دیگر بلوک صدا ندارد', () {
      final src = File('lib/features/settings/settings_screen.dart').readAsStringSync();
      expect(src.contains('AppSounds'), isFalse);
      expect(src.contains('app_sounds.dart'), isFalse);
      expect(src.contains('SoundSettings'), isFalse);
    });
  });
}
