import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:encrypt/encrypt.dart' as enc;
import 'package:flutter_test/flutter_test.dart';
import 'package:mykar/core/theme/decor.dart';

Uint8List _key() {
  final buf = StringBuffer();
  while (utf8.encode(buf.toString()).length < 32) {
    buf.write('mykar-default-key');
  }
  return Uint8List.fromList(utf8.encode(buf.toString()).sublist(0, 32));
}

void main() {
  test('فایل بکاپ نمایشی موجود، رمزگشایی‌پذیر و سازگار با نسخه ۷ است', () {
    final file = File('demo/demo-backup.mkb');
    expect(file.existsSync(), isTrue, reason: 'demo/demo-backup.mkb باید در مخزن باشد');

    final bytes = file.readAsBytesSync();
    expect(bytes.length, greaterThan(1000));

    final iv = enc.IV(bytes.sublist(0, 16));
    final encrypter = enc.Encrypter(enc.AES(enc.Key(_key()), mode: enc.AESMode.cbc));
    final plain = encrypter.decryptBytes(enc.Encrypted(Uint8List.fromList(bytes.sublist(16))), iv: iv);

    final archive = ZipDecoder().decodeBytes(plain);
    final names = archive.files.map((f) => f.name).toList();
    expect(names, contains('meta.json'));
    expect(names, contains('data/mykar.db'));

    final meta = jsonDecode(utf8.decode(archive.files.firstWhere((f) => f.name == 'meta.json').content as List<int>));
    expect(meta['dbVersion'], 7);

    final db = archive.files.firstWhere((f) => f.name == 'data/mykar.db').content as List<int>;
    final text = latin1.decode(db, allowInvalid: true);
    for (final table in ['project_contracts', 'activity_log', 'payroll_snapshots', 'employees', 'attendance', 'salary_payments', 'tools']) {
      expect(text.contains(table), isTrue, reason: 'جدول $table در بکاپ دمو نباشد');
    }
    // ستون‌های افزودهٔ نسخهٔ ۷ باید در فایل دمو وجود داشته باشند
    expect(text.contains('from_date'), isTrue, reason: 'ستون‌های payroll_snapshots در بکاپ دمو نیست');
    expect(text.contains('project_id'), isTrue);
  });

  test('۱۸ پس‌زمینهٔ اختصاصی پروژه (۸ ثابت + ۱۰ گیف) وجود دارد و همه باندل می‌شوند', () {
    expect(Decor.backdrops.length, 18);
    expect(Decor.animatedBackdrops.length, 10);
    for (final path in Decor.backdrops) {
      expect(File(path).existsSync(), isTrue, reason: '$path پیدا نشد');
      final size = File(path).lengthSync();
      expect(size, greaterThan(20 * 1024), reason: '$path بیش از حد کوچک است');
    }
    // تابلوهای تصادفی همیشه از همین مجموعه انتخاب می‌شوند
    for (var i = 0; i < 20; i++) {
      expect(Decor.backdrops, contains(Decor.randomBackdrop()));
    }
  });
}
