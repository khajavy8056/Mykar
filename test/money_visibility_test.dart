import 'package:flutter_test/flutter_test.dart';
import 'package:mykar/core/settings/money_visibility.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('حالت مخفی به‌صورت پیش‌فرض روشن است (مبالغ ستاره)', () async {
    SharedPreferences.setMockInitialValues({});
    final notifier = MoneyVisibility();
    await Future<void>.delayed(Duration.zero);
    expect(notifier.state, true, reason: 'در نسخهٔ ۱.۵ مبالغ به‌صورت پیش‌فرض مخفی هستند');
  });

  test('انتخاب قبلی کاربر (نمایان بودن) حفظ می‌شود', () async {
    SharedPreferences.setMockInitialValues({'money_hidden': false});
    final notifier = MoneyVisibility();
    await Future<void>.delayed(const Duration(milliseconds: 10));
    expect(notifier.state, false);
  });

  test('تغییر وضعیت در حافظهٔ دستگاه ذخیره می‌شود', () async {
    SharedPreferences.setMockInitialValues({});
    final notifier = MoneyVisibility();
    await Future<void>.delayed(const Duration(milliseconds: 10));
    expect(notifier.state, true);
    await notifier.toggle();
    expect(notifier.state, false);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('money_hidden'), false);

    final again = MoneyVisibility();
    await Future<void>.delayed(const Duration(milliseconds: 10));
    expect(again.state, false);
  });
}
