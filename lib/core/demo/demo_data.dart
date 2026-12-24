import 'dart:math';

import '../accounting/accounting_repository.dart';
import '../database/activity_log.dart';
import '../database/app_database.dart';
import '../utils/persian_utils.dart';
import '../notifications/notification_engine.dart';

/// داده نمایشی (دمو) — شبیه‌سازی چند ماه استفاده واقعی از برنامه
/// همه رکوردها با پیشوند `demo-` ساخته می‌شوند تا در هر لحظه قابل حذف کامل باشند
/// و داده واقعی کاربر دست نخورد.
class DemoData {
  static const String prefix = 'demo-';

  static String _id(String kind, int n) => '$prefix$kind-$n';

  static String _iso(DateTime d) => d.toIso8601String();

  static String _day(DateTime d) => '${d.toIso8601String().substring(0, 10)}T00:00:00.000';

  static String _hm(int minutes) {
    final h = (minutes ~/ 60) % 24;
    final m = minutes % 60;
    return '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}';
  }

  /// آیا داده نمایشی وجود دارد؟
  static Future<bool> exists() async {
    final rows = await AppDatabase.query('projects', where: "id LIKE '$prefix%'", limit: 1);
    return rows.isNotEmpty;
  }

  /// حذف کامل داده نمایشی از همه جدول‌های **دیتابیس دمو**
  static Future<void> clear() async {
    if (!AppDatabase.isDemoMode) {
      throw StateError('پاک‌سازی دادهٔ نمایشی فقط در دیتابیس دمو مجاز است');
    }
    const tables = [
      'employee_adjustments',
      'salary_payments',
      'salary_periods',
      'attendance',
      'tool_events',
      'tool_stock',
      'tools',
      'inventory_movements',
      'inventory_items',
      'cheques',
      'tasks',
      'transactions',
      'employee_rates',
      'employees',
      'projects',
      'accounts',
    ];
    for (final t in tables) {
      try {
        await AppDatabase.delete(t, where: "id LIKE ?", whereArgs: ['$prefix%']);
      } catch (_) {}
    }
    try {
      await AppDatabase.delete('notifications', where: "entity_id LIKE ?", whereArgs: ['$prefix%']);
    } catch (_) {}
  }

  /// ساخت داده نمایشی چندماهه — **فقط** در دیتابیس مستقل دمو
  ///
  /// این نگهبان عمداً سخت‌گیرانه است: اگر کسی به‌اشتباه این تابع را در حالت
  /// معمولی صدا بزند، به‌جای آلوده‌کردن اطلاعات واقعی، خطا می‌دهد.
  static Future<int> seed() async {
    if (!AppDatabase.isDemoMode) {
      throw StateError('دادهٔ نمایشی فقط در دیتابیس مستقل دمو ساخته می‌شود (DemoSession.enter)');
    }
    await clear();
    final db = await AppDatabase.database;
    final batch = db.batch();
    final rnd = Random(1405);
    final now = DateTime.now();
    var rows = 0;

    void add(String table, Map<String, Object?> values) {
      batch.insert(table, values);
      rows++;
    }

    // ---------------- حساب‌ها ----------------
    final accounts = [
      {
        'id': _id('acc', 1),
        'bank_name': 'بانک ملت',
        'title': 'جاری شرکت',
        'account_number': '1234567890',
        'card_number': '6104337511112222',
        'sheba': 'IR120120000000123456789012',
        'owner_name': 'شرکت تاسیسات آریا',
        'last4': '2222',
        'initial_balance': 180000000,
      },
      {
        'id': _id('acc', 2),
        'bank_name': 'بانک صادرات',
        'title': 'حساب پروژه‌ها',
        'account_number': '0102030405',
        'card_number': '6037997712345678',
        'sheba': 'IR190190000000010203040506',
        'owner_name': 'شرکت تاسیسات آریا',
        'last4': '5678',
        'initial_balance': 95000000,
      },
      {
        'id': _id('acc', 3),
        'bank_name': 'بانک پارسیان',
        'title': 'حساب هزینه‌های جاری',
        'account_number': '9876543210',
        'card_number': '6221061100003333',
        'sheba': 'IR540540000000987654321099',
        'owner_name': 'شرکت تاسیسات آریا',
        'last4': '3333',
        'initial_balance': 42000000,
      },
    ];
    for (final a in accounts) {
      add('accounts', {
        ...a,
        'created_at': _iso(now.subtract(const Duration(days: 190))),
        'updated_at': _iso(now),
      });
    }
    final accIds = accounts.map((a) => a['id'] as String).toList();

    // ---------------- پروژه‌ها ----------------
    final projects = [
      {
        'id': _id('prj', 1),
        'name': 'برج مسکونی نیلوفر',
        'code': 'PRJ-1401',
        'client_name': 'شرکت عمران پارس',
        'client_phone': '09121234567',
        'province': 'تهران',
        'city': 'تهران',
        'address': 'سعادت‌آباد، بلوار دریا',
        'activity_type': 'تاسیسات مکانیکی',
        'contract_amount': 4800000000,
        'advance_amount': 960000000,
        'budget_amount': 3600000000,
        'status': 'فعال',
        'progress': 62,
        'icon_key': 'pi:0',
        'backdrop_key': 'assets/backdrops/bd1.jpg',
        'color_key': '#2563EB',
        'description': 'اجرای کامل تاسیسات مکانیکی ۱۲ طبقه',
        'start_days': 165,
        'end_days': -70,
      },
      {
        'id': _id('prj', 2),
        'name': 'مجتمع تجاری آفتاب',
        'code': 'PRJ-1402',
        'client_name': 'تعاونی مسکن آفتاب',
        'client_phone': '09127654321',
        'province': 'خراسان رضوی',
        'city': 'مشهد',
        'address': 'بلوار وکیل‌آباد',
        'activity_type': 'تاسیسات برقی',
        'contract_amount': 2950000000,
        'advance_amount': 590000000,
        'budget_amount': 2300000000,
        'status': 'فعال',
        'progress': 38,
        'icon_key': 'pi:10',
        'backdrop_key': 'assets/backdrops/bd3.jpg',
        'color_key': '#0E9B8B',
        'description': 'شبکه برق‌رسانی و تابلوها',
        'start_days': 95,
        'end_days': -120,
      },
      {
        'id': _id('prj', 3),
        'name': 'ویلاهای ساحلی چالوس',
        'code': 'PRJ-1403',
        'client_name': 'آقای رضایی',
        'client_phone': '09118887766',
        'province': 'مازندران',
        'city': 'چالوس',
        'address': 'جاده ساحلی، شهرک نارنج',
        'activity_type': 'تاسیسات کامل',
        'contract_amount': 1450000000,
        'advance_amount': 300000000,
        'budget_amount': 1100000000,
        'status': 'تکمیل‌شده',
        'progress': 100,
        'icon_key': 'pi:28',
        'backdrop_key': 'assets/backdrops/bd2.jpg',
        'color_key': '#F59E0B',
        'description': '۸ ویلای دوبلکس — تحویل شده',
        'start_days': 300,
        'end_days': 40,
      },
      {
        'id': _id('prj', 4),
        'name': 'بیمارستان تخصصی مهر',
        'code': 'PRJ-1404',
        'client_name': 'بنیاد سلامت مهر',
        'client_phone': '09123334455',
        'province': 'اصفهان',
        'city': 'اصفهان',
        'address': 'خیابان چهارباغ بالا',
        'activity_type': 'تاسیسات بیمارستانی',
        'contract_amount': 6200000000,
        'advance_amount': 1240000000,
        'budget_amount': 4800000000,
        'status': 'در حال برنامه‌ریزی',
        'progress': 8,
        'icon_key': 'pi:13',
        'backdrop_key': 'assets/backdrops/bd5.jpg',
        'color_key': '#7C3AED',
        'description': 'فاز اول: اتاق‌های عمل و اکسیژن‌رسانی',
        'start_days': 20,
        'end_days': -400,
      },
    ];
    for (final p in projects) {
      final startDays = p.remove('start_days') as int;
      final endDays = p.remove('end_days') as int;
      add('projects', {
        ...p,
        'start_date': _iso(now.subtract(Duration(days: startDays))),
        'expected_end_date': _iso(now.subtract(Duration(days: endDays))),
        'actual_end_date': p['status'] == 'تکمیل‌شده' ? _iso(now.subtract(Duration(days: endDays))) : null,
        'created_at': _iso(now.subtract(Duration(days: startDays))),
        'updated_at': _iso(now.subtract(Duration(days: rnd.nextInt(10)))),
      });
    }
    final prjIds = projects.map((p) => p['id'] as String).toList();

    // ---------------- کارکنان ----------------
    final employees = [
      {'first': 'محمدصدیق', 'last': 'خواجوی', 'spec': 'لوله‌کش', 'pos': 'سرپرست تیم', 'type': 'روزمزد', 'rate': 1800000, 'ot': 320000, 'avatar': 'assets/avatars/av1.jpg', 'color': '#0B3D66'},
      {'first': 'حسین', 'last': 'کجینی', 'spec': 'برقکار', 'pos': 'تکنسین برق', 'type': 'روزمزد', 'rate': 1500000, 'ot': 280000, 'avatar': 'assets/avatars/av4.jpg', 'color': '#2563EB'},
      {'first': 'مریم', 'last': 'رضایی', 'spec': 'مهندس مکانیک', 'pos': 'ناظر فنی', 'type': 'ساعتی', 'rate': 320000, 'ot': 0, 'avatar': 'assets/avatars/av2.jpg', 'color': '#7C3AED'},
      {'first': 'علی', 'last': 'محمدی', 'spec': 'جوشکار', 'pos': 'جوشکار درجه یک', 'type': 'روزمزد', 'rate': 1350000, 'ot': 240000, 'avatar': 'assets/avatars/av3.jpg', 'color': '#0E9B8B'},
      {'first': 'رضا', 'last': 'اکبری', 'spec': 'تاسیسات', 'pos': 'کمک‌کار', 'type': 'روزمزد', 'rate': 950000, 'ot': 180000, 'avatar': 'assets/avatars/av1.jpg', 'color': '#F59E0B'},
      {'first': 'سمانه', 'last': 'نوری', 'spec': 'حسابداری', 'pos': 'کارشناس مالی', 'type': 'ساعتی', 'rate': 210000, 'ot': 0, 'avatar': 'assets/avatars/av2.jpg', 'color': '#E11D48'},
    ];
    final empIds = <String>[];
    for (var i = 0; i < employees.length; i++) {
      final e = employees[i];
      final id = _id('emp', i + 1);
      empIds.add(id);
      final hire = now.subtract(Duration(days: 240 - i * 12));
      add('employees', {
        'id': id,
        'first_name': e['first'],
        'last_name': e['last'],
        'mobile': '0912${(1000000 + i * 137).toString()}',
        'national_code': '00${(12345678 + i * 971).toString()}',
        'specialty': e['spec'],
        'position': e['pos'],
        'hire_date': _iso(hire),
        'wage_type': e['type'],
        'wage_rate': e['rate'],
        'overtime_rate': e['ot'],
        'daily_hours': 8,
        'bank_info': '${i % 2 == 0 ? 'بانک ملت' : 'بانک صادرات'} — ${6100 + i * 111} **** ${2200 + i * 13}',
        'description': '${e['spec']} — ${e['pos']}',
        'photo_path': e['avatar'],
        'status': 'فعال',
        'avatar_key': e['avatar'],
        'color_key': e['color'],
        'created_at': _iso(hire),
        'updated_at': _iso(now),
      });
      add('employee_rates', {
        'id': _id('rate', i + 1),
        'employee_id': id,
        'amount': e['rate'],
        'wage_type': e['type'],
        'valid_from': _iso(hire),
        'valid_to': null,
        'project_id': null,
        'created_at': _iso(hire),
      });
    }

    // ---------------- حضور و غیاب (۱۵۰ روز) ----------------
    var attnCount = 0;
    for (var day = 150; day >= 0; day--) {
      final date = now.subtract(Duration(days: day));
      if (date.weekday == DateTime.friday) continue;
      // ۲ تا ۴ نفر در روز، پروژه بر اساس بازه هر پروژه
      final activeProjects = <int>[0, 1, 2];
      final teamSize = 2 + rnd.nextInt(3);
      final used = <int>{};
      for (var k = 0; k < teamSize; k++) {
        final empIdx = rnd.nextInt(4); // کارکنان اجرایی
        if (used.contains(empIdx)) continue;
        used.add(empIdx);
        final prjIdx = activeProjects[rnd.nextInt(activeProjects.length)];
        if (day > 40 && prjIdx == 1) continue; // پروژه دوم دیرتر شروع شده
        final startMin = 7 * 60 + 15 + rnd.nextInt(50);
        final workMinutes = 470 + rnd.nextInt(130); // ۷:۵۰ تا ۱۰:۰۰
        final totalMin = workMinutes + 30; // استراحت
        final endMin = startMin + totalMin;
        final overtime = workMinutes > 480 ? workMinutes - 480 : 0;
        final normal = workMinutes - overtime;
        attnCount++;
        add('attendance', {
          'id': _id('att', attnCount),
          'employee_id': empIds[empIdx],
          'project_id': prjIds[prjIdx],
          'date': _day(date),
          'check_in': _hm(startMin),
          'check_out': _hm(endMin),
          'break_minutes': 30,
          'work_minutes': normal,
          'overtime_minutes': overtime,
          'type': 'حضور',
          'status': 'بسته',
          'note': overtime > 0 ? 'اضافه‌کاری برای تحویل مرحله' : '',
          'created_at': _iso(date),
          'updated_at': _iso(date),
        });
      }
    }
    // دو رکورد باز امروز
    for (var i = 0; i < 2; i++) {
      add('attendance', {
        'id': _id('att-open', i + 1),
        'employee_id': empIds[i],
        'project_id': prjIds[0],
        'date': _day(now),
        'check_in': _hm(7 * 60 + 40 + i * 25),
        'check_out': null,
        'break_minutes': 0,
        'work_minutes': 0,
        'overtime_minutes': 0,
        'type': 'حضور',
        'status': 'باز',
        'note': '',
        'created_at': _iso(now),
        'updated_at': _iso(now),
      });
    }

    // ---------------- تراکنش‌ها ----------------
    var tx = 0;
    void transaction({
      required String type,
      required String title,
      required int amount,
      required DateTime date,
      String? accountId,
      String? toAccountId,
      String? projectId,
      String? person,
      String? category,
      String method = 'واریز',
      String? description,
      String? employeeId,
      String? source,
      String? tracking,
    }) {
      tx++;
      add('transactions', {
        'id': _id('tx', tx),
        'type': type,
        'title': title,
        'amount': amount,
        'date': _iso(date),
        'time': _hm(9 * 60 + rnd.nextInt(480)),
        'account_id': accountId,
        'to_account_id': toAccountId,
        'project_id': projectId,
        'person_name': person,
        'category': category,
        'method': method,
        'tracking_number': tracking ?? (100000 + rnd.nextInt(899999)).toString(),
        'reference_number': (600000000000 + rnd.nextInt(999999999)).toString(),
        'description': description,
        'receipt_text': null,
        'receipt_path': null,
        'employee_id': employeeId,
        'source': source,
        'is_duplicate_check': 0,
        'created_at': _iso(date),
        'updated_at': _iso(date),
      });
    }

    // دریافت از کارفرما — اقساط ماهانه
    final milestones = [
      ('دریافت مرحله اول', 720000000, 0),
      ('دریافت مرحله دوم', 960000000, 0),
      ('دریافت مرحله سوم', 480000000, 0),
      ('دریافت پیش‌پرداخت', 590000000, 1),
      ('دریافت صورت‌وضعیت ۱', 450000000, 1),
      ('دریافت صورت‌وضعیت ۲', 320000000, 1),
      ('تسویه نهایی', 1450000000, 2),
    ];
    for (var i = 0; i < milestones.length; i++) {
      final m = milestones[i];
      transaction(
        type: 'دریافت',
        title: m.$1,
        amount: m.$2,
        date: now.subtract(Duration(days: 130 - i * 16)),
        accountId: accIds[i % 2],
        projectId: prjIds[m.$3],
        person: projects[m.$3]['client_name'] as String,
        category: i == 0 ? 'پیش‌پرداخت' : 'دریافت مرحله‌ای',
        description: 'واریز کارفرما بابت ${projects[m.$3]['name']}',
      );
    }

    // هزینه‌ها — مصالح، حمل‌ونقل، تعمیرات، اداری
    final expenseCatalog = [
      ('خرید لوله و اتصالات', 'خرید قطعات', 185000000, 0),
      ('خرید کابل و سیم', 'خرید قطعات', 96000000, 1),
      ('حمل‌ونقل مصالح', 'حمل‌ونقل', 14000000, 0),
      ('خرید شیرآلات', 'خرید قطعات', 62000000, 0),
      ('تعمیر دستگاه جوش', 'تعمیرات', 8500000, 1),
      ('هزینه اداری و دفتری', 'هزینه اداری', 12000000, 3),
      ('خرید تابلو برق', 'خرید قطعات', 78000000, 1),
      ('اجاره انبار', 'هزینه اداری', 22000000, 3),
      ('خرید پمپ سیرکولاسیون', 'خرید قطعات', 54000000, 0),
    ];
    for (var i = 0; i < expenseCatalog.length; i++) {
      final e = expenseCatalog[i];
      for (var rep = 0; rep < 2; rep++) {
        transaction(
          type: 'پرداخت',
          title: e.$1,
          amount: e.$3 + rnd.nextInt(5000000),
          date: now.subtract(Duration(days: 140 - i * 12 - rep * 55)),
          accountId: accIds[(i + rep) % 3],
          projectId: e.$4 < 3 ? prjIds[e.$4] : null,
          person: ['فروشگاه تاسیسات مهر', 'بازرگانی آریا', 'شرکت حمل بار', 'مالک انبار'][i % 4],
          category: e.$2,
          method: i.isEven ? 'کارت به کارت' : 'واریز',
          description: '${e.$1} — ${e.$4 < 3 ? projects[e.$4]['name'] : 'اداری'}',
        );
      }
    }

    // ---------------- دوره‌های حقوق و پرداخت‌ها ----------------
    final periods = [
      ('دوره ماه اول', 120),
      ('دوره ماه دوم', 90),
      ('دوره ماه سوم', 60),
      ('دوره ماه چهارم', 30),
    ];
    for (var i = 0; i < periods.length; i++) {
      final p = periods[i];
      add('salary_periods', {
        'id': _id('per', i + 1),
        'title': p.$1,
        'start_date': _iso(now.subtract(Duration(days: p.$2 + 29))),
        'end_date': _iso(now.subtract(Duration(days: p.$2))),
        'created_at': _iso(now.subtract(Duration(days: p.$2 + 29))),
      } as Map<String, Object?>);
    }

    // پرداخت حقوق ماهانه برای هر کارمند (بخشی از بدهی)
    var pay = 0;
    for (var m = 0; m < 4; m++) {
      for (var i = 0; i < empIds.length; i++) {
        if (i > 3 && m.isOdd) continue; // پرداخت‌های ناقص برای واقعی بودن
        pay++;
        final amount = 24000000 + rnd.nextInt(8000000);
        add('salary_payments', {
          'id': _id('pay', pay),
          'employee_id': empIds[i],
          'period_id': _id('per', m + 1),
          'amount': amount,
          'date': _iso(now.subtract(Duration(days: 118 - m * 30))),
          'time': _hm(10 * 60),
          'account_id': accIds[i % 3],
          'method': 'واریز',
          'tracking_number': (200000 + rnd.nextInt(799999)).toString(),
          'description': 'پرداخت حقوق ${employees[i]['first']} ${employees[i]['last']}',
          'created_at': _iso(now.subtract(Duration(days: 118 - m * 30))),
        });
        transaction(
          type: 'پرداخت',
          title: 'پرداخت حقوق ${employees[i]['first']} ${employees[i]['last']}',
          amount: amount,
          date: now.subtract(Duration(days: 118 - m * 30)),
          accountId: accIds[i % 3],
          employeeId: empIds[i],
          category: 'حقوق و دستمزد',
          source: 'salary',
          description: 'تسویه بدهی حقوق — هزینه جدید نیست',
          person: '${employees[i]['first']} ${employees[i]['last']}',
        );
      }
    }

    // ---------------- پاداش و جریمه ----------------
    add('employee_adjustments', {
      'id': _id('adj', 1),
      'employee_id': empIds[0],
      'kind': 'پاداش',
      'amount': 3500000,
      'date': _iso(now.subtract(const Duration(days: 45))),
      'reason': 'تحویل مرحله یک پروژه پیش از موعد',
      'project_id': prjIds[0],
      'transaction_id': null,
      'created_at': _iso(now.subtract(const Duration(days: 45))),
      'updated_at': _iso(now.subtract(const Duration(days: 45))),
    } as Map<String, Object?>);
    add('employee_adjustments', {
      'id': _id('adj', 2),
      'employee_id': empIds[3],
      'kind': 'پاداش',
      'amount': 2000000,
      'date': _iso(now.subtract(const Duration(days: 20))),
      'reason': 'کیفیت بالای جوشکاری',
      'project_id': prjIds[1],
      'transaction_id': null,
      'created_at': _iso(now.subtract(const Duration(days: 20))),
      'updated_at': _iso(now.subtract(const Duration(days: 20))),
    } as Map<String, Object?>);
    add('employee_adjustments', {
      'id': _id('adj', 3),
      'employee_id': empIds[4],
      'kind': 'جریمه',
      'amount': 700000,
      'date': _iso(now.subtract(const Duration(days: 12))),
      'reason': 'تأخیر مکرر در شروع کار',
      'project_id': prjIds[1],
      'transaction_id': null,
      'created_at': _iso(now.subtract(const Duration(days: 12))),
      'updated_at': _iso(now.subtract(const Duration(days: 12))),
    } as Map<String, Object?>);

    // ---------------- ابزارها با موجودی چندمحلی ----------------
    final tools = [
      ('دریل چکشی بوش', 'DRL-01', 'ابزار برقی', 8, 4800000, 'ti:1', '#F59E0B'),
      ('دستگاه جوش اینورتر', 'WLD-02', 'جوشکاری', 5, 12500000, 'ti:2', '#E11D48'),
      ('پمپ تست فشار', 'PMP-03', 'تاسیسات', 3, 9200000, 'ti:11', '#0E9B8B'),
      ('نردبان آلومینیومی', 'LDR-04', 'تجهیزات ایمنی', 12, 2600000, 'ti:21', '#2563EB'),
      ('مولتی‌متر دیجیتال', 'MLT-05', 'ابزار دقیق', 6, 3100000, 'ti:4', '#7C3AED'),
      ('کمپرسور هوا', 'CMP-06', 'تاسیسات', 2, 28500000, 'ti:13', '#0B3D66'),
    ];
    var loc = 0;
    for (var i = 0; i < tools.length; i++) {
      final t = tools[i];
      final toolId = _id('tool', i + 1);
      final qty = t.$4;
      add('tools', {
        'id': toolId,
        'name': t.$1,
        'code': t.$2,
        'category': t.$3,
        'brand': i.isEven ? 'بوش' : 'استانلی',
        'model': 'MX-${100 + i}',
        'serial_number': 'SN-${2024000 + i * 37}',
        'quantity': qty,
        'purchase_price': t.$5,
        'purchase_date': _iso(now.subtract(Duration(days: 200 - i * 10))),
        'health_status': i == 4 ? 'نیازمند تعمیر' : 'سالم',
        'location': 'انبار مرکزی',
        'location_type': 'انبار',
        'current_project_id': null,
        'return_due_date': null,
        'image_path': null,
        'icon_key': t.$6,
        'color_key': t.$7,
        'description': '${t.$1} — ${t.$3}',
        'created_at': _iso(now.subtract(Duration(days: 200 - i * 10))),
        'updated_at': _iso(now),
      } as Map<String, Object?>);

      // تقسیم موجودی بین انبار و پروژه‌ها
      final inProjects = i.isEven ? 2 : 1;
      var remaining = qty;
      // حداقل یک عدد در انبار مرکزی بماند تا موجودی چندمحلی واقعی دیده شود
      for (var k = 0; k < inProjects; k++) {
        final pool = remaining - 1;
        if (pool <= 0) break;
        final share = (pool / (inProjects - k)).floor().clamp(1, pool).toInt();
        loc++;
        add('tool_stock', {
          'id': _id('ts', loc),
          'tool_id': toolId,
          'location_type': 'پروژه',
          'project_id': prjIds[k],
          'quantity': share,
          'updated_at': _iso(now.subtract(Duration(days: 30 - k * 5))),
        } as Map<String, Object?>);
        add('tool_events', {
          'id': _id('tev', loc),
          'tool_id': toolId,
          'event_type': 'انتقال',
          'quantity': share,
          'from_location': 'انبار مرکزی',
          'from_type': 'انبار',
          'to_location': projects[k]['name'],
          'to_type': 'پروژه',
          'date': _iso(now.subtract(Duration(days: 30 - k * 5))),
          'cost': null,
          'description': 'تحویل به پروژه',
          'photo_path': null,
          'created_at': _iso(now.subtract(Duration(days: 30 - k * 5))),
        } as Map<String, Object?>);
        remaining -= share;
      }
      loc++;
      add('tool_stock', {
        'id': _id('ts', loc),
        'tool_id': toolId,
        'location_type': 'انبار',
        'project_id': null,
        'quantity': remaining < 1 ? 1 : remaining,
        'updated_at': _iso(now.subtract(const Duration(days: 10))),
      } as Map<String, Object?>);
      add('tool_events', {
        'id': _id('tev', 100 + i),
        'tool_id': toolId,
        'event_type': 'ثبت اولیه',
        'quantity': qty,
        'from_location': null,
        'from_type': null,
        'to_location': 'انبار مرکزی',
        'to_type': 'انبار',
        'date': _iso(now.subtract(Duration(days: 200 - i * 10))),
        'cost': t.$5 * qty,
        'description': 'ثبت اولیه در انبار مرکزی',
        'photo_path': null,
        'created_at': _iso(now.subtract(Duration(days: 200 - i * 10))),
      } as Map<String, Object?>);
    }

    // ---------------- انبار قطعات ----------------
    final items = [
      ('لوله مسی ⅝ اینچ', 'ITM-01', 'لوله', 'متر', 240, 60, 185000),
      ('شیر توپی ۱ اینچ', 'ITM-02', 'شیرآلات', 'عدد', 80, 20, 320000),
      ('کابل NYA ۲.۵', 'ITM-03', 'کابل', 'متر', 500, 100, 48000),
      ('تابلو برق ۱۲ خط', 'ITM-04', 'تابلو', 'عدد', 12, 4, 4200000),
      ('عایق حرارتی', 'ITM-05', 'عایق', 'رول', 18, 6, 950000),
    ];
    for (var i = 0; i < items.length; i++) {
      final it = items[i];
      final itemId = _id('itm', i + 1);
      add('inventory_items', {
        'id': itemId,
        'name': it.$1,
        'code': it.$2,
        'category': it.$3,
        'unit': it.$4,
        'stock': it.$5,
        'project_stock': 0,
        'purchase_price': it.$7,
        'min_stock': it.$6,
        'location': 'انبار مرکزی',
        'description': '${it.$1} — ${it.$3}',
        'created_at': _iso(now.subtract(const Duration(days: 180))),
        'updated_at': _iso(now),
      } as Map<String, Object?>);
      add('inventory_movements', {
        'id': _id('mv', i + 1),
        'item_id': itemId,
        'movement_type': 'خرید',
        'quantity': it.$5,
        'project_id': null,
        'date': _iso(now.subtract(Duration(days: 150 - i * 8))),
        'cost': it.$7 * it.$5,
        'description': 'خرید اولیه',
        'created_at': _iso(now.subtract(Duration(days: 150 - i * 8))),
      } as Map<String, Object?>);
      add('inventory_movements', {
        'id': _id('mv', 100 + i),
        'item_id': itemId,
        'movement_type': 'تحویل به پروژه',
        'quantity': (it.$5 / 4).floor(),
        'project_id': prjIds[i % 2],
        'date': _iso(now.subtract(Duration(days: 40 - i * 3))),
        'cost': null,
        'description': 'تحویل به پروژه',
        'created_at': _iso(now.subtract(Duration(days: 40 - i * 3))),
      } as Map<String, Object?>);
    }

    // ---------------- چک‌ها ----------------
    final cheques = [
      ('دریافتی', '452189', 850000000, 'بانک ملت', 'شرکت عمران پارس', 5, 'در جریان'),
      ('دریافتی', '771203', 420000000, 'بانک صادرات', 'تعاونی مسکن آفتاب', 25, 'در جریان'),
      ('صادره', '993401', 310000000, 'بانک ملت', 'بازرگانی آریا', 3, 'در جریان'),
      ('صادره', '993402', 160000000, 'بانک پارسیان', 'فروشگاه تاسیسات مهر', -12, 'در جریان'),
    ];
    for (var i = 0; i < cheques.length; i++) {
      final c = cheques[i];
      add('cheques', {
        'id': _id('chq', i + 1),
        'direction': c.$1,
        'cheque_number': c.$2,
        'amount': c.$3,
        'issue_date': _iso(now.subtract(Duration(days: 40))),
        'due_date': _iso(now.add(Duration(days: c.$6))),
        'bank_name': c.$4,
        'issuer_name': c.$1 == 'دریافتی' ? c.$5 : 'شرکت تاسیسات آریا',
        'receiver_name': c.$1 == 'دریافتی' ? 'شرکت تاسیسات آریا' : c.$5,
        'account_id': accIds[0],
        'project_id': prjIds[0],
        'status': c.$7,
        'description': 'چک ${c.$1} — ${c.$5}',
        'settled_date': null,
        'transaction_id': null,
        'created_at': _iso(now.subtract(Duration(days: 40))),
        'updated_at': _iso(now),
      } as Map<String, Object?>);
    }

    // ---------------- وظایف ----------------
    final tasks = [
      ('نصب رایزرهای طبقه ۵ تا ۸', 0, -6, 'زیاد', 'انجام‌نشده'),
      ('تست فشار لوله‌کشی', 0, 3, 'زیاد', 'در حال انجام'),
      ('تحویل مدارک فنی به کارفرما', 0, 12, 'متوسط', 'انجام‌نشده'),
      ('نصب تابلوهای برق طبقه همکف', 1, -2, 'زیاد', 'در حال انجام'),
      ('خرید کابل باقی‌مانده', 1, 5, 'متوسط', 'انجام‌نشده'),
      ('بررسی نقشه‌های بیمارستان', 3, 9, 'زیاد', 'انجام‌نشده'),
      ('تسویه صورت‌وضعیت', 1, 1, 'زیاد', 'انجام‌نشده'),
      ('بازدید ایمنی کارگاه', 0, 7, 'متوسط', 'انجام‌نشده'),
      ('تحویل ابزار به انبار', 1, -1, 'کم', 'انجام‌نشده'),
      ('گزارش پیشرفت هفتگی', 0, 2, 'متوسط', 'انجام‌نشده'),
    ];
    for (var i = 0; i < tasks.length; i++) {
      final t = tasks[i];
      add('tasks', {
        'id': _id('task', i + 1),
        'title': t.$1,
        'description': 'وظیفه مرتبط با ${projects[t.$2]['name']}',
        'project_id': prjIds[t.$2],
        'due_date': _iso(now.add(Duration(days: t.$3))),
        'priority': t.$4,
        'status': t.$5,
        'checklist': null,
        'created_at': _iso(now.subtract(Duration(days: 20))),
        'updated_at': _iso(now.subtract(Duration(days: 2))),
      } as Map<String, Object?>);
    }

    await batch.commit(noResult: true);

    // قرارداد هر نیرو در هر پروژه (دستمزد مستقل در هر پروژه) + تاریخچهٔ نمونه
    try {
      await _seedProjectContracts(empIds, prjIds, employees, now);
    } catch (_) {}

    // متعادل‌سازی مانده‌ها: یک کارمند کاملاً تصفیه‌شده و یک کارمند با مازاد دریافتی
    try {
      await _balanceDemo(empIds, prjIds, accIds, employees, now);
    } catch (_) {}

    // موتور اعلان‌ها بر پایه داده نمایشی دوباره اجرا می‌شود
    try {
      await NotificationEngine.sync();
    } catch (_) {}

    return rows;
  }

  /// قرارداد هر نیرو در هر پروژه — یک نفر دستمزد بالاتری در پروژهٔ دوم دارد
  /// و یک افزایش دستمزد میان‌راه هم ثبت می‌شود تا تاریخچه دیده شود.
  static Future<void> _seedProjectContracts(
    List<String> empIds,
    List<String> prjIds,
    List<Map<String, Object>> employees,
    DateTime now,
  ) async {
    for (var e = 0; e < empIds.length; e++) {
      final isHourly = (employees[e]['type'] as String).contains('ساعت');
      final base = employees[e]['rate'] as int;
      for (var p = 0; p < 3; p++) {
        final rate = base + p * (isHourly ? 30000 : 180000);
        await AppDatabase.insert('project_contracts', {
          'id': _id('ctr', e * 10 + p),
          'employee_id': empIds[e],
          'project_id': prjIds[p],
          'wage_type': employees[e]['type'],
          'rate': rate,
          'daily_hours': 8,
          'overtime_rate': employees[e]['ot'],
          'effective_from': _iso(now.subtract(Duration(days: 200 - e * 10))),
          'status': 'فعال',
          'note': '',
          'created_at': _iso(now.subtract(Duration(days: 200 - e * 10))),
        });
        await AppDatabase.insert('project_assignments', {
          'id': _id('pa', e * 10 + p),
          'employee_id': empIds[e],
          'project_id': prjIds[p],
          'role': employees[e]['pos'],
          'start_date': _iso(now.subtract(Duration(days: 200 - e * 10))),
          'end_date': null,
          'custom_rate': rate,
          'description': 'عضویت در پروژه',
          'created_at': _iso(now.subtract(Duration(days: 200 - e * 10))),
        });
      }
      // افزایش دستمزد یک نفر در پروژهٔ دوم از ۲۰ روز پیش (گذشته دست نمی‌خورد)
      if (e == 3) {
        await AppDatabase.insert('project_contracts', {
          'id': _id('ctr', 900 + e),
          'employee_id': empIds[e],
          'project_id': prjIds[1],
          'wage_type': 'روزمزد',
          'rate': base + 300000,
          'daily_hours': 8,
          'overtime_rate': employees[e]['ot'],
          'effective_from': _iso(now.subtract(const Duration(days: 20))),
          'status': 'فعال',
          'note': 'افزایش دستمزد در همین پروژه',
          'created_at': _iso(now.subtract(const Duration(days: 20))),
        });
        await ActivityLog.add(
          entityType: 'contract',
          entityId: prjIds[1],
          projectId: prjIds[1],
          employeeId: empIds[e],
          action: 'تغییر دستمزد در پروژه',
          before: 'روزمزد — ${PersianUtils.formatMoneyToman(base + 180000)}',
          after: 'روزمزد — ${PersianUtils.formatMoneyToman(base + 300000)} از ${PersianUtils.formatDate(now.subtract(const Duration(days: 20)))}',
          note: 'افزایش دستمزد، بدون تغییر محاسبات گذشته',
        );
      }
    }
  }

  /// ماندهٔ هدف: نفر اول صفر (تصفیه‌شده با یک ماه کامل کارکرد)، نفر دوم
  /// ۶ میلیون تومان مازاد (معادل ۴ روز کاری ۱٫۵ میلیونی) و بقیه بستانکار.
  static Future<void> _balanceDemo(
    List<String> empIds,
    List<String> prjIds,
    List<String> accIds,
    List<Map<String, Object>> employees,
    DateTime now,
  ) async {
    final engine = await AccountingRepository.load();
    final targets = <int, int>{0: 0, 1: -6000000};
    for (var i = 0; i < empIds.length && i < 2; i++) {
      final target = targets[i] ?? 0;
      final balance = engine.employeeAccount(empIds[i]).balance;
      final needed = balance - target;
      if (needed <= 0) continue;
      final name = '${employees[i]['first']} ${employees[i]['last']}';
      final id = _id('paybal', i + 1);
      await AppDatabase.insert('salary_payments', {
        'id': id,
        'employee_id': empIds[i],
        'period_id': null,
        'amount': needed,
        'date': _iso(now),
        'time': _hm(10 * 60),
        'account_id': accIds[i % accIds.length],
        'method': 'واریز',
        'tracking_number': '9${(100000 + i * 137).toString()}',
        'description': i == 0 ? 'تسویهٔ کامل حقوق $name — مانده صفر' : 'علی‌الحساب $name — مازاد دریافتی',
        'created_at': _iso(now),
      });
      await AppDatabase.insert('transactions', {
        'id': _id('txbal', i + 1),
        'type': 'پرداخت',
        'title': 'پرداخت حقوق $name',
        'amount': needed,
        'date': _iso(now),
        'time': _hm(10 * 60),
        'account_id': accIds[i % accIds.length],
        'project_id': null,
        'person_name': name,
        'category': 'حقوق و دستمزد',
        'method': 'واریز',
        'employee_id': empIds[i],
        'source': 'salary',
        'description': 'تسویه بدهی حقوق — هزینه جدید نیست',
        'created_at': _iso(now),
        'updated_at': _iso(now),
      });
      await ActivityLog.add(
        entityType: 'salary',
        entityId: empIds[i],
        employeeId: empIds[i],
        action: i == 0 ? 'تسویهٔ کامل حقوق' : 'پرداخت علی‌الحساب (مازاد)',
        after: '${PersianUtils.formatMoneyToman(needed)} — ${PersianUtils.formatDate(now)}',
      );
    }
  }
}
