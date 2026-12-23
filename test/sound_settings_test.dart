import 'package:flutter_test/flutter_test.dart';
import 'package:mykar/core/settings/app_sounds.dart';

void main() {
  test('پیش‌فرض: صداها فعال و ولوم ۰.۸', () {
    const s = SoundSettings();
    expect(s.enabled, isTrue);
    expect(s.volume, 0.8);
    expect(s.mutedNames, isEmpty);
    for (final sound in AppSound.values) {
      expect(shouldPlaySound(sound: sound, settings: s), isTrue);
    }
  });

  test('غیرفعال‌کردن کلی، همهٔ صداها را می‌بندد', () {
    const s = SoundSettings(enabled: false);
    expect(shouldPlaySound(sound: AppSound.income, settings: s), isFalse);
  });

  test('ولوم صفر یعنی پخش نشود', () {
    const s = SoundSettings(volume: 0);
    expect(shouldPlaySound(sound: AppSound.checkin, settings: s), isFalse);
  });

  test('دستهٔ خاموش فقط همان صدا را می‌بندد', () {
    const s = SoundSettings(mutedNames: {'income'});
    expect(shouldPlaySound(sound: AppSound.income, settings: s), isFalse);
    expect(shouldPlaySound(sound: AppSound.expense, settings: s), isTrue);
  });

  test('حالت بی‌صدای دستگاه رعایت می‌شود', () {
    const s = SoundSettings();
    expect(shouldPlaySound(sound: AppSound.salary, settings: s, silentMode: true), isFalse);
  });

  test('هر رویداد نام کانال مستقل دارد (صدای غیرتکراری)', () {
    final names = AppSound.values.map((s) => s.channelName).toSet();
    expect(names.length, AppSound.values.length);
    expect(names, containsAll(['checkin', 'checkout', 'income', 'expense', 'salary', 'success']));
  });
}
