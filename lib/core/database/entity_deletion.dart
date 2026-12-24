import 'app_database.dart';

/// موجودیت‌هایی که کاربر می‌تواند حذف کند
enum EntityKind { project, employee, tool, inventoryItem }

extension EntityKindLabel on EntityKind {
  /// نام فارسی موجودیت برای عنوان پیام‌ها
  String get noun => switch (this) {
        EntityKind.project => 'پروژه',
        EntityKind.employee => 'کارمند',
        EntityKind.tool => 'ابزار',
        EntityKind.inventoryItem => 'کالا',
      };

  /// جدول اصلی در دیتابیس
  String get table => switch (this) {
        EntityKind.project => 'projects',
        EntityKind.employee => 'employees',
        EntityKind.tool => 'tools',
        EntityKind.inventoryItem => 'inventory_items',
      };

  /// آیا «غیرفعال کردن» به‌جای حذف پشتیبانی می‌شود؟
  bool get canArchive => this == EntityKind.project || this == EntityKind.employee;
}

/// یک ردیف از «چیزی که با حذف، پاک/جدا می‌شود»
class ImpactLine {
  final String label;
  final int count;

  /// true = پاک می‌شود، false = فقط پیوندش قطع می‌شود (سابقه می‌ماند)
  final bool deleted;

  const ImpactLine(this.label, this.count, {this.deleted = true});
}

/// نتیجهٔ بررسی وابستگی‌ها پیش از حذف
class DeleteImpact {
  final List<ImpactLine> lines;

  const DeleteImpact(this.lines);

  List<ImpactLine> get present => lines.where((l) => l.count > 0).toList();

  bool get hasDependencies => present.isNotEmpty;

  /// مجموع ردیف‌هایی که واقعاً پاک می‌شوند
  int get deletedRows => present.where((l) => l.deleted).fold<int>(0, (a, l) => a + l.count);
}

/// حذف امنِ موجودیت‌ها: بررسی وابستگی، ترتیب درست حذف (کلیدهای خارجی)،
/// هرگز پاک‌کردن دادهٔ سایر موجودیت‌ها بدون اعلام، و ثبت در تاریخچه.
class EntityDeletion {
  EntityDeletion._();

  static Future<int> _count(String table, String where, List<dynamic> args) async {
    try {
      final db = await AppDatabase.database;
      final rows = await db.rawQuery('SELECT COUNT(*) AS c FROM $table WHERE $where', args);
      return (rows.isEmpty ? 0 : (rows.first['c'] as int?)) ?? 0;
    } catch (_) {
      return 0;
    }
  }

  /// بررسی اینکه حذف این موجودیت چه چیزی را با خود می‌برد
  static Future<DeleteImpact> inspect(EntityKind kind, String id) async {
    final lines = <ImpactLine>[];
    switch (kind) {
      case EntityKind.project:
        lines.addAll([
          ImpactLine('رکورد حضور و غیاب', await _count('attendance', 'project_id = ?', [id])),
          ImpactLine('قرارداد نیرو در این پروژه', await _count('project_contracts', 'project_id = ?', [id])),
          ImpactLine('تخصیص نیرو به پروژه', await _count('project_assignments', 'project_id = ?', [id])),
          ImpactLine('پاداش/جریمهٔ مرتبط با پروژه', await _count('employee_adjustments', 'project_id = ?', [id])),
          ImpactLine('گردش کالای پروژه', await _count('inventory_movements', 'project_id = ?', [id])),
          ImpactLine('وظیفهٔ پروژه', await _count('tasks', 'project_id = ?', [id])),
          ImpactLine('موجودی ابزار در پروژه', await _count('tool_stock', 'project_id = ?', [id])),
          ImpactLine('تراکنش مالی (پیوند قطع می‌شود)', await _count('transactions', 'project_id = ?', [id]), deleted: false),
          ImpactLine('چک (پیوند قطع می‌شود)', await _count('cheques', 'project_id = ?', [id]), deleted: false),
          ImpactLine('پرداخت حقوق (پیوند قطع می‌شود)', await _count('salary_payments', 'project_id = ?', [id]), deleted: false),
          ImpactLine('سند (پیوند قطع می‌شود)', await _count('documents', 'project_id = ?', [id]), deleted: false),
          ImpactLine('ابزارِ در این پروژه (به انبار برمی‌گردد)', await _count('tools', 'current_project_id = ?', [id]), deleted: false),
        ]);
        break;
      case EntityKind.employee:
        lines.addAll([
          ImpactLine('رکورد حضور و غیاب', await _count('attendance', 'employee_id = ?', [id])),
          ImpactLine('قرارداد پروژه‌ها', await _count('project_contracts', 'employee_id = ?', [id])),
          ImpactLine('تخصیص به پروژه', await _count('project_assignments', 'employee_id = ?', [id])),
          ImpactLine('تاریخچهٔ نرخ دستمزد', await _count('employee_rates', 'employee_id = ?', [id])),
          ImpactLine('پرداخت حقوق', await _count('salary_payments', 'employee_id = ?', [id])),
          ImpactLine('پاداش/جریمه', await _count('employee_adjustments', 'employee_id = ?', [id])),
          ImpactLine('گزارش ذخیره‌شدهٔ حقوق', await _count('payroll_snapshots', 'employee_id = ?', [id])),
          ImpactLine('تراکنش مالی (پیوند قطع می‌شود)', await _count('transactions', 'employee_id = ?', [id]), deleted: false),
          ImpactLine('سند (پیوند قطع می‌شود)', await _count('documents', 'employee_id = ?', [id]), deleted: false),
        ]);
        break;
      case EntityKind.tool:
        lines.addAll([
          ImpactLine('رویداد ابزار (خرید/تحویل/ضایعات)', await _count('tool_events', 'tool_id = ?', [id])),
          ImpactLine('موجودی در انبار/پروژه', await _count('tool_stock', 'tool_id = ?', [id])),
          ImpactLine('سند (پیوند قطع می‌شود)', await _count('documents', 'tool_id = ?', [id]), deleted: false),
        ]);
        break;
      case EntityKind.inventoryItem:
        lines.addAll([
          ImpactLine('گردش کالا (خرید/تحویل/مصرف)', await _count('inventory_movements', 'item_id = ?', [id])),
        ]);
        break;
    }
    return DeleteImpact(lines);
  }

  /// حذف نهایی.
  ///
  /// - اگر وابستگی وجود داشته باشد و [confirmedWithHistory] نباشد، حذف انجام
  ///   نمی‌شود و خطای قابل نمایش پرتاب می‌شود.
  /// - ترتیب حذف طوری است که کلیدهای خارجی نقض نشوند.
  /// - قبل از حذف، خلاصهٔ داده در تاریخچه (`audit_log`) ثبت می‌شود.
  static Future<DeleteImpact> delete(
    EntityKind kind,
    String id, {
    bool confirmedWithHistory = false,
    String? label,
  }) async {
    final impact = await inspect(kind, id);
    if (impact.hasDependencies && !confirmedWithHistory) {
      throw StateError('این ${kind.noun} سابقه دارد؛ حذف بدون تأیید انجام نمی‌شود.');
    }

    await AppDatabase.transaction((txn) async {
      switch (kind) {
        case EntityKind.project:
          // ترتیب: فرزندانِ بدون CASCADE → جدا کردن پیوندها → خود پروژه
          await txn.delete('inventory_movements', where: 'project_id = ?', whereArgs: [id]);
          await txn.delete('attendance', where: 'project_id = ?', whereArgs: [id]);
          await txn.delete('tool_stock', where: 'project_id = ?', whereArgs: [id]);
          await txn.delete('tasks', where: 'project_id = ?', whereArgs: [id]);
          await txn.delete('payroll_snapshots', where: 'project_id = ?', whereArgs: [id]);
          await txn.update('documents', {'project_id': null}, where: 'project_id = ?', whereArgs: [id]);
          await txn.update('transactions', {'project_id': null}, where: 'project_id = ?', whereArgs: [id]);
          await txn.update('cheques', {'project_id': null}, where: 'project_id = ?', whereArgs: [id]);
          await txn.update('salary_payments', {'project_id': null}, where: 'project_id = ?', whereArgs: [id]);
          // ابزارهای همان پروژه به انبار برمی‌گردند (نه حذف)
          await txn.update(
            'tools',
            {'current_project_id': null, 'location_type': 'انبار', 'location': 'انبار'},
            where: 'current_project_id = ?',
            whereArgs: [id],
          );
          await txn.delete('projects', where: 'id = ?', whereArgs: [id]);
          break;
        case EntityKind.employee:
          await txn.update('documents', {'employee_id': null}, where: 'employee_id = ?', whereArgs: [id]);
          await txn.update('transactions', {'employee_id': null}, where: 'employee_id = ?', whereArgs: [id]);
          await txn.delete('payroll_snapshots', where: 'employee_id = ?', whereArgs: [id]);
          await txn.delete('employees', where: 'id = ?', whereArgs: [id]);
          break;
        case EntityKind.tool:
          await txn.update('documents', {'tool_id': null}, where: 'tool_id = ?', whereArgs: [id]);
          await txn.delete('tool_events', where: 'tool_id = ?', whereArgs: [id]);
          await txn.delete('tool_stock', where: 'tool_id = ?', whereArgs: [id]);
          await txn.delete('tools', where: 'id = ?', whereArgs: [id]);
          break;
        case EntityKind.inventoryItem:
          await txn.delete('inventory_movements', where: 'item_id = ?', whereArgs: [id]);
          await txn.delete('inventory_items', where: 'id = ?', whereArgs: [id]);
          break;
      }
    });

    // سابقهٔ حذف: چه چیزی و چقدر پاک شد (برای پیگیری، نه بازیابی کامل)
    final summary = impact.present.map((l) => '${l.label}: ${l.count}').join(' • ');
    await AppDatabase.logAudit(
      kind.table,
      id,
      'delete',
      summary.isEmpty ? 'بدون سابقه${label == null ? '' : ' — $label'}' : summary,
    );
    return impact;
  }

  /// «غیرفعال کردن» به‌جای حذف — برای پروژه و کارمند
  /// وضعیت بایگانی هر موجودیت — دقیقاً از مقادیر مجاز همان فرم‌ها
  static String archiveStatus(EntityKind kind) => kind == EntityKind.project ? 'متوقف' : 'غیرفعال';

  static Future<void> archive(EntityKind kind, String id) async {
    if (!kind.canArchive) throw StateError('برای این مورد «غیرفعال کردن» وجود ندارد');
    await AppDatabase.update(
      kind.table,
      {'status': archiveStatus(kind), 'updated_at': DateTime.now().toIso8601String()},
      where: 'id = ?',
      whereArgs: [id],
    );
    await AppDatabase.logAudit(kind.table, id, 'archive', 'به‌جای حذف، ${archiveStatus(kind)} شد');
  }
}
