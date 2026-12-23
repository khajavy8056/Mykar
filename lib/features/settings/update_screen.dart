import '../../core/utils/error_text.dart';
import 'dart:io';

import 'package:flutter/material.dart';

import '../../core/app_info.dart';
import '../../core/database/activity_log.dart';
import '../../core/theme/app_colors.dart';
import '../../core/update/apk_installer.dart';
import '../../core/update/update_service.dart';
import '../../core/utils/persian_utils.dart';
import '../../core/widgets/common_widgets.dart';

/// به‌روزرسانی مستقیم داخل برنامه:
/// بررسی نسخه از GitHub → دانلود با نوار پیشرفت (حجم/سرعت) → نصب بدون خروج از برنامه
class UpdateScreen extends StatefulWidget {
  const UpdateScreen({super.key});

  @override
  State<UpdateScreen> createState() => _UpdateScreenState();
}

class _UpdateScreenState extends State<UpdateScreen> with WidgetsBindingObserver {
  /// فایلی که منتظر اجازهٔ نصب است؛ بعد از برگشت از تنظیمات، دوباره نصب امتحان می‌شود
  File? _pendingInstall;
  bool _awaitingPermission = false;
  bool _checking = false;
  bool _downloading = false;
  bool _busy = false;
  UpdateCheckResult? _result;
  String? _status;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _check();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// کاربر از صفحهٔ «اجازهٔ نصب» برگشته است: اگر اجازه داده شده، نصب را ادامه بده
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    final pending = _pendingInstall;
    if (!_awaitingPermission || pending == null) return;
    _awaitingPermission = false;
    _pendingInstall = pending;
    Future.delayed(const Duration(milliseconds: 400), () {
      if (mounted) _startInstall(pending);
    });
  }

  /// تلاش برای باز کردن نصب‌کننده با پیام‌های روشن و پشتیبانی از اجازهٔ نصب
  Future<void> _startInstall(File file) async {
    if (!mounted) return;
    final allowed = await ApkInstaller.canInstall();
    if (!allowed) {
      _pendingInstall = file;
      _awaitingPermission = true;
      if (mounted) {
        showAppSnack(context, 'برای نصب، اجازهٔ «نصب برنامه‌های ناشناس» را برای «کار من» فعال کنید', isError: true);
      }
      await ApkInstaller.openSettings();
      return;
    }
    final res = await ApkInstaller.install(file.path);
    if (!mounted) return;
    if (res.ok) {
      _pendingInstall = null;
      showAppSnack(context, res.userMessage);
      return;
    }
    if (res.needsPermission) {
      _pendingInstall = file;
      _awaitingPermission = true;
      showAppSnack(context, res.userMessage, isError: true);
      await ApkInstaller.openSettings();
      return;
    }
    // ثبت خطا برای پیگیری (متن فنی فقط در تاریخچهٔ رویدادها می‌ماند)
    try {
      await ActivityLog.add(
        entityType: 'update',
        action: 'نصب به‌روزرسانی ناموفق',
        after: res.code,
        note: res.detail,
      );
    } catch (_) {}
    if (mounted) {
      showAppSnack(context, '${res.userMessage}${res.code == 'no_installer' ? '' : ' (کد: ${res.code})'}', isError: true);
    }
  }

  Future<void> _check() async {
    if (_checking) return;
    setState(() {
      _checking = true;
      _status = null;
    });
    final res = await UpdateService.check();
    if (!mounted) return;
    setState(() {
      _checking = false;
      _result = res;
      _status = res.message;
    });
  }

  Future<void> _startDownloadAndInstall(UpdateInfo info) async {
    if (_downloading || _busy) return;
    // اجازه نصب از منابع ناشناس
    final canInstall = await ApkInstaller.canInstall();
    if (!mounted) return;
    if (!canInstall) {
      final go = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('اجازه نصب لازم است'),
          content: const Text('برای نصب نسخه جدید داخل همین برنامه، اجازه «نصب برنامه‌های ناشناس» را برای «کار من» فعال کنید.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('بعداً')),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('باز کردن تنظیمات')),
          ],
        ),
      );
      if (go == true) {
        await ApkInstaller.openSettings();
      }
      if (!mounted) return;
      if (go != true) return;
    }

    setState(() {
      _downloading = true;
      _busy = true;
    });

    var cancelled = false;
    var received = 0;
    var total = info.size;
    var speed = 0.0;
    var dialogClosed = false;
    StateSetter? progressRefresh;

    void closeProgress() {
      if (dialogClosed) return;
      dialogClosed = true;
      if (mounted && Navigator.of(context, rootNavigator: true).canPop()) {
        Navigator.of(context, rootNavigator: true).pop();
      }
    }

    // پنجره پیشرفت — پاپ‌آپ داخل خود برنامه
    // ignore: unawaited_futures
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (c) => StatefulBuilder(
        builder: (c, setDialogState) {
          progressRefresh = setDialogState;
          final percent = total > 0 ? (received / total).clamp(0.0, 1.0) : 0.0;
          final receivedMb = received / (1024 * 1024);
          final totalMb = total / (1024 * 1024);
          final speedMb = speed / (1024 * 1024);
          final remainingSec = speed > 0 && total > received ? ((total - received) / speed).round() : null;
          return AlertDialog(
            title: Row(children: const [
              Icon(Icons.system_update_alt, color: AppColors.primary),
              SizedBox(width: 8),
              Expanded(child: Text('در حال دانلود نسخه جدید', style: TextStyle(fontSize: 15))),
            ]),
            content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('نسخه ${PersianUtils.toFa(info.version)} — ${info.sizeText}', style: const TextStyle(fontSize: 11)),
              const SizedBox(height: 14),
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: LinearProgressIndicator(value: percent <= 0 ? null : percent, minHeight: 12),
              ),
              const SizedBox(height: 10),
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                Text('${PersianUtils.toFaNum((percent * 100).round())}٪', style: const TextStyle(fontWeight: FontWeight.bold)),
                Text('${receivedMb.toStringAsFixed(1)} از ${totalMb.toStringAsFixed(1)} مگابایت', style: const TextStyle(fontSize: 11)),
              ]),
              const SizedBox(height: 6),
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                Text('سرعت: ${PersianUtils.toFa(speedMb.toStringAsFixed(2))} مگابایت/ثانیه', style: const TextStyle(fontSize: 11)),
                if (remainingSec != null)
                  Text('باقی‌مانده: ${PersianUtils.toFaNum(remainingSec)} ثانیه', style: const TextStyle(fontSize: 11)),
              ]),
              const SizedBox(height: 8),
              Text('پس از پایان دانلود، پنجره نصب اندروید باز می‌شود و بدون خروج از برنامه نصب را تأیید می‌کنید.',
                  style: TextStyle(fontSize: 10, color: AppColors.textMuted(Theme.of(c).brightness))),
            ]),
            actions: [
              TextButton(
                onPressed: () {
                  cancelled = true;
                  dialogClosed = true;
                  Navigator.pop(c);
                },
                child: const Text('لغو'),
              ),
            ],
          );
        },
      ),
    );

    File? downloaded;
    Object? failure;
    try {
      downloaded = await UpdateService.download(
        info,
        onProgress: (r, t, s) {
          received = r;
          if (t > 0) total = t;
          speed = s;
          progressRefresh?.call(() {});
        },
        isCancelled: () => cancelled,
      );
    } catch (e) {
      failure = e;
    }

    closeProgress();
    if (!mounted) return;
    setState(() {
      _downloading = false;
      _busy = false;
    });

    if (cancelled) {
      showAppSnack(context, 'دانلود لغو شد');
      return;
    }
    if (failure != null) {
      showAppSnack(context, '$failure', isError: true);
      return;
    }

    try {
      final file = downloaded;
      if (file == null || !mounted) return;
      await _startInstall(file);
    } catch (e) {
      if (mounted) showAppSnack(context, friendlyError(e, action: 'باز کردن پنجرهٔ نصب'), isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final muted = AppColors.textMuted(Theme.of(context).brightness);
    final result = _result;
    final info = result?.info;
    return Scaffold(
      appBar: AppBar(title: const Text('به‌روزرسانی برنامه')),
      body: RefreshIndicator(
        onRefresh: _check,
        child: ListView(padding: const EdgeInsets.all(16), children: [
          GlassCard(
            gradient: AppColors.primaryGradient,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Row(children: [
                Icon(Icons.verified_user, color: Colors.white, size: 20),
                SizedBox(width: 8),
                Text('نسخه نصب‌شده', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
              ]),
              const SizedBox(height: 10),
              Text('نسخه ${PersianUtils.toFa(AppInfo.version)}', style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold)),
              const SizedBox(height: 4),
              Text('به‌روزرسانی مستقیم از مخزن رسمی (${AppInfo.repo} — شاخه main)',
                  style: const TextStyle(color: Colors.white70, fontSize: 10.5)),
            ]),
          ),
          const SizedBox(height: 14),
          if (_checking) const LinearProgressIndicator(),
          if (!_checking) ...[
            if (result != null && result.available && info != null)
              GlassCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    const Icon(Icons.new_releases, color: AppColors.success),
                    const SizedBox(width: 8),
                    Expanded(child: Text('نسخه ${PersianUtils.toFa(info.version)} آماده نصب است',
                        style: const TextStyle(fontWeight: FontWeight.bold))),
                  ]),
                  const SizedBox(height: 8),
                  _row('حجم دانلود', info.sizeText, muted),
                  _row('نام فایل', info.apkName, muted),
                  if (info.publishedAt != null)
                    _row('انتشار', PersianUtils.formatDateTime(info.publishedAt!), muted),
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 50,
                    child: ElevatedButton.icon(
                      onPressed: _busy ? null : () => _startDownloadAndInstall(info),
                      icon: _downloading
                          ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                          : const Icon(Icons.download_for_offline),
                      label: Text(_downloading ? 'در حال دانلود…' : 'دانلود و نصب نسخه جدید'),
                    ),
                  ),
                ]),
              )
            else
              GlassCard(
                child: Row(children: [
                  Icon(result == null ? Icons.wifi_find : Icons.check_circle, color: result == null ? muted : AppColors.success),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _status ?? 'برای بررسی نسخه جدید، دکمه زیر را بزنید',
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                ]),
              ),
            const SizedBox(height: 14),
            SizedBox(
              height: 48,
              child: OutlinedButton.icon(
                onPressed: _checking ? null : _check,
                icon: const Icon(Icons.refresh),
                label: const Text('بررسی نسخه جدید'),
              ),
            ),
          ],
          const SizedBox(height: 18),
          GlassCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('این به‌روزرسانی چطور کار می‌کند؟', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
              const SizedBox(height: 6),
              Text(
                '۱) نسخه از فایل version.json آخرین ریلیز مخزن خوانده می‌شود.\n'
                '۲) فایل نصبی یونیورسال (همه پردازنده‌ها) داخل برنامه دانلود می‌شود؛ حجم و سرعت نمایش داده می‌شود.\n'
                '۳) چک‌سام SHA-256 بررسی و سپس پنجره نصب اندروید باز می‌شود — بدون خروج از برنامه.\n'
                'داده‌های شما در این فرایند دست‌نخورده می‌مانند.',
                style: TextStyle(fontSize: 11, height: 1.7, color: muted),
              ),
              const SizedBox(height: 8),
              Text('منبع: ${AppInfo.releaseUrl}', style: TextStyle(fontSize: 10, color: muted)),
            ]),
          ),
        ]),
      ),
    );
  }

  Widget _row(String title, String value, Color muted) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text(title, style: TextStyle(fontSize: 11, color: muted)),
          Flexible(child: Text(value, textAlign: TextAlign.left, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600))),
        ]),
      );
}
