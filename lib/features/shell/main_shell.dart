import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/backup/auto_backup.dart';
import '../../core/database/app_database.dart';
import '../../core/demo/demo_session.dart';
import '../../core/notifications/local_notifications.dart';
import '../../core/notifications/notification_bootstrap.dart';
import '../../core/data_revision.dart';
import '../../core/providers.dart';
import '../../core/media/stock_image_service.dart';
import '../../core/settings/app_sounds.dart';
import '../../core/system/full_screen.dart';
import '../../core/theme/app_colors.dart';
import '../dashboard/dashboard_screen.dart';
import '../finance/finance_screen.dart';
import '../more/more_screen.dart';
import '../operations/operations_screen.dart';
import '../notifications/notification_center_screen.dart';
import '../projects/projects_screen.dart';

/// ناوبری پایین ۵ بخشی: خانه، پروژه‌ها، مالی، عملیات، بیشتر
class MainShell extends StatefulWidget {
  const MainShell({super.key});
  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> with WidgetsBindingObserver {
  int _index = 0;
  StreamSubscription<List<ConnectivityResult>>? _netSub;
  Timer? _startupTimer;
  Timer? _notifTimer;

  void _go(int i) => setState(() => _index = i);

  /// لمس اعلان سیستمی → همان بخش اعلان‌ها باز می‌شود
  void _openTappedNotification() {
    final payload = LocalNotifications.tappedPayload.value;
    if (payload == null || !mounted) return;
    LocalNotifications.tappedPayload.value = null;
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => const NotificationCenterScreen()));
  }

  /// بکاپ روزانهٔ خودکار — هرگز کاربر را معطل یا با خطا مواجه نمی‌کند
  void _autoBackup() {
    // ignore: discarded_futures
    AutoBackup.runIfDue().catchError((Object _) {});
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // تصویر ابزارهایی که هنوز عکس ندارند: کمی بعد از بالا آمدن برنامه
    _startupTimer = Timer(const Duration(seconds: 6), () => StockImageService.retryPending());
    // بکاپ خودکار روزانه: اولین باز شدن برنامه در هر روز
    Timer(const Duration(seconds: 12), _autoBackup);
    // اعلان‌ها: کمی بعد از بالا آمدن برنامه و سپس هر ۱۵ دقیقه همگام می‌شوند
    Timer(const Duration(seconds: 3), () => NotificationBootstrap.refresh());
    _notifTimer = Timer.periodic(const Duration(minutes: 15), (_) => NotificationBootstrap.refresh());
    LocalNotifications.tappedPayload.addListener(_openTappedNotification);
    // صداها را زود آماده می‌کنیم تا اولین رویداد هم صدا داشته باشد
    Timer(const Duration(seconds: 2), () => AppSounds.warmUp());
    Timer(const Duration(seconds: 6), () => AppSounds.warmUp());
    // صدای کوتاه و نرم خوش‌آمدگویی — یک‌بار در هر اجرای برنامه (بدون تنظیمات)
    Timer(const Duration(milliseconds: 1400), () => AppSounds.welcome());
    // هر بار اینترنت وصل شد، تلاش دوباره (بدون معطل کردن کاربر)
    try {
      _netSub = Connectivity().onConnectivityChanged.listen((results) {
        final online = results.any((r) => r != ConnectivityResult.none);
        if (online) StockImageService.retryPending();
      });
    } catch (_) {}
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // بازگشت به برنامه = فرصت مناسب برای بکاپ روزانه (اگر امروز گرفته نشده)
    if (state == AppLifecycleState.resumed) {
      // بازگشت به برنامه = داده‌ها بدون رفرش دستی تازه می‌شوند
      try {
        refreshAllDataOf(ProviderScope.containerOf(context, listen: false));
      } catch (_) {}
      _autoBackup();
      // اعلان‌ها بعد از بازگشت دوباره همگام و زمان‌بندی می‌شوند
      NotificationBootstrap.refresh(force: true);
      // پس از بازگشت از پس‌زمینه، موتور صدا دوباره گرم می‌شود
      AppSounds.warmUp();
      // بعضی گوشی‌ها پس از بازگشت نوارها را برمی‌گردانند: فول‌اسکرین دوباره اعمال می‌شود
      FullScreenMode.enable();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _netSub?.cancel();
    _startupTimer?.cancel();
    _notifTimer?.cancel();
    LocalNotifications.tappedPayload.removeListener(_openTappedNotification);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      DashboardScreen(onNavigate: _go),
      const ProjectsScreen(),
      const FinanceScreen(),
      const OperationsScreen(),
      const MoreScreen(),
    ];
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      body: Column(children: [
        if (AppDatabase.isDemoMode)
          Material(
            color: AppColors.warning.withOpacity(0.16),
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
                child: Row(children: [
                  const Icon(Icons.visibility_outlined, size: 16, color: AppColors.warning),
                  const SizedBox(width: 6),
                  const Expanded(
                    child: Text('حالت پیش‌نمایش — داده‌های نمایشی (دیتابیس جدا از اطلاعات شما)',
                        style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: AppColors.warning)),
                  ),
                  TextButton(
                    onPressed: () async {
                      await DemoSession.exit();
                      if (!context.mounted) return;
                      resetDataCaches(context);
                      setState(() {});
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('از پیش‌نمایش خارج شدید — اطلاعات واقعی شما بازگشت')),
                      );
                    },
                    style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 8), minimumSize: const Size(0, 30)),
                    child: const Text('خروج', style: TextStyle(fontSize: 11)),
                  ),
                ]),
              ),
            ),
          ),
        Expanded(child: IndexedStack(index: _index, children: pages)),
      ]),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Container(
          margin: const EdgeInsets.fromLTRB(14, 0, 14, 10),
          height: 68,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: isDark ? const [Color(0xFF22394F), Color(0xFF16283D)] : const [Colors.white, Color(0xFFEEF3F9)],
            ),
            borderRadius: BorderRadius.circular(26),
            boxShadow: [
              BoxShadow(color: (isDark ? Colors.black : const Color(0xFF9FB3C8)).withOpacity(0.35), blurRadius: 22, offset: const Offset(0, 10)),
              BoxShadow(color: Colors.white.withOpacity(isDark ? 0.05 : 0.9), blurRadius: 8, offset: const Offset(-3, -3)),
            ],
            border: Border.all(color: isDark ? Colors.white12 : Colors.white, width: 1.4),
          ),
          child: Row(
            children: _items.asMap().entries.map((e) {
              final selected = e.key == _index;
              final color = selected ? AppColors.primary : (isDark ? Colors.white54 : Colors.grey.shade500);
              return Expanded(
                child: InkWell(
                  borderRadius: BorderRadius.circular(22),
                  onTap: () => _go(e.key),
                  splashColor: AppColors.primary.withOpacity(0.05),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 260),
                        curve: Curves.easeOutBack,
                        padding: EdgeInsets.symmetric(horizontal: selected ? 15 : 8, vertical: selected ? 7 : 5),
                        decoration: BoxDecoration(
                          gradient: selected ? AppColors.primaryGradient : null,
                          color: selected ? null : Colors.transparent,
                          borderRadius: BorderRadius.circular(16),
                          boxShadow: selected
                              ? [
                                  BoxShadow(color: AppColors.primary.withOpacity(0.4), blurRadius: 14, offset: const Offset(0, 6)),
                                  BoxShadow(color: Colors.white.withOpacity(0.25), blurRadius: 4, offset: const Offset(-2, -2)),
                                ]
                              : null,
                        ),
                        child: AnimatedScale(
                          duration: const Duration(milliseconds: 260),
                          scale: selected ? 1.08 : 1.0,
                          child: Icon(e.value.$1, color: selected ? Colors.white : color, size: 21),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(e.value.$2,
                          style: TextStyle(
                              fontSize: 9.5,
                              color: selected ? AppColors.primary : color,
                              fontWeight: selected ? FontWeight.bold : FontWeight.normal)),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
        ),
      ),
    );
  }

  static const _items = [
    (Icons.home_rounded, 'خانه'),
    (Icons.apartment_rounded, 'پروژه‌ها'),
    (Icons.account_balance_wallet_rounded, 'مالی'),
    (Icons.construction_rounded, 'عملیات'),
    (Icons.more_horiz_rounded, 'بیشتر'),
  ];
}
