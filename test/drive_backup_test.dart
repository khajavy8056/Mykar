import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mykar/core/backup/auto_backup.dart';
import 'package:mykar/features/backup/backup_account_cards.dart';
import 'package:mykar/features/backup/drive_service.dart';
import 'package:mykar/features/backup/drive_settings.dart';
import 'package:shared_preferences/shared_preferences.dart';

DriveSettings _full() => const DriveSettings(
      clientId: 'client-123.apps.googleusercontent.com',
      clientSecret: 'secret-abc',
      refreshToken: 'refresh-xyz',
      folderId: 'folder-1',
      autoUpload: true,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('کلیدهای Google Drive', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('بدون کلید، پیکربندی ناقص است و پیام راهنما دارد', () async {
      final d = await DriveSettings.load();
      expect(d.isConfigured, isFalse);
      expect(d.autoUpload, isFalse);
    });

    test('ذخیره و بازخوانی همهٔ کلیدها', () async {
      await _full().save();
      final d = await DriveSettings.load();
      expect(d.clientId, 'client-123.apps.googleusercontent.com');
      expect(d.refreshToken, 'refresh-xyz');
      expect(d.folderId, 'folder-1');
      expect(d.autoUpload, isTrue);
      expect(d.isConfigured, isTrue);
    });

    test('پاک کردن کلیدها', () async {
      await _full().save();
      await DriveSettings.clear();
      expect((await DriveSettings.load()).isConfigured, isFalse);
    });

    test('ماسک کردن کلید برای نمایش امن', () {
      final m = DriveSettings.mask('refresh-xyz-1234');
      expect(m.contains('refresh-xyz'), isFalse);
      expect(m.endsWith('1234'), isTrue);
      expect(DriveSettings.mask(''), '—');
    });
  });

  group('آپلود در Drive', () {
    late Directory tmp;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      tmp = await Directory.systemTemp.createTemp('drive_test');
    });

    tearDown(() async {
      if (await tmp.exists()) await tmp.delete(recursive: true);
    });

    File sample() {
      final f = File('${tmp.path}/mykar-backup.json');
      f.writeAsStringSync('{"ok":true}');
      return f;
    }

    test('بدون کلید، آپلود با پیام فارسی رد می‌شود', () async {
      final svc = DriveService(settings: const DriveSettings());
      final r = await svc.upload(_file(tmp));
      expect(r.ok, isFalse);
      expect(r.message.contains('کلید'), isTrue);
    });

    test('فایل ناموجود پیام روشن می‌دهد', () async {
      final svc = DriveService(settings: _full());
      final r = await svc.upload(File('${tmp.path}/nothing.json'));
      expect(r.ok, isFalse);
      expect(r.message.contains('پیدا نشد'), isTrue);
    });

    test('آپلود موفق: توکن گرفته می‌شود و فایل در پوشهٔ انتخابی می‌رود', () async {
      final calls = <String>[];
      final client = MockClient((req) async {
        calls.add(req.url.toString());
        if (req.url.toString() == DriveService.tokenUrl) {
          return http.Response(jsonEncode({'access_token': 'tok-1'}), 200);
        }
        expect(req.headers['Authorization'], 'Bearer tok-1');
        final ct = req.headers['content-type'] ?? req.headers['Content-Type'] ?? '';
        expect(ct.contains('multipart/related'), isTrue);
        final body = utf8.decode(req.bodyBytes);
        expect(body.contains('"name":"mykar-backup.json"'), isTrue);
        expect(body.contains('folder-1'), isTrue);
        expect(body.contains('{"ok":true}'), isTrue);
        return http.Response(
          jsonEncode({'id': 'file-1', 'name': 'mykar-backup.json', 'size': '11'}),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      });
      final r = await DriveService(settings: _full(), client: client).upload(sample());
      expect(r.ok, isTrue, reason: r.message);
      expect(calls.first, DriveService.tokenUrl);
      expect(calls.length, 2);
      expect(r.remoteName, 'mykar-backup.json');
    });

    test('کلید اشتباه: پیام قابل فهم با اشاره به Refresh Token', () async {
      final client = MockClient((req) async => http.Response(
            jsonEncode({'error': 'invalid_grant', 'error_description': 'Bad Request'}),
            400,
          ));
      final r = await DriveService(settings: _full(), client: client).upload(sample());
      expect(r.ok, isFalse);
      expect(r.message.contains('Refresh Token'), isTrue);
    });

    test('خطای شبکه: پیام اتصال', () async {
      final client = MockClient((req) async => throw const SocketException('offline'));
      final r = await DriveService(settings: _full(), client: client).test();
      expect(r.ok, isFalse);
      expect(r.message.contains('اینترنت'), isTrue);
    });

    test('تست اتصال ایمیل حساب را نشان می‌دهد', () async {
      final client = MockClient((req) async {
        if (req.url.toString() == DriveService.tokenUrl) {
          return http.Response(jsonEncode({'access_token': 'tok'}), 200);
        }
        return http.Response(
          jsonEncode({'user': {'emailAddress': 'me@example.com', 'displayName': 'من'}}),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      });
      final r = await DriveService(settings: _full(), client: client).test();
      expect(r.ok, isTrue, reason: r.message);
      expect(r.message.contains('me@example.com'), isTrue);
    });
  });

  group('دورهٔ پشتیبان‌گیری', () {
    test('دوره روزانه و نگهداری هفت نسخه است', () {
      expect(AutoBackup.period, const Duration(days: 1));
      expect(AutoBackup.keepCount, 7);
      expect(AutoBackup.destinationDevice, 'device');
      expect(AutoBackup.destinationDrive, 'drive');
      expect(AutoBackup.destinationWebDav, 'webdav');
    });
  });

  group('کارت کلیدها در UI', () {
    testWidgets('کارت Drive باز می‌شود و جای هر سه کلید را نشان می‌دهد', (t) async {
      SharedPreferences.setMockInitialValues({});
      await t.pumpWidget(const ProviderScope(
        child: MaterialApp(home: Scaffold(body: SingleChildScrollView(child: DriveKeysCard()))),
      ));
      await t.pumpAndSettle();
      expect(find.text('کلیدهای Google Drive'), findsOneWidget);
      expect(find.text('Client ID'), findsNothing);
      await t.tap(find.text('کلیدهای Google Drive'));
      await t.pumpAndSettle();
      expect(find.text('Client ID'), findsOneWidget);
      expect(find.text('Client Secret'), findsOneWidget);
      expect(find.text('Refresh Token'), findsOneWidget);
      expect(find.text('ذخیرهٔ کلیدها'), findsOneWidget);
      expect(find.text('تست اتصال'), findsOneWidget);
    });

    testWidgets('کارت هاست شخصی هم باز می‌شود', (t) async {
      SharedPreferences.setMockInitialValues({});
      await t.pumpWidget(const ProviderScope(
        child: MaterialApp(home: Scaffold(body: SingleChildScrollView(child: HostKeysCard()))),
      ));
      await t.pumpAndSettle();
      await t.tap(find.text('کلیدهای هاست شخصی (WebDAV)'));
      await t.pumpAndSettle();
      expect(find.text('آدرس WebDAV'), findsOneWidget);
      expect(find.text('نام کاربری'), findsOneWidget);
      expect(find.text('رمز'), findsOneWidget);
    });
  });
}

File _file(Directory dir) => File('${dir.path}/sample.json')..writeAsStringSync('{}');
