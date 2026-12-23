import 'package:shared_preferences/shared_preferences.dart';

/// تنظیمات اتصال WebDAV/هاست — در حافظهٔ دستگاه ذخیره می‌شود تا
/// آپلود خودکار روزانه بدون ورود دوبارهٔ اطلاعات انجام شود.
class WebDavSettings {
  final String url;
  final String username;
  final String password;
  final String dir;
  /// آپلود خودکار نسخهٔ روزانه روی هاست
  final bool autoUpload;

  const WebDavSettings({
    this.url = '',
    this.username = '',
    this.password = '',
    this.dir = 'mykar',
    this.autoUpload = false,
  });

  bool get isConfigured => url.trim().isNotEmpty;

  WebDavSettings copyWith({String? url, String? username, String? password, String? dir, bool? autoUpload}) =>
      WebDavSettings(
        url: url ?? this.url,
        username: username ?? this.username,
        password: password ?? this.password,
        dir: dir ?? this.dir,
        autoUpload: autoUpload ?? this.autoUpload,
      );

  static const String _kUrl = 'webdav_url';
  static const String _kUser = 'webdav_user';
  static const String _kPass = 'webdav_pass';
  static const String _kDir = 'webdav_dir';
  static const String _kAuto = 'webdav_auto';

  static Future<WebDavSettings> load() async {
    try {
      final p = await SharedPreferences.getInstance();
      return WebDavSettings(
        url: p.getString(_kUrl) ?? '',
        username: p.getString(_kUser) ?? '',
        password: p.getString(_kPass) ?? '',
        dir: p.getString(_kDir) ?? 'mykar',
        autoUpload: p.getBool(_kAuto) ?? false,
      );
    } catch (_) {
      return const WebDavSettings();
    }
  }

  Future<void> save() async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString(_kUrl, url);
      await p.setString(_kUser, username);
      await p.setString(_kPass, password);
      await p.setString(_kDir, dir);
      await p.setBool(_kAuto, autoUpload);
    } catch (_) {}
  }
}
