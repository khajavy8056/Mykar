import '../../core/utils/error_text.dart';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

/// کلاینت ساده WebDAV برای پشتیبان‌گیری روی سرور شخصی (Nextcloud، ownCloud، آپاچی WebDAV و ...)
class WebDavService {
  final String baseUrl;
  final String username;
  final String password;
  final String remoteDir;

  WebDavService({required this.baseUrl, required this.username, required this.password, this.remoteDir = 'mykar'});

  Map<String, String> get _headers => {
        if (username.isNotEmpty) 'Authorization': 'Basic ${base64Encode(utf8.encode('$username:$password'))}',
      };

  String _cleanBase() {
    var b = baseUrl.trim();
    if (!b.startsWith('http')) b = 'https://$b';
    if (b.endsWith('/')) b = b.substring(0, b.length - 1);
    return b;
  }

  String get _dirUrl {
    final b = _cleanBase();
    final d = remoteDir.trim().replaceAll(RegExp(r'^/+|/+$'), '');
    return d.isEmpty ? b : '$b/$d';
  }

  /// تست اتصال + ساخت پوشه مقصد در صورت نیاز
  Future<({bool ok, String message})> testConnection() async {
    try {
      final url = Uri.parse(_dirUrl);
      var res = await http.head(url, headers: _headers).timeout(const Duration(seconds: 15));
      if (res.statusCode == 404) {
        final mk = await http.Request('MKCOL', url)..headers.addAll(_headers);
        final streamed = await mk.send().timeout(const Duration(seconds: 15));
        res = await http.Response.fromStream(streamed);
        if (res.statusCode >= 200 && res.statusCode < 300) {
          return (ok: true, message: 'پوشه «$remoteDir» ساخته شد و اتصال برقرار است');
        }
        return (ok: false, message: 'ساخت پوشه ناموفق (${res.statusCode})');
      }
      if (res.statusCode >= 200 && res.statusCode < 400) return (ok: true, message: 'اتصال برقرار است');
      if (res.statusCode == 401) return (ok: false, message: 'نام کاربری یا رمز نادرست است (401)');
      return (ok: false, message: 'پاسخ سرور: ${res.statusCode}');
    } catch (e) {
      return (ok: false, message: friendlyError(e, action: 'برقراری اتصال'));
    }
  }

  /// آپلود فایل پشتیبان
  Future<({bool ok, String message})> upload(File file) async {
    try {
      final name = file.uri.pathSegments.last;
      final url = Uri.parse('$_dirUrl/$name');
      final bytes = await file.readAsBytes();
      final res = await http.put(url, headers: {..._headers, 'Content-Type': 'application/octet-stream'}, body: bytes).timeout(const Duration(minutes: 5));
      if (res.statusCode >= 200 && res.statusCode < 300) {
        return (ok: true, message: 'آپلود موفق: $name (${(bytes.length / 1024).toStringAsFixed(0)} KB)');
      }
      return (ok: false, message: 'آپلود ناموفق (${res.statusCode})');
    } catch (e) {
      return (ok: false, message: friendlyError(e, action: 'آپلود فایل'));
    }
  }

  /// فهرست نسخه‌های روی سرور
  Future<List<Map<String, dynamic>>> list() async {
    try {
      final url = Uri.parse(_dirUrl);
      final req = http.Request('PROPFIND', url)
        ..headers.addAll({..._headers, 'Depth': '1', 'Content-Type': 'application/xml'})
        ..body = '<?xml version="1.0"?><d:propfind xmlns:d="DAV:"><d:prop><d:getcontentlength/><d:getlastmodified/></d:prop></d:propfind>';
      final streamed = await req.send().timeout(const Duration(seconds: 20));
      final res = await http.Response.fromStream(streamed);
      if (res.statusCode >= 300) return [];
      final body = res.body;
      final items = <Map<String, dynamic>>[];
      for (final m in RegExp(r'<d:href>([^<]+)</d:href>', caseSensitive: false).allMatches(body)) {
        final href = Uri.decodeFull(m.group(1)!);
        if (!href.endsWith('.mkb') && !href.endsWith('.zip')) continue;
        final name = href.split('/').last;
        final sizeMatch = RegExp('<d:getcontentlength>([0-9]+)</d:getcontentlength>', caseSensitive: false);
        final size = sizeMatch.firstMatch(body)?.group(1);
        items.add({'name': name, 'href': href, 'size': int.tryParse(size ?? '') ?? 0});
      }
      return items;
    } catch (_) {
      return [];
    }
  }

  /// دانلود یک نسخه از سرور
  Future<({bool ok, String message, String? path})> download(String href, String targetPath) async {
    try {
      final url = href.startsWith('http') ? Uri.parse(href) : Uri.parse('${_cleanBase()}${href.startsWith('/') ? '' : '/'}$href');
      final res = await http.get(url, headers: _headers).timeout(const Duration(minutes: 5));
      if (res.statusCode != 200) return (ok: false, message: 'دانلود ناموفق (${res.statusCode})', path: null);
      final f = File(targetPath);
      await f.writeAsBytes(res.bodyBytes);
      return (ok: true, message: 'دانلود شد', path: f.path);
    } catch (e) {
      return (ok: false, message: friendlyError(e, action: 'دانلود فایل'), path: null);
    }
  }
}
