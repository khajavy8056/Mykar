import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'database/app_database.dart';

/// ---------------------------------------------------------------------------
/// به‌روزرسانی خودکار داده‌ها (بدون رفرش دستی)
/// ---------------------------------------------------------------------------
/// هر نوشتن در دیتابیس (ثبت تراکنش، پرداخت حقوق، حضور، پروژه، ابزار، ...) یک
/// سیگنال می‌فرستد؛ همهٔ Providerهای داده به [dataRevisionProvider] وابسته‌اند،
/// پس فهرست‌ها، «آخرین تراکنش‌ها»، موجودی و گزارش‌ها همان لحظه تازه می‌شوند.
final dbChangeTickProvider = StreamProvider<int>((ref) {
  var revision = 0;
  final controller = StreamController<int>();
  Timer? debounce;
  final sub = AppDatabase.changes.listen((table) {
    // تنظیمات ظاهری روی داده‌های مالی اثری ندارد
    if (table == 'settings') return;
    debounce?.cancel();
    // چند نوشتن پشت‌سرهم (مثلاً سند حقوق + رکورد پرداخت) یک‌بار تازه‌سازی می‌شود
    debounce = Timer(const Duration(milliseconds: 300), () {
      revision++;
      if (!controller.isClosed) controller.add(revision);
    });
  });
  ref.onDispose(() {
    debounce?.cancel();
    sub.cancel();
    controller.close();
  });
  return controller.stream;
});

/// درخواست تازه‌سازی دستی (مثلاً بازگشت برنامه از پس‌زمینه)
final manualRefreshProvider = StateProvider<int>((ref) => 0);

/// شمارندهٔ نهایی تغییر داده — داده‌ها به این وابسته‌اند
final dataRevisionProvider = Provider<int>((ref) {
  final auto = ref.watch(dbChangeTickProvider).value ?? 0;
  final manual = ref.watch(manualRefreshProvider);
  return auto + manual;
});

/// تازه‌سازی فوری از داخل ویجت‌ها
void refreshAllData(WidgetRef ref) {
  ref.read(manualRefreshProvider.notifier).state++;
}

/// تازه‌سازی از جایی که به ProviderContainer دسترسی داریم (مثل MainShell)
void refreshAllDataOf(ProviderContainer container) {
  container.read(manualRefreshProvider.notifier).state++;
}
