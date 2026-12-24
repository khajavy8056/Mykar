/// مرتب‌سازی فهرست‌ها: موارد بسته‌شده/غیرفعال/تمام‌شده همیشه به **انتهای**
/// فهرست می‌روند تا موارد جاری بالا بمانند.
///
/// قاعده‌ها:
///  - پروژه: فعال/در حال برنامه‌ریزی/آماده شروع → ابتدا؛ «متوقف» → وسط؛
///    «تکمیل‌شده» و «لغوشده» → انتها.
///  - کارمند: «فعال» (یا بدون وضعیت) → ابتدا؛ «غیرفعال» و «پایان همکاری» → انتها.
///  - ابزار: اسقاط/ضایعات یا موجودی صفر → انتها.
///  - کالای انبار: موجودی صفر → انتها.
///
/// ترتیب داخل هر گروه همان ترتیب قبلی فهرست (معمولاً تازه‌ترین‌ها بالا) است؛
/// مرتب‌سازی پایدار است و رکوردی جابه‌جا نمی‌شود مگر برای رفتن به انتها.
class ListOrdering {
  ListOrdering._();

  // ---------------------------------------------------------------- پروژه‌ها
  static const List<String> projectOpenStatuses = ['فعال', 'در حال برنامه‌ریزی', 'آماده شروع'];
  static const List<String> projectClosedStatuses = ['تکمیل‌شده', 'لغوشده'];

  /// ۰ = جاری، ۱ = متوقف، ۲ = بسته/لغو‌شده
  static int projectRank(String? status) {
    final s = (status ?? '').trim();
    if (projectClosedStatuses.contains(s)) return 2;
    if (s == 'متوقف') return 1;
    return 0;
  }

  // ---------------------------------------------------------------- کارکنان
  static const List<String> employeeInactiveStatuses = ['غیرفعال', 'پایان همکاری'];

  /// ۰ = فعال، ۲ = غیرفعال/پایان همکاری
  static int employeeRank(String? status) {
    final s = (status ?? '').trim();
    return employeeInactiveStatuses.contains(s) ? 2 : 0;
  }

  // ---------------------------------------------------------------- ابزارها
  static const List<String> scrappedHealth = ['اسقاط', 'ضایعات', 'مفقود'];

  /// ۰ = قابل استفاده، ۱ = اسقاط/ضایعات/موجودی صفر
  static int toolRank({String? health, int? quantity}) {
    final h = (health ?? '').trim();
    if (scrappedHealth.contains(h)) return 1;
    if ((quantity ?? 0) <= 0) return 1;
    return 0;
  }

  // ---------------------------------------------------------------- انبار
  /// ۰ = موجود، ۱ = موجودی صفر
  static int inventoryRank(int? stock) => ((stock ?? 0) <= 0) ? 1 : 0;

  /// مرتب‌سازی پایدار بر اساس [rank].
  ///
  /// خروجی: همان ردیف‌ها، ولی ردیف‌های با رتبهٔ بالاتر در انتها و ترتیب داخلی
  /// هر گروه دقیقاً مثل ورودی می‌ماند.
  static List<Map<String, dynamic>> sortByRank(
    Iterable<Map<String, dynamic>> rows,
    int Function(Map<String, dynamic> row) rank,
  ) {
    final indexed = <({int index, int rank, Map<String, dynamic> row})>[];
    var i = 0;
    for (final row in rows) {
      indexed.add((index: i++, rank: rank(row), row: row));
    }
    indexed.sort((a, b) {
      final byRank = a.rank.compareTo(b.rank);
      return byRank != 0 ? byRank : a.index.compareTo(b.index);
    });
    return indexed.map((e) => e.row).toList();
  }

  /// پروژه‌های قابل انتخاب برای ثبت کار جدید (حضور، هزینه، وظیفه، …).
  /// پروژه‌های تکمیل‌شده/لغوشده/متوقف نمی‌آیند تا در چند سال، فهرست کوتاه و
  /// سریع بماند؛ سابقه‌شان در گزارش‌ها هست.
  static List<Map<String, dynamic>> openProjects(Iterable<Map<String, dynamic>> projects) =>
      projects.where((p) => projectRank(p['status'] as String?) == 0).toList();

  /// کارمندهای قابل انتخاب (غیرفعال/پایان همکاری نمی‌آیند)
  static List<Map<String, dynamic>> activeEmployees(Iterable<Map<String, dynamic>> employees) =>
      employees.where((e) => employeeRank(e['status'] as String?) == 0).toList();

  /// آیا این ردیف باید خاکستری/کم‌رنگ نمایش داده شود؟
  static bool isDimmed(int rank) => rank > 0;

  /// متن کوتاه وضعیت برای فهرست
  static String? dimReason(int rank) => rank == 0 ? null : 'بسته/غیرفعال — انتهای فهرست';
}
