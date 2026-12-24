import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mykar/core/utils/list_ordering.dart';

/// فهرست‌ها باید موارد بسته/غیرفعال/تمام‌شده را به انتها ببرند و ترتیب بقیه را
/// دست نزنند؛ و همهٔ فهرست‌های بلند باید جستجو داشته باشند.
void main() {
  group('رتبهٔ پروژه', () {
    test('فعال و در حال برنامه‌ریزی ابتدا، متوقف وسط، تکمیل/لغو انتها', () {
      expect(ListOrdering.projectRank('فعال'), 0);
      expect(ListOrdering.projectRank('در حال برنامه‌ریزی'), 0);
      expect(ListOrdering.projectRank('آماده شروع'), 0);
      expect(ListOrdering.projectRank('متوقف'), 1);
      expect(ListOrdering.projectRank('تکمیل‌شده'), 2);
      expect(ListOrdering.projectRank('لغوشده'), 2);
      expect(ListOrdering.projectRank(null), 0);
    });
  });

  group('رتبهٔ کارمند', () {
    test('فعال ابتدا؛ غیرفعال و پایان همکاری انتها', () {
      expect(ListOrdering.employeeRank('فعال'), 0);
      expect(ListOrdering.employeeRank(null), 0);
      expect(ListOrdering.employeeRank('غیرفعال'), 2);
      expect(ListOrdering.employeeRank('پایان همکاری'), 2);
    });
  });

  group('رتبهٔ ابزار و کالا', () {
    test('اسقاط/ضایعات/مفقود یا موجودی صفر انتهای فهرست', () {
      expect(ListOrdering.toolRank(health: 'سالم', quantity: 3), 0);
      expect(ListOrdering.toolRank(health: 'نیازمند تعمیر', quantity: 1), 0);
      expect(ListOrdering.toolRank(health: 'اسقاط', quantity: 2), 1);
      expect(ListOrdering.toolRank(health: 'ضایعات', quantity: 2), 1);
      expect(ListOrdering.toolRank(health: 'سالم', quantity: 0), 1);
      expect(ListOrdering.inventoryRank(5), 0);
      expect(ListOrdering.inventoryRank(0), 1);
      expect(ListOrdering.inventoryRank(null), 1);
    });
  });

  group('مرتب‌سازی پایدار', () {
    test('موارد بسته به انتها می‌روند و ترتیب داخل هر گروه حفظ می‌شود', () {
      final rows = <Map<String, dynamic>>[
        {'id': 'p1', 'status': 'تکمیل‌شده'},
        {'id': 'p2', 'status': 'فعال'},
        {'id': 'p3', 'status': 'متوقف'},
        {'id': 'p4', 'status': 'فعال'},
        {'id': 'p5', 'status': 'لغوشده'},
        {'id': 'p6', 'status': 'در حال برنامه‌ریزی'},
      ];
      final sorted = ListOrdering.sortByRank(
        rows,
        (r) => ListOrdering.projectRank(r['status'] as String?),
      );
      expect(sorted.map((r) => r['id']).toList(), ['p2', 'p4', 'p6', 'p3', 'p1', 'p5'],
          reason: 'ابتدا جاری‌ها به ترتیب قبلی، بعد متوقف، بعد بسته‌ها');
    });

    test('کارمند غیرفعال همیشه آخر می‌آید', () {
      final rows = <Map<String, dynamic>>[
        {'id': 'e1', 'status': 'پایان همکاری'},
        {'id': 'e2', 'status': 'فعال'},
        {'id': 'e3', 'status': 'غیرفعال'},
        {'id': 'e4', 'status': 'فعال'},
      ];
      final sorted = ListOrdering.sortByRank(
        rows,
        (r) => ListOrdering.employeeRank(r['status'] as String?),
      );
      expect(sorted.map((r) => r['id']).toList(), ['e2', 'e4', 'e1', 'e3']);
    });

    test('کالای بدون موجودی آخر می‌آید', () {
      final rows = <Map<String, dynamic>>[
        {'id': 'i1', 'stock': 0},
        {'id': 'i2', 'stock': 7},
        {'id': 'i3', 'stock': 2},
      ];
      final sorted = ListOrdering.sortByRank(rows, (r) => ListOrdering.inventoryRank(r['stock'] as int?));
      expect(sorted.map((r) => r['id']).toList(), ['i2', 'i3', 'i1']);
    });

    test('فهرست خالی و تک‌عضوی خطا نمی‌دهد', () {
      expect(ListOrdering.sortByRank(const <Map<String, dynamic>>[], (r) => 0), isEmpty);
      expect(ListOrdering.sortByRank([{'id': 'x'}], (r) => 0).single['id'], 'x');
    });
  });

  group('اتصال به صفحه‌ها', () {
    String read(String path) => File(path).readAsStringSync();

    test('چهار فهرست اصلی از مرتب‌سازی مشترک استفاده می‌کنند', () {
      for (final path in [
        'lib/features/projects/projects_screen.dart',
        'lib/features/employees/employees_screen.dart',
        'lib/features/tools/tools_screen.dart',
        'lib/features/warehouse/warehouse_screen.dart',
      ]) {
        final src = read(path);
        expect(src.contains('ListOrdering.sortByRank'), isTrue, reason: '$path → مرتب‌سازی');
        expect(src.contains('Opacity('), isTrue, reason: '$path → خاکستری‌کردن موارد بسته');
      }
    });

    test('جستجو در همهٔ فهرست‌های بلند وجود دارد', () {
      for (final path in [
        'lib/features/projects/projects_screen.dart',
        'lib/features/employees/employees_screen.dart',
        'lib/features/tools/tools_screen.dart',
        'lib/features/warehouse/warehouse_screen.dart',
        'lib/features/documents/documents_screen.dart',
        'lib/features/tasks/tasks_screen.dart',
        'lib/features/finance/transactions_screen.dart',
      ]) {
        final src = read(path);
        expect(src.contains('Icons.search'), isTrue, reason: '$path → آیکون جستجو');
        expect(src.contains('onChanged'), isTrue, reason: '$path → ورودی جستجو');
      }
    });

    test('جستجوی پروژه/کارمند/ابزار فراتر از نام هم می‌گردد', () {
      final projects = read('lib/features/projects/projects_screen.dart');
      expect(projects.contains("p['client_name']"), isTrue);
      expect(projects.contains("p['code']"), isTrue);
      final employees = read('lib/features/employees/employees_screen.dart');
      expect(employees.contains("e['mobile']"), isTrue);
      expect(employees.contains("e['position']"), isTrue);
      final tools = read('lib/features/tools/tools_screen.dart');
      expect(tools.contains("t['serial_number']"), isTrue);
      expect(tools.contains("t['code']"), isTrue);
      final warehouse = read('lib/features/warehouse/warehouse_screen.dart');
      expect(warehouse.contains("i['code']"), isTrue);
    });
  });
}
