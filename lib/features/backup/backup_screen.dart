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
import 'backup_service.dart';
import 'webdav_service.dart';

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
  String _destination = 'حافظه گوشی';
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
    final prefs = await SharedPreferences.getInstance();
    _davUrl.text = prefs.getString('dav_url') ?? '';
    _davUser.text = prefs.getString('dav_user') ?? '';
    _davPass.text = prefs.getString('dav_pass') ?? '';
    _davDir.text = prefs.getString('dav_dir') ?? 'mykar';
  }

  WebDavService get _dav => WebDavService(baseUrl: _davUrl.text, username: _davUser.text, password: _davPass.text, remoteDir: _davDir.text);

  Future<void> _saveDavPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('dav_url', _davUrl.text.trim());
    await prefs.setString('dav_user', _davUser.text.trim());
    await prefs.setString('dav_pass', _davPass.text);
    await prefs.setString('dav_dir', _davDir.text.trim());
  }

  Future<void> _load() async {
    await _loadDavPrefs();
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
          FutureBuilder<String?>(
            future: AutoBackup.lastRunDay(),
            builder: (c, snap) {
              final last = snap.data;
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: GlassCard(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  child: Row(children: [
                    const Icon(Icons.schedule, size: 16, color: AppColors.secondary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        last == null
                            ? 'پشتیبان خودکار روزانه فعال است — اولین نسخه امروز ساخته می‌شود و ۴ نسخهٔ آخر نگه داشته می‌شود'
                            : 'آخرین پشتیبان خودکار: ${PersianUtils.toFa(last)} — ۴ نسخهٔ آخر نگه داشته می‌شود',
                        style: TextStyle(fontSize: 10.5, color: AppColors.textSecondary(Theme.of(context).brightness)),
                      ),
                    ),
                  ]),
                ),
              );
            },
          ),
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
            const Text('مقصد پشتیبان‌گیری', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            RadioListTile<String>(value: 'حافظه گوشی', groupValue: _destination, title: const Text('حافظه گوشی', style: TextStyle(fontSize: 13)), onChanged: (v) => setState(() => _destination = v!), contentPadding: EdgeInsets.zero, dense: true),
            RadioListTile<String>(value: 'Google Drive', groupValue: _destination, title: const Text('Google Drive', style: TextStyle(fontSize: 13)), subtitle: const Text('نیازمند اینترنت و مجوز OAuth', style: TextStyle(fontSize: 10)), onChanged: (v) => setState(() => _destination = v!), contentPadding: EdgeInsets.zero, dense: true),
            RadioListTile<String>(value: 'سرور شخصی', groupValue: _destination, title: const Text('سرور شخصی (WebDAV/SFTP/S3)', style: TextStyle(fontSize: 13)), onChanged: (v) => setState(() => _destination = v!), contentPadding: EdgeInsets.zero, dense: true),
            if (_destination == 'Google Drive') ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(color: AppColors.warning.withOpacity(0.1), borderRadius: BorderRadius.circular(10)),
                child: const Text('نسخه پشتیبان ابتدا روی گوشی ساخته می‌شود؛ سپس با دکمه «ارسال به Google Drive» فایل به اپ Drive منتقل می‌شود (بدون نیاز به ورود حساب داخل اپ).', style: TextStyle(fontSize: 11)),
              ),
              const SizedBox(height: 8),
              SizedBox(width: double.infinity, child: OutlinedButton.icon(
                onPressed: () async {
                  final list = await BackupService.listBackups();
                  if (list.isEmpty) { if (mounted) showAppSnack(context, 'ابتدا یک نسخه بسازید', isError: true); return; }
                  await Share.shareXFiles([XFile(list.first['path'] as String)], text: 'نسخه پشتیبان کار من — برای آپلود در Google Drive انتخاب کنید');
                },
                icon: const Icon(Icons.cloud_upload_outlined),
                label: const Text('ارسال آخرین نسخه به Google Drive'),
              )),
            ],
          ])),
          const SizedBox(height: 16),
          if (_destination == 'سرور شخصی')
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
                Expanded(child: OutlinedButton.icon(onPressed: _davBusy ? null : _testDav, icon: const Icon(Icons.wifi_tethering, size: 16), label: const Text('تست اتصال'))),
                const SizedBox(width: 8),
                Expanded(child: ElevatedButton.icon(onPressed: _davBusy ? null : _uploadDav, icon: const Icon(Icons.cloud_upload, size: 16), label: const Text('ارسال آخرین نسخه'))),
              ]),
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
