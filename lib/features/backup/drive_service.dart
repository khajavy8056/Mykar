import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import 'drive_settings.dart';

/// نتیجهٔ عملیات ابری (آپلود/تست) با پیام فارسی برای کاربر
class RemoteResult {
  final bool ok;
  final String message;
  final String? remoteName;

  const RemoteResult({required this.ok, required this.message, this.remoteName});

  static RemoteResult fail(String message) => RemoteResult(ok: false, message: message);
  static RemoteResult success(String message, {String? remoteName}) =>
      RemoteResult(ok: true, message: message, remoteName: remoteName);
}

/// آپلود مستقیم در Google Drive با «Refresh Token» — بدون واسطه و بدون باز شدن اپ.
///
/// ۱) با refresh_token یک access_token کوتاه‌مدت گرفته می‌شود (OAuth 2.0).
/// ۲) فایل با `uploadType=multipart` (multipart/related) در پوشهٔ انتخابی آپلود می‌شود.
class DriveService {
  final DriveSettings settings;
  final http.Client? client;

  const DriveService({required this.settings, this.client});

  static const String tokenUrl = 'https://oauth2.googleapis.com/token';
  static const String uploadUrl = 'https://www.googleapis.com/upload/drive/v3/files';
  static const String aboutUrl =
      'https://www.googleapis.com/drive/v3/about?fields=user(emailAddress,displayName)';

  http.Client get _client => client ?? http.Client();

  Future<RemoteResult> _accessToken() async {
    try {
      final resp = await _client.post(
        Uri.parse(tokenUrl),
        headers: {'Content-Type': 'application/x-www-form-urlencoded'},
        body: {
          'client_id': settings.clientId.trim(),
          'client_secret': settings.clientSecret.trim(),
          'refresh_token': settings.refreshToken.trim(),
          'grant_type': 'refresh_token',
        },
      ).timeout(const Duration(seconds: 30));
      if (resp.statusCode != 200) {
        return RemoteResult.fail(tokenError(resp.statusCode, resp.body));
      }
      final json = jsonDecode(resp.body) as Map<String, dynamic>;
      final token = (json['access_token'] ?? '').toString();
      if (token.isEmpty) {
        return RemoteResult.fail('گوگل توکن معتبر برنگرداند — کلیدها را دوباره بررسی کنید');
      }
      return RemoteResult.success(token);
    } catch (_) {
      return RemoteResult.fail('اتصال به گوگل برقرار نشد — اینترنت را بررسی کنید');
    }
  }

  static String tokenError(int status, String body) {
    var detail = '';
    try {
      final j = jsonDecode(body) as Map<String, dynamic>;
      detail = (j['error_description'] ?? j['error'] ?? '').toString();
    } catch (_) {}
    if (status == 400 || status == 401) {
      return 'کلیدهای گوگل پذیرفته نشد (${detail.isEmpty ? 'invalid_grant' : detail}) — '
          'Client ID / Client Secret یا Refresh Token اشتباه است';
    }
    return 'گوگل خطای $status داد — دوباره تلاش کنید';
  }

  /// تست اتصال: توکن گرفته می‌شود و ایمیل حساب خوانده می‌شود
  Future<RemoteResult> test() async {
    if (!settings.isConfigured) {
      return RemoteResult.fail('اول Client ID، Client Secret و Refresh Token را وارد و ذخیره کنید');
    }
    final token = await _accessToken();
    if (!token.ok) return token;
    try {
      final resp = await _client.get(
        Uri.parse(aboutUrl),
        headers: {'Authorization': 'Bearer ${token.message}'},
      ).timeout(const Duration(seconds: 30));
      if (resp.statusCode != 200) {
        return RemoteResult.fail(
            'اتصال برقرار شد ولی خواندن حساب ممکن نشد (${resp.statusCode}) — Drive API را فعال کنید');
      }
      final j = jsonDecode(resp.body) as Map<String, dynamic>;
      final user = (j['user'] as Map<String, dynamic>?) ?? const <String, dynamic>{};
      final email = (user['emailAddress'] ?? '').toString();
      return RemoteResult.success(
        email.isEmpty ? 'اتصال به Google Drive برقرار است' : 'اتصال به Google Drive برقرار است — $email',
      );
    } catch (_) {
      return RemoteResult.fail('پاسخ گوگل قابل خواندن نبود — دوباره تلاش کنید');
    }
  }

  /// ساخت بدنهٔ multipart/related برای آپلود Drive (بدون وابستگی اضافه)
  static Uint8List multipartBody({
    required Map<String, dynamic> metadata,
    required List<int> fileBytes,
    required String fileName,
    required String boundary,
  }) {
    final b = BytesBuilder(copy: false);
    b.add(utf8.encode('--$boundary\r\n'));
    b.add(utf8.encode('Content-Type: application/json; charset=UTF-8\r\n\r\n'));
    b.add(utf8.encode(jsonEncode(metadata)));
    b.add(utf8.encode('\r\n--$boundary\r\n'));
    b.add(utf8.encode('Content-Type: application/octet-stream\r\n'));
    b.add(utf8.encode('Content-Disposition: form-data; name="file"; filename="$fileName"\r\n\r\n'));
    b.add(fileBytes);
    b.add(utf8.encode('\r\n--$boundary--\r\n'));
    return b.toBytes();
  }

  /// آپلود فایل پشتیبان در Drive (بی‌صدا)
  Future<RemoteResult> upload(File file) async {
    if (!settings.isConfigured) {
      return RemoteResult.fail('کلیدهای Google Drive وارد نشده است');
    }
    if (!await file.exists()) {
      return RemoteResult.fail('فایل پشتیبان پیدا نشد');
    }
    final token = await _accessToken();
    if (!token.ok) return token;

    try {
      final bytes = await file.readAsBytes();
      final name = file.uri.pathSegments.last;
      final boundary = 'mykar_${DateTime.now().microsecondsSinceEpoch}';
      final metadata = <String, dynamic>{
        'name': name,
        if (settings.folderId.trim().isNotEmpty) 'parents': [settings.folderId.trim()],
      };
      final body = multipartBody(
        metadata: metadata,
        fileBytes: bytes,
        fileName: name,
        boundary: boundary,
      );
      final resp = await _client.post(
        Uri.parse('$uploadUrl?uploadType=multipart&fields=id,name,size'),
        headers: {
          'Authorization': 'Bearer ${token.message}',
          'Content-Type': 'multipart/related; boundary=$boundary',
        },
        body: body,
      ).timeout(const Duration(minutes: 3));
      if (resp.statusCode != 200 && resp.statusCode != 201) {
        return RemoteResult.fail(uploadError(resp.statusCode));
      }
      final json = resp.body.isEmpty
          ? const <String, dynamic>{}
          : jsonDecode(utf8.decode(resp.bodyBytes)) as Map<String, dynamic>;
      return RemoteResult.success('نسخه در Google Drive آپلود شد', remoteName: (json['name'] ?? name).toString());
    } catch (_) {
      return RemoteResult.fail('آپلود به Google Drive انجام نشد — اینترنت یا حجم حساب را بررسی کنید');
    }
  }

  static String uploadError(int status) {
    if (status == 401) return 'دسترسی منقضی شد — کلیدها را دوباره وارد کنید';
    if (status == 403) return 'گوگل اجازهٔ آپلود نداد — Drive API و دسترسی پوشه را بررسی کنید';
    if (status == 404) return 'پوشهٔ مقصد در Drive پیدا نشد — شناسهٔ پوشه را بررسی کنید';
    return 'آپلود به Google Drive با خطای $status انجام نشد';
  }
}
