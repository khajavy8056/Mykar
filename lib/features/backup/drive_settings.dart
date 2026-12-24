import 'package:shared_preferences/shared_preferences.dart';

/// کلیدهای دسترسی Google Drive — در حافظهٔ دستگاه ذخیره می‌شوند تا آپلود
/// خودکار و بی‌صدا انجام شود.
///
/// روش: در Google Cloud Console یک «OAuth Client» از نوع Desktop ساخته می‌شود،
/// با آن یک Refresh Token گرفته می‌شود و همین سه مقدار (Client ID / Client Secret /
/// Refresh Token) اینجا وارد می‌شوند. برنامه با Refresh Token هر بار یک Access Token
/// کوتاه‌مدت می‌گیرد و فایل را مستقیم در Drive آپلود می‌کند.
class DriveSettings {
  final String clientId;
  final String clientSecret;
  final String refreshToken;

  /// شناسهٔ پوشهٔ مقصد در Drive (اختیاری — خالی یعنی ریشهٔ My Drive)
  final String folderId;

  /// آپلود خودکار روزانه به Drive (بی‌صدا)
  final bool autoUpload;

  const DriveSettings({
    this.clientId = '',
    this.clientSecret = '',
    this.refreshToken = '',
    this.folderId = '',
    this.autoUpload = false,
  });

  /// فقط وقتی هر سه کلید وارد شده باشد، آپلود خودکار ممکن است
  bool get isConfigured =>
      clientId.trim().isNotEmpty && clientSecret.trim().isNotEmpty && refreshToken.trim().isNotEmpty;

  DriveSettings copyWith({
    String? clientId,
    String? clientSecret,
    String? refreshToken,
    String? folderId,
    bool? autoUpload,
  }) =>
      DriveSettings(
        clientId: clientId ?? this.clientId,
        clientSecret: clientSecret ?? this.clientSecret,
        refreshToken: refreshToken ?? this.refreshToken,
        folderId: folderId ?? this.folderId,
        autoUpload: autoUpload ?? this.autoUpload,
      );

  static const String _kId = 'drive_client_id';
  static const String _kSecret = 'drive_client_secret';
  static const String _kRefresh = 'drive_refresh_token';
  static const String _kFolder = 'drive_folder_id';
  static const String _kAuto = 'drive_auto_upload';

  static Future<DriveSettings> load() async {
    try {
      final p = await SharedPreferences.getInstance();
      return DriveSettings(
        clientId: p.getString(_kId) ?? '',
        clientSecret: p.getString(_kSecret) ?? '',
        refreshToken: p.getString(_kRefresh) ?? '',
        folderId: p.getString(_kFolder) ?? '',
        autoUpload: p.getBool(_kAuto) ?? false,
      );
    } catch (_) {
      return const DriveSettings();
    }
  }

  Future<void> save() async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString(_kId, clientId.trim());
      await p.setString(_kSecret, clientSecret.trim());
      await p.setString(_kRefresh, refreshToken.trim());
      await p.setString(_kFolder, folderId.trim());
      await p.setBool(_kAuto, autoUpload);
    } catch (_) {}
  }

  /// حذف کامل کلیدها (خروج از حساب ابری)
  static Future<void> clear() async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.remove(_kId);
      await p.remove(_kSecret);
      await p.remove(_kRefresh);
      await p.remove(_kFolder);
      await p.remove(_kAuto);
    } catch (_) {}
  }

  /// پوشاندن راز برای نمایش (مثل «••••abcd»)
  static String mask(String value) {
    final v = value.trim();
    if (v.isEmpty) return '—';
    if (v.length <= 4) return '••••';
    return '••••${v.substring(v.length - 4)}';
  }
}
