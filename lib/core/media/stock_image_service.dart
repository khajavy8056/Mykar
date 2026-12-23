import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:sqflite/sqflite.dart';

import '../database/app_database.dart';
import 'photo_service.dart';

/// گرفتن خودکار تصویر واقعی برای ابزار/قطعه از اینترنت
///
/// • جستجو بر اساس نام فارسی: اول ویکی‌پدیای فارسی، بعد ویکی‌انبار (Commons) و در
///   آخر Openverse؛ همه بدون کلید و رایگان.
/// • هر بار برای یک نام تازه، از میان نتایج به‌صورت تصادفی انتخاب می‌کند تا
///   تصویرهای متنوع دیده شود.
/// • تصویر دانلودشده در پوشهٔ برنامه ذخیره و در جدول `image_cache` ثبت می‌شود؛
///   بار بعد بدون اینترنت هم همان تصویر استفاده می‌شود (بدون دانلود دوباره).
/// • اگر اینترنت نبود، درخواست در صف می‌ماند و هر بار اتصال برقرار شد دوباره
///   تلاش می‌شود (`retryPending`).
class StockImageService {
  StockImageService._();

  static final Random _rnd = Random();
  static const String _ua = 'Mykar/1.1 (com.mykar.app; offline-first)';
  static const Duration _timeout = Duration(seconds: 14);

  /// نگاشت واژه‌های فارسی حوزهٔ تاسیسات/پنل خورشیدی به عبارت جستجوی انگلیسی
  static const Map<String, String> keywords = {
    'پنل خورشیدی': 'solar panel',
    'پنل': 'solar panel',
    'اینورتر': 'solar inverter',
    'شارژ کنترلر': 'solar charge controller',
    'باتری': 'solar battery',
    'استراکچر': 'solar panel mounting structure',
    'ریل': 'solar mounting rail',
    'کلمپ': 'solar panel clamp',
    'دستگاه جوش': 'welding machine',
    'جوش': 'welding',
    'الکترود': 'welding electrode',
    'سیم جوش': 'welding wire',
    'دریل': 'power drill',
    'پیچ‌گوشتی': 'screwdriver',
    'پیچگوشتی': 'screwdriver',
    'انبردست': 'pliers',
    'آچار': 'wrench',
    'چکش': 'hammer',
    'فرز': 'angle grinder',
    'سنگ': 'cutting disc',
    'متر': 'tape measure',
    'نردبان': 'ladder',
    'کابل': 'electrical cable',
    'سیم': 'electrical wire',
    'کابلشو': 'cable lug',
    'کلید مینیاتوری': 'circuit breaker',
    'فیوز': 'fuse electrical',
    'جعبه تقسیم': 'electrical junction box',
    'مولتی متر': 'multimeter',
    'مولتی‌متر': 'multimeter',
    'کمپرسور': 'air compressor',
    'پمپ': 'water pump',
    'شیلنگ': 'hose',
    'تراز': 'spirit level',
    'قیچی': 'metal shears',
    'دستکش': 'work gloves',
    'کلاه': 'hard hat',
    'طناب': 'rope',
    'بست': 'cable tie',
    'لوله': 'pipe',
    'پروفیل': 'metal profile',
    'ورق': 'sheet metal',
    'گاز': 'gas cylinder',
  };

  static String normalize(String name) => name
      .replaceAll('ي', 'ی')
      .replaceAll('ك', 'ک')
      .replaceAll('\u200c', ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  /// عبارت جستجو برای یک نام ابزار/قطعه (اول تطبیق واژه‌های شناخته‌شده)
  static String queryFor(String name, {String? category, String? kind}) {
    final n = normalize(name);
    final haystack = '$n ${normalize(category ?? '')}'.trim();
    // بلندترین واژهٔ شناخته‌شده اولویت دارد («دستگاه جوش» قبل از «جوش»)
    final keys = keywords.keys.toList()..sort((a, b) => b.length.compareTo(a.length));
    for (final k in keys) {
      // کلیدها هم نرمال می‌شوند تا «پیچ‌گوشتی» با «پیچ گوشتی» یکی باشد
      if (haystack.contains(normalize(k))) return keywords[k]!;
    }
    // عبارت‌های لاتین موجود در نام را همان‌طور استفاده می‌کنیم
    if (RegExp(r'[A-Za-z]{3,}').hasMatch(n)) return n;
    // در نهایت خود نام فارسی (ویکی‌پدیای فارسی معمولاً نتیجه دارد)
    if (n.isNotEmpty) return n;
    return (kind == 'قطعه') ? 'electrical parts' : 'construction tools';
  }

  /// تصویر برای یک عبارت؛ ابتدا کش، بعد دانلود
  static Future<String?> forQuery(String query, {String folder = 'stock'}) async {
    final key = normalize(query);
    if (key.isEmpty) return null;
    final cached = await _readCache(key);
    if (cached != null) return cached;

    final attempts = <Future<_Candidate?> Function()>[
      () => _fromWikipedia(key, 'fa'),
      () => _fromCommons(key),
      () => _fromWikipedia(key, 'en'),
      () => _fromOpenverse(key),
    ];
    for (final attempt in attempts) {
      try {
        final candidate = await attempt();
        if (candidate == null) continue;
        final bytes = await _download(candidate.url);
        if (bytes == null) continue;
        final path = await PhotoService.saveBytes(bytes, folder);
        if (path == null) continue;
        await _writeCache(key, candidate.url, path, candidate.source);
        return PhotoService.encode(path);
      } catch (_) {
        continue;
      }
    }
    return null;
  }

  /// گرفتن تصویر برای یک ابزار و ذخیره در رکورد آن
  static Future<String?> autoAssignTool(String toolId, {required String name, String? category, String? kind}) async {
    final query = queryFor(name, category: category, kind: kind);
    final path = await forQuery(query, folder: 'tools');
    if (path == null) return null;
    try {
      await AppDatabase.update(
        'tools',
        {
          'photo_path': path,
          'photo_url': await _cachedUrl(query),
          'updated_at': DateTime.now().toIso8601String(),
        },
        where: 'id = ?',
        whereArgs: [toolId],
      );
    } catch (_) {}
    return path;
  }

  /// تلاش دوباره برای همهٔ ابزارهایی که هنوز تصویر ندارند
  /// (هنگام باز شدن برنامه و هر بار که اینترنت وصل می‌شود)
  static Future<int> retryPending({int limit = 8}) async {
    int done = 0;
    try {
      final rows = await AppDatabase.query(
        'tools',
        where: "photo_path IS NULL OR photo_path = ''",
        orderBy: 'created_at DESC',
        limit: limit,
      );
      for (final row in rows) {
        final id = row['id'] as String?;
        final name = (row['name'] ?? '') as String;
        if (id == null || name.trim().isEmpty) continue;
        final path = await autoAssignTool(
          id,
          name: name,
          category: row['category'] as String?,
          kind: row['kind'] as String?,
        );
        if (path != null) done++;
      }
    } catch (_) {}
    return done;
  }

  // ---------------------------------------------------------------------------
  // منابع تصویر
  // ---------------------------------------------------------------------------

  static Future<_Candidate?> _fromWikipedia(String query, String lang) async {
    final uri = Uri.https('$lang.wikipedia.org', '/w/api.php', {
      'action': 'query',
      'prop': 'pageimages',
      'piprop': 'thumbnail',
      'pithumbsize': '900',
      'redirects': '1',
      'format': 'json',
      'origin': '*',
      'titles': query,
    });
    final json = await _getJson(uri);
    final pages = json?['query']?['pages'];
    if (pages is! Map) return null;
    final urls = <String>[];
    for (final page in pages.values) {
      final thumb = page?['thumbnail']?['source'];
      if (thumb is String && _looksLikeImage(thumb)) urls.add(thumb);
    }
    if (urls.isEmpty) return null;
    return _Candidate(_pick(urls), 'wikipedia-$lang');
  }

  static Future<_Candidate?> _fromCommons(String query) async {
    final uri = Uri.https('commons.wikimedia.org', '/w/api.php', {
      'action': 'query',
      'format': 'json',
      'generator': 'search',
      'gsrsearch': 'filetype:bitmap $query',
      'gsrnamespace': '6',
      'gsrlimit': '20',
      'prop': 'imageinfo',
      'iiprop': 'url|mime',
      'iiurlwidth': '900',
      'origin': '*',
    });
    final json = await _getJson(uri);
    final pages = json?['query']?['pages'];
    if (pages is! Map) return null;
    final urls = <String>[];
    for (final page in pages.values) {
      final info = page?['imageinfo'];
      if (info is! List || info.isEmpty) continue;
      final thumb = info.first?['thumburl'] ?? info.first?['url'];
      if (thumb is String && _looksLikeImage(thumb)) urls.add(thumb);
    }
    if (urls.isEmpty) return null;
    return _Candidate(_pick(urls), 'commons');
  }

  static Future<_Candidate?> _fromOpenverse(String query) async {
    final uri = Uri.https('api.openverse.org', '/v1/images/', {'q': query, 'page_size': '20'});
    final json = await _getJson(uri);
    final results = json?['results'];
    if (results is! List) return null;
    final urls = <String>[];
    for (final r in results) {
      final u = r?['url'];
      if (u is String && _looksLikeImage(u)) urls.add(u);
    }
    if (urls.isEmpty) return null;
    return _Candidate(_pick(urls), 'openverse');
  }

  static bool _looksLikeImage(String url) {
    final u = url.toLowerCase();
    if (!(u.startsWith('http'))) return false;
    if (u.endsWith('.svg') || u.contains('.svg.')) return false;
    return true;
  }

  static String _pick(List<String> urls) {
    // انتخاب تصادفی از میان نتایج (هر ثبت تازه تصویر متفاوت می‌گیرد)
    final unique = urls.toSet().toList();
    unique.shuffle(_rnd);
    return unique.first;
  }

  static Future<Map<String, dynamic>?> _getJson(Uri uri) async {
    try {
      final res = await http.get(uri, headers: {'User-Agent': _ua, 'Accept': 'application/json'}).timeout(_timeout);
      if (res.statusCode != 200) return null;
      final decoded = jsonDecode(utf8.decode(res.bodyBytes));
      return decoded is Map<String, dynamic> ? decoded : null;
    } catch (_) {
      return null;
    }
  }

  static Future<Uint8List?> _download(String url) async {
    try {
      final res = await http.get(Uri.parse(url), headers: {'User-Agent': _ua}).timeout(_timeout);
      if (res.statusCode != 200 || res.bodyBytes.length < 2500) return null;
      final ct = res.headers['content-type'] ?? '';
      if (ct.isNotEmpty && !ct.startsWith('image')) return null;
      return res.bodyBytes;
    } catch (_) {
      return null;
    }
  }

  // ---------------------------------------------------------------------------
  // کش
  // ---------------------------------------------------------------------------

  static Future<String?> _readCache(String query) async {
    try {
      final rows = await AppDatabase.query('image_cache', where: 'query = ?', whereArgs: [query], limit: 1);
      if (rows.isEmpty) return null;
      final key = rows.first['local_path'] as String?;
      if (key != null && await PhotoService.exists(key)) return key;
      return null;
    } catch (_) {
      return null;
    }
  }

  static Future<String?> _cachedUrl(String query) async {
    try {
      final rows = await AppDatabase.query('image_cache', where: 'query = ?', whereArgs: [normalize(query)], limit: 1);
      return rows.isEmpty ? null : rows.first['url'] as String?;
    } catch (_) {
      return null;
    }
  }

  static Future<void> _writeCache(String query, String url, String localPath, String source) async {
    try {
      final db = await AppDatabase.database;
      // هر عبارت فقط یک ردیف کش دارد؛ نسخهٔ قبلی جایگزین می‌شود
      await db.delete('image_cache', where: 'query = ?', whereArgs: [query]);
      await db.insert('image_cache', {
        'id': 'img-${DateTime.now().microsecondsSinceEpoch}',
        'query': query,
        'url': url,
        'local_path': PhotoService.encode(localPath),
        'source': source,
        'created_at': DateTime.now().toIso8601String(),
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    } catch (_) {}
  }

  /// حجم کش تصاویر (برای نمایش در تنظیمات)
  static Future<int> cacheSize() async {
    int total = 0;
    try {
      final rows = await AppDatabase.query('image_cache');
      for (final r in rows) {
        final path = PhotoService.localPath(r['local_path'] as String?);
        if (path == null) continue;
        final f = File(path);
        if (await f.exists()) total += await f.length();
      }
    } catch (_) {}
    return total;
  }

  /// پاک کردن کش تصاویر (فایل‌ها و ردیف‌ها)
  static Future<void> clearCache() async {
    try {
      final rows = await AppDatabase.query('image_cache');
      for (final r in rows) {
        await PhotoService.deleteKey(r['local_path'] as String?);
      }
      final db = await AppDatabase.database;
      await db.delete('image_cache');
    } catch (_) {}
  }
}

class _Candidate {
  final String url;
  final String source;
  const _Candidate(this.url, this.source);
}
