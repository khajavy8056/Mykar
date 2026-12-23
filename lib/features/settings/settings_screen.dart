import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/database/app_database.dart';
import '../../core/providers.dart';
import '../../core/settings/app_sounds.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/persian_utils.dart';
import '../../core/widgets/common_widgets.dart';
import '../backup/backup_screen.dart';
import '../../core/notifications/notification_engine.dart';
import '../help/help_screen.dart';
import '../notifications/notification_center_screen.dart';
import 'update_screen.dart';
import 'owner_profile_screen.dart';
import '../../core/settings/app_settings.dart';
import '../../core/app_info.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});
  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  String _theme = 'system';
  bool _pinEnabled = false;
  bool _notifEnabled = true;
  final Map<NotificationCategory, bool> _notifCats = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _loadNotif() async {
    final map = await NotificationEngine.settings();
    if (!mounted) return;
    setState(() {
      _notifEnabled = map['enabled'] != '0';
      for (final c in NotificationCategory.values) {
        _notifCats[c] = map[c.key] != '0';
      }
    });
  }

  Future<void> _load() async {
    await _loadNotif();
    final prefs = await SharedPreferences.getInstance();
    if (mounted) setState(() { _theme = prefs.getString('theme_mode') ?? 'system'; _pinEnabled = prefs.getBool('pin_enabled') ?? false; });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('تنظیمات')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        GlassCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('ظاهر برنامه', style: TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          SegmentedButton<String>(
            segments: const [ButtonSegment(value: 'light', label: Text('روشن'), icon: Icon(Icons.light_mode)), ButtonSegment(value: 'dark', label: Text('تاریک'), icon: Icon(Icons.dark_mode)), ButtonSegment(value: 'system', label: Text('سیستم'), icon: Icon(Icons.settings_suggest))],
            selected: {_theme},
            onSelectionChanged: (s) async {
              final mode = s.first;
              setState(() => _theme = mode);
              ref.read(themeModeProvider.notifier).state = mode;
              final prefs = await SharedPreferences.getInstance();
              await prefs.setString('theme_mode', mode);
            },
          ),
        ])),
        const SizedBox(height: 12),
        GlassCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Text('اعلان‌ها و یادآوری‌ها', style: TextStyle(fontWeight: FontWeight.bold)),
            const Spacer(),
            IconButton(
              tooltip: 'دفتر اعلان‌ها',
              icon: const Icon(Icons.open_in_new, size: 18),
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const NotificationCenterScreen())),
            ),
          ]),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: _notifEnabled,
            activeColor: AppColors.secondary,
            title: const Text('اعلان‌های هوشمند فعال باشد', style: TextStyle(fontSize: 13)),
            subtitle: const Text('هشدار سررسید چک، حضور باز، کمبود انبار، تأخیر پروژه و ...', style: TextStyle(fontSize: 10)),
            onChanged: (v) async {
              setState(() => _notifEnabled = v);
              await NotificationEngine.setEnabled(v);
              ref.invalidate(notificationsProvider);
            },
          ),
          if (_notifEnabled)
            Wrap(spacing: 8, runSpacing: 6, children: NotificationCategory.values.map((c) => FilterChip(
              label: Text(c.label, style: const TextStyle(fontSize: 11)),
              selected: _notifCats[c] ?? true,
              onSelected: (v) async {
                setState(() => _notifCats[c] = v);
                await NotificationEngine.setCategory(c, v);
                ref.invalidate(notificationsProvider);
              },
            )).toList()),
        ])),
        const SizedBox(height: 12),
        GlassCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('امنیت', style: TextStyle(fontWeight: FontWeight.bold)),
          SwitchListTile(
            value: _pinEnabled,
            onChanged: (v) async {
              setState(() => _pinEnabled = v);
              final prefs = await SharedPreferences.getInstance();
              await prefs.setBool('pin_enabled', v);
              if (v && mounted) _setPin();
            },
            title: const Text('قفل برنامه با PIN', style: TextStyle(fontSize: 13)),
            subtitle: const Text('برای حفاظت از اطلاعات مالی', style: TextStyle(fontSize: 11)),
            contentPadding: EdgeInsets.zero,
            activeColor: AppColors.secondary,
          ),
        ])),
        const SizedBox(height: 12),
        ValueListenableBuilder<SoundSettings>(
          valueListenable: AppSounds.settings,
          builder: (c, snd, _) => GlassCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Row(children: [
                Icon(Icons.volume_up, size: 18, color: AppColors.secondary),
                SizedBox(width: 6),
                Text('صداهای برنامه', style: TextStyle(fontWeight: FontWeight.bold)),
              ]),
              const SizedBox(height: 2),
              Text('هر رویداد صدای اختصاصی خودش را دارد و فقط بعد از ثبت موفق پخش می‌شود',
                  style: TextStyle(fontSize: 10.5, color: AppColors.textMuted(Theme.of(context).brightness))),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: snd.enabled,
                activeColor: AppColors.secondary,
                title: const Text('پخش صداهای برنامه', style: TextStyle(fontSize: 13)),
                subtitle: const Text('در حالت بی‌صدا/لرزان گوشی، صداها به‌صورت خودکار پخش نمی‌شوند', style: TextStyle(fontSize: 10)),
                onChanged: (v) => AppSounds.toggleEnabled(v),
              ),
              Row(children: [
                const Text('بلندی صدا', style: TextStyle(fontSize: 11)),
                Expanded(
                  child: Slider(
                    value: snd.volume,
                    divisions: 10,
                    label: '${(snd.volume * 100).round()}٪',
                    onChanged: snd.enabled ? (v) => AppSounds.setVolume(v) : null,
                    onChangeEnd: (v) {
                      if (snd.enabled) AppSounds.play(AppSound.success);
                    },
                  ),
                ),
                Text('${(snd.volume * 100).round()}٪', style: const TextStyle(fontSize: 10)),
              ]),
              Wrap(spacing: 8, runSpacing: 6, children: AppSound.values.map((s) => FilterChip(
                label: Text(s.label, style: const TextStyle(fontSize: 10.5)),
                selected: !snd.mutedNames.contains(s.channelName),
                onSelected: (v) {
                  AppSounds.toggleCategory(s, v);
                  if (v && snd.enabled) AppSounds.play(s);
                },
              )).toList()),
              const SizedBox(height: 4),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: snd.enabled ? () => AppSounds.play(AppSound.success, force: true) : null,
                  icon: const Icon(Icons.play_circle_outline, size: 16),
                  label: const Text('شنیدن نمونهٔ صدا', style: TextStyle(fontSize: 11)),
                ),
              ),
            ]),
          ),
        ),
        const SizedBox(height: 12),
        _tile(Icons.backup, 'پشتیبان‌گیری و بازیابی', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const BackupScreen()))),
        _tile(Icons.menu_book, 'راهنمای برنامه', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const HelpScreen()))),
        _tile(Icons.history, 'تاریخچه تغییرات', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AuditLogScreen()))),
        _tile(Icons.badge_outlined, 'پروفایل مدیر و تنظیمات پایه', () async {
          await Navigator.push(context, MaterialPageRoute(builder: (_) => const OwnerProfileScreen()));
          await AppSettings.load(force: true);
          if (mounted) setState(() {});
        }, badge: AppSettings.displayName.isEmpty ? 'نام، تصویر، واحد پول، ساعت کاری' : AppSettings.displayName),
        _tile(Icons.system_update, 'به‌روزرسانی برنامه', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const UpdateScreen())), badge: 'نسخه ${PersianUtils.toFa(AppInfo.version)}'),
        _tile(Icons.info_outline, 'درباره برنامه', () => showAboutDialog(context: context, applicationName: AppInfo.appName, applicationVersion: AppInfo.version, children: const [Text('مدیریت پروژه‌ها، نیروی انسانی، ابزار و حساب‌وکتاب\nکاملاً آفلاین — داده‌ها روی دستگاه شما ذخیره می‌شوند.')])),
        const SizedBox(height: 16),
        GlassCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('اطلاعات سیستم', style: TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          FutureBuilder<String>(
            future: AppDatabase.databasePath,
            builder: (c, s) => Text('مسیر دیتابیس: ${s.data ?? '...'}', style: const TextStyle(fontSize: 10)),
          ),
          Text('نسخه دیتابیس: ${PersianUtils.toFaNum(AppDatabase.dbVersion)}', style: const TextStyle(fontSize: 11)),
        ])),
        const SizedBox(height: 30),
      ]),
    );
  }

  Widget _tile(IconData icon, String title, VoidCallback onTap, {String? badge}) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: GlassCard(padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4), onTap: onTap, child: ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(icon, color: AppColors.primary),
      title: Text(title, style: const TextStyle(fontSize: 14)),
      subtitle: badge == null ? null : Text(badge, style: const TextStyle(fontSize: 10.5)),
      trailing: const Icon(Icons.chevron_left, size: 18),
    )),
  );

  Future<void> _setPin() async {
    final ctrl = TextEditingController();
    await showDialog(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('تعیین PIN'),
        content: TextField(controller: ctrl, keyboardType: TextInputType.number, obscureText: true, maxLength: 6, decoration: const InputDecoration(labelText: 'PIN چهار تا شش رقمی')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('انصراف')),
          ElevatedButton(onPressed: () async {
            final prefs = await SharedPreferences.getInstance();
            await prefs.setString('app_pin', ctrl.text);
            if (c.mounted) Navigator.pop(c);
          }, child: const Text('ذخیره')),
        ],
      ),
    );
  }
}

class AuditLogScreen extends StatelessWidget {
  const AuditLogScreen({super.key});
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('تاریخچه تغییرات')),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: AppDatabase.query('audit_log', orderBy: 'created_at DESC', limit: 300),
        builder: (c, snap) {
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          if (snap.data!.isEmpty) return const EmptyState(icon: Icons.history, message: 'تغییری ثبت نشده است');
          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: snap.data!.length,
            itemBuilder: (c, i) {
              final l = snap.data![i];
              return ListTile(
                dense: true,
                leading: const Icon(Icons.history, size: 16, color: AppColors.secondary),
                title: Text('${l['entity']} — ${l['action']}', style: const TextStyle(fontSize: 12)),
                subtitle: Text('${PersianUtils.formatDateTime(DateTime.tryParse(l['created_at'] as String) ?? DateTime.now())}${l['details'] != null ? "\n${l['details']}" : ""}', style: const TextStyle(fontSize: 10)),
              );
            },
          );
        },
      ),
    );
  }
}
