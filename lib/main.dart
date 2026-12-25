import 'dart:async';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/database/app_database.dart';
import 'core/demo/demo_cleanup.dart';
import 'core/providers.dart';
import 'core/settings/app_settings.dart';
import 'core/notifications/notification_bootstrap.dart';
import 'core/settings/app_sounds.dart';
import 'core/system/full_screen.dart';
import 'core/theme/app_colors.dart';
import 'core/theme/app_theme.dart';
import 'core/utils/clock_service.dart';
import 'features/shell/main_shell.dart';
import 'features/onboarding/onboarding_screen.dart';
import 'features/settings/lock_screen.dart';

/// نقطه ورود: هیچ کار سنگینی پیش از اولین فریم انجام نمی‌شود.
/// UI فوراً بالا می‌آید و راه‌اندازی (دیتابیس/تنظیمات) با صفحه برندینگ و
/// مدیریت خطا انجام می‌شود تا برنامه هرگز روی صفحه اسپلش گیر نکند.
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // برنامه در حالت تمام‌صفحه باز می‌شود (نوارها با کشیدن از لبه ظاهر می‌شوند)
  FullScreenMode.enable();
  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    AppDatabase.logStartupError(details.exceptionAsString(), details.stack);
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    AppDatabase.logStartupError(error, stack);
    return true;
  };
  // در تولید، خطای ویجت نباید صفحه خاکستری بی‌پیام بدهد
  ErrorWidget.builder = (details) => Material(
        color: const Color(0xFFF6F8FB),
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              const Icon(Icons.warning_amber_rounded, size: 40, color: Colors.orange),
              const SizedBox(height: 12),
              const Text('نمایش این بخش با خطا مواجه شد', style: TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 6),
              const Text('اطلاعات شما محفوظ است. یک‌بار به عقب برگردید یا برنامه را باز کنید.',
                  textAlign: TextAlign.center, style: TextStyle(fontSize: 11)),
            ]),
          ),
        ),
      );
  runApp(const ProviderScope(child: AppBootstrap()));
}

/// راه‌اندازی با وضعیت قابل مشاهده: در حال آماده‌سازی / آماده / خطا
class AppBootstrap extends StatefulWidget {
  const AppBootstrap({super.key});

  @override
  State<AppBootstrap> createState() => _AppBootstrapState();
}

class _AppBootstrapState extends State<AppBootstrap> {
  bool _ready = false;
  String? _error;
  String _themeMode = 'system';
  String _phase = 'در حال آماده‌سازی پایگاه داده…';

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    setState(() {
      _error = null;
      _ready = false;
      _phase = 'در حال آماده‌سازی پایگاه داده…';
    });
    try {
      // همیشه با دیتابیس واقعی بالا می‌آییم؛ پیش‌نمایش هرگز خودکار شروع نمی‌شود
      AppDatabase.isDemoMode = false;
      await AppDatabase.database.timeout(const Duration(seconds: 40));
      // پاک‌سازی یک‌بارهٔ بقایای دادهٔ نمایشی نسخه‌های قدیمی از دیتابیس واقعی
      // (با نسخهٔ اضطراری؛ فقط رکوردهای شناسه‌دار demo- و وابسته‌هایشان)
      try {
        final cleanup = await DemoCleanup.runOnce().timeout(const Duration(seconds: 20));
        if (cleanup.removed > 0) {
          await AppDatabase.logStartupError('DEMO_CLEANUP: ${cleanup.report}');
        }
      } catch (e) {
        AppDatabase.logStartupError('DEMO_CLEANUP_FAILED: $e');
      }
      // ساعت ذخیره‌شده بارگذاری و در پس‌زمینه با اینترنت همگام می‌شود
      // (اجرای برنامه را معطل نمی‌کند؛ در نبود اینترنت ساعت گوشی استفاده می‌شود)
      try {
        await ClockService.load().timeout(const Duration(seconds: 5));
      } catch (_) {}
      ClockService.syncInBackground();
      // تنظیمات برنامه (نام مدیر/شرکت، واحد پول، ساعت کاری) برای داشبورد و سلام
      try {
        await AppSettings.load(force: true).timeout(const Duration(seconds: 6));
        await AppSounds.load().timeout(const Duration(seconds: 3));
      } catch (_) {}
      // اعلان‌های سیستمی: کانال + اجازه + همگام‌سازی اولیه + زمان‌بندی آینده
      // (اجرای برنامه را معطل نمی‌کند)
      unawaited(NotificationBootstrap.refresh(force: true, requestPermission: true)
          .catchError((Object _) {}));
      if (!mounted) return;
      setState(() => _phase = 'بارگذاری تنظیمات…');
      String mode = 'system';
      try {
        final prefs = await SharedPreferences.getInstance().timeout(const Duration(seconds: 12));
        mode = prefs.getString('theme_mode') ?? 'system';
      } catch (e) {
        // تنظیمات نمایشی نباید مانع ورود به برنامه شود
        AppDatabase.logStartupError(e);
      }
      if (!mounted) return;
      setState(() {
        _themeMode = mode;
        _ready = true;
      });
    } catch (e, st) {
      AppDatabase.logStartupError(e, st);
      if (!mounted) return;
      setState(() => _error = e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_ready) {
      return ProviderScope(
        overrides: [themeModeProvider.overrideWith((ref) => _themeMode)],
        child: const MykarApp(),
      );
    }
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      locale: const Locale('fa', 'IR'),
      supportedLocales: const [Locale('fa', 'IR'), Locale('en', 'US')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: (context, child) => Directionality(textDirection: TextDirection.rtl, child: child ?? const SizedBox.shrink()),
      home: _error == null
          ? _SplashScreen(phase: _phase)
          : _StartupErrorScreen(message: _error!, onRetry: _start),
    );
  }
}

/// صفحه برندینگ راه‌اندازی — روشن/تیره، با انیمیشن ملایم
class _SplashScreen extends StatelessWidget {
  final String phase;
  const _SplashScreen({required this.phase});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
            colors: isDark
                ? [const Color(0xFF0F1E33), const Color(0xFF132A45)]
                : [const Color(0xFFF6F8FB), const Color(0xFFE8EFF7)],
          ),
        ),
        child: Center(
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0.86, end: 1),
            duration: const Duration(milliseconds: 700),
            curve: Curves.easeOutBack,
            builder: (c, v, child) => Transform.scale(scale: v, child: child),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Container(
                width: 112,
                height: 112,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(30),
                  boxShadow: [
                    BoxShadow(color: AppColors.primary.withOpacity(0.35), blurRadius: 28, offset: const Offset(0, 12)),
                  ],
                ),
                clipBehavior: Clip.antiAlias,
                child: Image.asset('assets/branding/app_icon.png', fit: BoxFit.cover,
                    errorBuilder: (c, e, s) => Container(
                          decoration: const BoxDecoration(gradient: AppColors.primaryGradient),
                          child: const Icon(Icons.handyman_rounded, color: Colors.white, size: 52),
                        )),
              ),
              const SizedBox(height: 22),
              Text('کار من',
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: isDark ? Colors.white : AppColors.primary)),
              const SizedBox(height: 6),
              Text('پروژه، نیرو، ابزار و حساب‌وکتاب',
                  style: TextStyle(fontSize: 12, color: isDark ? Colors.white70 : Colors.grey.shade600)),
              const SizedBox(height: 30),
              SizedBox(
                width: 130,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: const LinearProgressIndicator(minHeight: 4),
                ),
              ),
              const SizedBox(height: 12),
              Text(phase, style: TextStyle(fontSize: 11, color: isDark ? Colors.white54 : Colors.grey.shade500)),
            ]),
          ),
        ),
      ),
    );
  }
}

/// صفحه خطای راه‌اندازی: پیام روشن + تلاش دوباره + راه بازیابی
class _StartupErrorScreen extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;
  const _StartupErrorScreen({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(color: AppColors.danger.withOpacity(0.1), shape: BoxShape.circle),
                child: const Icon(Icons.report_problem_outlined, color: AppColors.danger, size: 34),
              ),
              const SizedBox(height: 16),
              const Text('آماده‌سازی برنامه انجام نشد', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              const Text(
                'داده‌های شما پاک نشده است. می‌توانید دوباره تلاش کنید.',
                style: TextStyle(fontSize: 12),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: Colors.black.withOpacity(0.05), borderRadius: BorderRadius.circular(12)),
                child: Text(message, style: const TextStyle(fontSize: 10), maxLines: 6, overflow: TextOverflow.ellipsis),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton.icon(onPressed: onRetry, icon: const Icon(Icons.refresh), label: const Text('تلاش دوباره')),
              ),
              const SizedBox(height: 10),
              TextButton(
                onPressed: () async {
                  final ok = await showDialog<bool>(
                    context: context,
                    builder: (c) => AlertDialog(
                      title: const Text('ساخت پایگاه داده جدید'),
                      content: const Text(
                          'اگر فایل پایگاه داده خراب شده باشد، برنامه یک نسخه پشتیبان از فایل خراب نگه می‌دارد و از نو شروع می‌کند. ادامه می‌دهید؟'),
                      actions: [
                        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('انصراف')),
                        FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('بله، بساز')),
                      ],
                    ),
                  );
                  if (ok == true) {
                    await AppDatabase.resetLocalDatabase();
                    if (context.mounted) Navigator.of(context).pop();
                    onRetry();
                  }
                },
                child: const Text('بازنشانی پایگاه داده (آخرین راه‌حل)'),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

class MykarApp extends ConsumerWidget {
  const MykarApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(themeModeProvider);
    final themeMode = switch (mode) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
    return MaterialApp(
      title: 'کار من',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: themeMode,
      locale: const Locale('fa', 'IR'),
      supportedLocales: const [Locale('fa', 'IR'), Locale('en', 'US')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: (context, child) => Directionality(
        textDirection: TextDirection.rtl,
        child: child ?? const SizedBox.shrink(),
      ),
      home: const AppGate(),
    );
  }
}

/// دروازهٔ برنامه: راه‌اندازی اولیه (یک‌بار) → قفل ورود (اگر فعال باشد) → صفحه اصلی
class AppGate extends StatefulWidget {
  const AppGate({super.key});

  @override
  State<AppGate> createState() => _AppGateState();
}

class _AppGateState extends State<AppGate> {
  bool? _onboarded;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      await AppSettings.load();
    } catch (_) {}
    if (!mounted) return;
    setState(() => _onboarded = AppSettings.onboardingCompleted);
  }

  @override
  Widget build(BuildContext context) {
    if (_onboarded == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_onboarded == false) {
      return OnboardingScreen(
        onFinished: () {
          AppSettings.load(force: true);
          setState(() => _onboarded = true);
        },
      );
    }
    return const LockScreen(child: MainShell());
  }
}
