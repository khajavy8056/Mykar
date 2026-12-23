import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mykar/core/app_info.dart';
import 'package:mykar/core/update/update_service.dart';

void main() {
  group('مقایسه نسخه‌ها (UpdateService.isNewer)', () {
    test('نسخه بزرگ‌تر جدیدتر است', () {
      expect(UpdateService.isNewer('1.1.0', '1.0.9'), isTrue);
      expect(UpdateService.isNewer('2.0.0', '1.9.9'), isTrue);
    });

    test('نسخه مساوی جدید نیست', () {
      expect(UpdateService.isNewer('1.1.0', '1.1.0'), isFalse);
    });

    test('نسخه کوچک‌تر جدید نیست', () {
      expect(UpdateService.isNewer('1.0.0', '1.1.0'), isFalse);
      expect(UpdateService.isNewer('1.0.9', '1.0.12'), isFalse);
    });

    test('مقایسه عددی است نه متنی', () {
      // مقایسه متنی «1.0.9» را بزرگ‌تر از «1.0.12» می‌دید
      expect(UpdateService.isNewer('1.0.12', '1.0.9'), isTrue);
    });

    test('طول‌های متفاوت و پیش‌انتشار', () {
      expect(UpdateService.isNewer('1.2', '1.1.9'), isTrue);
      expect(UpdateService.isNewer('1.2.0-beta', '1.1.0'), isTrue);
      expect(UpdateService.isNewer('1.1', '1.1.0'), isFalse);
    });

    test('نسخه خالی/نامعتبر باعث استثنا نمی‌شود', () {
      expect(UpdateService.isNewer('', '1.0.0'), isFalse);
      expect(UpdateService.isNewer('abc', '1.0.0'), isFalse);
    });
  });

  group('اطلاعات نسخه', () {
    test('نسخه اپ با pubspec.yaml یکی است', () {
      final pubspec = File('pubspec.yaml').readAsStringSync();
      final match = RegExp(r'^version:\s*([0-9]+\.[0-9]+\.[0-9]+)\+', multiLine: true).firstMatch(pubspec);
      expect(match, isNotNull, reason: 'قالب نسخه در pubspec.yaml پیدا نشد');
      expect(match!.group(1), AppInfo.version,
          reason: 'AppInfo.version با pubspec.yaml هم‌خوان نیست — نسخه به‌روزرسانی اشتباه تشخیص داده می‌شود');
    });

    test('به‌روزرسانی از مخزن رسمی و شاخه main خوانده می‌شود', () {
      expect(AppInfo.repo, 'khajavy8056/Mykar');
      expect(AppInfo.releaseTag, 'apk-latest');
      expect(AppInfo.releaseUrl, contains('github.com/khajavy8056/Mykar'));
    });
  });
}
