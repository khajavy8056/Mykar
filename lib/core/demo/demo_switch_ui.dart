import 'package:flutter/material.dart';

import '../../features/shell/main_shell.dart';
import '../providers.dart';
import '../utils/error_text.dart';
import 'demo_session.dart';

/// جابه‌جایی بین «اطلاعات واقعی» و «پیش‌نمایش» از دل رابط کاربری.
///
/// چون دیتابیس عوض می‌شود، همهٔ کش‌های داده پاک و صفحهٔ اصلی از نو ساخته
/// می‌شود تا هیچ عدد قدیمی/نمایشی روی اطلاعات واقعی نمایش داده نشود.
Future<void> switchDemoMode(BuildContext context, {required bool enter}) async {
  final navigator = Navigator.of(context);
  try {
    if (enter) {
      await DemoSession.enter();
    } else {
      await DemoSession.exit();
    }
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(friendlyError(e, action: 'تغییر حالت'))),
      );
    }
    return;
  }
  resetDataCaches(context);
  navigator.pushAndRemoveUntil(
    MaterialPageRoute(builder: (_) => const MainShell()),
    (route) => false,
  );
}
