import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/database/app_database.dart';
import '../../core/providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/help/help_content.dart';
import '../../core/help/help_widgets.dart';
import '../../core/utils/persian_utils.dart';
import '../../core/widgets/common_widgets.dart';
import '../backup/backup_screen.dart';
import '../../core/notifications/local_notifications.dart';
import '../../core/notifications/notification_bootstrap.dart';
import '../../core/notifications/notification_engine.dart';
import '../help/help_screen.dart';
import '../notifications/notification_center_screen.dart';
import 'update_screen.dart';
import 'about_screen.dart';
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
  bool _notifSound = true;
  bool _systemNotifOk = true;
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
      _notifSound = map['sound'] != '0';
      for (final c in NotificationCategory.values) {
        _notifCats[c] = map[c.key] != '0';
      }
    });
  }

  Future<void> _checkSystemNotif() async {
    final ok = await NotificationBootstrap.systemEnabled();
    if (mounted) setState(() => _systemNotifOk = ok);
  }

  Future<void> _load() async {
    await _loadNotif();
    await _checkSystemNotif();
    final prefs = await SharedPreferences.getInstance();
    if (mounted) setState(() { _theme = prefs.getString('theme_mode') ?? 'system'; _pinEnabled = prefs.getBool('pin_enabled') ?? false; });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('تنظیمات'), actions: const [SectionHelpButton(sectionId: 'settings')]),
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
              await NotificationBootstrap.refresh(force: true);
              ref.invalidate(notificationsProvider);
            },
          ),
          if (_notifEnabled)
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _notifSound,
              activeColor: AppColors.secondary,
              title: const Text('صدای اعلان‌ها', style: TextStyle(fontSize: 13)),
              subtitle: const Text('اعلان سیستمی با صدای اختصاصی «کار من» می‌آید', style: TextStyle(fontSize: 10)),
              onChanged: (v) async {
                setState(() => _notifSound = v);
                await NotificationEngine.setSound(v);
                await NotificationBootstrap.refresh(force: true);
              },
            ),
          if (_notifEnabled)
            Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: (_systemNotifOk ? AppColors.success : AppColors.warning).withOpacity(0.10),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: (_systemNotifOk ? AppColors.success : AppColors.warning).withOpacity(0.3)),
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Icon(_systemNotifOk ? Icons.notifications_active : Icons.notifications_off,
                      size: 16, color: _systemNotifOk ? AppColors.success : AppColors.warning),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      _systemNotifOk
                          ? 'اعلان‌های سیستمی در گوشی فعال است — هم با برنامهٔ باز، هم بسته.'
                          : 'اعلان‌های گوشی خاموش است؛ با دکمهٔ زیر اجازه بدهید.',
                      style: const TextStyle(fontSize: 10.5, height: 1.6),
                    ),
                  ),
                ]),
                const SizedBox(height: 6),
                Wrap(spacing: 8, children: [
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4), visualDensity: VisualDensity.compact),
                    onPressed: () async {
                      await LocalNotifications.requestPermissions(force: true);
                      await NotificationBootstrap.refresh(force: true, requestPermission: true);
                      await _checkSystemNotif();
                      if (mounted) showAppSnack(context, 'اعلان‌ها آماده شد');
                    },
                    icon: const Icon(Icons.check_circle_outline, size: 14),
                    label: const Text('اجازه / فعال‌سازی', style: TextStyle(fontSize: 10.5)),
                  ),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4), visualDensity: VisualDensity.compact),
                    onPressed: () async {
                      await LocalNotifications.init();
                      await LocalNotifications.show(
                        id: 990001,
                        title: 'اعلان آزمایشی کار من',
                        body: 'اگر این پیام را با صدا دیدید، اعلان‌ها درست کار می‌کنند.',
                        payload: 'notifications',
                      );
                    },
                    icon: const Icon(Icons.notifications_none, size: 14),
                    label: const Text('اعلان آزمایشی', style: TextStyle(fontSize: 10.5)),
                  ),
                ]),
              ]),
            ),
          if (_notifEnabled)
            Wrap(spacing: 8, runSpacing: 6, children: NotificationCategory.values.map((c) => FilterChip(
              label: Text(c.label, style: const TextStyle(fontSize: 11)),
              selected: _notifCats[c] ?? true,
              onSelected: (v) async {
                setState(() => _notifCats[c] = v);
                await NotificationEngine.setCategory(c, v);
                await NotificationBootstrap.refresh(force: true);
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
        _tile(Icons.backup, 'پشتیبان‌گیری و بازیابی', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const BackupScreen()))),
        _tile(Icons.menu_book, 'راهنمای برنامه', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const HelpScreen()))),
        _tile(Icons.history, 'تاریخچه تغییرات', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AuditLogScreen()))),
        _tile(Icons.badge_outlined, 'پروفایل مدیر و تنظیمات پایه', () async {
          await Navigator.push(context, MaterialPageRoute(builder: (_) => const OwnerProfileScreen()));
          await AppSettings.load(force: true);
          if (mounted) setState(() {});
        }, badge: AppSettings.displayName.isEmpty ? 'نام، تصویر، واحد پول، ساعت کاری' : AppSettings.displayName),
        _tile(Icons.system_update, 'به‌روزرسانی برنامه', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const UpdateScreen())), badge: 'نسخه ${PersianUtils.toFa(AppInfo.version)}'),
        _tile(Icons.info_outline, 'درباره ما و ارتباط با توسعه‌دهنده',
            () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AboutScreen())),
            badge: 'محمد صدیق خجوی — تلفن، ایمیل و تلگرام'),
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
