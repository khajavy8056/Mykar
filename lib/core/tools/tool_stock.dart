import '../database/app_database.dart';

/// یک «محل نگهداری» از یک ابزار با تعداد مشخص
class ToolLocation {
  final String? projectId; // null = انبار مرکزی
  final String locationType; // انبار | پروژه | ضایعات
  String name;
  int quantity;

  ToolLocation({
    required this.projectId,
    required this.locationType,
    required this.name,
    required this.quantity,
  });

  String get key => '${locationType}:${projectId ?? '-'}';
}

/// مدیریت انبار چندمحلی ابزارها
/// از یک ابزار می‌توان ۱۰ عدد داشت: ۲ در پروژه الف، ۲ در پروژه ب، ۲ در انبار، …
/// مبدأ هر انتقال فقط محلی است که واقعاً موجودی دارد.
class ToolStock {
  static const String warehouseName = 'انبار مرکزی';

  /// ساخت ردیف‌های موجودی برای ابزارهایی که هنوز دارند (مایگریشن نرم)
  static Future<void> ensureForTool(String toolId) async {
    final rows = await AppDatabase.query('tool_stock', where: 'tool_id = ?', whereArgs: [toolId]);
    if (rows.isNotEmpty) return;
    final tools = await AppDatabase.query('tools', where: 'id = ?', whereArgs: [toolId]);
    if (tools.isEmpty) return;
    final t = tools.first;
    final qty = (t['quantity'] as int?) ?? 1;
    final type = (t['location_type'] as String?) ?? 'انبار';
    final projectId = t['current_project_id'] as String?;
    final now = DateTime.now().toIso8601String();
    await AppDatabase.insert('tool_stock', {
      'id': 'ts-${DateTime.now().microsecondsSinceEpoch}',
      'tool_id': toolId,
      'location_type': type == 'ضایعات' ? 'ضایعات' : (projectId == null ? 'انبار' : 'پروژه'),
      'project_id': type == 'ضایعات' ? null : projectId,
      'quantity': qty <= 0 ? 1 : qty,
      'updated_at': now,
    });
  }

  /// موجودی همه ابزارها به تفکیک محل — برای فهرست ابزارها (بدون N+1)
  static Future<Map<String, List<ToolLocation>>> map() async {
    final tools = await AppDatabase.query('tools');
    for (final t in tools) {
      await ensureForTool(t['id'] as String);
    }
    final rows = await AppDatabase.query('tool_stock', orderBy: 'quantity DESC');
    final projects = await AppDatabase.query('projects');
    final names = <String, String>{for (final p in projects) p['id'] as String: p['name'] as String};
    final result = <String, List<ToolLocation>>{};
    for (final r in rows) {
      final pid = r['project_id'] as String?;
      final type = (r['location_type'] as String?) ?? 'انبار';
      final loc = ToolLocation(
        projectId: pid,
        locationType: type,
        name: type == 'ضایعات'
            ? 'ضایعات'
            : (pid == null ? warehouseName : (names[pid] ?? 'پروژه حذف‌شده')),
        quantity: (r['quantity'] as int?) ?? 0,
      );
      if (loc.quantity <= 0) continue;
      result.putIfAbsent(r['tool_id'] as String, () => []).add(loc);
    }
    return result;
  }

  static Future<List<ToolLocation>> locationsOf(String toolId) async {
    await ensureForTool(toolId);
    final rows = await AppDatabase.query('tool_stock', where: 'tool_id = ? AND quantity > 0', whereArgs: [toolId], orderBy: 'quantity DESC');
    final projects = await AppDatabase.query('projects');
    final names = <String, String>{for (final p in projects) p['id'] as String: p['name'] as String};
    return rows.map((r) {
      final pid = r['project_id'] as String?;
      final type = (r['location_type'] as String?) ?? 'انبار';
      return ToolLocation(
        projectId: pid,
        locationType: type,
        name: type == 'ضایعات'
            ? 'ضایعات'
            : (pid == null ? warehouseName : (names[pid] ?? 'پروژه حذف‌شده')),
        quantity: (r['quantity'] as int?) ?? 0,
      );
    }).toList();
  }

  /// انتقال تعداد مشخص از مبدأ انتخاب‌شده به مقصد
  static Future<void> transfer({
    required String toolId,
    required ToolLocation from,
    required String toType, // انبار | پروژه | ضایعات
    String? toProjectId,
    required int quantity,
    String? note,
    String eventType = 'انتقال',
  }) async {
    if (quantity <= 0) throw Exception('تعداد انتقال باید بزرگ‌تر از صفر باشد');
    await ensureForTool(toolId);

    final sourceRows = await AppDatabase.query('tool_stock', where: 'tool_id = ?', whereArgs: [toolId]);
    final source = sourceRows.firstWhere(
      (r) => r['location_type'] == from.locationType && (r['project_id'] as String?) == from.projectId,
      orElse: () => <String, dynamic>{},
    );
    if (source.isEmpty) throw Exception('مبدأ انتخابی موجود نیست');
    final available = (source['quantity'] as int?) ?? 0;
    if (quantity > available) throw Exception('موجودی مبدأ فقط $available عدد است');

    final now = DateTime.now().toIso8601String();
    // کاهش مبدأ
    final left = available - quantity;
    await AppDatabase.update('tool_stock', {'quantity': left, 'updated_at': now},
        where: 'id = ?', whereArgs: [source['id']]);

    // افزایش مقصد (اگر وجود داشت)
    final destRows = await AppDatabase.query('tool_stock', where: 'tool_id = ?', whereArgs: [toolId]);
    final dest = destRows.where((r) {
      if (r['location_type'] != toType) return false;
      return (r['project_id'] as String?) == (toType == 'انبار' || toType == 'ضایعات' ? null : toProjectId);
    }).toList();
    if (dest.isNotEmpty) {
      await AppDatabase.update('tool_stock',
          {'quantity': ((dest.first['quantity'] as int?) ?? 0) + quantity, 'updated_at': now},
          where: 'id = ?', whereArgs: [dest.first['id']]);
    } else {
      await AppDatabase.insert('tool_stock', {
        'id': 'ts-${DateTime.now().microsecondsSinceEpoch}',
        'tool_id': toolId,
        'location_type': toType,
        'project_id': (toType == 'انبار' || toType == 'ضایعات') ? null : toProjectId,
        'quantity': quantity,
        'updated_at': now,
      });
    }

    // رویداد زنجیره‌ای
    final projects = await AppDatabase.query('projects');
    final names = <String, String>{for (final p in projects) p['id'] as String: p['name'] as String};
    final destName = toType == 'ضایعات'
        ? 'ضایعات'
        : (toProjectId == null ? warehouseName : (names[toProjectId] ?? 'پروژه'));
    await AppDatabase.insert('tool_events', {
      'id': 'tev-${DateTime.now().microsecondsSinceEpoch}',
      'tool_id': toolId,
      'event_type': eventType,
      'quantity': quantity,
      'from_location': from.name,
      'from_type': from.locationType,
      'to_location': destName,
      'to_type': toType,
      'date': now,
      'description': note ?? '',
      'created_at': now,
    });

    // جمع‌بندی محل اصلی ابزار (بیشترین موجودی)
    final after = await AppDatabase.query('tool_stock', where: 'tool_id = ? AND quantity > 0', whereArgs: [toolId], orderBy: 'quantity DESC');
    if (after.isNotEmpty) {
      final top = after.first;
      final pid = top['project_id'] as String?;
      final type = (top['location_type'] as String?) ?? 'انبار';
      await AppDatabase.update('tools', {
        'location': type == 'ضایعات'
            ? 'ضایعات'
            : (pid == null ? warehouseName : (names[pid] ?? 'پروژه')),
        'location_type': type,
        'current_project_id': pid,
        'updated_at': now,
      }, where: 'id = ?', whereArgs: [toolId]);
    }
    await AppDatabase.logAudit('tool_stock', toolId, 'transfer', '${from.name} → $destName ($quantity)');
  }

  /// تعداد کل موجودی سالم (بدون ضایعات) از ردیف‌های انبار چندمحلی
  static int healthyTotal(List<ToolLocation> locs) =>
      locs.where((l) => l.locationType != 'ضایعات').fold<int>(0, (s, l) => s + l.quantity);
}
