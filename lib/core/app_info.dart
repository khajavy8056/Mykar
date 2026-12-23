/// اطلاعات نسخه برنامه — یک منبع واحد برای نمایش و مقایسه با نسخه منتشرشده
class AppInfo {
  AppInfo._();

  /// باید با مقدار `version:` در pubspec.yaml یکی باشد
  static const String version = '1.1.0';

  /// مخزن رسمی گیت‌هاب — به‌روزرسانی همیشه از همین مخزن (شاخه main) خوانده می‌شود
  static const String repo = 'khajavy8056/Mykar';

  /// تگ نسخه نصبی در GitHub Releases
  static const String releaseTag = 'apk-latest';

  static const String appName = 'کار و کاسبی من';

  static String get releaseUrl => 'https://github.com/$repo/releases/tag/$releaseTag';
}
