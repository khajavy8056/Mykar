import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../../core/backup/auto_backup.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/common_widgets.dart';
import 'backup_service.dart';
import 'drive_service.dart';
import 'drive_settings.dart';
import 'webdav_service.dart';
import 'webdav_settings.dart';

/// کارت کلیدهای ابری — «کلیدها کجا وارد شوند؟»
///
/// دو مقصد ابری داریم و برای هرکدام کلیدهایش جداگانه در همین صفحه ذخیره می‌شود:
///  - Google Drive: Client ID + Client Secret + Refresh Token + شناسهٔ پوشه
///  - هاست شخصی: آدرس WebDAV + نام کاربری + رمز + پوشه
class CloudKeysSection extends StatelessWidget {
  const CloudKeysSection({super.key});

  @override
  Widget build(BuildContext context) => Column(
        children: const [
          DriveKeysCard(),
          SizedBox(height: 10),
          HostKeysCard(),
        ],
      );
}

// ---------------------------------------------------------------------------
// Google Drive
// ---------------------------------------------------------------------------
class DriveKeysCard extends StatefulWidget {
  const DriveKeysCard({super.key});

  @override
  State<DriveKeysCard> createState() => _DriveKeysCardState();
}

class _DriveKeysCardState extends State<DriveKeysCard> {
  final _id = TextEditingController();
  final _secret = TextEditingController();
  final _refresh = TextEditingController();
  final _folder = TextEditingController();
  bool _auto = false;
  bool _busy = false;
  bool _open = false;
  String? _status;
  bool _ok = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final d = await DriveSettings.load();
    if (!mounted) return;
    setState(() {
      _id.text = d.clientId;
      _secret.text = d.clientSecret;
      _refresh.text = d.refreshToken;
      _folder.text = d.folderId;
      _auto = d.autoUpload;
      _open = d.isConfigured;
    });
  }

  Future<DriveSettings> _current({bool? auto}) async {
    final saved = await DriveSettings.load();
    return DriveSettings(
      clientId: _id.text.trim(),
      clientSecret: _secret.text.trim(),
      refreshToken: _refresh.text.trim(),
      folderId: _folder.text.trim(),
      autoUpload: auto ?? saved.autoUpload,
    );
  }

  Future<void> _save({bool? auto}) async {
    final d = await _current(auto: auto);
    await d.save();
    if (!mounted) return;
    setState(() {
      _auto = d.autoUpload;
      _status = d.isConfigured
          ? 'کلیدها ذخیره شد — برای اطمینان «تست اتصال» را بزنید'
          : 'کلیدها ذخیره شد، ولی برای آپلود خودکار هر سه کلید لازم است';
      _ok = d.isConfigured;
    });
  }

  Future<void> _test() async {
    setState(() {
      _busy = true;
      _status = null;
    });
    final d = await _current();
    final res = d.isConfigured ? await DriveService(settings: d).test() : RemoteResult.fail('اول کلیدها را وارد و ذخیره کنید');
    if (!mounted) return;
    setState(() {
      _busy = false;
      _status = res.message;
      _ok = res.ok;
    });
  }

  Future<void> _clear() async {
    await DriveSettings.clear();
    if (!mounted) return;
    setState(() {
      _id.clear();
      _secret.clear();
      _refresh.clear();
      _folder.clear();
      _auto = false;
      _status = 'کلیدهای Drive حذف شد';
      _ok = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final muted = AppColors.textMuted(Theme.of(context).brightness);
    return GlassCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        InkWell(
          onTap: () => setState(() => _open = !_open),
          child: Row(children: [
            Container(
              width: 34,
              height: 34,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: const Color(0xFF1A73E8).withOpacity(0.12), borderRadius: BorderRadius.circular(10)),
              child: const Icon(Icons.add_to_drive, size: 18, color: Color(0xFF1A73E8)),
            ),
            const SizedBox(width: 8),
            const Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('کلیدهای Google Drive', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5)),
                Text('برای آپلود خودکار و بی‌صدا — فقط یک‌بار وارد می‌شود', style: TextStyle(fontSize: 10)),
              ]),
            ),
            Icon(_open ? Icons.expand_less : Icons.expand_more, size: 20, color: muted),
          ]),
        ),
        if (_open) ...[
          const SizedBox(height: 10),
          Text('این سه کلید را از Google Cloud Console بگیرید: پروژه → APIs & Services → Credentials → OAuth client (Desktop) → '
              'و Refresh Token با همان Client. راهنمای کامل در کارت «خودکارسازی بی‌صدا + API» پایین صفحه است.',
              style: TextStyle(fontSize: 10.5, height: 1.7, color: muted)),
          const SizedBox(height: 10),
          TextField(controller: _id, decoration: const InputDecoration(labelText: 'Client ID', isDense: true)),
          const SizedBox(height: 8),
          TextField(controller: _secret, obscureText: true, decoration: const InputDecoration(labelText: 'Client Secret', isDense: true)),
          const SizedBox(height: 8),
          TextField(controller: _refresh, obscureText: true, decoration: const InputDecoration(labelText: 'Refresh Token', isDense: true)),
          const SizedBox(height: 8),
          TextField(controller: _folder, decoration: const InputDecoration(labelText: 'شناسهٔ پوشه در Drive (اختیاری)', helperText: 'خالی = ریشهٔ My Drive', isDense: true)),
          const SizedBox(height: 10),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: _auto,
            activeColor: AppColors.success,
            title: const Text('آپلود خودکار و بی‌صدا به Drive', style: TextStyle(fontSize: 12)),
            subtitle: const Text('هر روز نسخهٔ تازه بدون هیچ دکمه‌ای به Drive شما می‌رود', style: TextStyle(fontSize: 10)),
            onChanged: _busy
                ? null
                : (v) async {
                    setState(() => _auto = v);
                    await _save(auto: v);
                  },
          ),
          Row(children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _busy ? null : _save,
                icon: const Icon(Icons.save_outlined, size: 16),
                label: const Text('ذخیرهٔ کلیدها', style: TextStyle(fontSize: 11)),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _busy ? null : _test,
                icon: _busy
                    ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.wifi_tethering, size: 16),
                label: const Text('تست اتصال', style: TextStyle(fontSize: 11)),
              ),
            ),
          ]),
          if (_status != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(_ok ? Icons.check_circle : Icons.info_outline, size: 14, color: _ok ? AppColors.success : AppColors.warning),
                const SizedBox(width: 5),
                Expanded(child: Text(_status!, style: const TextStyle(fontSize: 10.5, height: 1.6))),
              ]),
            ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: _busy ? null : _clear,
              icon: const Icon(Icons.delete_outline, size: 15),
              label: const Text('حذف کلیدها', style: TextStyle(fontSize: 10.5)),
            ),
          ),
        ],
      ]),
    );
  }
}

// ---------------------------------------------------------------------------
// هاست شخصی (WebDAV)
// ---------------------------------------------------------------------------
class HostKeysCard extends StatefulWidget {
  const HostKeysCard({super.key});

  @override
  State<HostKeysCard> createState() => _HostKeysCardState();
}

class _HostKeysCardState extends State<HostKeysCard> {
  final _url = TextEditingController();
  final _user = TextEditingController();
  final _pass = TextEditingController();
  final _dir = TextEditingController(text: 'mykar');
  bool _auto = false;
  bool _busy = false;
  bool _open = false;
  String? _status;
  bool _ok = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final d = await WebDavSettings.load();
    if (!mounted) return;
    setState(() {
      _url.text = d.url;
      _user.text = d.username;
      _pass.text = d.password;
      _dir.text = d.dir;
      _auto = d.autoUpload;
      _open = d.isConfigured;
    });
  }

  WebDavSettings get _settings => WebDavSettings(
        url: _url.text.trim(),
        username: _user.text.trim(),
        password: _pass.text,
        dir: _dir.text.trim().isEmpty ? 'mykar' : _dir.text.trim(),
        autoUpload: _auto,
      );

  Future<void> _save({bool? auto}) async {
    final s = _settings.copyWith(autoUpload: auto ?? _auto);
    await s.save();
    if (!mounted) return;
    setState(() {
      _auto = s.autoUpload;
      _status = s.isConfigured ? 'تنظیمات هاست ذخیره شد' : 'آدرس سرور لازم است';
      _ok = s.isConfigured;
    });
  }

  Future<void> _test() async {
    setState(() {
      _busy = true;
      _status = null;
    });
    final s = _settings;
    RemoteResult result;
    if (!s.isConfigured) {
      result = RemoteResult.fail('آدرس WebDAV را وارد کنید');
    } else {
      final res = await WebDavService(
        baseUrl: s.url,
        username: s.username,
        password: s.password,
        remoteDir: s.dir,
      ).testConnection();
      result = RemoteResult(ok: res.ok, message: res.message);
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _status = result.message;
      _ok = result.ok;
    });
  }

  @override
  Widget build(BuildContext context) {
    final muted = AppColors.textMuted(Theme.of(context).brightness);
    return GlassCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        InkWell(
          onTap: () => setState(() => _open = !_open),
          child: Row(children: [
            Container(
              width: 34,
              height: 34,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: AppColors.secondary.withOpacity(0.12), borderRadius: BorderRadius.circular(10)),
              child: const Icon(Icons.dns_outlined, size: 18, color: AppColors.secondary),
            ),
            const SizedBox(width: 8),
            const Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('کلیدهای هاست شخصی (WebDAV)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5)),
                Text('آدرس، نام کاربری و رمز فضای خودتان', style: TextStyle(fontSize: 10)),
              ]),
            ),
            Icon(_open ? Icons.expand_less : Icons.expand_more, size: 20, color: muted),
          ]),
        ),
        if (_open) ...[
          const SizedBox(height: 10),
          TextField(controller: _url, decoration: const InputDecoration(labelText: 'آدرس WebDAV', hintText: 'https://example.com/remote.php/dav/files/user', isDense: true)),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(child: TextField(controller: _user, decoration: const InputDecoration(labelText: 'نام کاربری', isDense: true))),
            const SizedBox(width: 8),
            Expanded(child: TextField(controller: _pass, obscureText: true, decoration: const InputDecoration(labelText: 'رمز', isDense: true))),
          ]),
          const SizedBox(height: 8),
          TextField(controller: _dir, decoration: const InputDecoration(labelText: 'نام پوشه در هاست', isDense: true)),
          const SizedBox(height: 10),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: _auto,
            activeColor: AppColors.success,
            title: const Text('آپلود خودکار و بی‌صدا روی هاست', style: TextStyle(fontSize: 12)),
            subtitle: const Text('هر روز نسخهٔ تازه بدون هیچ دکمه‌ای روی هاست شما می‌رود', style: TextStyle(fontSize: 10)),
            onChanged: _busy
                ? null
                : (v) async {
                    setState(() => _auto = v);
                    await _save(auto: v);
                  },
          ),
          Row(children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _busy ? null : _save,
                icon: const Icon(Icons.save_outlined, size: 16),
                label: const Text('ذخیرهٔ تنظیمات', style: TextStyle(fontSize: 11)),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _busy ? null : _test,
                icon: _busy
                    ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.wifi_tethering, size: 16),
                label: const Text('تست اتصال', style: TextStyle(fontSize: 11)),
              ),
            ),
          ]),
          if (_status != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(_ok ? Icons.check_circle : Icons.info_outline, size: 14, color: _ok ? AppColors.success : AppColors.warning),
                const SizedBox(width: 5),
                Expanded(child: Text(_status!, style: const TextStyle(fontSize: 10.5, height: 1.6))),
              ]),
            ),
        ],
      ]),
    );
  }
}

// ---------------------------------------------------------------------------
// دوره و محل ذخیره
// ---------------------------------------------------------------------------
class BackupScheduleCard extends StatefulWidget {
  final String destination;
  final VoidCallback? onRunNow;

  const BackupScheduleCard({super.key, required this.destination, this.onRunNow});

  @override
  State<BackupScheduleCard> createState() => _BackupScheduleCardState();
}

class _BackupScheduleCardState extends State<BackupScheduleCard> {
  String? _lastDay;
  String _path = '';
  int _count = 0;
  int _bytes = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final last = await AutoBackup.lastRunDay();
    final path = await BackupService.directoryPath();
    final list = await BackupService.listBackups();
    var bytes = 0;
    for (final b in list) {
      bytes += (b['size'] as int?) ?? 0;
    }
    if (!mounted) return;
    setState(() {
      _lastDay = last;
      _path = path;
      _count = list.length;
      _bytes = bytes;
    });
  }

  String get _destTitle => switch (widget.destination) {
        AutoBackup.destinationDrive => 'Google Drive',
        AutoBackup.destinationWebDav => 'هاست شخصی (WebDAV)',
        _ => 'حافظهٔ همین گوشی',
      };

  @override
  Widget build(BuildContext context) {
    final muted = AppColors.textMuted(Theme.of(context).brightness);
    return GlassCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(Icons.event_repeat, size: 18, color: AppColors.primary),
          const SizedBox(width: 6),
          const Expanded(child: Text('دوره و محل ذخیره', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13))),
          Text(_destTitle, style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: AppColors.primary)),
        ]),
        const SizedBox(height: 8),
        _line('دورهٔ پشتیبان‌گیری', 'هر روز — بعد از نیمه‌شب، اولین باری که برنامه باز شود', muted),
        _line('نگهداری نسخه‌ها', 'حداکثر ${_fa(AutoBackup.keepCount)} نسخه؛ قدیمی‌ترها خودکار پاک می‌شوند', muted),
        _line('آخرین اجرای خودکار', _lastDay == null ? 'هنوز اجرا نشده' : _lastDay!, muted),
        _line('نسخه‌های موجود روی گوشی', '${_fa(_count)} نسخه • ${(_bytes / 1024).toStringAsFixed(0)} کیلوبایت', muted),
        if (widget.destination == AutoBackup.destinationDrive)
          _line('محل روی ابر', 'Google Drive — پوشهٔ انتخابی شما (بی‌صدا)', muted),
        if (widget.destination == AutoBackup.destinationWebDav)
          _line('محل روی ابر', 'پوشهٔ هاست شما (بی‌صدا)', muted),
        _line('مسیر ذخیرهٔ محلی (داخل برنامه)', _path.isEmpty ? '—' : _path, muted),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(
            child: OutlinedButton.icon(
              onPressed: widget.onRunNow,
              icon: const Icon(Icons.play_circle_outline, size: 16),
              label: const Text('پشتیبان‌گیری همین حالا', style: TextStyle(fontSize: 11)),
            ),
          ),
          const SizedBox(width: 8),
          IconButton(
            tooltip: 'به‌روزرسانی وضعیت',
            onPressed: _load,
            icon: const Icon(Icons.refresh, size: 18),
          ),
        ]),
        const SizedBox(height: 6),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: _saveToPhoneStorage,
            icon: const Icon(Icons.smartphone, size: 16),
            label: const Text('ذخیرهٔ آخرین نسخه در حافظهٔ گوشی', style: TextStyle(fontSize: 11)),
          ),
        ),
        Text(
          'نکته: اگر «آپلود خودکار» مقصد ابری روشن باشد، نسخهٔ روزانه در همان لحظه آپلود می‌شود؛ '
          'در غیر این صورت نسخه روی گوشی می‌ماند و با دکمهٔ ارسال، دستی فرستاده می‌شود.',
          style: TextStyle(fontSize: 10, height: 1.6, color: muted),
        ),
      ]),
    );
  }

  /// ذخیرهٔ آخرین نسخه در حافظهٔ گوشی با انتخاب پوشه توسط خود کاربر
  Future<void> _saveToPhoneStorage() async {
    final list = await BackupService.listBackups();
    if (list.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('ابتدا یک نسخه بسازید')));
      return;
    }
    try {
      final src = File(list.first['path'] as String);
      final bytes = await src.readAsBytes();
      final name = src.uri.pathSegments.last;
      final target = await FilePicker.platform.saveFile(
        dialogTitle: 'ذخیرهٔ نسخهٔ پشتیبان در حافظهٔ گوشی',
        fileName: name,
        bytes: bytes,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(target == null ? 'ذخیره لغو شد' : 'در حافظهٔ گوشی ذخیره شد: $target')),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('ذخیره در حافظهٔ گوشی انجام نشد')));
    }
  }

  Widget _line(String label, String value, Color muted) => Padding(
        padding: const EdgeInsets.only(bottom: 3),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(width: 120, child: Text(label, style: TextStyle(fontSize: 10.5, color: muted))),
          Expanded(child: Text(value, style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600))),
        ]),
      );

  String _fa(int n) => n.toString().replaceAllMapped(RegExp(r'[0-9]'), (m) => '۰۱۲۳۴۵۶۷۸۹'[int.parse(m[0]!)]);
}
