  /// ارسال آخرین نسخه به Google Drive.
  /// اگر کلیدهای Drive ذخیره شده باشد → آپلود مستقیم و بی‌صدا؛
  /// در غیر این صورت → باز شدن اپ Drive از طریق منوی اشتراک‌گذاری.
  Future<void> _sendLatestToDrive() async {
    final list = await BackupService.listBackups();
    if (list.isEmpty) {
      if (mounted) showAppSnack(context, 'ابتدا یک نسخه بسازید', isError: true);
      return;
    }
    final file = File(list.first['path'] as String);
    final settings = await DriveSettings.load();
    if (settings.isConfigured) {
      setState(() => _drivePending = true);
      final res = await DriveService(settings: settings).upload(file);
      if (!mounted) return;
      if (res.ok) {
        await AutoBackup.markDriveUploaded();
        if (!mounted) return;
        setState(() => _drivePending = false);
        showAppSnack(context, '${res.message} — ${res.remoteName ?? ''}');
      } else {
        showAppSnack(context, res.message, isError: true);
      }
      return;
    }
    try {
      await Share.shareXFiles(
        [XFile(file.path)],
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
import 'backup_account_cards.dart';
import 'drive_service.dart';
import 'drive_settings.dart';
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
  String? _lastAutoDay;
  bool _drivePending = false;
  String? _hostStatus;
  ({bool notifications, bool battery})? _perm;
  List<Map<String, dynamic>> _remote = [];
  bool _hostBusy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// سرویس هاست با کلیدهای ذخیره‌شده (بدون فیلد در این صفحه)
  Future<WebDavService?> _savedDav() async {
    final d = await WebDavSettings.load();
    if (!d.isConfigured) return null;
    return WebDavService(baseUrl: d.url, username: d.username, password: d.password, remoteDir: d.dir);
  }

  Future<void> _loadAuto() async {
    final enabled = await AutoBackup.isEnabled();
    final dest = await AutoBackup.destination();
    final last = await AutoBackup.lastRunDay();
    final pending = await AutoBackup.hasPendingDriveUpload();
    if (!mounted) return;
    setState(() {
      _autoEnabled = enabled;
      _destination = dest;
      _lastAutoDay = last;
      _drivePending = pending;
    });
  }

  Future<void> _refreshPerm() async {
    final st = await StartupPermissions.status();
    if (!mounted) return;
    setState(() => _perm = (notifications: st.notifications, battery: st.battery));
  }

  Future<void> _load() async {
    await _loadAuto();
    await _refreshPerm();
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
              if (_perm != null)
                Row(children: [
                  Icon(_perm!.notifications ? Icons.notifications_active : Icons.notifications_off_outlined,
                      size: 14, color: _perm!.notifications ? AppColors.success : AppColors.warning),
                  const SizedBox(width: 4),
                  Text('اعلان: ${_perm!.notifications ? 'فعال' : 'خاموش'}',
                      style: TextStyle(fontSize: 10, color: _perm!.notifications ? AppColors.success : AppColors.warning)),
                  const SizedBox(width: 12),
                  Icon(_perm!.battery ? Icons.battery_charging_full : Icons.battery_alert,
                      size: 14, color: _perm!.battery ? AppColors.success : AppColors.warning),
                  const SizedBox(width: 4),
                  Text('باتری: ${_perm!.battery ? 'بدون محدودیت' : 'بهینه‌شده'}',
                      style: TextStyle(fontSize: 10, color: _perm!.battery ? AppColors.success : AppColors.warning)),
                ]),
              const SizedBox(height: 6),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () async {
                    await showStartupPermissionsDialog(context, firstRun: false);
                    await _refreshPerm();
                  },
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
            const SizedBox(height: 4),
            Text(
              'اگر کلیدهای Google Drive را وارد کرده باشید، فایل بی‌صدا و مستقیم در Drive آپلود می‌شود؛ '
              'در غیر این صورت اپ Drive باز می‌شود تا خودتان تأیید کنید.',
              style: TextStyle(fontSize: 10.5, height: 1.6, color: AppColors.textMuted(Theme.of(context).brightness)),
            ),
            const SizedBox(height: 8),
            SizedBox(width: double.infinity, child: OutlinedButton.icon(
              onPressed: _sendLatestToDrive,
              icon: const Icon(Icons.cloud_upload_outlined),
              label: const Text('ارسال آخرین نسخه به Google Drive'),
            )),
          ])),
          const SizedBox(height: 16),
          // ---------- کلیدهای ابری (جایی که کلیدها وارد می‌شوند) ----------
          const CloudKeysSection(),
          const SizedBox(height: 12),
          // ---------- دوره و محل ذخیره ----------
          BackupScheduleCard(destination: _destination, onRunNow: _runAutoBackupNow),
          const SizedBox(height: 12),
          // ---------- ارسال دستی به ابر ----------
          GlassCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Row(children: [
              Icon(Icons.cloud_upload_outlined, color: AppColors.secondary, size: 18),
              SizedBox(width: 6),
              Text('ارسال نسخهٔ فعلی به ابر', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
            ]),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _hostBusy ? null : _uploadLatestToHost,
                icon: _hostBusy
                    ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.dns_outlined, size: 16),
                label: const Text('ارسال آخرین نسخه به هاست شخصی', style: TextStyle(fontSize: 11)),
              ),
            ),
            if (_hostStatus != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(_hostStatus!, style: TextStyle(fontSize: 10.5, color: AppColors.textMuted(Theme.of(context).brightness))),
              ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: _hostBusy ? null : _listRemote,
                icon: const Icon(Icons.cloud_queue, size: 16),
                label: const Text('نمایش نسخه‌های روی هاست', style: TextStyle(fontSize: 11)),
              ),
            ),
            ..._remote.take(6).map((r) => ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.cloud, size: 18, color: AppColors.secondary),
                  title: Text(r['name'] as String, style: const TextStyle(fontSize: 11)),
                  subtitle: Text(
                      r['size'] != null && (r['size'] as int) > 0
                          ? '${((r['size'] as int) / 1024).toStringAsFixed(0)} کیلوبایت'
                          : '',
                      style: const TextStyle(fontSize: 10)),
                  trailing: TextButton(onPressed: () => _downloadRemote(r), child: const Text('دانلود', style: TextStyle(fontSize: 11))),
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

  /// اجرای فوری پشتیبان‌گیری خودکار (بدون صبر تا فردا)
  Future<void> _runAutoBackupNow() async {
    setState(() => _busy = true);
    final name = await AutoBackup.runIfDue(force: true);
    await _load();
    if (!mounted) return;
    setState(() => _busy = false);
    showAppSnack(context, name == null ? 'پشتیبان‌گیری انجام نشد — تنظیمات و مقصد را بررسی کنید' : 'نسخهٔ تازه ساخته شد: $name');
  }

  /// ارسال آخرین نسخه به هاست با کلیدهای ذخیره‌شده
  Future<void> _uploadLatestToHost() async {
    setState(() {
      _hostBusy = true;
      _hostStatus = 'در حال ارسال به هاست...';
    });
    final dav = await _savedDav();
    final backups = await BackupService.listBackups();
    if (dav == null) {
      if (mounted) setState(() { _hostBusy = false; _hostStatus = 'کلیدهای هاست هنوز وارد نشده است'; });
      return;
    }
    if (backups.isEmpty) {
      if (mounted) setState(() { _hostBusy = false; _hostStatus = 'ابتدا یک نسخه بسازید'; });
      return;
    }
    final r = await dav.upload(File(backups.first['path'] as String));
    if (!mounted) return;
    setState(() {
      _hostBusy = false;
      _hostStatus = r.message;
    });
  }

  Future<void> _listRemote() async {
    setState(() {
      _hostBusy = true;
      _hostStatus = 'در حال دریافت فهرست...';
    });
    final dav = await _savedDav();
    if (dav == null) {
      if (mounted) setState(() { _hostBusy = false; _hostStatus = 'کلیدهای هاست هنوز وارد نشده است'; });
      return;
    }
    final list = await dav.list();
    if (!mounted) return;
    setState(() {
      _hostBusy = false;
      _remote = list;
      _hostStatus = list.isEmpty ? 'نسخه‌ای روی هاست یافت نشد' : '${list.length} نسخه روی هاست';
    });
  }

  Future<void> _downloadRemote(Map<String, dynamic> r) async {
    setState(() {
      _hostBusy = true;
      _hostStatus = 'در حال دانلود...';
    });
    final dav = await _savedDav();
    if (dav == null) {
      if (mounted) setState(() { _hostBusy = false; _hostStatus = 'کلیدهای هاست هنوز وارد نشده است'; });
      return;
    }
    final dir = await getApplicationDocumentsDirectory();
    final target = p.join(dir.path, 'backups', r['name'] as String);
    final res = await dav.download(r['href'] as String, target);
    if (!mounted) return;
    setState(() {
      _hostBusy = false;
      _hostStatus = res.message;
    });
    if (res.ok) {
      await _load();
      if (mounted) showAppSnack(context, 'نسخه دانلود شد — از فهرست نسخه‌ها بازیابی کنید');
    }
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
