import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// صداهای اختصاصی برنامه — هر رویداد صدای خودش را دارد و فقط پس از
/// موفقیت قطعی عملیات پخش می‌شود.
enum AppSound { checkin, checkout, income, expense, salary, success }

extension AppSoundName on AppSound {
  String get channelName => switch (this) {
        AppSound.checkin => 'checkin',
        AppSound.checkout => 'checkout',
        AppSound.income => 'income',
        AppSound.expense => 'expense',
        AppSound.salary => 'salary',
        AppSound.success => 'success',
      };

  String get label => switch (this) {
        AppSound.checkin => 'ثبت ورود کارکنان',
        AppSound.checkout => 'ثبت خروج کارکنان',
        AppSound.income => 'ثبت دریافتی',
        AppSound.expense => 'ثبت مخارج',
        AppSound.salary => 'پرداخت حقوق',
        AppSound.success => 'موفقیت عمومی',
      };
}

/// تنظیمات صدا (قابل ذخیره در حافظهٔ دستگاه)
class SoundSettings {
  final bool enabled;
  final double volume;
  final Set<String> mutedNames;

  const SoundSettings({this.enabled = true, this.volume = 0.8, this.mutedNames = const {}});

  SoundSettings copyWith({bool? enabled, double? volume, Set<String>? mutedNames}) => SoundSettings(
        enabled: enabled ?? this.enabled,
        volume: volume ?? this.volume,
        mutedNames: mutedNames ?? this.mutedNames,
      );
}

/// تصمیم خالص «آیا این صدا پخش شود؟» — بدون وابستگی به پلتفرم، قابل تست
bool shouldPlaySound({
  required AppSound sound,
  required SoundSettings settings,
  bool silentMode = false,
}) {
  if (!settings.enabled) return false;
  if (settings.volume <= 0) return false;
  if (settings.mutedNames.contains(sound.channelName)) return false;
  if (silentMode) return false;
  return true;
}

class AppSounds {
  AppSounds._();

  static const MethodChannel _channel = MethodChannel('com.mykar.app/native');

  static const String _kEnabled = 'sound_enabled';
  static const String _kVolume = 'sound_volume';
  static const String _kMuted = 'sound_muted';

  static final ValueNotifier<SoundSettings> settings = ValueNotifier(const SoundSettings());

  static Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final muted = prefs.getStringList(_kMuted) ?? const <String>[];
      settings.value = SoundSettings(
        enabled: prefs.getBool(_kEnabled) ?? true,
        volume: (prefs.getDouble(_kVolume) ?? 0.8).clamp(0.0, 1.0),
        mutedNames: muted.toSet(),
      );
    } catch (_) {}
  }

  static Future<void> update(SoundSettings next) async {
    settings.value = next;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_kEnabled, next.enabled);
      await prefs.setDouble(_kVolume, next.volume);
      await prefs.setStringList(_kMuted, next.mutedNames.toList());
    } catch (_) {}
  }

  static Future<void> toggleEnabled(bool value) =>
      update(settings.value.copyWith(enabled: value));

  static Future<void> setVolume(double value) =>
      update(settings.value.copyWith(volume: value.clamp(0.0, 1.0)));

  static Future<void> toggleCategory(AppSound sound, bool enabled) {
    final muted = {...settings.value.mutedNames};
    if (enabled) {
      muted.remove(sound.channelName);
    } else {
      muted.add(sound.channelName);
    }
    return update(settings.value.copyWith(mutedNames: muted));
  }

  /// پخش صدا — فقط بعد از موفقیت واقعی عملیات فراخوانی شود.
  /// خروجی: آیا پخش انجام شد (برای تست و لاگ).
  static Future<bool> play(AppSound sound, {bool force = false}) async {
    final s = settings.value;
    if (!force && !shouldPlaySound(sound: sound, settings: s)) return false;
    try {
      final played = await _channel.invokeMethod<bool>('playSound', {
        'name': sound.channelName,
        'volume': force ? (s.volume <= 0 ? 0.6 : s.volume) : s.volume,
      });
      return played ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> stop() async {
    try {
      await _channel.invokeMethod('stopSounds');
    } catch (_) {}
  }
}
