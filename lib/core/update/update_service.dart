import '../utils/error_text.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../app_info.dart';

/// اطلاعات نسخه جدید (خوانده‌شده از GitHub Releases مخزن رسمی روی main)
class UpdateInfo {
  final String version;
  final int build;
  final String apkName;
  final String apkUrl;
  final int size;
  final String? sha256;
  final DateTime? publishedAt;

  const UpdateInfo({
    required this.version,
    required this.build,
    required this.apkName,
    required this.apkUrl,
    required this.size,
    this.sha256,
    this.publishedAt,
  });

  String get sizeText {
    if (size <= 0) return 'نامشخص';
    final mb = size / (1024 * 1024);
    return '${mb.toStringAsFixed(1)} مگابایت';
  }
}

/// نتیجه بررسی به‌روزرسانی
class UpdateCheckResult {
  final bool available;
  final UpdateInfo? info;
  final String message;
  const UpdateCheckResult({required this.available, this.info, required this.message});
}

/// بررسی و دانلود نسخه جدید از GitHub Releases
class UpdateService {
  UpdateService._();

  static const String _apiBase = 'https://api.github.com';
  static const Map<String, String> _headers = {
    'Accept': 'application/vnd.github+json',
    'X-GitHub-Api-Version': '2022-11-28',
  };

  /// مقایسه نسخه‌ها (1.1.0 در برابر 1.0.12) — true اگر remote جدیدتر باشد
  static bool isNewer(String remote, String local) {
    List<int> parts(String v) => v
        .split(RegExp(r'[^0-9]+'))
        .where((s) => s.isNotEmpty)
        .map((s) => int.tryParse(s) ?? 0)
        .toList();
    final r = parts(remote);
    final l = parts(local);
    final n = r.length > l.length ? r.length : l.length;
    for (var i = 0; i < n; i++) {
      final a = i < r.length ? r[i] : 0;
      final b = i < l.length ? l[i] : 0;
      if (a != b) return a > b;
    }
    return false;
  }

  /// بررسی آخرین نسخه منتشرشده در مخزن رسمی
  static Future<UpdateCheckResult> check({Duration timeout = const Duration(seconds: 20)}) async {
    final local = AppInfo.version;
    try {
      // ۱) اطلاعات نسخه از فایل version.json همان ریلیز
      final release = await _getJson('$_apiBase/repos/${AppInfo.repo}/releases/tags/${AppInfo.releaseTag}', timeout);
      if (release == null) {
        return const UpdateCheckResult(available: false, message: 'نسخه منتشرشده‌ای پیدا نشد (یا اینترنت در دسترس نیست)');
      }
      final assets = (release['assets'] as List?) ?? const [];
      String? versionJsonUrl;
      String? apkUrl;
      String? apkName;
      int apkSize = 0;
      DateTime? publishedAt = DateTime.tryParse((release['published_at'] ?? '') as String? ?? '');

      for (final a in assets) {
        final name = (a['name'] ?? '') as String;
        final url = (a['browser_download_url'] ?? '') as String;
        final size = (a['size'] as num?)?.toInt() ?? 0;
        if (name == 'version.json') versionJsonUrl = url;
        if (name.endsWith('.apk') && (name.contains('universal') || name == 'app-release.apk')) {
          apkUrl = url;
          apkName = name;
          apkSize = size;
        }
      }

      // اگر APK یونیورسال نبود، اولین APK موجود
      if (apkUrl == null) {
        for (final a in assets) {
          final name = (a['name'] ?? '') as String;
          if (name.endsWith('.apk') && !name.contains('debug')) {
            apkUrl = (a['browser_download_url'] ?? '') as String;
            apkName = name;
            apkSize = (a['size'] as num?)?.toInt() ?? 0;
            break;
          }
        }
      }
      if (apkUrl == null) {
        return const UpdateCheckResult(available: false, message: 'فایل نصبی در نسخه منتشرشده پیدا نشد');
      }

      String remoteVersion = '';
      int remoteBuild = 0;
      String? sha;
      if (versionJsonUrl != null) {
        final meta = await _getJson(versionJsonUrl, timeout);
        if (meta != null) {
          remoteVersion = (meta['version'] ?? '') as String? ?? '';
          remoteBuild = (meta['build'] as num?)?.toInt() ?? 0;
          sha = (meta['sha256'] ?? '') as String?;
          final nameInMeta = (meta['apk'] ?? '') as String?;
          if (nameInMeta != null && nameInMeta.isNotEmpty && nameInMeta != apkName) {
            for (final a in assets) {
              if ((a['name'] as String?) == nameInMeta) {
                apkUrl = (a['browser_download_url'] ?? '') as String;
                apkName = nameInMeta;
                apkSize = (a['size'] as num?)?.toInt() ?? apkSize;
              }
            }
          }
          publishedAt = DateTime.tryParse((meta['published_at'] ?? '') as String? ?? '') ?? publishedAt;
        }
      }
      remoteVersion = remoteVersion.isEmpty ? _versionFromRelease(release) : remoteVersion;
      if (remoteVersion.isEmpty) {
        return const UpdateCheckResult(available: false, message: 'شماره نسخه در ریلیز مشخص نیست');
      }

      final info = UpdateInfo(
        version: remoteVersion,
        build: remoteBuild,
        apkName: apkName ?? 'mykar-universal-release.apk',
        apkUrl: apkUrl!,
        size: apkSize,
        sha256: (sha == null || sha.isEmpty) ? null : sha,
        publishedAt: publishedAt,
      );

      if (isNewer(remoteVersion, local)) {
        return UpdateCheckResult(available: true, info: info, message: 'نسخه جدید $remoteVersion موجود است');
      }
      return UpdateCheckResult(available: false, info: info, message: 'برنامه به‌روز است (نسخه $local)');
    } on SocketException {
      return const UpdateCheckResult(available: false, message: 'اینترنت در دسترس نیست — برای بررسی به‌روزرسانی به اینترنت نیاز است');
    } on TimeoutException {
      return const UpdateCheckResult(available: false, message: 'اتصال به سرور زمان‌بر شد؛ دوباره تلاش کنید');
    } catch (e) {
      return UpdateCheckResult(available: false, message: friendlyError(e, action: 'بررسی به‌روزرسانی'));
    }
  }

  static String _versionFromRelease(Map<String, dynamic> release) {
    final tag = (release['tag_name'] ?? '') as String? ?? '';
    final match = RegExp(r'(\d+\.\d+\.\d+)').firstMatch(tag);
    return match?.group(1) ?? '';
  }

  static Future<Map<String, dynamic>?> _getJson(String url, Duration timeout) async {
    final res = await http.get(Uri.parse(url), headers: _headers).timeout(timeout);
    if (res.statusCode != 200) return null;
    final decoded = jsonDecode(utf8.decode(res.bodyBytes));
    return decoded is Map<String, dynamic> ? decoded : null;
  }

  /// مسیر دانلود APK
  static Future<File> targetFile(String version) async {
    // فایل در پوشهٔ cache ذخیره می‌شود چون FileProvider اندروید فقط مسیرهای
    // files/cache را می‌شناسد؛ پوشهٔ app_flutter زیر هیچ‌کدام نیست و باعث
    // خطای «پنجرهٔ نصب باز نشد» می‌شد.
    final dir = await getTemporaryDirectory();
    final updates = Directory(p.join(dir.path, 'updates'));
    if (!await updates.exists()) await updates.create(recursive: true);
    return File(p.join(updates.path, 'mykar-$version.apk'));
  }

  /// دانلود با گزارش پیشرفت (بایت‌های دریافت‌شده، کل، سرعت)
  static Future<File> download(
    UpdateInfo info, {
    required void Function(int received, int total, double bytesPerSecond) onProgress,
    bool Function()? isCancelled,
  }) async {
    final file = await targetFile(info.version);
    if (await file.exists()) await file.delete();
    // پاک‌سازی فایل‌های APK قدیمی‌تر برای آزادکردن فضا
    try {
      final siblings = file.parent.listSync().whereType<File>().where((f) => f.path.endsWith('.apk'));
      for (final old in siblings) {
        if (old.path != file.path) {
          try {
            await old.delete();
          } catch (_) {}
        }
      }
    } catch (_) {}

    final client = http.Client();
    try {
      final req = http.Request('GET', Uri.parse(info.apkUrl));
      req.headers.addAll({'Accept': 'application/octet-stream', 'User-Agent': 'Mykar-Updater'});
      final res = await client.send(req).timeout(const Duration(seconds: 30));
      if (res.statusCode != 200) {
        throw Exception('دانلود ناموفق (کد ${res.statusCode})');
      }
      final total = res.contentLength ?? info.size;
      final sink = file.openWrite();
      var received = 0;
      final started = DateTime.now();
      try {
        await for (final chunk in res.stream) {
          if (isCancelled?.call() == true) break;
          sink.add(chunk);
          received += chunk.length;
          final elapsed = DateTime.now().difference(started).inMilliseconds / 1000.0;
          final speed = elapsed > 0 ? received / elapsed : 0.0;
          onProgress(received, total, speed);
        }
      } finally {
        await sink.flush();
        await sink.close();
      }
    } finally {
      client.close();
    }

    if (info.sha256 != null && info.sha256!.isNotEmpty) {
      final digest = sha256.convert(await file.readAsBytes()).toString();
      if (digest.toLowerCase() != info.sha256!.toLowerCase()) {
        await file.delete();
        throw Exception('فایل دانلودشده معتبر نیست (چک‌سام ناهمخوان) — دوباره تلاش کنید');
      }
    }
    return file;
  }
}
