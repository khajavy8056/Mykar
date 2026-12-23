import '../../core/utils/error_text.dart';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/accounting/accounting_repository.dart';
import '../../core/demo/demo_data.dart';
import '../../core/providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/persian_utils.dart';
import '../../core/widgets/common_widgets.dart';
import '../finance/cheques_screen.dart';
import '../notifications/notification_center_screen.dart';
import '../../core/backup/auto_backup.dart';
import 'backup_guides.dart';
import 'backup_service.dart';
import 'webdav_service.dart';
import 'webdav_settings.dart';
import '../../core/settings/startup_permissions.dart';

class BackupScreen extends ConsumerStatefulWidget {
  const BackupScreen({super.key});
  @override
  ConsumerState<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends ConsumerState<BackupScreen> {
  bool _busy = false;
  bool _demoBusy = false;
  bool _demoExists = false;
  int _demoRows = 0;
  List<Map<String, dynamic>> _backups = [];
  String? _lastAt;
  String? _lastSize;
  String? _lastStatus;
  String _destination = AutoBackup.destinationDevice;
  bool _autoEnabled = true;
  bool _autoOnHost = false;
  String? _lastAutoDay;
  bool _drivePending = false;
  final _davUrl = TextEditingController();
  final _davUser = TextEditingController();
  final _davPass = TextEditingController();
  final _davDir = TextEditingController(text: 'mykar');
  String? _davStatus;
  List<Map<String, dynamic>> _remote = [];
  bool _davBusy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _davUrl.dispose();
    _davUser.dispose();
    _davPass.dispose();
    _davDir.dispose();
    super.dispose();
  }

  Future<void> _loadDavPrefs() async {
    final dav = await WebDavSettings.load();
    _davUrl.text = dav.url;
    _davUser.text = dav.username;
    _davPass.text = dav.password;
    _davDir.text = dav.dir;
  }

  WebDavService get _dav => WebDavService(baseUrl: _davUrl.text, username: _davUser.text, password: _davPass.text, remoteDir: _davDir.text);

  Future<void> _saveDavPrefs({bool? autoUpload}) async {
    final current = await WebDavSettings.load();
    final next = WebDavSettings(
      url: _davUrl.text.trim(),
      username: _davUser.text.trim(),
      password: _davPass.text,
      dir: _davDir.text.trim().isEmpty ? 'mykar' : _davDir.text.trim(),
      autoUpload: autoUpload ?? current.autoUpload,
    );
    await next.save();
    if (mounted) setState(() => _autoOnHost = next.autoUpload);
  }

  Future<void> _loadAuto() async {
    final enabled = await AutoBackup.isEnabled();
    final dest = await AutoBackup.destination();
    final last = await AutoBackup.lastRunDay();
    final dav = await WebDavSettings.load();
    final pending = await AutoBackup.hasPendingDriveUpload();
    if (!mounted) return;
    setState(() {
      _autoEnabled = enabled;
      _destination = dest;
      _lastAutoDay = last;
      _drivePending = pending;
      _autoOnHost = dav.autoUpload;
    });
  }

  Future<void> _load() async {
    await _loadDavPrefs();
    await _loadAuto();
    final list = await BackupService.listBackups();
    final at = await BackupService.getSetting('last_backup_at');
    final size = await BackupService.getSetting('last_backup_size');
    final status = await BackupService.getSetting('last_backup_status');
    var demoExists = false;
    try {
      demoExists = await DemoData.exists();
    } catch (_) {}
    if (mounted) setState(() { _backups = list; _lastAt = at; _lastSize = size; _lastStatus = status; _demoExists = demoExists; });
  }

  void _refreshAll() {
    ref.invalidate(accountsProvider);
    ref.invalidate(totalBalanceProvider);
    ref.invalidate(incomeExpenseProvider);
    ref.invalidate(projectsProvider);
    ref.invalidate(employeesProvider);
    ref.invalidate(attendanceProvider);
    ref.invalidate(transactionsProvider);
    ref.invalidate(toolsProvider);
    ref.invalidate(inventoryProvider);
    ref.invalidate(tasksProvider);
    ref.invalidate(documentsProvider);
    ref.invalidate(dashboardStatsProvider);
    ref.invalidate(accountingProvider);
    ref.invalidate(chequesProvider);
    ref.invalidate(notificationsProvider);
    ref.invalidate(unreadNotificationsProvider);
  }

  Future<void> _seedDemo() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('ساخت داده نمایشی'),
        content: const Text('چند ماه داده واقع‌نما در همه بخش‌ها ساخته می‌شود:\n\n۴ پروژه، ۶ نیرو، حضور ۱۵۰ روز، دوره‌های حقوق، پاداش و جریمه، ۶ ابزار با موجودی چندمحلی، انبار قطعات، تراکنش‌های مالی، چک‌ها و وظایف.\n\nداده‌های فعلی شما حذف نمی‌شوند؛ رکوردهای نمایشی جدا و با یک دکمه قابل پاک‌شدن هستند.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('انصراف')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('بساز')),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => _demoBusy = true);
    try {
      final rows = await DemoData.seed();
      _refreshAll();
      if (!mounted) return;
      setState(() { _demoBusy = false; _demoExists = true; _demoRows = rows; });
      showAppSnack(context, 'داده نمایشی ساخته شد (${PersianUtils.toFaNum(rows)} رکورد) — حالا نسخه پشتیبان بگیرید');
      await _load();
    } catch (e) {
      if (!mounted) return;
      setState(() => _demoBusy = false);
      showAppSnack(context, friendlyError(e, action: 'ساخت داده نمایشی'), isError: true);
    }
  }

  Future<void> _clearDemo() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حذف داده نمایشی'),
        content: const Text('همه رکوردهای نمایشی (با پیشوند demo) حذف می‌شوند. داده‌های واقعی شما دست نمی‌خورد. ادامه می‌دهید؟'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('انصراف')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('حذف کن')),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => _demoBusy = true);
    try {
      await DemoData.clear();
      _refreshAll();
      if (!mounted) return;
      setState(() { _demoBusy = false; _demoExists = false; _demoRows = 0; });
      showAppSnack(context, 'داده نمایشی حذف شد');
    } catch (e) {
      if (!mounted) return;
      setState(() => _demoBusy = false);
      showAppSnack(context, friendlyError(e, action: 'حذف داده نمایشی'), isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('پشتیبان‌گیری و بازیابی')),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(padding: const EdgeInsets.all(16), children: [
          // ---------- پشتیبان‌گیری خودکار (پیش‌فرض روشن) ----------
          GlassCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                const Icon(Icons.autorenew, size: 18, color: AppColors.success),
                const SizedBox(width: 6),
                const Expanded(child: Text('پشتیبان‌گیری خودکار', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13))),
                Switch(
                  value: _autoEnabled,
                  activeColor: AppColors.success,
                  onChanged: (v) async {
                    await AutoBackup.setEnabled(v);
                    if (mounted) setState(() => _autoEnabled = v);
                    if (mounted) showAppSnack(context, v ? 'پشتیبان‌گیری خودکار روشن شد' : 'پشتیبان‌گیری خودکار خاموش شد');
                  },
                ),
              ]),
              Text(
                'هر روز بعد از نیمه‌شب، اولین باری که برنامه باز شود یک نسخه ساخته می‌شود. حداکثر ۷ نسخهٔ آخر نگه داشته می‌شود و قدیمی‌ترها خودکار پاک می‌شوند.',
                style: TextStyle(fontSize: 10.5, height: 1.6, color: AppColors.textMuted(Theme.of(context).brightness)),
              ),
              const SizedBox(height: 6),
              Text(
                _lastAutoDay == null ? 'هنوز نسخهٔ خودکاری ساخته نشده' : 'آخرین نسخهٔ خودکار: ${PersianUtils.toFa(_lastAutoDay!)}',
                style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 10),
              const Text('مقصد نسخه‌های خودکار', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold)),
              RadioListTile<String>(
                value: AutoBackup.destinationDevice,
                groupValue: _destination,
                title: const Text('حافظهٔ همین گوشی (پیش‌فرض و مطمئن‌ترین)', style: TextStyle(fontSize: 12)),
                subtitle: const Text('بدون اینترنت و بدون هیچ تنظیمی کار می‌کند', style: TextStyle(fontSize: 10)),
                contentPadding: EdgeInsets.zero,
                dense: true,
                onChanged: (v) async {
                  await AutoBackup.setDestination(v!);
                  if (mounted) setState(() => _destination = v);
                },
              ),
              RadioListTile<String>(
                value: AutoBackup.destinationDrive,
                groupValue: _destination,
                title: const Text('Google Drive', style: TextStyle(fontSize: 12)),
                subtitle: const Text('نسخه ساخته می‌شود و با یک ضربه به درایو شما می‌رود (راهنمای گام‌به‌گام پایین همین صفحه)', style: TextStyle(fontSize: 10)),
                contentPadding: EdgeInsets.zero,
                dense: true,
                onChanged: (v) async {
                  await AutoBackup.setDestination(v!);
                  if (mounted) setState(() => _destination = v);
                },
              ),
              RadioListTile<String>(
                value: AutoBackup.destinationWebDav,
                groupValue: _destination,
                title: const Text('هاست شخصی (WebDAV) — کاملاً خودکار', style: TextStyle(fontSize: 12)),
                subtitle: const Text('بدون کار روزانه؛ هر روز خودش آپلود می‌کند (راهنمای پایین صفحه)', style: TextStyle(fontSize: 10)),
                contentPadding: EdgeInsets.zero,
                dense: true,
                onChanged: (v) async {
                  await AutoBackup.setDestination(v!);
                  if (mounted) setState(() => _destination = v);
                },
              ),
              if (_drivePending && _destination == AutoBackup.destinationDrive)
                Container(
                  margin: const EdgeInsets.only(top: 6),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(color: AppColors.warning.withOpacity(0.12), borderRadius: BorderRadius.circular(10)),
                  child: Row(children: [
                    const Icon(Icons.cloud_upload_outlined, size: 16, color: AppColors.warning),
                    const SizedBox(width: 6),
                    const Expanded(child: Text('یک نسخه آمادهٔ ارسال به Google Drive است', style: TextStyle(fontSize: 10.5))),
                    TextButton(
                      onPressed: _sendLatestToDrive,
                      child: const Text('ارسال', style: TextStyle(fontSize: 11)),
                    ),
                  ]),
                ),
              const SizedBox(height: 6),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () => showStartupPermissionsDialog(context, firstRun: false),
                  icon: const Icon(Icons.verified_user_outlined, size: 16),
                  label: const Text('فعال‌سازی اجازه‌های لازم برای خودکارسازی', style: TextStyle(fontSize: 11)),
                ),
              ),
            ]),
          ),
          const SizedBox(height: 12),
          // ---------- راهنمای گام‌به‌گام ----------
          const GuideCard(guide: driveGuide),
          const GuideCard(guide: hostGuide),
          const GuideCard(guide: autoGuide),
          const SizedBox(height: 4),
          GlassCard(gradient: AppColors.primaryGradient, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Row(children: [Icon(Icons.cloud_upload, color: Colors.white), SizedBox(width: 8), Text('وضعیت پشتیبان‌گیری', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold))]),
            const SizedBox(height: 10),
            _info('آخرین نسخه', _lastAt != null ? PersianUtils.formatDateTime(DateTime.parse(_lastAt!)) : 'هنوز انجام نشده'),
            _info('حجم', _lastSize != null ? '${(int.tryParse(_lastSize!) ?? 0) ~/ 1024} کیلوبایت' : '-'),
            _info('وضعیت', _lastStatus ?? '-'),
            _info('تعداد نسخه‌ها', PersianUtils.toFaNum(_backups.length)),
          ])),
          const SizedBox(height: 16),
          GlassCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Row(children: [Icon(Icons.auto_awesome, color: AppColors.secondary, size: 20), SizedBox(width: 6), Text('داده نمایشی برای کارفرما', style: TextStyle(fontWeight: FontWeight.bold))]),
            const SizedBox(height: 8),
            const Text('شبیه‌سازی چند ماه استفاده واقعی در همه بخش‌ها: پروژه‌ها، نیروها، حضور و غیاب، حقوق، پاداش/جریمه، ابزارها، انبار، تراکنش‌ها، چک‌ها و وظایف.', style: TextStyle(fontSize: 11)),
            const SizedBox(height: 6),
            Text(_demoExists ? 'وضعیت: داده نمایشی فعال است' : 'وضعیت: داده نمایشی وجود ندارد', style: TextStyle(fontSize: 11, color: _demoExists ? AppColors.success : AppColors.textMuted(Theme.of(context).brightness), fontWeight: FontWeight.bold)),
            if (_demoRows > 0) Text('${PersianUtils.toFaNum(_demoRows)} رکورد نمایشی ساخته شد', style: const TextStyle(fontSize: 11)),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(child: ElevatedButton.icon(
                onPressed: _demoBusy ? null : _seedDemo,
                icon: _demoBusy ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)) : const Icon(Icons.play_circle_outline, size: 18),
                label: const Text('ایجاد داده نمایشی', style: TextStyle(fontSize: 12)),
              )),
              const SizedBox(width: 8),
              Expanded(child: OutlinedButton.icon(
                onPressed: (_demoBusy || !_demoExists) ? null : _clearDemo,
                icon: const Icon(Icons.delete_sweep_outlined, size: 18),
                label: const Text('حذف داده نمایشی', style: TextStyle(fontSize: 12)),
              )),
            ]),
            const SizedBox(height: 6),
            const Text('بعد از ساخت داده نمایشی، دکمه «ایجاد نسخه پشتیبان» را بزنید تا فایل .mkb آماده نمایش به کارفرما شود.', style: TextStyle(fontSize: 10)),
          ])),
          const SizedBox(height: 16),
          GlassCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('ارسال فوری نسخه', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            if (_destination == AutoBackup.destinationDrive) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(color: AppColors.warning.withOpacity(0.1), borderRadius: BorderRadius.circular(10)),
                child: const Text('نسخه پشتیبان ابتدا روی گوشی ساخته می‌شود؛ سپس با دکمه «ارسال به Google Drive» فایل به اپ Drive منتقل می‌شود (بدون نیاز به ورود حساب داخل اپ).', style: TextStyle(fontSize: 11)),
              ),
              const SizedBox(height: 8),
              SizedBox(width: double.infinity, child: OutlinedButton.icon(
                onPressed: _sendLatestToDrive,
                icon: const Icon(Icons.cloud_upload_outlined),
                label: const Text('ارسال آخرین نسخه به Google Drive'),
              )),
            ],
          ])),
          const SizedBox(height: 16),
          if (_destination == AutoBackup.destinationWebDav)
            GlassCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Row(children: [Icon(Icons.dns, color: AppColors.primary, size: 18), SizedBox(width: 6), Text('اتصال WebDAV', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13))]),
              const SizedBox(height: 10),
              TextField(controller: _davUrl, decoration: const InputDecoration(labelText: 'آدرس سرور', hintText: 'https://example.com/remote.php/dav/files/user')),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(child: TextField(controller: _davUser, decoration: const InputDecoration(labelText: 'نام کاربری'))),
                const SizedBox(width: 8),
                Expanded(child: TextField(controller: _davPass, obscureText: true, decoration: const InputDecoration(labelText: 'رمز عبور'))),
              ]),
              const SizedBox(height: 10),
              TextField(controller: _davDir, decoration: const InputDecoration(labelText: 'مسیر ذخیره‌سازی')),
              const SizedBox(height: 12),
              Row(children: [
                Expanded(child: OutlinedButton.icon(onPressed: _davBusy ? null : _saveDav, icon: const Icon(Icons.save_outlined, size: 16), label: const Text('ذخیرهٔ تنظیمات'))),
                const SizedBox(width: 8),
                Expanded(child: OutlinedButton.icon(onPressed: _davBusy ? null : _testDav, icon: const Icon(Icons.wifi_tethering, size: 16), label: const Text('تست اتصال'))),
              ]),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(onPressed: _davBusy ? null : _uploadDav, icon: const Icon(Icons.cloud_upload, size: 16), label: const Text('ارسال آخرین نسخه')),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: _autoOnHost,
                activeColor: AppColors.success,
                title: const Text('آپلود خودکار روزانه روی هاست', style: TextStyle(fontSize: 12)),
                subtitle: const Text('هر روز نسخهٔ تازه خودکار ساخته و روی هاست آپلود می‌شود', style: TextStyle(fontSize: 10)),
                onChanged: (v) async {
                  await _saveDavPrefs(autoUpload: v);
                  if (!mounted) return;
                  setState(() => _autoOnHost = v);
                  showAppSnack(context, v ? 'آپلود خودکار هاست روشن شد' : 'آپلود خودکار هاست خاموش شد');
                },
              ),
              if (_davStatus != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_davStatus!, style: const TextStyle(fontSize: 11))),
              const SizedBox(height: 8),
              Align(alignment: Alignment.centerRight, child: TextButton.icon(onPressed: _davBusy ? null : _listDav, icon: const Icon(Icons.refresh, size: 16), label: const Text('نمایش نسخه‌های روی سرور'))),
              ..._remote.map((r) => ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.cloud, size: 18, color: AppColors.secondary),
                title: Text(r['name'] as String, style: const TextStyle(fontSize: 11)),
                subtitle: Text(r['size'] != null && (r['size'] as int) > 0 ? '${((r['size'] as int) / 1024).toStringAsFixed(0)} کیلوبایت' : '', style: const TextStyle(fontSize: 10)),
                trailing: TextButton(onPressed: () => _downloadDav(r), child: const Text('دانلود', style: TextStyle(fontSize: 11))),
              )),
            ])),
          const SizedBox(height: 16),
          SizedBox(height: 52, child: ElevatedButton.icon(
            onPressed: _busy ? null : _createBackup,
            icon: _busy ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)) : const Icon(Icons.backup),
            label: Text(_busy ? 'در حال پشتیبان‌گیری...' : 'ایجاد نسخه پشتیبان'),
          )),
          const SizedBox(height: 16),
          Row(children: [
            const Expanded(child: Text('نسخه‌های موجود', style: TextStyle(fontWeight: FontWeight.bold))),
            TextButton.icon(
              onPressed: _importBackup,
              icon: const Icon(Icons.file_open_outlined, size: 16),
              label: const Text('افزودن فایل بکاپ', style: TextStyle(fontSize: 11)),
            ),
          ]),
          const SizedBox(height: 8),
          if (_backups.isEmpty) const EmptyState(icon: Icons.cloud_off, message: 'نسخه پشتیبانی موجود نیست'),
          ..._backups.map((b) => Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: GlassCard(padding: const EdgeInsets.all(12), child: Row(children: [
              const Icon(Icons.archive, color: AppColors.secondary),
              const SizedBox(width: 10),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(b['name'] as String, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                Text('${((b['size'] as int) / 1024).toStringAsFixed(1)} کیلوبایت • ${PersianUtils.formatDateTime(DateTime.parse(b['modified'] as String))}', style: TextStyle(fontSize: 10, color: Colors.grey.shade600)),
              ])),
              IconButton(icon: const Icon(Icons.ios_share, size: 18), onPressed: () => Share.shareXFiles([XFile(b['path'] as String)], text: 'نسخه پشتیبان کار من'), tooltip: 'اشتراک‌گذاری'),
              IconButton(icon: const Icon(Icons.restore, size: 18, color: AppColors.accent), onPressed: () => _restore(b['path'] as String), tooltip: 'بازیابی'),
            ])),
          )),
          const SizedBox(height: 16),
          GlassCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Row(children: [Icon(Icons.security, color: AppColors.secondary, size: 18), SizedBox(width: 6), Text('امنیت', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13))]),
            const SizedBox(height: 6),
            const Text('نسخه‌های پشتیبان با AES رمزنگاری و با SHA-256 بررسی می‌شوند. رمز بازیابی خود را جای امنی نگه دارید؛ رمز پیش‌فرض قابل تغییر است.', style: TextStyle(fontSize: 11)),
            const SizedBox(height: 8),
            OutlinedButton.icon(onPressed: _changePassword, icon: const Icon(Icons.password, size: 16), label: const Text('تعیین رمز بازیابی')),
          ])),
          const SizedBox(height: 30),
        ]),
      ),
    );
  }

  Widget _info(String l, String v) => Padding(padding: const EdgeInsets.symmetric(vertical: 2), child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text(l, style: const TextStyle(color: Colors.white70, fontSize: 11)), Flexible(child: Text(v, style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600), textAlign: TextAlign.left))]));

  Future<void> _createBackup() async {
    setState(() => _busy = true);
    final prefs = await SharedPreferences.getInstance();
    final pass = prefs.getString('backup_password');
    final result = await BackupService.createBackup(password: pass);
    setState(() => _busy = false);
    await _load();
    if (!mounted) return;
    if (result.success) {
      showAppSnack(context, 'پشتیبان ساخته شد (${(result.sizeBytes / 1024).toStringAsFixed(1)} کیلوبایت)');
    } else {
      showAppSnack(context, 'خطا: ${result.error}', isError: true);
    }
  }

  /// افزودن فایل بکاپ از حافظه گوشی (مثلاً فایل دموی کارفرما)
  Future<void> _importBackup() async {
    try {
      final picked = await FilePicker.platform.pickFiles(withData: true, type: FileType.any);
      if (picked == null || picked.files.isEmpty) return;
      final f = picked.files.first;
      final bytes = f.bytes ?? (f.path != null ? await File(f.path!).readAsBytes() : null);
      if (bytes == null) {
        if (mounted) showAppSnack(context, 'خواندن فایل ممکن نشد', isError: true);
        return;
      }
      final target = await BackupService.importFile(f.name, bytes);
      await _load();
      if (!mounted) return;
      showAppSnack(context, 'فایل بکاپ افزوده شد — برای بازگردانی روی آیکون بازیابی بزنید');
      final check = await BackupService.validateBackup(target);
      if (!mounted) return;
      showAppSnack(context, check.ok ? 'فایل سالم است؛ آماده بازیابی' : 'هشدار: ${check.message}', isError: !check.ok);
    } catch (e) {
      if (mounted) showAppSnack(context, friendlyError(e, action: 'افزودن فایل'), isError: true);
    }
  }

  Future<void> _restore(String path) async {
    final passCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('بازیابی نسخه پشتیبان'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('اطلاعات فعلی ابتدا به‌صورت خودکار پشتیبان‌گیری می‌شود، سپس بازیابی انجام خواهد شد. ادامه می‌دهید؟', style: TextStyle(fontSize: 12)),
          const SizedBox(height: 12),
          TextField(controller: passCtrl, obscureText: true, decoration: const InputDecoration(labelText: 'رمز بازیابی (در صورت رمزنگاری)')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('انصراف')),
          ElevatedButton(onPressed: () => Navigator.pop(c, true), child: const Text('بازیابی')),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => _busy = true);
    final check = await BackupService.validateBackup(path, password: passCtrl.text);
    if (!check.ok) {
      setState(() => _busy = false);
      if (mounted) showAppSnack(context, 'فایل نامعتبر: ${check.message}', isError: true);
      return;
    }
    final r = await BackupService.restore(path, password: passCtrl.text);
    setState(() => _busy = false);
    if (!mounted) return;
    if (r.success) {
      showAppSnack(context, 'بازیابی انجام شد — ${r.checksum}');
      await _load();
      setState(() {});
    } else {
      showAppSnack(context, 'خطا در بازیابی: ${r.error}', isError: true);
    }
  }

  /// ذخیرهٔ تنظیمات اتصال (بدون تست)
  Future<void> _saveDav() async {
    await _saveDavPrefs();
    if (!mounted) return;
    showAppSnack(context, 'تنظیمات هاست ذخیره شد');
  }

  /// ارسال آخرین نسخهٔ ساخته‌شده به Google Drive (از طریق منوی اشتراک‌گذاری اندروید)
  Future<void> _sendLatestToDrive() async {
    final list = await BackupService.listBackups();
    if (list.isEmpty) {
      if (mounted) showAppSnack(context, 'ابتدا یک نسخه بسازید', isError: true);
      return;
    }
    try {
      await Share.shareXFiles(
        [XFile(list.first['path'] as String)],
        text: 'نسخه پشتیبان «کار من» — برای آپلود در Google Drive، اپ Drive را انتخاب کنید',
      );
      await AutoBackup.markDriveUploaded();
      if (mounted) {
        setState(() => _drivePending = false);
        showAppSnack(context, 'فایل به اپ Drive فرستاده شد — در Drive گزینهٔ آپلود را تأیید کنید');
      }
    } catch (e) {
      if (mounted) showAppSnack(context, friendlyError(e, action: 'ارسال به Google Drive'), isError: true);
    }
  }

  Future<void> _testDav() async {
    setState(() { _davBusy = true; _davStatus = 'در حال بررسی...'; });
    await _saveDavPrefs();
    final r = await _dav.testConnection();
    setState(() { _davBusy = false; _davStatus = r.message; });
  }

  Future<void> _uploadDav() async {
    setState(() { _davBusy = true; _davStatus = 'در حال ارسال...'; });
    await _saveDavPrefs();
    final backups = await BackupService.listBackups();
    if (backups.isEmpty) {
      setState(() { _davBusy = false; _davStatus = 'ابتدا یک نسخه پشتیبان بسازید'; });
      return;
    }
    final r = await _dav.upload(File(backups.first['path'] as String));
    setState(() { _davBusy = false; _davStatus = r.message; });
  }

  Future<void> _listDav() async {
    setState(() { _davBusy = true; _davStatus = 'در حال دریافت فهرست...'; });
    await _saveDavPrefs();
    final list = await _dav.list();
    setState(() { _davBusy = false; _remote = list; _davStatus = list.isEmpty ? 'نسخه‌ای روی سرور یافت نشد' : '${list.length} نسخه روی سرور' ; });
  }

  Future<void> _downloadDav(Map<String, dynamic> r) async {
    setState(() { _davBusy = true; _davStatus = 'در حال دانلود...'; });
    final dir = await getApplicationDocumentsDirectory();
    final target = p.join(dir.path, 'backups', r['name'] as String);
    final res = await _dav.download(r['href'] as String, target);
    setState(() { _davBusy = false; _davStatus = res.message; });
    if (res.ok) {
      await _load();
      if (mounted) showAppSnack(context, 'نسخه دانلود شد — از فهرست نسخه‌ها بازیابی کنید');
    }
  }

  Future<void> _changePassword() async {
    final ctrl = TextEditingController();
    final prefs = await SharedPreferences.getInstance();
    ctrl.text = prefs.getString('backup_password') ?? '';
    if (!mounted) return;
    await showDialog(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('رمز بازیابی'),
        content: TextField(controller: ctrl, decoration: const InputDecoration(labelText: 'رمز', helperText: 'این رمز را جای امنی نگه دارید')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('انصراف')),
          ElevatedButton(onPressed: () async {
            await prefs.setString('backup_password', ctrl.text);
            if (c.mounted) Navigator.pop(c);
          }, child: const Text('ذخیره')),
        ],
      ),
    );
    if (mounted) showAppSnack(context, 'رمز بازیابی ثبت شد');
  }
}
