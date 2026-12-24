import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mykar/core/theme/decor.dart';

/// ۱۰ پس‌زمینهٔ متحرک (GIF) برای پروژه‌ها: باید واقعاً GIF چندفریمی باشند،
/// در فهرست پس‌زمینه‌ها ثبت شده باشند و انتخاب‌گر هم برچسب «متحرک» بدهد.
void main() {
  group('فایل‌های گیف', () {
    test('۱۰ گیف با پسوند .gif در assets/backdrops هست', () {
      final gifs = Directory('assets/backdrops')
          .listSync()
          .whereType<File>()
          .where((f) => f.path.toLowerCase().endsWith('.gif'))
          .toList();
      expect(gifs.length, greaterThanOrEqualTo(10));
      for (final f in gifs) {
        expect(f.lengthSync(), greaterThan(20 * 1024), reason: '${f.path} خیلی کوچک است');
      }
    });

    test('هر فایل واقعاً GIF چندفریمی است', () {
      final gifs = Directory('assets/backdrops')
          .listSync()
          .whereType<File>()
          .where((f) => f.path.toLowerCase().endsWith('.gif'))
          .toList();
      for (final f in gifs) {
        final bytes = f.readAsBytesSync();
        final header = String.fromCharCodes(bytes.take(6));
        expect(header.startsWith('GIF8'), isTrue, reason: '${f.path} → $header');
        // هر فریم یک Graphic Control Extension دارد: 0x21 0xF9 0x04
        var frames = 0;
        for (var i = 0; i + 3 < bytes.length; i++) {
          if (bytes[i] == 0x21 && bytes[i + 1] == 0xF9 && bytes[i + 2] == 0x04) frames++;
        }
        expect(frames, greaterThanOrEqualTo(2), reason: '${f.path} متحرک نیست ($frames فریم)');
      }
    });
  });

  group('ثبت در برنامه', () {
    test('همهٔ گیف‌ها در فهرست پس‌زمینه‌ها هستند و فهرست متحرک‌ها ۱۰ عدد است', () {
      expect(Decor.backdrops.length, greaterThanOrEqualTo(18));
      expect(Decor.animatedBackdrops.length, 10);
      for (final a in Decor.animatedBackdrops) {
        expect(a.toLowerCase().endsWith('.gif'), isTrue);
        expect(Decor.backdrops.contains(a), isTrue, reason: '$a در فهرست اصلی نیست');
        expect(File(a).existsSync(), isTrue, reason: '$a در assets نیست');
      }
    });

    test('انتخاب‌گر پس‌زمینهٔ پروژه گیف‌ها را با برچسب «متحرک» نشان می‌دهد', () {
      final src = File('lib/core/theme/decor.dart').readAsStringSync();
      expect(src.contains("endsWith('.gif')"), isTrue);
      expect(src.contains('متحرک'), isTrue);
    });
  });
}
