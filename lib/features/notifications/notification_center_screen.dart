import '../../core/utils/error_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/accounting/accounting_repository.dart';
import '../../core/notifications/notification_engine.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/persian_utils.dart';
import '../../core/widgets/common_widgets.dart';
import '../attendance/attendance_screen.dart';
import '../backup/backup_screen.dart';
import '../finance/cheques_screen.dart';
import '../finance/transactions_screen.dart';
import '../projects/projects_screen.dart';
import '../tools/tools_screen.dart';
import '../warehouse/warehouse_screen.dart';

/// دفتر اعلان‌ها و هشدارهای هوشمند
class NotificationCenterScreen extends ConsumerStatefulWidget {
  const NotificationCenterScreen({super.key});
  @override
  ConsumerState<NotificationCenterScreen> createState() => _NotificationCenterScreenState();
}

class _NotificationCenterScreenState extends ConsumerState<NotificationCenterScreen> {
  bool _onlyUnread = false;
  NotificationCategory? _category;
  bool _historyMode = false;

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(notificationsProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('اعلان‌ها و یادآوری‌ها'),
        actions: [
          IconButton(
            tooltip: 'همه را خوانده کن',
            icon: const Icon(Icons.done_all),
            onPressed: () async {
              await NotificationEngine.markAllRead();
              ref.invalidate(notificationsProvider);
            },
          ),
          IconButton(
            tooltip: 'بررسی مجدد رویدادها',
            icon: const Icon(Icons.refresh),
            onPressed: () async {
              await NotificationEngine.sync();
              ref.invalidate(notificationsProvider);
              if (context.mounted) showAppSnack(context, 'رویدادها بررسی شد');
            },
          ),
        ],
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text(friendlyError(e))),
        data: (all) {
          final list = all.where((n) {
            if (_historyMode && n.resolvedAt == null) return false;
            if (!_historyMode && n.resolvedAt != null) return false;
            if (_onlyUnread && n.isRead) return false;
            if (_category != null && n.category != _category) return false;
            return true;
          }).toList();
          final critical = all.where((n) => n.severity == NotificationSeverity.critical && n.resolvedAt == null).length;

          return RefreshIndicator(
            onRefresh: () async {
              await NotificationEngine.sync();
              ref.invalidate(notificationsProvider);
            },
            child: ListView(padding: const EdgeInsets.all(16), children: [
              GlassCard(
                gradient: critical > 0 ? AppColors.dangerGradient : AppColors.primaryGradient,
                child: Row(children: [
                  Icon(critical > 0 ? Icons.priority_high : Icons.verified_user, color: Colors.white, size: 26),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(
                        critical > 0 ? '${PersianUtils.toFaNum(critical)} مورد فوری نیازمند اقدام' : 'هیچ مورد فوری وجود ندارد',
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14),
                      ),
                      Text('${PersianUtils.toFaNum(all.where((n) => n.resolvedAt == null).length)} اعلان فعال • ${PersianUtils.toFaNum(all.where((n) => n.resolvedAt == null && !n.isRead).length)} خوانده‌نشده',
                          style: const TextStyle(color: Colors.white70, fontSize: 10)),
                    ]),
                  ),
                ]),
              ),
              const SizedBox(height: 12),
              Wrap(spacing: 8, runSpacing: 6, children: [
                FilterChip(
                  label: const Text('خوانده‌نشده', style: TextStyle(fontSize: 11)),
                  selected: _onlyUnread,
                  onSelected: (v) => setState(() => _onlyUnread = v),
                ),
                FilterChip(
                  label: const Text('تاریخچه', style: TextStyle(fontSize: 11)),
                  selected: _historyMode,
                  onSelected: (v) => setState(() => _historyMode = v),
                ),
                FilterChip(
                  label: const Text('همه دسته‌ها', style: TextStyle(fontSize: 11)),
                  selected: _category == null,
                  onSelected: (_) => setState(() => _category = null),
                ),
                ...NotificationCategory.values.map((cat) => FilterChip(
                      label: Text(cat.label, style: const TextStyle(fontSize: 11)),
                      selected: _category == cat,
                      onSelected: (_) => setState(() => _category = cat),
                    )),
              ]),
              const SizedBox(height: 12),
              if (list.isEmpty)
                EmptyState(
                  icon: Icons.notifications_none,
                  message: _historyMode ? 'تاریخچه‌ای وجود ندارد' : 'اعلان فعالی وجود ندارد — همه‌چیز مرتب است',
                ),
              ...list.map((n) => _NotificationCard(notification: n, onChanged: () => ref.invalidate(notificationsProvider))),
              const SizedBox(height: 30),
            ]),
          );
        },
      ),
    );
  }
}

class _NotificationCard extends ConsumerWidget {
  final AppNotification notification;
  final VoidCallback onChanged;
  const _NotificationCard({required this.notification, required this.onChanged});

  Color get _color => switch (notification.severity) {
        NotificationSeverity.critical => AppColors.danger,
        NotificationSeverity.warning => AppColors.warning,
        NotificationSeverity.info => AppColors.info,
      };

  IconData get _icon => switch (notification.category) {
        NotificationCategory.attendance => Icons.timelapse,
        NotificationCategory.finance => Icons.account_balance_wallet,
        NotificationCategory.project => Icons.apartment,
        NotificationCategory.inventory => Icons.inventory_2,
        NotificationCategory.tool => Icons.handyman,
        NotificationCategory.system => Icons.settings_suggest,
      };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final n = notification;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: GlassCard(
        padding: const EdgeInsets.all(12),
        onTap: () async {
          await NotificationEngine.markRead(n.id);
          onChanged();
          await _openRoute(context, ref, n.route);
        },
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(color: _color.withOpacity(0.12), borderRadius: BorderRadius.circular(12)),
              child: Icon(_icon, size: 18, color: _color),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(
                    child: Text(n.title,
                        style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                            color: n.isRead ? Colors.grey.shade600 : null)),
                  ),
                  StatusBadge(status: n.severity.label, color: _color),
                ]),
                if ((n.body ?? '').isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(n.body!, style: TextStyle(fontSize: 11, color: Colors.grey.shade700)),
                ],
                const SizedBox(height: 4),
                Text('${n.category.label} • ${PersianUtils.formatDateTime(n.createdAt)}',
                    style: TextStyle(fontSize: 10, color: Colors.grey.shade500)),
              ]),
            ),
          ]),
          const SizedBox(height: 6),
          Row(mainAxisAlignment: MainAxisAlignment.end, children: [
            if (!n.isRead)
              TextButton(
                onPressed: () async {
                  await NotificationEngine.markRead(n.id);
                  onChanged();
                },
                child: const Text('خواندم', style: TextStyle(fontSize: 11)),
              ),
            TextButton(
              onPressed: () async {
                await NotificationEngine.snooze(n.id, const Duration(hours: 4));
                showAppSnack(context, 'یادآوری ۴ ساعت دیگر تکرار می‌شود');
                onChanged();
              },
              child: const Text('بعداً (۴س)', style: TextStyle(fontSize: 11)),
            ),
            TextButton(
              onPressed: () async {
                await NotificationEngine.dismiss(n.id);
                onChanged();
              },
              child: const Text('رد کردن', style: TextStyle(fontSize: 11, color: AppColors.danger)),
            ),
          ]),
        ]),
      ),
    );
  }

  Future<void> _openRoute(BuildContext context, WidgetRef ref, String? route) async {
    if (route == null || route.isEmpty) return;
    Widget? page;
    if (route == 'attendance') page = const AttendanceScreen();
    if (route == 'cheques') page = const ChequesScreen();
    if (route == 'warehouse') page = const WarehouseScreen();
    if (route == 'tools') page = const ToolsScreen();
    if (route == 'transactions') page = const TransactionsScreen();
    if (route == 'backup') page = const BackupScreen();
    if (route.startsWith('project:')) {
      final id = route.substring('project:'.length);
      page = ProjectDetailScreen(projectId: id);
    }
    if (page == null) return;
    await Navigator.push(context, MaterialPageRoute(builder: (_) => page!));
    ref.invalidate(accountingProvider);
    ref.invalidate(notificationsProvider);
  }
}

/// provider اعلان‌ها
final notificationsProvider = FutureProvider<List<AppNotification>>((ref) async {
  await NotificationEngine.sync();
  return NotificationEngine.history();
});

final unreadNotificationsProvider = FutureProvider<int>((ref) async {
  ref.watch(notificationsProvider);
  return NotificationEngine.unreadCount();
});

/// زنگ اعلان با شمارنده — در AppBar همه صفحه‌های اصلی قابل استفاده
class NotificationBell extends ConsumerWidget {
  const NotificationBell({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unread = ref.watch(unreadNotificationsProvider);
    final count = unread.valueOrNull ?? 0;
    return Stack(children: [
      IconButton(
        tooltip: 'اعلان‌ها',
        icon: const Icon(Icons.notifications_outlined),
        onPressed: () async {
          await Navigator.push(context, MaterialPageRoute(builder: (_) => const NotificationCenterScreen()));
          ref.invalidate(notificationsProvider);
        },
      ),
      if (count > 0)
        Positioned(
          right: 6,
          top: 6,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
            decoration: BoxDecoration(color: AppColors.danger, borderRadius: BorderRadius.circular(10)),
            child: Text(PersianUtils.toFaNum(count), style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.bold)),
          ),
        ),
    ]);
  }
}
