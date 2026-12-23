import 'package:flutter_test/flutter_test.dart';
import 'package:mykar/core/settings/money_visibility.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('حالت مخفی به‌صورت پیش‌فرض خاموش است', () async {
    SharedPreferences.setMockInitialValues({});
    final notifier = MoneyVisibility();
    await Future<void>.delayed(Duration.zero);
    expect(notifier.state, false);
  });

  test('تغییر وضعیت در حافظهٔ دستگاه ذخیره می‌شود', () async {
    SharedPreferences.setMockInitialValues({});
    final notifier = MoneyVisibility();
    await notifier.toggle();
    expect(notifier.state, true);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('money_hidden'), true);

    final again = MoneyVisibility();
    await Future<void>.delayed(const Duration(milliseconds: 10));
    expect(again.state, true);
  });
}
