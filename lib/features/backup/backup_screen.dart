import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/persian_utils.dart';
import '../../core/widgets/common_widgets.dart';
import 'backup_service.dart';

class BackupScreen extends ConsumerStatefulWidget {
  const BackupScreen({super.key});
  @override
  ConsumerState<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends ConsumerState<BackupScreen> {
  bool _busy = false;
  List<Map<String, dynamic>> _backups = [];
  String? _lastAt;
  String? _lastSize;
  String? _lastStatus;
  String _destination = 'حافظه گوشی';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final list = await BackupService.listBackups();
    final at = await BackupService.getSetting('last_backup_at');
    final size = await BackupService.getSetting('last_backup_size');
    final status = await BackupService.getSetting('last_backup_status');
    if (mounted) setState(() { _backups = list; _lastAt = at; _lastSize = size; _lastStatus = status; });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('پشتیبان‌گیری و بازیابی')),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(padding: const EdgeInsets.all(16), children: [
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
            const Text('مقصد پشتیبان‌گیری', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            RadioListTile<String>(value: 'حافظه گوشی', groupValue: _destination, title: const Text('حافظه گوشی', style: TextStyle(fontSize: 13)), onChanged: (v) => setState(() => _destination = v!), contentPadding: EdgeInsets.zero, dense: true),
            RadioListTile<String>(value: 'Google Drive', groupValue: _destination, title: const Text('Google Drive', style: TextStyle(fontSize: 13)), subtitle: const Text('نیازمند اینترنت و مجوز OAuth', style: TextStyle(fontSize: 10)), onChanged: (v) => setState(() => _destination = v!), contentPadding: EdgeInsets.zero, dense: true),
            RadioListTile<String>(value: 'سرور شخصی', groupValue: _destination, title: const Text('سرور شخصی (WebDAV/SFTP/S3)', style: TextStyle(fontSize: 13)), onChanged: (v) => setState(() => _destination = v!), contentPadding: EdgeInsets.zero, dense: true),
            if (_destination != 'حافظه گوشی') ...[
              const SizedBox(height: 8),
              Container(padding: const EdgeInsets.all(10), decoration: BoxDecoration(color: AppColors.warning.withOpacity(0.1), borderRadius: BorderRadius.circular(10)), child: const Text('اتصال ابری نیازمند تنظیم اعتبارنامه است. فایل پشتیبان ابتدا روی گوشی ساخته می‌شود و سپس می‌توانید آن را با دکمه اشتراک‌گذاری به Google Drive یا سرور منتقل کنید.', style: TextStyle(fontSize: 11))),
            ],
          ])),
          const SizedBox(height: 16),
          SizedBox(height: 52, child: ElevatedButton.icon(
            onPressed: _busy ? null : _createBackup,
            icon: _busy ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)) : const Icon(Icons.backup),
            label: Text(_busy ? 'در حال پشتیبان‌گیری...' : 'ایجاد نسخه پشتیبان'),
          )),
          const SizedBox(height: 16),
          const Text('نسخه‌های موجود', style: TextStyle(fontWeight: FontWeight.bold)),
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
              IconButton(icon: const Icon(Icons.ios_share, size: 18), onPressed: () => Share.shareXFiles([XFile(b['path'] as String)], text: 'نسخه پشتیبان Mykar'), tooltip: 'اشتراک‌گذاری'),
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
