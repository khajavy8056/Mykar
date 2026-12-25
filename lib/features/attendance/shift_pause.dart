import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/accounting/accounting_repository.dart';
import '../../core/database/activity_log.dart';
import '../../core/database/app_database.dart';
import '../../core/providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/clock_service.dart';
import '../../core/utils/persian_utils.dart';
import '../../core/widgets/common_widgets.dart';

/// ---------------------------------------------------------------------------
/// استراحت/توقف یک شیفت **باز و لایو** (همین امروز)
/// ---------------------------------------------------------------------------
/// مدیر روی یک دکمهٔ کوچک کنار «ثبت خروج» می‌زند → شیفت بسته نمی‌شود، فقط
/// زمان شروع استراحت ذخیره می‌شود. با زدن دوباره، مدت استراحت به
/// `break_minutes` اضافه و شیفت همان‌جا ادامه پیدا می‌کند.
///
/// محاسبه: کارکرد = (خروج − ورود) − استراحت. پس این زمان هم از دستمزد کم
/// می‌شود و هم در گزارش‌ها با عنوان «استراحت» دیده می‌شود.
class ShiftBreak {
  ShiftBreak._();

  static bool isOpen(Map<String, dynamic> row) {
    final checkOut = (row['check_out'] ?? '').toString();
    final status = (row['status'] ?? '').toString();
    return status == 'باز' || checkOut.trim().isEmpty;
  }

  /// فقط شیفت بازِ **امروز** (ثبت لایو) قابل استراحت است؛ شیفت‌های گذشته نه.
  static bool isLive(Map<String, dynamic> row, {DateTime? now}) {
    if (!isOpen(row)) return false;
    final raw = (row['date'] ?? '').toString();
    final date = DateTime.tryParse(raw.length > 10 ? raw.substring(0, 10) : raw);
    if (date == null) return false;
    final n = now ?? ClockService.now();
    return date.year == n.year && date.month == n.month && date.day == n.day;
  }

  static bool isPaused(Map<String, dynamic> row) => ((row['break_started_at'] ?? '') as String).trim().isNotEmpty;

  static DateTime? pausedSince(Map<String, dynamic> row) {
    final raw = ((row['break_started_at'] ?? '') as String).trim();
    if (raw.isEmpty) return null;
    return DateTime.tryParse(raw);
  }

  /// دقیقه‌های استراحتِ در جریان (اگر الان در استراحت باشد)
  static int runningMinutes(Map<String, dynamic> row, {DateTime? now}) {
    final since = pausedSince(row);
    if (since == null) return 0;
    final diff = (now ?? ClockService.now()).difference(since).inMinutes;
    if (diff <= 0) return 0;
    // سقف منطقی یک شیفت (۲۴ ساعت) تا استراحتِ فراموش‌شدهٔ چندروزه کارکرد را
    // بی‌دلیل صفر نکند؛ کاربر می‌تواند در فرم خروج آن را اصلاح کند.
    return diff > 24 * 60 ? 24 * 60 : diff;
  }

  /// جمع استراحت: ثبت‌شده + در جریان
  static int totalBreakMinutes(Map<String, dynamic> row, {DateTime? now}) {
    final stored = (row['break_minutes'] as int?) ?? 0;
    return stored + runningMinutes(row, now: now);
  }

  /// شروع استراحت (شیفت باز می‌ماند)
  static Future<void> pause(String id, {DateTime? at}) async {
    final now = at ?? ClockService.now();
    await AppDatabase.update(
      'attendance',
      {'break_started_at': now.toIso8601String(), 'updated_at': now.toIso8601String()},
      where: 'id = ?',
      whereArgs: [id],
    );
    await AppDatabase.logAudit('attendance', id, 'break_start', now.toIso8601String());
  }

  /// پایان استراحت: مدت سپری‌شده به جمع استراحت اضافه و شیفت ادامه می‌یابد
  static Future<int> resume(Map<String, dynamic> row, {DateTime? at}) async {
    final now = at ?? ClockService.now();
    final added = runningMinutes(row, now: now);
    final total = ((row['break_minutes'] as int?) ?? 0) + added;
    await AppDatabase.update(
      'attendance',
      {
        'break_minutes': total,
        'break_started_at': null,
        'updated_at': now.toIso8601String(),
      },
      where: 'id = ?',
      whereArgs: [row['id']],
    );
    await AppDatabase.logAudit('attendance', row['id'] as String?, 'break_end', '$added دقیقه • جمع $total');
    return added;
  }
}

/// دقیقه‌های استراحتِ در جریان، فقط اگر شیفت لایو امروز باشد (برای خروج گروهی)
int pausedMinutesOf(Map<String, dynamic> row, {DateTime? now}) =>
    ShiftBreak.isLive(row, now: now) ? ShiftBreak.runningMinutes(row, now: now) : 0;

/// دکمهٔ **ریز** کنار «ثبت خروج»: شروع/پایان استراحت
class ShiftPauseButton extends ConsumerWidget {
  final Map<String, dynamic> attendance;
  final VoidCallback? onChanged;

  /// فقط آیکون (پیش‌فرض) یا با برچسب کوتاه
  final bool withLabel;

  const ShiftPauseButton({super.key, required this.attendance, this.onChanged, this.withLabel = false});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final live = ShiftBreak.isLive(attendance);
    if (!live) return const SizedBox.shrink();
    final paused = ShiftBreak.isPaused(attendance);
    final running = ShiftBreak.runningMinutes(attendance);
    final color = paused ? AppColors.success : AppColors.warning;
    final icon = paused ? Icons.play_arrow_rounded : Icons.pause_rounded;
    final tooltip = paused
        ? 'پایان استراحت و ادامهٔ همین شیفت${running > 0 ? ' (${PersianUtils.toFaNum(running)} دقیقه)' : ''}'
        : 'استراحت کوتاه — شیفت بسته نمی‌شود';

    final button = InkWell(
      onTap: () => _toggle(context, ref),
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: withLabel ? const EdgeInsets.symmetric(horizontal: 8, vertical: 5) : const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: color.withOpacity(0.14),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: color.withOpacity(0.45)),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 16, color: color),
          if (withLabel) ...[
            const SizedBox(width: 4),
            Text(paused ? 'ادامه' : 'استراحت', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: color)),
          ],
        ]),
      ),
    );

    return Tooltip(message: tooltip, child: button);
  }

  Future<void> _toggle(BuildContext context, WidgetRef ref) async {
    if (!ShiftBreak.isLive(attendance)) {
      showAppSnack(context, 'استراحت فقط برای شیفت بازِ امروز قابل ثبت است', isError: true);
      return;
    }
    final paused = ShiftBreak.isPaused(attendance);
    try {
      if (paused) {
        final added = await ShiftBreak.resume(attendance);
        await ActivityLog.add(
          entityType: 'attendance',
          entityId: attendance['id'] as String?,
          projectId: attendance['project_id'] as String?,
          employeeId: attendance['employee_id'] as String?,
          action: 'پایان استراحت',
          after: '${PersianUtils.toFaNum(added)} دقیقه',
        );
        if (context.mounted) showAppSnack(context, 'ادامهٔ شیفت — ${PersianUtils.toFaNum(added)} دقیقه استراحت ثبت شد');
      } else {
        await ShiftBreak.pause(attendance['id'] as String);
        await ActivityLog.add(
          entityType: 'attendance',
          entityId: attendance['id'] as String?,
          projectId: attendance['project_id'] as String?,
          employeeId: attendance['employee_id'] as String?,
          action: 'شروع استراحت',
          after: 'شیفت باز ماند',
        );
        if (context.mounted) showAppSnack(context, 'استراحت شروع شد — شیفت باز است؛ برای ادامه دوباره بزنید');
      }
      ref.invalidate(attendanceProvider);
      ref.invalidate(accountingProvider);
      onChanged?.call();
    } catch (e) {
      await AppDatabase.logAudit('attendance', attendance['id'] as String?, 'break_error', e.toString());
      if (context.mounted) showAppSnack(context, 'ثبت استراحت انجام نشد؛ دوباره تلاش کنید', isError: true);
    }
  }
}
