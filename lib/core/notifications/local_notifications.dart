import 'dart:async';
import 'dart:ui' show Color;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../settings/app_sounds.dart';

/// اعلان‌های **سیستمی** «کار من» — با کانال و صداي مخصوص خودشان.
///
/// - روی اندروید یک Channel اختصاصی با صدای [soundRawName] ساخته می‌شود
///   (فایل `android/app/src/main/res/raw/mykar_chime.wav`)؛ پس اعلان هم در
///   حالت باز بودن برنامه و هم بسته بودن آن با همان صدا می‌آید.
/// - روی iOS/دسکتاپ از همان مسیر `show`/`zonedSchedule` استفاده می‌شود.
/// - همهٔ تابع‌ها «امن» هستند: اگر پلاگین آماده نباشد یا اجازه نداشته باشیم،
///   هیچ خطایی به رابط کاربری نمی‌رسد (اعلان فقط نمایش داده نمی‌شود).
class LocalNotifications {
  static final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();

  /// شناسهٔ کانال صدادار (نسخه‌دار تا تنظیمات صدا/کانال دوباره اعمال شود).
  /// v4: صدا با usage=ALARM ساخته می‌شود تا در حالت بی‌صدا/لرزان هم شنیده شود.
  static const String soundChannelId = 'mykar_alerts_sound_v4';
  static const String silentChannelId = 'mykar_alerts_silent_v4';
  static const String soundChannelName = 'اعلان‌های کار من';
  static const String silentChannelName = 'اعلان‌های بی‌صدا';

  /// نام فایل صدا در `res/raw` (بدون پسوند)
  static const String soundRawName = 'mykar_chime';

  static const MethodChannel _native = MethodChannel('com.mykar.app/native');

  static bool _ready = false;
  static bool _soundEnabled = true;
  static bool _permissionAsked = false;

  /// آیا کانال اعلان روی گوشی صدای اختصاصی دارد؟ (اگر نه، خودمان صدا می‌زنیم)
  static bool _channelHasSound = true;

  /// مسیر/شناسهٔ اعلانی که کاربر روی آن زده است (برای رفتن به همان صفحه)
  static final ValueNotifier<String?> tappedPayload = ValueNotifier<String?>(null);

  static bool get isReady => _ready;
  static bool get soundEnabled => _soundEnabled;
  static bool get channelHasSound => _channelHasSound;

  static void setSoundEnabled(bool value) => _soundEnabled = value;

  /// راه‌اندازی یک‌باره (بی‌خطر است اگر چند بار صدا زده شود)
  static Future<void> init({bool requestPermission = false}) async {
    if (_ready) {
      if (requestPermission) await requestPermissions();
      return;
    }
    try {
      tzdata.initializeTimeZones();
      try {
        tz.setLocalLocation(tz.getLocation('Asia/Tehran'));
      } catch (_) {}
      const android = AndroidInitializationSettings('@mipmap/ic_launcher');
      const darwin = DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      );
      const linux = LinuxInitializationSettings(defaultActionName: 'باز کردن');
      await _plugin.initialize(
        const InitializationSettings(android: android, iOS: darwin, macOS: darwin, linux: linux),
        onDidReceiveNotificationResponse: (response) {
          tappedPayload.value = response.payload;
        },
      );
      await _createChannels();
      _ready = true;
      if (requestPermission) await requestPermissions();
    } catch (e) {
      // روی محیط تست/دسکتاپ ممکن است پلاگین نباشد — برنامه باید بی‌وقفه کار کند
      debugPrint('LocalNotifications.init failed: $e');
      _ready = false;
    }
  }

  static Future<void> _createChannels() async {
    final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    // صدای کانال با usage=ALARM تنظیم می‌شود: در حالت بی‌صدا/لرزان هم پخش می‌شود.
    await android?.createNotificationChannel(const AndroidNotificationChannel(
      soundChannelId,
      soundChannelName,
      description: 'یادآوری چک، وظیفه، حضور و هشدارهای مالی — با صدای اختصاصی برنامه',
      importance: Importance.max,
      playSound: true,
      sound: RawResourceAndroidNotificationSound(soundRawName),
      enableVibration: true,
      audioAttributesUsage: AudioAttributesUsage.alarm,
    ));
    await android?.createNotificationChannel(const AndroidNotificationChannel(
      silentChannelId,
      silentChannelName,
      description: 'همان اعلان‌های کار من، بدون صدا',
      importance: Importance.max,
      playSound: false,
      enableVibration: true,
      audioAttributesUsage: AudioAttributesUsage.alarm,
    ));
    // حذف کانال‌های نسخه‌های قبل؛ تنظیمات صدا در اندروید روی کانال قفل می‌شود و
    // کانال قدیمیِ بی‌صدا باعث می‌شد اعلان‌ها بی‌صدا بمانند.
    for (final legacy in const [
      'mykar_alerts_sound_v1',
      'mykar_alerts_sound_v2',
      'mykar_alerts_sound_v3',
      'mykar_alerts_silent_v1',
      'mykar_alerts_silent_v2',
      'mykar_alerts_silent_v3',
    ]) {
      try {
        await android?.deleteNotificationChannel(legacy);
      } catch (_) {}
    }
    // لایهٔ بومی هم کانال را می‌سازد/ترمیم می‌کند و می‌گوید صدا روی کانال هست یا نه
    try {
      final res = await _native.invokeMethod('prepareAlertChannel');
      if (res is Map && res['sound'] is bool) {
        _channelHasSound = res['sound'] as bool;
      }
    } catch (_) {
      _channelHasSound = true;
    }
  }

  /// درخواست اجازهٔ اعلان (اندروید ۱۳+ و iOS)
  static Future<bool> requestPermissions({bool force = false}) async {
    if (_permissionAsked && !force) return true;
    _permissionAsked = true;
    try {
      final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      final granted = await android?.requestNotificationsPermission();
      final ios = _plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();
      final iosGranted = await ios?.requestPermissions(alert: true, badge: true, sound: true);
      return (granted ?? iosGranted) ?? true;
    } catch (_) {
      return true;
    }
  }

  /// آیا اعلان‌ها در گوشی روشن هستند؟
  static Future<bool> areEnabled() async {
    try {
      final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      final enabled = await android?.areNotificationsEnabled();
      return enabled ?? true;
    } catch (_) {
      return true;
    }
  }

  /// نمایش فوری اعلان (برنامه باز است → همان لحظه با صدا)
  static Future<void> show({
    required int id,
    required String title,
    String? body,
    String? payload,
    bool withSound = true,
  }) async {
    if (!_ready) return;
    try {
      await _plugin.show(id, title, body, _details(withSound), payload: payload);
      // اگر کانال گوشی صدای اختصاصی نداشت (کانال قدیمی/بی‌صدا)، صدا را خودمان
      // با استریم آلارم پخش می‌کنیم تا اعلان هیچ‌وقت بی‌صدا نماند.
      if (withSound && _soundEnabled && !_channelHasSound) {
        await AppSounds.play(AppSound.alert);
      }
    } catch (e) {
      debugPrint('LocalNotifications.show failed: $e');
    }
  }

  /// زمان‌بندی اعلان برای آیندهٔ دور (برنامه بسته است → سیستم آن را می‌آورد)
  static Future<void> zoned({
    required int id,
    required DateTime when,
    required String title,
    String? body,
    String? payload,
    bool repeatDaily = false,
    bool withSound = true,
  }) async {
    if (!_ready) return;
    if (when.isBefore(DateTime.now().add(const Duration(seconds: 5)))) return;
    try {
      await _plugin.zonedSchedule(
        id,
        title,
        body,
        tz.TZDateTime.from(when, tz.local),
        _details(withSound),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
        matchDateTimeComponents: repeatDaily ? DateTimeComponents.time : null,
        payload: payload,
      );
    } catch (e) {
      debugPrint('LocalNotifications.zoned failed: $e');
    }
  }

  static Future<void> cancel(int id) async {
    if (!_ready) return;
    try {
      await _plugin.cancel(id);
    } catch (_) {}
  }

  static Future<void> cancelAll() async {
    if (!_ready) return;
    try {
      await _plugin.cancelAll();
    } catch (_) {}
  }

  static Future<int> pendingCount() async {
    if (!_ready) return 0;
    try {
      final pending = await _plugin.pendingNotificationRequests();
      return pending.length;
    } catch (_) {
      return 0;
    }
  }

  static NotificationDetails _details(bool withSound) {
    final sound = _soundEnabled && withSound;
    return NotificationDetails(
      android: AndroidNotificationDetails(
        sound ? soundChannelId : silentChannelId,
        sound ? soundChannelName : silentChannelName,
        channelDescription: 'یادآوری‌های برنامهٔ کار من',
        importance: Importance.max,
        priority: Priority.max,
        playSound: sound,
        enableVibration: true,
        sound: sound ? const RawResourceAndroidNotificationSound(soundRawName) : null,
        audioAttributesUsage: AudioAttributesUsage.alarm,
        category: AndroidNotificationCategory.reminder,
        color: const Color(0xFF1D4ED8),
        visibility: NotificationVisibility.public,
      ),
      iOS: DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: sound,
      ),
      macOS: DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: sound,
      ),
    );
  }
}
