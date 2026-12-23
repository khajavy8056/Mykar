import 'dart:math';

import 'app_database.dart';

/// تاریخچهٔ رویدادها — هر تغییر مهم با مقدار قبل/بعد ثبت می‌شود تا
/// در پروفایل شخص و پروفایل پروژه قابل پیگیری باشد.
class ActivityLog {
  static final Random _rnd = Random();

  static String _newId() =>
      'log-${DateTime.now().microsecondsSinceEpoch}-${_rnd.nextInt(9999)}';

  /// ثبت یک رویداد (نوع موجودیت، شناسه، عملیات، مقدار قبل و بعد)
  static Future<void> add({
    required String entityType,
    String? entityId,
    String? projectId,
    String? employeeId,
    required String action,
    String? before,
    String? after,
    String? note,
    String? actor,
  }) async {
    try {
      final now = DateTime.now().toIso8601String();
      await AppDatabase.insert('activity_log', {
        'id': _newId(),
        'entity_type': entityType,
        'entity_id': entityId,
        'project_id': projectId,
        'employee_id': employeeId,
        'action': action,
        'before_value': before,
        'after_value': after,
        'note': note,
        'actor': actor,
        'created_at': now,
      });
    } catch (_) {
      // ثبت لاگ هرگز نباید عملیات اصلی را متوقف کند
    }
  }

  /// رویدادهای یک شخص یا یک پروژه از جدید به قدیم
  static Future<List<Map<String, dynamic>>> query({
    String? employeeId,
    String? projectId,
    String? entityType,
    String? entityId,
    int limit = 100,
  }) async {
    try {
      final where = <String>[];
      final args = <Object?>[];
      if (employeeId != null) {
        where.add('employee_id = ?');
        args.add(employeeId);
      }
      if (projectId != null) {
        where.add('project_id = ?');
        args.add(projectId);
      }
      if (entityType != null) {
        where.add('entity_type = ?');
        args.add(entityType);
      }
      if (entityId != null) {
        where.add('entity_id = ?');
        args.add(entityId);
      }
      return await AppDatabase.query(
        'activity_log',
        where: where.isEmpty ? null : where.join(' AND '),
        whereArgs: args.isEmpty ? null : args,
        orderBy: 'created_at DESC',
        limit: limit,
      );
    } catch (_) {
      return const [];
    }
  }
}
