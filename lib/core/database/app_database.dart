import 'dart:async';
import 'dart:io';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:sqflite/sqflite.dart';

/// دیتابیس محلی SQLite — آفلاین، بدون سرور
/// نسخه‌بندی و مایگریشن امن
class AppDatabase {
  static const String dbName = 'mykar.db';

  /// دیتابیس مستقل «پیش‌نمایش/دمو» — هرگز با دیتابیس واقعی قاطی نمی‌شود
  static const String demoDbName = 'mykar-demo.db';
  static const int dbVersion = 10;
  static Database? _db;

  /// کانال «چیزی در دیتابیس عوض شد» — رابط کاربری با همین خودکار تازه می‌شود
  static final StreamController<String> _changeController = StreamController<String>.broadcast();
  static Stream<String> get changes => _changeController.stream;

  /// اعلام تغییر یک جدول (بعد از هر نوشتن موفق)
  static void notifyChanged(String table) {
    if (!_changeController.isClosed) _changeController.add(table);
  }

  /// آیا الان به دیتابیس نمایشی وصل هستیم؟
  static bool isDemoMode = false;

  /// نام فایل فعال (واقعی یا نمایشی)
  static String get activeDbName => isDemoMode ? demoDbName : dbName;

  /// مسیر فایل دیتابیس واقعی (همیشه برای بکاپ/پاک‌سازی امن)
  static Future<String> get realDatabasePath async {
    final dir = await getApplicationDocumentsDirectory();
    return p.join(dir.path, dbName);
  }

  /// آخرین خطای راه‌اندازی دیتابیس (برای نمایش در صفحه خطا)
  static String? lastError;

  /// اگر فایل دیتابیس خراب بود و کنار گذاشته شد، اینجا نگه داشته می‌شود
  static String? quarantinedPath;

  static Future<Database> get database async {
    if (_db != null) return _db!;
    final path = await databasePath;
    try {
      _db = await _open(path);
      return _db!;
    } catch (e) {
      // اگر فایل خراب/قفل بود: یک نسخه از فایل کنار گذاشته و از نو ساخته می‌شود
      // تا برنامه هرگز روی صفحه راه‌اندازی گیر نکند و داده قبلی هم از بین نرود.
      lastError = e.toString();
      try {
        final stamp = DateTime.now().millisecondsSinceEpoch;
        final quarantine = '$path.corrupt-$stamp';
        await databaseFactory.deleteDatabase(quarantine);
        // کپی فایل فعلی برای بازیابی دستی
        final bytes = await File(path).readAsBytes();
        await File(quarantine).writeAsBytes(bytes, flush: true);
        quarantinedPath = quarantine;
        for (final suffix in ['', '-wal', '-shm']) {
          final f = File('$path$suffix');
          if (await f.exists()) await f.delete();
        }
        _db = await _open(path);
        return _db!;
      } catch (e2) {
        lastError = '$e | $e2';
        rethrow;
      }
    }
  }

  static Future<Database> _open(String path) async {
    return openDatabase(
      path,
      version: dbVersion,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
      onConfigure: (db) async {
        // فقط تنظیمات سبک؛ PRAGMA های دارای خروجی (مثل journal_mode)
        // در onConfigure مجاز نیستند و باعث توقف راه‌اندازی می‌شوند.
        try {
          await db.execute('PRAGMA foreign_keys = ON');
        } catch (_) {}
      },
      onOpen: (db) async {
        // WAL در پس‌زمینه و با تحمل خطا فعال می‌شود؛ شکست آن مانع اجرای برنامه نیست
        try {
          await db.rawQuery('PRAGMA journal_mode = WAL');
        } catch (_) {}
        // ترمیم ساختار: اگر نسخه‌ای از برنامه جدول/ستون تازه‌ای اضافه کرده باشد،
        // بدون حذف داده و بدون خطا در ذخیره‌سازی، ساختار کامل می‌شود.
        try {
          await _repairSchema(db);
        } catch (_) {}
      },
    ).timeout(const Duration(seconds: 25), onTimeout: () => throw TimeoutException('باز کردن دیتابیس بیش از حد طول کشید'));
  }

  /// بستن و پاک کردن کامل دیتابیس (فقط با تأیید صریح کاربر؛ آخرین راه‌حل)
  static Future<void> resetLocalDatabase() async {
    try {
      await _db?.close();
    } catch (_) {}
    _db = null;
    // در حالت نمایشی، ریست فقط فایل دمو را پاک می‌کند
    if (isDemoMode) {
      final dir = await getApplicationDocumentsDirectory();
      final demoPath = p.join(dir.path, demoDbName);
      for (final suffix in ['', '-wal', '-shm']) {
        final f = File('$demoPath$suffix');
        if (await f.exists()) await f.delete();
      }
      return;
    }
    final path = await databasePath;
    for (final suffix in ['', '-wal', '-shm']) {
      final f = File('$path$suffix');
      if (await f.exists()) await f.delete();
    }
  }

  /// نوشتن خطاهای راه‌اندازی در فایل تا در صورت نیاز قابل بررسی باشد
  static Future<void> logStartupError(Object error, [StackTrace? stack]) async {
    try {
      final dir = await getApplicationDocumentsDirectory();
      final f = File(p.join(dir.path, 'mykar-errors.log'));
      await f.writeAsString(
        '${DateTime.now().toIso8601String()}\n$error\n${stack ?? ''}\n---\n',
        mode: FileMode.append,
        flush: true,
      );
    } catch (_) {}
  }

  static Future<String> get databasePath async {
    final dir = await getApplicationDocumentsDirectory();
    return p.join(dir.path, activeDbName);
  }

  // -------------------------------------------------------------------------
  // جدا کردن کامل دیتای نمایشی از اطلاعات واقعی
  // -------------------------------------------------------------------------

  /// ورود به حالت پیش‌نمایش: دیتابیس واقعی بسته می‌شود و فایل مستقل دمو باز می‌شود.
  /// هیچ کوئری‌ای در این حالت روی فایل واقعی اجرا نمی‌شود.
  static Future<void> enterDemoMode() async {
    if (isDemoMode) return;
    await close();
    isDemoMode = true;
    _db = null;
    try {
      await database; // ساخت/باز کردن فایل دمو با همان ساختار
    } catch (e) {
      isDemoMode = false;
      _db = null;
      rethrow;
    }
  }

  /// خروج از پیش‌نمایش: بستن فایل دمو و بازگشت به دیتابیس واقعی
  static Future<void> exitDemoMode() async {
    if (!isDemoMode) return;
    await close();
    isDemoMode = false;
    _db = null;
    await database;
  }

  /// پاک کردن کامل فایل دمو (فقط فایل دمو؛ هرگز به فایل واقعی دست نمی‌زند)
  static Future<bool> deleteDemoDatabase() async {
    final wasDemo = isDemoMode;
    try {
      if (wasDemo) await close();
      final dir = await getApplicationDocumentsDirectory();
      final path = p.join(dir.path, demoDbName);
      for (final suffix in ['', '-wal', '-shm']) {
        final f = File('$path$suffix');
        if (await f.exists()) await f.delete();
      }
      if (wasDemo) await database;
      return true;
    } catch (_) {
      return false;
    }
  }

  static Future<void> _onCreate(Database db, int version) async {
    final batch = db.batch();

    // حساب‌های بانکی و صندوق
    batch.execute('''
      CREATE TABLE accounts (
        id TEXT PRIMARY KEY,
        bank_name TEXT NOT NULL,
        title TEXT NOT NULL,
        account_number TEXT,
        card_number TEXT,
        sheba TEXT,
        owner_name TEXT,
        last4 TEXT,
        initial_balance INTEGER NOT NULL DEFAULT 0,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');

    // پروژه‌ها
    batch.execute('''
      CREATE TABLE projects (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        code TEXT,
        client_name TEXT,
        client_phone TEXT,
        province TEXT,
        city TEXT,
        address TEXT,
        activity_type TEXT,
        start_date TEXT,
        expected_end_date TEXT,
        actual_end_date TEXT,
        contract_amount INTEGER NOT NULL DEFAULT 0,
        advance_amount INTEGER NOT NULL DEFAULT 0,
        budget_amount INTEGER NOT NULL DEFAULT 0,
        description TEXT,
        status TEXT NOT NULL DEFAULT 'در حال برنامه‌ریزی',
        progress INTEGER NOT NULL DEFAULT 0,
        icon_key TEXT,
        backdrop_key TEXT,
        color_key TEXT,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');

    // کارکنان
    batch.execute('''
      CREATE TABLE employees (
        id TEXT PRIMARY KEY,
        first_name TEXT NOT NULL,
        last_name TEXT NOT NULL,
        mobile TEXT,
        national_code TEXT,
        specialty TEXT,
        position TEXT,
        hire_date TEXT,
        wage_type TEXT NOT NULL DEFAULT 'روزمزد',
        wage_rate INTEGER NOT NULL DEFAULT 0,
        overtime_rate INTEGER NOT NULL DEFAULT 0,
        daily_hours INTEGER NOT NULL DEFAULT 8,
        bank_info TEXT,
        description TEXT,
        photo_path TEXT,
        status TEXT NOT NULL DEFAULT 'فعال',
        avatar_key TEXT,
        color_key TEXT,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');

    // نرخ‌های دستمزد (تاریخچه)
    batch.execute('''
      CREATE TABLE employee_rates (
        id TEXT PRIMARY KEY,
        employee_id TEXT NOT NULL REFERENCES employees(id) ON DELETE CASCADE,
        amount INTEGER NOT NULL,
        wage_type TEXT NOT NULL,
        valid_from TEXT NOT NULL,
        valid_to TEXT,
        project_id TEXT,
        created_at TEXT NOT NULL
      )
    ''');

    // تخصیص نیرو به پروژه
    batch.execute('''
      CREATE TABLE project_assignments (
        id TEXT PRIMARY KEY,
        employee_id TEXT NOT NULL REFERENCES employees(id) ON DELETE CASCADE,
        project_id TEXT NOT NULL REFERENCES projects(id) ON DELETE CASCADE,
        role TEXT,
        start_date TEXT,
        end_date TEXT,
        custom_rate INTEGER,
        description TEXT,
        created_at TEXT NOT NULL
      )
    ''');

    // حضور و غیاب — چند بازه در روز
    batch.execute('''
      CREATE TABLE attendance (
        id TEXT PRIMARY KEY,
        employee_id TEXT NOT NULL REFERENCES employees(id) ON DELETE CASCADE,
        project_id TEXT REFERENCES projects(id),
        date TEXT NOT NULL,
        check_in TEXT,
        check_out TEXT,
        break_minutes INTEGER NOT NULL DEFAULT 0,
        work_minutes INTEGER NOT NULL DEFAULT 0,
        overtime_minutes INTEGER NOT NULL DEFAULT 0,
        type TEXT NOT NULL DEFAULT 'حضور',
        status TEXT NOT NULL DEFAULT 'بسته',
        note TEXT,
        shift_wage INTEGER,
        shift_wage_source TEXT NOT NULL DEFAULT 'قرارداد',
        shift_base_rate INTEGER NOT NULL DEFAULT 0,
        break_started_at TEXT,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');

    // تراکنش‌های مالی — درآمد / هزینه / انتقال
    batch.execute('''
      CREATE TABLE transactions (
        id TEXT PRIMARY KEY,
        type TEXT NOT NULL,
        title TEXT NOT NULL,
        amount INTEGER NOT NULL,
        date TEXT NOT NULL,
        time TEXT,
        account_id TEXT REFERENCES accounts(id),
        to_account_id TEXT REFERENCES accounts(id),
        project_id TEXT REFERENCES projects(id),
        person_name TEXT,
        category TEXT,
        method TEXT NOT NULL DEFAULT 'واریز',
        tracking_number TEXT,
        reference_number TEXT,
        description TEXT,
        receipt_text TEXT,
        receipt_path TEXT,
        employee_id TEXT,
        source TEXT,
        is_duplicate_check INTEGER NOT NULL DEFAULT 0,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');

    // ابزارها
    batch.execute('''
      CREATE TABLE tools (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        code TEXT,
        category TEXT,
        brand TEXT,
        model TEXT,
        serial_number TEXT,
        quantity INTEGER NOT NULL DEFAULT 1,
        purchase_price INTEGER NOT NULL DEFAULT 0,
        purchase_date TEXT,
        health_status TEXT NOT NULL DEFAULT 'سالم',
        location TEXT NOT NULL DEFAULT 'انبار',
        location_type TEXT NOT NULL DEFAULT 'انبار',
        current_project_id TEXT,
        return_due_date TEXT,
        image_path TEXT,
        icon_key TEXT,
        color_key TEXT,
        description TEXT,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');

    // رویدادهای ابزار — انتقال، خرابی، تعمیر، مفقودی
    batch.execute('''
      CREATE TABLE tool_events (
        id TEXT PRIMARY KEY,
        tool_id TEXT NOT NULL REFERENCES tools(id) ON DELETE CASCADE,
        event_type TEXT NOT NULL,
        quantity INTEGER NOT NULL DEFAULT 1,
        from_location TEXT,
        to_location TEXT,
        from_type TEXT,
        to_type TEXT,
        date TEXT NOT NULL,
        cost INTEGER,
        description TEXT,
        photo_path TEXT,
        created_at TEXT NOT NULL
      )
    ''');

    // اقلام انبار
    batch.execute('''
      CREATE TABLE inventory_items (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        code TEXT,
        category TEXT,
        unit TEXT NOT NULL DEFAULT 'عدد',
        stock INTEGER NOT NULL DEFAULT 0,
        project_stock INTEGER NOT NULL DEFAULT 0,
        purchase_price INTEGER NOT NULL DEFAULT 0,
        min_stock INTEGER NOT NULL DEFAULT 0,
        location TEXT,
        description TEXT,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');

    // گردش انبار
    batch.execute('''
      CREATE TABLE inventory_movements (
        id TEXT PRIMARY KEY,
        item_id TEXT NOT NULL REFERENCES inventory_items(id) ON DELETE CASCADE,
        movement_type TEXT NOT NULL,
        quantity INTEGER NOT NULL,
        project_id TEXT REFERENCES projects(id),
        date TEXT NOT NULL,
        cost INTEGER,
        description TEXT,
        created_at TEXT NOT NULL
      )
    ''');

    // وظایف
    batch.execute('''
      CREATE TABLE tasks (
        id TEXT PRIMARY KEY,
        title TEXT NOT NULL,
        description TEXT,
        project_id TEXT REFERENCES projects(id),
        due_date TEXT,
        priority TEXT NOT NULL DEFAULT 'متوسط',
        status TEXT NOT NULL DEFAULT 'انجام‌نشده',
        checklist TEXT,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');

    // اسناد
    batch.execute('''
      CREATE TABLE documents (
        id TEXT PRIMARY KEY,
        title TEXT NOT NULL,
        type TEXT NOT NULL,
        file_path TEXT,
        project_id TEXT REFERENCES projects(id),
        employee_id TEXT REFERENCES employees(id),
        transaction_id TEXT REFERENCES transactions(id),
        tool_id TEXT REFERENCES tools(id),
        description TEXT,
        created_at TEXT NOT NULL
      )
    ''');

    // دوره‌های حقوق
    batch.execute('''
      CREATE TABLE salary_periods (
        id TEXT PRIMARY KEY,
        title TEXT NOT NULL,
        start_date TEXT NOT NULL,
        end_date TEXT NOT NULL,
        created_at TEXT NOT NULL
      )
    ''');

    // پرداخت حقوق
    batch.execute('''
      CREATE TABLE salary_payments (
        id TEXT PRIMARY KEY,
        employee_id TEXT NOT NULL REFERENCES employees(id) ON DELETE CASCADE,
        period_id TEXT REFERENCES salary_periods(id),
        amount INTEGER NOT NULL,
        date TEXT NOT NULL,
        time TEXT,
        account_id TEXT REFERENCES accounts(id),
        method TEXT NOT NULL DEFAULT 'واریز',
        tracking_number TEXT,
        description TEXT,
        project_id TEXT,
        receipt_text TEXT,
        receipt_path TEXT,
        created_at TEXT NOT NULL
      )
    ''');

    // چک‌ها — دریافتی و صادره
    batch.execute('''
      CREATE TABLE cheques (
        id TEXT PRIMARY KEY,
        direction TEXT NOT NULL,
        cheque_number TEXT NOT NULL,
        amount INTEGER NOT NULL,
        issue_date TEXT,
        due_date TEXT NOT NULL,
        bank_name TEXT,
        issuer_name TEXT,
        receiver_name TEXT,
        account_id TEXT REFERENCES accounts(id),
        project_id TEXT REFERENCES projects(id),
        status TEXT NOT NULL DEFAULT 'در جریان',
        description TEXT,
        settled_date TEXT,
        transaction_id TEXT,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');

    // اعلان‌ها — موتور مرکزی رویدادها
    batch.execute('''
      CREATE TABLE notifications (
        id TEXT PRIMARY KEY,
        rule_key TEXT NOT NULL,
        dedupe_key TEXT NOT NULL,
        category TEXT NOT NULL,
        severity TEXT NOT NULL,
        title TEXT NOT NULL,
        body TEXT,
        entity_type TEXT,
        entity_id TEXT,
        route TEXT,
        is_read INTEGER NOT NULL DEFAULT 0,
        snoozed_until TEXT,
        resolved_at TEXT,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');

    // تنظیمات
    batch.execute('''
      CREATE TABLE settings (
        key TEXT PRIMARY KEY,
        value TEXT
      )
    ''');

    // تاریخچه تغییرات مهم
    batch.execute('''
      CREATE TABLE audit_log (
        id TEXT PRIMARY KEY,
        entity TEXT NOT NULL,
        entity_id TEXT,
        action TEXT NOT NULL,
        details TEXT,
        created_at TEXT NOT NULL
      )
    ''');

    // قرارداد هر نیرو در هر پروژه — تغییر نرخ، تاریخچه‌ای و بی‌اثر بر گذشته
    batch.execute('''
      CREATE TABLE project_contracts (
        id TEXT PRIMARY KEY,
        employee_id TEXT NOT NULL REFERENCES employees(id) ON DELETE CASCADE,
        project_id TEXT NOT NULL REFERENCES projects(id) ON DELETE CASCADE,
        wage_type TEXT NOT NULL DEFAULT 'روزمزد',
        rate INTEGER NOT NULL DEFAULT 0,
        daily_hours INTEGER NOT NULL DEFAULT 8,
        overtime_rate INTEGER NOT NULL DEFAULT 0,
        effective_from TEXT NOT NULL,
        status TEXT NOT NULL DEFAULT 'فعال',
        note TEXT,
        created_at TEXT NOT NULL
      )
    ''');

    // تاریخچهٔ رویدادها — تغییر دستمزد، اضافه شدن نیرو، حضور، پرداخت و ...
    batch.execute('''
      CREATE TABLE activity_log (
        id TEXT PRIMARY KEY,
        entity_type TEXT NOT NULL,
        entity_id TEXT,
        project_id TEXT,
        employee_id TEXT,
        action TEXT NOT NULL,
        before_value TEXT,
        after_value TEXT,
        note TEXT,
        actor TEXT,
        created_at TEXT NOT NULL
      )
    ''');

    // محاسبهٔ قطعی حقوق — مبلغ و مبنای آن یک‌بار ثبت و دیگر بازمحاسبه نمی‌شود
    batch.execute('''
      CREATE TABLE payroll_snapshots (
        id TEXT PRIMARY KEY,
        employee_id TEXT NOT NULL,
        project_id TEXT,
        from_date TEXT NOT NULL,
        to_date TEXT NOT NULL,
        days INTEGER NOT NULL DEFAULT 0,
        minutes INTEGER NOT NULL DEFAULT 0,
        overtime_minutes INTEGER NOT NULL DEFAULT 0,
        wage_type TEXT NOT NULL,
        rate INTEGER NOT NULL DEFAULT 0,
        amount INTEGER NOT NULL DEFAULT 0,
        note TEXT,
        created_at TEXT NOT NULL
      )
    ''');

    // ایندکس‌ها
    batch.execute('CREATE INDEX idx_tx_date ON transactions(date)');
    batch.execute('CREATE INDEX idx_tx_type ON transactions(type)');
    batch.execute('CREATE INDEX idx_tx_project ON transactions(project_id)');
    batch.execute('CREATE INDEX idx_att_emp_date ON attendance(employee_id, date)');
    batch.execute('CREATE INDEX idx_tool_loc ON tools(location)');
    batch.execute('CREATE INDEX idx_inv_code ON inventory_items(code)');
    batch.execute('CREATE INDEX idx_cheque_due ON cheques(due_date)');
    batch.execute('CREATE INDEX idx_notif_dedupe ON notifications(dedupe_key)');
    batch.execute('CREATE INDEX idx_notif_read ON notifications(is_read)');
    batch.execute('CREATE INDEX idx_contract_lookup ON project_contracts(employee_id, project_id, effective_from)');
    batch.execute('CREATE INDEX idx_activity_entity ON activity_log(entity_type, entity_id)');
    batch.execute('CREATE INDEX idx_payroll_emp ON payroll_snapshots(employee_id, project_id, to_date)');

    await batch.commit(noResult: true);

    // داده اولیه: حساب صندوق نقدی
    final now = DateTime.now().toIso8601String();
    await db.insert('accounts', {
      'id': 'acc-cash',
      'bank_name': 'صندوق',
      'title': 'صندوق نقدی',
      'account_number': '',
      'card_number': '',
      'sheba': '',
      'owner_name': '',
      'last4': '',
      'initial_balance': 0,
      'created_at': now,
      'updated_at': now,
    });
    await db.execute('''CREATE TABLE tool_stock (
        id TEXT PRIMARY KEY,
        tool_id TEXT NOT NULL,
        location_type TEXT NOT NULL DEFAULT 'انبار',
        project_id TEXT,
        quantity INTEGER NOT NULL DEFAULT 0,
        updated_at TEXT NOT NULL
      )''');
    await db.execute('CREATE INDEX idx_tool_stock_tool ON tool_stock(tool_id)');
    await db.execute('''CREATE TABLE employee_adjustments (
        id TEXT PRIMARY KEY,
        employee_id TEXT NOT NULL,
        kind TEXT NOT NULL,
        amount INTEGER NOT NULL DEFAULT 0,
        date TEXT NOT NULL,
        reason TEXT,
        project_id TEXT,
        transaction_id TEXT,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )''');
    await db.execute('CREATE INDEX idx_adj_emp ON employee_adjustments(employee_id)');

    await db.insert('settings', {'key': 'app_name', 'value': 'کار من'});
    await db.insert('settings', {'key': 'theme_mode', 'value': 'system'});
    await db.insert('settings', {'key': 'currency', 'value': 'تومان'});
    await db.insert('settings', {'key': 'work_hours', 'value': '8'});
    await db.insert('settings', {'key': 'overtime_rate_default', 'value': '0'});
    await db.insert('settings', {'key': 'owner_name', 'value': ''});
    await db.insert('settings', {'key': 'company_name', 'value': ''});
    await db.insert('settings', {'key': 'onboarding_done', 'value': '0'});
    await db.insert('settings', {'key': 'sms_enabled', 'value': '0'});
    await db.insert('settings', {'key': 'sms_reminder', 'value': '1'});
  }

  static Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 10) {
      // رسید بانکی همان واریز: متن خام رسید برای حسابرسی و مسیر تصویر (در صورت وجود)
      await _addColumnIfMissing(db, 'salary_payments', 'receipt_text', 'TEXT');
      await _addColumnIfMissing(db, 'salary_payments', 'receipt_path', 'TEXT');
    }
    if (oldVersion < 9) {
      // استراحت/توقف شیفت: زمان شروع استراحت ذخیره می‌شود و جمع استراحت در
      // break_minutes می‌ماند؛ کارکرد = (خروج − ورود) − استراحت.
      await _addColumnIfMissing(db, 'attendance', 'break_started_at', 'TEXT');
    }
    if (oldVersion < 8) {
      // دستمزد اختصاصی هر شیفت — کاملاً مستقل از نرخ قرارداد پروژه
      // ستون shift_wage خالی/null یعنی «همان نرخ قرارداد»؛ پس محاسبات قبلی تغییر نمی‌کند.
      await _addColumnIfMissing(db, 'attendance', 'shift_wage', 'INTEGER');
      await _addColumnIfMissing(db, 'attendance', 'shift_wage_source', "TEXT NOT NULL DEFAULT 'قرارداد'");
      await _addColumnIfMissing(db, 'attendance', 'shift_base_rate', 'INTEGER NOT NULL DEFAULT 0');
    }
    if (oldVersion < 7) {
      await _addColumnIfMissing(db, 'salary_payments', 'project_id', 'TEXT');
      await db.execute('''CREATE TABLE IF NOT EXISTS payroll_snapshots (
        id TEXT PRIMARY KEY,
        employee_id TEXT NOT NULL,
        project_id TEXT,
        from_date TEXT NOT NULL,
        to_date TEXT NOT NULL,
        days INTEGER NOT NULL DEFAULT 0,
        minutes INTEGER NOT NULL DEFAULT 0,
        overtime_minutes INTEGER NOT NULL DEFAULT 0,
        wage_type TEXT NOT NULL,
        rate INTEGER NOT NULL DEFAULT 0,
        amount INTEGER NOT NULL DEFAULT 0,
        note TEXT,
        created_at TEXT NOT NULL
      )''');
      await db.execute('CREATE INDEX IF NOT EXISTS idx_payroll_emp ON payroll_snapshots(employee_id, project_id, to_date)');
    }
    if (oldVersion < 6) {
      // قرارداد پروژه‌محور + تاریخچهٔ رویدادها (فقط افزایشی — هیچ داده‌ای حذف نمی‌شود)
      await db.execute('''CREATE TABLE IF NOT EXISTS project_contracts (
        id TEXT PRIMARY KEY,
        employee_id TEXT NOT NULL REFERENCES employees(id) ON DELETE CASCADE,
        project_id TEXT NOT NULL REFERENCES projects(id) ON DELETE CASCADE,
        wage_type TEXT NOT NULL DEFAULT 'روزمزد',
        rate INTEGER NOT NULL DEFAULT 0,
        daily_hours INTEGER NOT NULL DEFAULT 8,
        overtime_rate INTEGER NOT NULL DEFAULT 0,
        effective_from TEXT NOT NULL,
        status TEXT NOT NULL DEFAULT 'فعال',
        note TEXT,
        created_at TEXT NOT NULL
      )''');
      await db.execute('CREATE INDEX IF NOT EXISTS idx_contract_lookup ON project_contracts(employee_id, project_id, effective_from)');
      await db.execute('''CREATE TABLE IF NOT EXISTS activity_log (
        id TEXT PRIMARY KEY,
        entity_type TEXT NOT NULL,
        entity_id TEXT,
        project_id TEXT,
        employee_id TEXT,
        action TEXT NOT NULL,
        before_value TEXT,
        after_value TEXT,
        note TEXT,
        actor TEXT,
        created_at TEXT NOT NULL
      )''');
      await db.execute('CREATE INDEX IF NOT EXISTS idx_activity_entity ON activity_log(entity_type, entity_id)');
    await db.execute('''CREATE TABLE IF NOT EXISTS payroll_snapshots (
      id TEXT PRIMARY KEY,
      employee_id TEXT NOT NULL,
      project_id TEXT,
      from_date TEXT NOT NULL,
      to_date TEXT NOT NULL,
      days INTEGER NOT NULL DEFAULT 0,
      minutes INTEGER NOT NULL DEFAULT 0,
      overtime_minutes INTEGER NOT NULL DEFAULT 0,
      wage_type TEXT NOT NULL,
      rate INTEGER NOT NULL DEFAULT 0,
      amount INTEGER NOT NULL DEFAULT 0,
      note TEXT,
      created_at TEXT NOT NULL
    )''');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_payroll_emp ON payroll_snapshots(employee_id, project_id, to_date)');
    }
    if (oldVersion < 2) {
      // ستون‌های اتصال تراکنش به کارمند و منبع سند (برای حسابداری دقیق)
      await _addColumnIfMissing(db, 'transactions', 'employee_id', 'TEXT');
      await _addColumnIfMissing(db, 'transactions', 'source', 'TEXT');
    }
    if (oldVersion < 3) {
      // حضور و غیاب دو مرحله‌ای (ورود مستقل، خروج بعدی)
      await _addColumnIfMissing(db, 'attendance', 'status', "TEXT NOT NULL DEFAULT 'بسته'");
      // دستمزد روزمزد + نرخ اضافه‌کاری
      await _addColumnIfMissing(db, 'employees', 'overtime_rate', 'INTEGER NOT NULL DEFAULT 0');
      await _addColumnIfMissing(db, 'employees', 'daily_hours', 'INTEGER NOT NULL DEFAULT 8');
      // بودجه پروژه برای هشدار عبور از بودجه
      await _addColumnIfMissing(db, 'projects', 'budget_amount', 'INTEGER NOT NULL DEFAULT 0');
      // محل فعلی ابزار به‌صورت شناسه پروژه (زنجیره انتقال)
      await _addColumnIfMissing(db, 'tools', 'current_project_id', 'TEXT');
      await _addColumnIfMissing(db, 'tools', 'return_due_date', 'TEXT');
      // چک‌ها و اعلان‌ها
      await db.execute('''CREATE TABLE IF NOT EXISTS cheques (
        id TEXT PRIMARY KEY,
        direction TEXT NOT NULL,
        cheque_number TEXT NOT NULL,
        amount INTEGER NOT NULL,
        issue_date TEXT,
        due_date TEXT NOT NULL,
        bank_name TEXT,
        issuer_name TEXT,
        receiver_name TEXT,
        account_id TEXT,
        project_id TEXT,
        status TEXT NOT NULL DEFAULT 'در جریان',
        description TEXT,
        settled_date TEXT,
        transaction_id TEXT,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )''');
      await db.execute('''CREATE TABLE IF NOT EXISTS notifications (
        id TEXT PRIMARY KEY,
        rule_key TEXT NOT NULL,
        dedupe_key TEXT NOT NULL,
        category TEXT NOT NULL,
        severity TEXT NOT NULL,
        title TEXT NOT NULL,
        body TEXT,
        entity_type TEXT,
        entity_id TEXT,
        route TEXT,
        is_read INTEGER NOT NULL DEFAULT 0,
        snoozed_until TEXT,
        resolved_at TEXT,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )''');
      await db.execute('CREATE INDEX IF NOT EXISTS idx_cheque_due ON cheques(due_date)');
      await db.execute('CREATE INDEX IF NOT EXISTS idx_notif_dedupe ON notifications(dedupe_key)');
      await db.execute('CREATE INDEX IF NOT EXISTS idx_notif_read ON notifications(is_read)');
    }
    if (oldVersion < 4) {
      // ۴: شخصی‌سازی ظاهر (آیکون/پس‌زمینه/رنگ) و انبار چندمحلی ابزار + پاداش/جریمه کارکنان
      await _addColumnIfMissing(db, 'projects', 'icon_key', 'TEXT');
      await _addColumnIfMissing(db, 'projects', 'backdrop_key', 'TEXT');
      await _addColumnIfMissing(db, 'projects', 'color_key', 'TEXT');
      await _addColumnIfMissing(db, 'employees', 'avatar_key', 'TEXT');
      await _addColumnIfMissing(db, 'employees', 'color_key', 'TEXT');
      await _addColumnIfMissing(db, 'tools', 'icon_key', 'TEXT');
      await _addColumnIfMissing(db, 'tools', 'color_key', 'TEXT');
      await db.execute('''CREATE TABLE IF NOT EXISTS tool_stock (
        id TEXT PRIMARY KEY,
        tool_id TEXT NOT NULL,
        location_type TEXT NOT NULL DEFAULT 'انبار',
        project_id TEXT,
        quantity INTEGER NOT NULL DEFAULT 0,
        updated_at TEXT NOT NULL
      )''');
      await db.execute('CREATE INDEX IF NOT EXISTS idx_tool_stock_tool ON tool_stock(tool_id)');
      await db.execute('''CREATE TABLE IF NOT EXISTS employee_adjustments (
        id TEXT PRIMARY KEY,
        employee_id TEXT NOT NULL,
        kind TEXT NOT NULL,
        amount INTEGER NOT NULL DEFAULT 0,
        date TEXT NOT NULL,
        reason TEXT,
        project_id TEXT,
        transaction_id TEXT,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )''');
      await db.execute('CREATE INDEX IF NOT EXISTS idx_adj_emp ON employee_adjustments(employee_id)');
    // یکسان‌سازی ارقام ساعت‌های ذخیره‌شده (نسخه‌های قدیمی ارقام فارسی ذخیره می‌کردند
    // و همین باعث محاسبه اشتباه کارکرد/حقوق می‌شد)
    await _normalizeTimeDigits(db);
      // مقادیر پیش‌فرض تصویری برای رکوردهای موجود (بدون تغییر داده مالی)
      try {
        await db.rawUpdate("UPDATE employees SET avatar_key = 'assets/avatars/av' || (((random() % 4) + 4) % 4 + 1) || '.jpg' WHERE avatar_key IS NULL");
        await db.rawUpdate("UPDATE projects SET backdrop_key = 'assets/backdrops/bd' || (((random() % 8) + 8) % 8 + 1) || '.jpg' WHERE backdrop_key IS NULL");
        await db.rawUpdate("UPDATE projects SET icon_key = 'pi:' || (((random() % 50) + 50) % 50) WHERE icon_key IS NULL");
        await db.rawUpdate("UPDATE projects SET color_key = '#2563EB' WHERE color_key IS NULL");
        await db.rawUpdate("UPDATE tools SET icon_key = 'ti:' || (((random() % 40) + 40) % 40) WHERE icon_key IS NULL");
      } catch (_) {}
      // نام جدید برنامه
      try {
        await db.rawUpdate("UPDATE settings SET value = 'کار من' WHERE key = 'app_name' AND value IN ('مدیریت پروژه‌ها', 'کار و کاسبی من')");
      } catch (_) {}
    }
    if (oldVersion < 5) {
      // ۵: تصویر واقعی پروفایل، تصویر خودکار ابزار/قطعه و اتصال پیامک بانکی
      // همه با «افزودن در صورت نبود» انجام می‌شود؛ هیچ داده‌ای حذف یا بازنویسی نمی‌شود.
      await _addColumnIfMissing(db, 'employees', 'photo_path', 'TEXT');
      await _addColumnIfMissing(db, 'tools', 'photo_path', 'TEXT');
      await _addColumnIfMissing(db, 'tools', 'photo_url', 'TEXT');
      await _addColumnIfMissing(db, 'tools', 'kind', 'TEXT');
      await _addColumnIfMissing(db, 'projects', 'photo_path', 'TEXT');
      await _addColumnIfMissing(db, 'accounts', 'sms_enabled', 'INTEGER NOT NULL DEFAULT 0');
      await _addColumnIfMissing(db, 'accounts', 'sms_keywords', 'TEXT');
      await _addColumnIfMissing(db, 'accounts', 'sms_last_sync', 'TEXT');
      await db.execute('''CREATE TABLE IF NOT EXISTS bank_sms (
        id TEXT PRIMARY KEY,
        sms_id TEXT,
        sender TEXT,
        body TEXT NOT NULL,
        received_at TEXT NOT NULL,
        account_id TEXT,
        amount INTEGER NOT NULL DEFAULT 0,
        direction TEXT,
        balance_after INTEGER,
        category TEXT,
        status TEXT NOT NULL DEFAULT 'جدید',
        transaction_id TEXT,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )''');
      await db.execute('CREATE INDEX IF NOT EXISTS idx_bank_sms_received ON bank_sms(received_at)');
      await db.execute('CREATE INDEX IF NOT EXISTS idx_bank_sms_status ON bank_sms(status)');
      await db.execute('''CREATE TABLE IF NOT EXISTS image_cache (
        id TEXT PRIMARY KEY,
        query TEXT NOT NULL,
        url TEXT,
        local_path TEXT,
        source TEXT,
        created_at TEXT NOT NULL
      )''');
      await db.execute('CREATE INDEX IF NOT EXISTS idx_image_cache_query ON image_cache(query)');
    }
    // ترمیم نهایی ساختار پس از هر ارتقا (ایمن و تکرارپذیر)
    try {
      await _repairSchema(db);
    } catch (_) {}
  }

  /// تکمیل ساختار جدول‌ها در هر بار باز شدن دیتابیس (ایمن و تکرارپذیر)
  static Future<void> _repairSchema(Database db) async {
    const columns = <List<String>>[
      ['projects', 'icon_key', 'TEXT'],
      ['projects', 'backdrop_key', 'TEXT'],
      ['projects', 'color_key', 'TEXT'],
      ['projects', 'budget_amount', 'INTEGER NOT NULL DEFAULT 0'],
      ['employees', 'avatar_key', 'TEXT'],
      ['employees', 'color_key', 'TEXT'],
      ['employees', 'overtime_rate', 'INTEGER NOT NULL DEFAULT 0'],
      ['employees', 'daily_hours', 'INTEGER NOT NULL DEFAULT 8'],
      ['tools', 'icon_key', 'TEXT'],
      ['tools', 'color_key', 'TEXT'],
      ['tools', 'current_project_id', 'TEXT'],
      ['tools', 'return_due_date', 'TEXT'],
      ['attendance', 'status', "TEXT NOT NULL DEFAULT 'بسته'"],
      ['attendance', 'shift_wage', 'INTEGER'],
      ['attendance', 'shift_wage_source', "TEXT NOT NULL DEFAULT 'قرارداد'"],
      ['attendance', 'shift_base_rate', 'INTEGER NOT NULL DEFAULT 0'],
      ['attendance', 'break_started_at', 'TEXT'],
      ['transactions', 'employee_id', 'TEXT'],
      ['transactions', 'source', 'TEXT'],
      ['employees', 'photo_path', 'TEXT'],
      ['tools', 'photo_path', 'TEXT'],
      ['tools', 'photo_url', 'TEXT'],
      ['tools', 'kind', 'TEXT'],
      ['projects', 'photo_path', 'TEXT'],
      ['accounts', 'sms_enabled', 'INTEGER NOT NULL DEFAULT 0'],
      ['accounts', 'sms_keywords', 'TEXT'],
      ['accounts', 'sms_last_sync', 'TEXT'],
      ['salary_payments', 'project_id', 'TEXT'],
      ['salary_payments', 'receipt_text', 'TEXT'],
      ['salary_payments', 'receipt_path', 'TEXT'],
    ];
    for (final c in columns) {
      // شکست یک ستون نباید بقیه ترمیم را متوقف کند
      try {
        await _addColumnIfMissing(db, c[0], c[1], c[2]);
      } catch (_) {}
    }
    await db.execute('''CREATE TABLE IF NOT EXISTS tool_stock (
      id TEXT PRIMARY KEY,
      tool_id TEXT NOT NULL,
      location_type TEXT NOT NULL DEFAULT 'انبار',
      project_id TEXT,
      quantity INTEGER NOT NULL DEFAULT 0,
      updated_at TEXT NOT NULL
    )''');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_tool_stock_tool ON tool_stock(tool_id)');
    await db.execute('''CREATE TABLE IF NOT EXISTS employee_adjustments (
      id TEXT PRIMARY KEY,
      employee_id TEXT NOT NULL,
      kind TEXT NOT NULL,
      amount INTEGER NOT NULL DEFAULT 0,
      date TEXT NOT NULL,
      reason TEXT,
      project_id TEXT,
      transaction_id TEXT,
      created_at TEXT NOT NULL,
      updated_at TEXT NOT NULL
    )''');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_adj_emp ON employee_adjustments(employee_id)');
    await db.execute('''CREATE TABLE IF NOT EXISTS project_contracts (
      id TEXT PRIMARY KEY,
      employee_id TEXT NOT NULL,
      project_id TEXT NOT NULL,
      wage_type TEXT NOT NULL DEFAULT 'روزمزد',
      rate INTEGER NOT NULL DEFAULT 0,
      daily_hours INTEGER NOT NULL DEFAULT 8,
      overtime_rate INTEGER NOT NULL DEFAULT 0,
      effective_from TEXT NOT NULL,
      status TEXT NOT NULL DEFAULT 'فعال',
      note TEXT,
      created_at TEXT NOT NULL
    )''');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_contract_lookup ON project_contracts(employee_id, project_id, effective_from)');
    await db.execute('''CREATE TABLE IF NOT EXISTS activity_log (
      id TEXT PRIMARY KEY,
      entity_type TEXT NOT NULL,
      entity_id TEXT,
      project_id TEXT,
      employee_id TEXT,
      action TEXT NOT NULL,
      before_value TEXT,
      after_value TEXT,
      note TEXT,
      actor TEXT,
      created_at TEXT NOT NULL
    )''');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_activity_entity ON activity_log(entity_type, entity_id)');
    // پیامک‌های بانکی (اتصال حساب به پیامک) — ساخت ایمن و تکرارپذیر
    await db.execute('''CREATE TABLE IF NOT EXISTS bank_sms (
      id TEXT PRIMARY KEY,
      sms_id TEXT,
      sender TEXT,
      body TEXT NOT NULL,
      received_at TEXT NOT NULL,
      account_id TEXT,
      amount INTEGER NOT NULL DEFAULT 0,
      direction TEXT,
      balance_after INTEGER,
      category TEXT,
      status TEXT NOT NULL DEFAULT 'جدید',
      transaction_id TEXT,
      created_at TEXT NOT NULL,
      updated_at TEXT NOT NULL
    )''');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_bank_sms_received ON bank_sms(received_at)');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_bank_sms_status ON bank_sms(status)');
    // کش تصاویر اینترنتی ابزار/قطعه — جلوگیری از دانلود دوباره
    await db.execute('''CREATE TABLE IF NOT EXISTS image_cache (
      id TEXT PRIMARY KEY,
      query TEXT NOT NULL,
      url TEXT,
      local_path TEXT,
      source TEXT,
      created_at TEXT NOT NULL
    )''');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_image_cache_query ON image_cache(query)');
  }

  /// تبدیل ارقام فارسی/عربی ساعت‌ها به لاتین تا محاسبات کارکرد و حقوق درست شود
  static Future<void> _normalizeTimeDigits(Database db) async {
    const faDigits = ['۰', '۱', '۲', '۳', '۴', '۵', '۶', '۷', '۸', '۹'];
    const arDigits = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
    const targets = <List<String>>[
      ['attendance', 'check_in'],
      ['attendance', 'check_out'],
      ['transactions', 'time'],
      ['salary_payments', 'time'],
    ];
    for (final t in targets) {
      final table = t[0];
      final column = t[1];
      var expr = column;
      for (var i = 0; i < 10; i++) {
        expr = "replace($expr, '${faDigits[i]}', '$i')";
        expr = "replace($expr, '${arDigits[i]}', '$i')";
      }
      final cond = [
        ...faDigits.map((d) => "$column LIKE '%$d%'"),
        ...arDigits.map((d) => "$column LIKE '%$d%'"),
      ].join(' OR ');
      try {
        await db.rawUpdate('UPDATE $table SET $column = $expr WHERE $cond');
      } catch (_) {}
    }
  }

  /// افزودن ستون در صورت نبود — مایگریشن ایمن و تکرارپذیر
  static Future<void> _addColumnIfMissing(Database db, String table, String column, String type) async {
    final info = await db.rawQuery('PRAGMA table_info($table)');
    // جدولی که در این نسخهٔ قدیمی هنوز ساخته نشده، در گام‌های بعدی مایگریشن
    // با ساختار کامل ساخته می‌شود؛ افزودن ستون به جدول ناموجود خطا می‌دهد.
    if (info.isEmpty) return;
    final exists = info.any((row) => row['name'] == column);
    if (!exists) {
      await db.execute('ALTER TABLE $table ADD COLUMN $column $type');
    }
  }

  static Future<void> close() async {
    await _db?.close();
    _db = null;
  }

  // -------------------------------------------------------------------------
  // قلاب‌های تست — فقط برای آزمودن واقعی SQLite/مایگریشن در تست‌ها
  // -------------------------------------------------------------------------
  @visibleForTesting
  static void attachDatabaseForTests(Database db, {bool demo = false}) {
    _db = db;
    isDemoMode = demo;
  }

  @visibleForTesting
  static void detachDatabaseForTests() {
    _db = null;
    isDemoMode = false;
  }

  /// ساخت کامل ساختار روی یک دیتابیس (مثل نصب تازه)
  @visibleForTesting
  static Future<void> createSchemaForTests(Database db) => _onCreate(db, dbVersion);

  /// اجرای مایگریشن افزایشی بین دو نسخه (برای تست ارتقای دیتابیس کاربر)
  @visibleForTesting
  static Future<void> migrateForTests(Database db, int from, int to) => _onUpgrade(db, from, to);

  // ---- Helpers ----
  static Future<List<Map<String, dynamic>>> query(String table, {String? where, List<dynamic>? whereArgs, String? orderBy, int? limit}) async {
    final db = await database;
    return db.query(table, where: where, whereArgs: whereArgs, orderBy: orderBy, limit: limit);
  }

  /// آیا خطای SQLite مربوط به نبود ستون/جدول است؟ (دیتابیس نصب‌شده قدیمی)
  static bool _isSchemaError(Object e) {
    final m = e.toString();
    return m.contains('no column named') ||
        m.contains('no such column') ||
        m.contains('no such table') ||
        m.contains('has no column');
  }

  static Future<int> insert(String table, Map<String, dynamic> values) async {
    final db = await database;
    int id;
    try {
      id = await db.insert(table, values);
    } on DatabaseException catch (e) {
      if (!_isSchemaError(e)) rethrow;
      // ترمیم خودکار ساختار و تلاش دوباره — هیچ داده‌ای گم نمی‌شود
      await _repairSchema(db);
      id = await db.insert(table, values);
    }
    notifyChanged(table);
    return id;
  }

  static Future<int> update(String table, Map<String, dynamic> values, {required String where, required List<dynamic> whereArgs}) async {
    final db = await database;
    int rows;
    try {
      rows = await db.update(table, values, where: where, whereArgs: whereArgs);
    } on DatabaseException catch (e) {
      if (!_isSchemaError(e)) rethrow;
      await _repairSchema(db);
      rows = await db.update(table, values, where: where, whereArgs: whereArgs);
    }
    notifyChanged(table);
    return rows;
  }

  static Future<int> delete(String table, {required String where, required List<dynamic> whereArgs}) async {
    final db = await database;
    final rows = await db.delete(table, where: where, whereArgs: whereArgs);
    notifyChanged(table);
    return rows;
  }

  /// کوئری خام (برای شمارش/پاک‌سازی محافظه‌کارانه)
  static Future<List<Map<String, dynamic>>> rawQuery(String sql, [List<dynamic>? args]) async {
    final db = await database;
    return db.rawQuery(sql, args);
  }

  /// حذف خام با پارامتر — برای حذف‌های وابسته (فقط با اثبات تعلق)
  static Future<int> rawDelete(String sql, [List<dynamic>? args]) async {
    final db = await database;
    return db.rawDelete(sql, args);
  }

  static Future<String?> getSetting(String key) async {
    try {
      final rows = await query('settings', where: 'key = ?', whereArgs: [key], limit: 1);
      return rows.isEmpty ? null : rows.first['value'] as String?;
    } catch (_) {
      return null;
    }
  }

  static Future<void> setSetting(String key, String value) async {
    try {
      final db = await database;
      await db.insert('settings', {'key': key, 'value': value}, conflictAlgorithm: ConflictAlgorithm.replace);
    } catch (_) {}
  }

  static Future<T> transaction<T>(Future<T> Function(Transaction txn) action) async {
    final db = await database;
    final result = await db.transaction(action);
    // نوشتن‌های داخل تراکنش (که مستقیم از txn استفاده می‌کنند) هم سیگنال می‌دهند
    notifyChanged('*');
    return result;
  }

  static Future<void> logAudit(String entity, String? entityId, String action, String? details) async {
    try {
      await insert('audit_log', {
        'id': 'aud-${DateTime.now().microsecondsSinceEpoch}',
        'entity': entity,
        'entity_id': entityId,
        'action': action,
        'details': details,
        'created_at': DateTime.now().toIso8601String(),
      });
    } catch (_) {}
  }
}
