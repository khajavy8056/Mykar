import 'dart:async';

import 'package:sqflite/sqflite.dart' show ConflictAlgorithm;

import '../accounting/accounting_engine.dart';
import '../accounting/accounting_repository.dart';
import '../database/app_database.dart';
import '../utils/attendance_time.dart';
import '../utils/clock_service.dart';
import 'local_notifications.dart';
import 'notification_plan.dart';

/// دسته‌بندی اعلان‌ها
enum NotificationCategory { attendance, finance, project, inventory, tool, system }

extension NotificationCategoryX on NotificationCategory {
  String get key => switch (this) {
        NotificationCategory.attendance => 'attendance',
        NotificationCategory.finance => 'finance',
        NotificationCategory.project => 'project',
        NotificationCategory.inventory => 'inventory',
        NotificationCategory.tool => 'tool',
        NotificationCategory.system => 'system',
      };
  String get label => switch (this) {
        NotificationCategory.attendance => 'حضور و غیاب',
        NotificationCategory.finance => 'مالی و چک',
        NotificationCategory.project => 'پروژه',
        NotificationCategory.inventory => 'انبار',
        NotificationCategory.tool => 'ابزار',
        NotificationCategory.system => 'سیستم',
      };
  static NotificationCategory fromKey(String k) => NotificationCategory.values.firstWhere((e) => e.key == k, orElse: () => NotificationCategory.system);
}

/// شدت اعلان
enum NotificationSeverity { info, warning, critical }

extension NotificationSeverityX on NotificationSeverity {
  String get key => name;
  String get label => switch (this) {
        NotificationSeverity.info => 'اطلاع',
        NotificationSeverity.warning => 'هشدار',
        NotificationSeverity.critical => 'فوری',
      };
  static NotificationSeverity fromKey(String k) => NotificationSeverity.values.firstWhere((e) => e.key == k, orElse: () => NotificationSeverity.info);
}

/// یک اعلان ذخیره‌شده
class AppNotification {
  final String id;
  final String ruleKey;
  final String dedupeKey;
  final NotificationCategory category;
  final NotificationSeverity severity;
  final String title;
  final String? body;
  final String? entityType;
  final String? entityId;
  final String? route;
  final bool isRead;
  final DateTime createdAt;
  final DateTime? snoozedUntil;
  final DateTime? resolvedAt;

  const AppNotification({
    required this.id,
    required this.ruleKey,
    required this.dedupeKey,
    required this.category,
    required this.severity,
    required this.title,
    this.body,
    this.entityType,
    this.entityId,
    this.route,
    this.isRead = false,
    required this.createdAt,
    this.snoozedUntil,
    this.resolvedAt,
  });

  factory AppNotification.fromMap(Map<String, dynamic> m) => AppNotification(
        id: m['id'] as String,
        ruleKey: (m['rule_key'] ?? '') as String,
        dedupeKey: (m['dedupe_key'] ?? '') as String,
        category: NotificationCategoryX.fromKey((m['category'] ?? 'system') as String),
        severity: NotificationSeverityX.fromKey((m['severity'] ?? 'info') as String),
        title: (m['title'] ?? '') as String,
        body: m['body'] as String?,
        entityType: m['entity_type'] as String?,
        entityId: m['entity_id'] as String?,
        route: m['route'] as String?,
        isRead: ((m['is_read'] as int?) ?? 0) == 1,
        createdAt: DateTime.tryParse((m['created_at'] ?? '') as String) ?? DateTime.now(),
        snoozedUntil: m['snoozed_until'] == null ? null : DateTime.tryParse(m['snoozed_until'] as String),
        resolvedAt: m['resolved_at'] == null ? null : DateTime.tryParse(m['resolved_at'] as String),
      );

  bool get isSnoozed => snoozedUntil != null && snoozedUntil!.isAfter(DateTime.now());
}

/// پیشنهاد اعلان که پیش از ذخیره ساخته می‌شود
class NotificationCandidate {
  final String ruleKey;
  final String dedupeKey;
  final NotificationCategory category;
  final NotificationSeverity severity;
  final String title;
  final String? body;
  final String? entityType;
  final String? entityId;
  final String? route;

  const NotificationCandidate({
    required this.ruleKey,
    required this.dedupeKey,
    required this.category,
    required this.severity,
    required this.title,
    this.body,
    this.entityType,
    this.entityId,
    this.route,
  });
}

/// موتور مرکزی اعلان‌ها — همه ماژول‌ها فقط رویداد را به این موتور می‌دهند.
///
/// قواعد:
/// - هر اعلان یک `dedupeKey` یکتا دارد؛ تا وقتی شرط برقرار است اعلان تکراری ساخته نمی‌شود.
/// - اگر شرط رفع شود، اعلان «حل‌شده» علامت می‌خورد و از فهرست فعال حذف می‌شود.
/// - دسته‌های غیرفعال در تنظیمات نادیده گرفته می‌شوند.
/// - «یادآوری مجدد» با snooze مدیریت می‌شود.
class NotificationEngine {
  static const int defaultDailyHours = 8;
  static const int dueSoonDays = 7;

  /// ساخت فهرست اعلان‌های لازم از داده واقعی سیستم (بدون نوشتن در دیتابیس)
  static List<NotificationCandidate> compute({
    required AccountingEngine accounting,
    required List<Map<String, dynamic>> cheques,
    required List<Map<String, dynamic>> notificationsHistory,
    required Map<String, String> settings,
    DateTime? nowInput,
  }) {
    final now = nowInput ?? ClockService.now();
    final out = <NotificationCandidate>[];
    String setting(String key, [String fallback = '']) => settings[key] ?? fallback;
    bool categoryEnabled(NotificationCategory c) => setting('notif_cat_${c.key}', '1') != '0';

    void add(NotificationCandidate c) {
      if (!categoryEnabled(c.category)) return;
      out.add(c);
    }

    // ---------- ۱) حضور و غیاب: رکوردهای باز ----------
    final employees = accounting.employees;
    final standardHours = <String, int>{};
    for (final e in employees) {
      standardHours[e['id'] as String] = ((e['daily_hours'] as int?) ?? defaultDailyHours);
    }

    for (final a in accounting.attendance) {
      final status = (a['status'] as String?) ?? 'بسته';
      final outTime = a['check_out'] as String?;
      final empId = a['employee_id'] as String;
      final empName = accounting.employeeAccount(empId).name;
      if (status == 'باز' || (outTime == null || outTime.isEmpty)) {
        // elapsed از «لحظه ورود» حساب می‌شود (نه اختلاف با نیمه‌شب) و برای
        // رکوردهای بازِ روزهای قبل هم درست است
        final elapsed = AttendanceTime.elapsedMinutes(a, nowInput: now);
        final std = (standardHours[empId] ?? defaultDailyHours) * 60;
        final projectName = accounting.projectName(_str(a['project_id']));
        final severe = elapsed >= std + 60;
        add(NotificationCandidate(
          ruleKey: 'ATT_OPEN',
          dedupeKey: 'ATT_OPEN:${a['id']}',
          category: NotificationCategory.attendance,
          severity: severe ? NotificationSeverity.critical : NotificationSeverity.warning,
          title: severe ? 'ثبت خروج فراموش شده' : 'حضور باز — ثبت خروج',
          body: severe
              ? '$empName پس از ${_fa(elapsed ~/ 60)} ساعت از لحظه ورود هنوز خروج ثبت نکرده است ($projectName).'
              : '$empName وارد شده اما خروج ثبت نشده است ($projectName).',
          entityType: 'attendance',
          entityId: a['id'] as String,
          route: 'attendance',
        ));
      }
      // کارکرد غیرعادی
      final total = ((a['work_minutes'] as int?) ?? 0) + ((a['overtime_minutes'] as int?) ?? 0);
      if (total > 16 * 60) {
        add(NotificationCandidate(
          ruleKey: 'ATT_LONG',
          dedupeKey: 'ATT_LONG:${a['id']}',
          category: NotificationCategory.attendance,
          severity: NotificationSeverity.warning,
          title: 'کارکرد غیرعادی',
          body: '$empName در یک روز بیش از ۱۶ ساعت ثبت شده است — بررسی کنید.',
          entityType: 'attendance',
          entityId: a['id'] as String,
          route: 'attendance',
        ));
      }
    }

    // ---------- ۲) چک‌ها ----------
    var issuedSoonTotal = 0;
    for (final ch in cheques) {
      final status = (ch['status'] as String?) ?? 'در جریان';
      if (status == 'وصول‌شده' || status == 'باطل' || status == 'برگشتی') continue;
      final due = DateTime.tryParse((ch['due_date'] as String?) ?? '');
      if (due == null) continue;
      final days = _daysBetween(now, due);
      final direction = (ch['direction'] as String?) ?? 'دریافتی';
      final amount = (ch['amount'] as int?) ?? 0;
      final number = (ch['cheque_number'] as String?) ?? '';
      if (direction == 'صادره') issuedSoonTotal += amount;

      if (days < 0) {
        add(NotificationCandidate(
          ruleKey: 'CHEQUE_OVERDUE',
          dedupeKey: 'CHEQUE_OVERDUE:${ch['id']}',
          category: NotificationCategory.finance,
          severity: NotificationSeverity.critical,
          title: 'چک ${direction} سررسید گذشته',
          body: 'چک شماره $number با مبلغ ${_money(amount)} تومان ${_fa(-days)} روز از سررسید گذشته و وضعیت آن هنوز «$status» است.',
          entityType: 'cheque',
          entityId: ch['id'] as String,
          route: 'cheques',
        ));
      } else if (days <= dueSoonDays) {
        add(NotificationCandidate(
          ruleKey: 'CHEQUE_DUE',
          dedupeKey: 'CHEQUE_DUE:${ch['id']}',
          category: NotificationCategory.finance,
          severity: days <= 2 ? NotificationSeverity.critical : NotificationSeverity.warning,
          title: 'نزدیک شدن سررسید چک $direction',
          body: 'چک شماره $number — ${_money(amount)} تومان — ${days == 0 ? "امروز" : "تا ${_fa(days)} روز دیگر"} سررسید می‌شود.',
          entityType: 'cheque',
          entityId: ch['id'] as String,
          route: 'cheques',
        ));
      }
    }

    // کمبود موجودی برای چک‌های صادره نزدیک سررسید
    if (issuedSoonTotal > 0) {
      final cash = accounting.summary().cashAndBank;
      if (issuedSoonTotal > cash) {
        add(NotificationCandidate(
          ruleKey: 'CHEQUE_NO_FUNDS',
          dedupeKey: 'CHEQUE_NO_FUNDS:$issuedSoonTotal',
          category: NotificationCategory.finance,
          severity: NotificationSeverity.critical,
          title: 'احتمال کمبود موجودی برای چک‌های صادره',
          body: 'مجموع چک‌های صادره نزدیک سررسید ${_money(issuedSoonTotal)} تومان است اما موجودی نقد و بانک ${_money(cash)} تومان است. تأمین وجه لازم است.',
          route: 'cheques',
        ));
      }
    }

    // ---------- ۳) پروژه ----------
    for (final p in accounting.projects) {
      final status = (p['status'] as String?) ?? '';
      if (status == 'تکمیل‌شده' || status == 'لغو‌شده') continue;
      final name = (p['name'] as String?) ?? 'پروژه';
      final pnl = accounting.projectPnlBase(p);
      final end = DateTime.tryParse((p['expected_end_date'] as String?) ?? '');
      if (end != null && end.isBefore(now)) {
        add(NotificationCandidate(
          ruleKey: 'PROJ_OVERDUE',
          dedupeKey: 'PROJ_OVERDUE:${p['id']}',
          category: NotificationCategory.project,
          severity: NotificationSeverity.warning,
          title: 'تأخیر در پروژه',
          body: '$name از تاریخ پایان پیش‌بینی‌شده ${_fa(_daysBetween(end, now))} روز گذشته و پیشرفت آن ${_fa(pnl.progress)}٪ است.',
          entityType: 'project',
          entityId: p['id'] as String,
          route: 'project:${p['id']}',
        ));
      }
      final budget = (p['budget_amount'] as int?) ?? 0;
      if (budget > 0 && pnl.totalCost > budget) {
        add(NotificationCandidate(
          ruleKey: 'PROJ_BUDGET',
          dedupeKey: 'PROJ_BUDGET:${p['id']}',
          category: NotificationCategory.project,
          severity: pnl.totalCost > budget * 1.2 ? NotificationSeverity.critical : NotificationSeverity.warning,
          title: 'عبور هزینه از بودجه پروژه',
          body: '$name: هزینه ${_money(pnl.totalCost)} تومان از بودجه ${_money(budget)} تومان عبور کرده است.',
          entityType: 'project',
          entityId: p['id'] as String,
          route: 'project:${p['id']}',
        ));
      }
    }

    // ---------- ۴) انبار ----------
    for (final item in accounting.inventoryItems) {
      final stock = (item['stock'] as int?) ?? 0;
      final minStock = (item['min_stock'] as int?) ?? 0;
      if (minStock > 0 && stock <= minStock) {
        add(NotificationCandidate(
          ruleKey: 'INV_LOW',
          dedupeKey: 'INV_LOW:${item['id']}',
          category: NotificationCategory.inventory,
          severity: stock <= 0 ? NotificationSeverity.critical : NotificationSeverity.warning,
          title: stock <= 0 ? 'موجودی تمام شد' : 'کمبود موجودی',
          body: '${item['name']}: موجودی ${_fa(stock)} ${item['unit'] ?? ''} — حداقل تعیین‌شده ${_fa(minStock)}.',
          entityType: 'inventory_item',
          entityId: item['id'] as String,
          route: 'warehouse',
        ));
      }
      final physicalStock = stock;
      if (physicalStock < 0) {
        add(NotificationCandidate(
          ruleKey: 'INV_NEG',
          dedupeKey: 'INV_NEG:${item['id']}',
          category: NotificationCategory.inventory,
          severity: NotificationSeverity.critical,
          title: 'موجودی منفی انبار',
          body: '${item['name']}: موجودی منفی (${_fa(physicalStock)}) — گردش انبار را بررسی کنید.',
          entityType: 'inventory_item',
          entityId: item['id'] as String,
          route: 'warehouse',
        ));
      }
    }

    // ---------- ۵) ابزار ----------
    final projectStatus = {for (final p in accounting.projects) p['id'] as String: (p['status'] as String?) ?? ''};
    for (final t in accounting.tools) {
      final name = (t['name'] as String?) ?? 'ابزار';
      final projId = t['current_project_id'] as String?;
      if (projId != null && projId.isNotEmpty) {
        final st = projectStatus[projId] ?? '';
        final projName = accounting.projectName(projId);
        if (st == 'تکمیل‌شده' || st == 'لغو‌شده') {
          add(NotificationCandidate(
            ruleKey: 'TOOL_IN_DONE',
            dedupeKey: 'TOOL_IN_DONE:${t['id']}',
            category: NotificationCategory.tool,
            severity: NotificationSeverity.warning,
            title: 'ابزار باقی‌مانده در پروژه پایان‌یافته',
            body: '$name هنوز در پروژه «$projName» ثبت شده است. بازگشت به انبار یا انتقال را ثبت کنید.',
            entityType: 'tool',
            entityId: t['id'] as String,
            route: 'tools',
          ));
        }
        final due = DateTime.tryParse((t['return_due_date'] as String?) ?? '');
        if (due != null && due.isBefore(now)) {
          add(NotificationCandidate(
            ruleKey: 'TOOL_RETURN_LATE',
            dedupeKey: 'TOOL_RETURN_LATE:${t['id']}',
            category: NotificationCategory.tool,
            severity: NotificationSeverity.warning,
            title: 'تأخیر در بازگشت ابزار',
            body: '$name باید تا ${_fa(_daysBetween(due, now))} روز پیش به انبار برگردد.',
            entityType: 'tool',
            entityId: t['id'] as String,
            route: 'tools',
          ));
        }
      }
      if ((t['health_status'] as String?) == 'خراب') {
        add(NotificationCandidate(
          ruleKey: 'TOOL_BROKEN',
          dedupeKey: 'TOOL_BROKEN:${t['id']}',
          category: NotificationCategory.tool,
          severity: NotificationSeverity.info,
          title: 'ابزار خراب',
          body: '$name در وضعیت خراب است؛ تعمیر یا ثبت ضایعات لازم است.',
          entityType: 'tool',
          entityId: t['id'] as String,
          route: 'tools',
        ));
      }
    }

    // ---------- ۶) مالی و سیستم ----------
    final openTx = accounting.transactions.where((t) {
      final acc = (t['account_id'] as String?) ?? '';
      return acc.isEmpty && (t['type'] as String?) != 'انتقال';
    }).toList();
    if (openTx.isNotEmpty) {
      add(NotificationCandidate(
        ruleKey: 'TX_NO_ACCOUNT',
        dedupeKey: 'TX_NO_ACCOUNT:${openTx.length}',
        category: NotificationCategory.finance,
        severity: NotificationSeverity.warning,
        title: 'تراکنش بدون حساب',
        body: '${_fa(openTx.length)} تراکنش حساب مالی ندارد و در تراز اثر نمی‌گذارد. آن‌ها را تکمیل کنید.',
        route: 'transactions',
      ));
    }

    for (final acc in accounting.allEmployeeAccounts()) {
      if (acc.balance > 0 && acc.balance > 0) {
        final last = acc.paid;
        if (last == 0 && acc.accrued > 0) {
          add(NotificationCandidate(
            ruleKey: 'SALARY_UNPAID',
            dedupeKey: 'SALARY_UNPAID:${acc.employeeId}',
            category: NotificationCategory.finance,
            severity: NotificationSeverity.info,
            title: 'حقوق پرداخت‌نشده',
            body: 'برای ${acc.name} دستمزد ${_money(acc.accrued)} تومان محقق شده اما هیچ پرداختی ثبت نشده است.',
            entityType: 'employee',
            entityId: acc.employeeId,
            route: 'salary',
          ));
        }
      }
    }

    final lastBackup = DateTime.tryParse(setting('last_backup_at'));
    if (lastBackup == null) {
      add(const NotificationCandidate(
        ruleKey: 'BACKUP_NEVER',
        dedupeKey: 'BACKUP_NEVER',
        category: NotificationCategory.system,
        severity: NotificationSeverity.info,
        title: 'هنوز پشتیبان نگرفته‌اید',
        body: 'یک نسخه پشتیبان رمزنگاری‌شده بسازید تا اطلاعات پروژه‌ها از دست نرود.',
        route: 'backup',
      ));
    } else if (_daysBetween(lastBackup, now) >= 7) {
      add(NotificationCandidate(
        ruleKey: 'BACKUP_OLD',
        dedupeKey: 'BACKUP_OLD:${_dayKey(lastBackup)}',
        category: NotificationCategory.system,
        severity: NotificationSeverity.info,
        title: 'پشتیبان قدیمی است',
        body: '${_fa(_daysBetween(lastBackup, now))} روز از آخرین پشتیبان‌گیری گذشته است.',
        route: 'backup',
      ));
    }

    // جلوگیری از تکرار: حذف اعلان‌های snooze شده و تکراری‌های فعال
    final seen = <String>{};
    final activeSnoozed = <String>{};
    for (final n in notificationsHistory) {
      if (n['resolved_at'] != null) continue;
      final snooze = DateTime.tryParse((n['snoozed_until'] as String?) ?? '');
      if (snooze != null && snooze.isAfter(now)) activeSnoozed.add(n['dedupe_key'] as String);
    }
    return out.where((c) => !activeSnoozed.contains(c.dedupeKey)).where((c) => seen.add(c.dedupeKey)).toList();
  }

  // ---------- ذخیره‌سازی ----------
  /// همگام‌سازی اعلان‌ها با داده فعلی: ساخت جدید، به‌روزرسانی، حل‌شدن قدیمی
  static Future<({int created, int resolved, int active})> sync() async {
    final settingsRows = await AppDatabase.query('settings');
    final settings = {for (final r in settingsRows) r['key'] as String: (r['value'] as String?) ?? ''};
    if (settings['notif_enabled'] == '0') return (created: 0, resolved: 0, active: 0);

    final accounting = await AccountingRepository.load();
    final cheques = await AppDatabase.query('cheques');
    final history = await AppDatabase.query('notifications');
    final candidates = compute(
      accounting: accounting,
      cheques: cheques,
      notificationsHistory: history,
      settings: settings,
      nowInput: ClockService.now(),
    );
    final now = ClockService.now().toIso8601String();
    final existing = {for (final h in history) (h['dedupe_key'] as String): h};
    final activeKeys = candidates.map((c) => c.dedupeKey).toSet();
    var created = 0;
    var resolved = 0;
    var notified = 0;

    for (final c in candidates) {
      final prev = existing[c.dedupeKey];
      if (prev == null) {
        await AppDatabase.insert('notifications', {
          'id': 'ntf-${DateTime.now().microsecondsSinceEpoch}-${created}',
          'rule_key': c.ruleKey,
          'dedupe_key': c.dedupeKey,
          'category': c.category.key,
          'severity': c.severity.key,
          'title': c.title,
          'body': c.body,
          'entity_type': c.entityType,
          'entity_id': c.entityId,
          'route': c.route,
          'is_read': 0,
          'created_at': now,
          'updated_at': now,
        });
        created++;
        // اعلان سیستمی همان لحظه (با صدای اختصاصی) — هم در برنامه، هم بیرون آن
        if (!AppDatabase.isDemoMode && notified < 5) {
          notified++;
          final route = c.route;
          unawaited(LocalNotifications.show(
            id: stableNoticeId(c.dedupeKey),
            title: c.title,
            body: c.body,
            payload: route,
          ));
        }
      } else {
        final wasResolved = prev['resolved_at'] != null;
        await AppDatabase.update('notifications', {
          'title': c.title,
          'body': c.body,
          'severity': c.severity.key,
          'route': c.route,
          'resolved_at': null,
          // اگر شرط برقرار است اما اعلان بسته شده بود، دوباره فعال و خوانده‌نشده می‌شود
          'is_read': wasResolved ? 0 : (prev['is_read'] as int?) ?? 0,
          'updated_at': now,
        }, where: 'dedupe_key = ?', whereArgs: [c.dedupeKey]);
      }
    }

    for (final h in history) {
      final key = h['dedupe_key'] as String;
      if (h['resolved_at'] != null) continue;
      if (!activeKeys.contains(key)) {
        await AppDatabase.update('notifications', {'resolved_at': now, 'updated_at': now}, where: 'dedupe_key = ?', whereArgs: [key]);
        resolved++;
      }
    }

    return (created: created, resolved: resolved, active: candidates.length);
  }

  static Future<List<AppNotification>> active() async {
    final rows = await AppDatabase.query('notifications', where: 'resolved_at IS NULL', orderBy: 'created_at DESC');
    return rows.map(AppNotification.fromMap).where((n) => !n.isSnoozed).toList();
  }

  static Future<List<AppNotification>> history() async {
    final rows = await AppDatabase.query('notifications', orderBy: 'created_at DESC', limit: 200);
    return rows.map(AppNotification.fromMap).toList();
  }

  static Future<int> unreadCount() async {
    final rows = await AppDatabase.query('notifications', where: 'resolved_at IS NULL AND is_read = 0');
    return rows.where((r) => !((r['snoozed_until'] != null) && DateTime.tryParse(r['snoozed_until'] as String)!.isAfter(DateTime.now()))).length;
  }

  static Future<void> markRead(String id, {bool read = true}) async {
    await AppDatabase.update('notifications', {'is_read': read ? 1 : 0, 'updated_at': DateTime.now().toIso8601String()},
        where: 'id = ?', whereArgs: [id]);
  }

  static Future<void> markAllRead() async {
    await AppDatabase.update('notifications', {'is_read': 1, 'updated_at': DateTime.now().toIso8601String()},
        where: 'is_read = 0 AND resolved_at IS NULL', whereArgs: const []);
  }

  /// یادآوری مجدد در زمان مشخص
  static Future<void> snooze(String id, Duration d) async {
    await AppDatabase.update('notifications', {
      'snoozed_until': DateTime.now().add(d).toIso8601String(),
      'updated_at': DateTime.now().toIso8601String(),
    }, where: 'id = ?', whereArgs: [id]);
  }

  static Future<void> dismiss(String id) async {
    await AppDatabase.update('notifications', {
      'resolved_at': DateTime.now().toIso8601String(),
      'updated_at': DateTime.now().toIso8601String(),
    }, where: 'id = ?', whereArgs: [id]);
  }

  /// تنظیمات اعلان
  static Future<Map<String, String>> settings() async {
    final rows = await AppDatabase.query('settings');
    final map = {for (final r in rows) r['key'] as String: (r['value'] as String?) ?? ''};
    return {
      'enabled': map['notif_enabled'] ?? '1',
      'sound': map['notif_sound'] ?? '1',
      for (final c in NotificationCategory.values) c.key: map['notif_cat_${c.key}'] ?? '1',
    };
  }

  static Future<void> setEnabled(bool enabled) async {
    await AppDatabase.transaction((txn) => txn.insert('settings', {'key': 'notif_enabled', 'value': enabled ? '1' : '0'},
        conflictAlgorithm: ConflictAlgorithm.replace));
  }

  /// صدای اعلان‌های سیستمی روشن/خاموش
  static Future<void> setSound(bool enabled) async {
    await AppDatabase.transaction((txn) => txn.insert('settings', {'key': 'notif_sound', 'value': enabled ? '1' : '0'},
        conflictAlgorithm: ConflictAlgorithm.replace));
    LocalNotifications.setSoundEnabled(enabled);
  }

  static Future<void> setCategory(NotificationCategory c, bool enabled) async {
    await AppDatabase.transaction((txn) => txn.insert('settings', {'key': 'notif_cat_${c.key}', 'value': enabled ? '1' : '0'},
        conflictAlgorithm: ConflictAlgorithm.replace));
  }

  // ---------- ابزارهای کمکی ----------

  static String _dayKey(DateTime d) => '${d.year}-${d.month}-${d.day}';
  static int _daysBetween(DateTime from, DateTime to) => DateTime(to.year, to.month, to.day).difference(DateTime(from.year, from.month, from.day)).inDays;
  static String _str(Object? v) => (v ?? '').toString();
  static String _money(int v) {
    final s = v.abs().toString();
    final b = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
      b.write(s[i]);
    }
    return (v < 0 ? '-' : '') + b.toString();
  }

  static String _fa(int v) {
    const fa = ['۰', '۱', '۲', '۳', '۴', '۵', '۶', '۷', '۸', '۹'];
    return v.toString().split('').map((c) => int.tryParse(c) != null ? fa[int.parse(c)] : c).join();
  }
}
