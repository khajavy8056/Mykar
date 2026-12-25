import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mykar/core/help/help_content.dart';
import 'package:mykar/core/utils/smart_search.dart';

/// جستجو باید کلمه‌محور باشد، نه حرف‌به‌حرف؛ و تفاوت‌های نوشتاری فارسی/عربی
/// (ی/ي، ک/ك، نیم‌فاصله، اعراب، رقم فارسی) نباید نتیجه را عوض کند.
void main() {
  const projectName = 'مجتمع تجاری و صنعتی نیلوفر';

  group('پیدا کردن کلمه داخل نام بلند', () {
    test('«نیلوفر» پروژهٔ «مجتمع تجاری و صنعتی نیلوفر» را پیدا می‌کند', () {
      expect(SmartSearch.matches(projectName, 'نیلوفر'), isTrue);
    });

    test('چند کلمه با هر ترتیبی', () {
      expect(SmartSearch.matches(projectName, 'تجاری نیلوفر'), isTrue);
      expect(SmartSearch.matches(projectName, 'نیلوفر تجاری'), isTrue);
      expect(SmartSearch.matches(projectName, 'صنعتی مجتمع'), isTrue);
    });

    test('بخشی از کلمه هم پیدا می‌شود', () {
      expect(SmartSearch.matches(projectName, 'نیلو'), isTrue);
      expect(SmartSearch.matches(projectName, 'تجار'), isTrue);
    });

    test('کلمهٔ نامرتبط نتیجه نمی‌دهد', () {
      expect(SmartSearch.matches(projectName, 'نیلوفر یاس'), isFalse);
      expect(SmartSearch.matches(projectName, 'مدرسه'), isFalse);
    });

    test('جستجوی خالی همه را برمی‌گرداند', () {
      expect(SmartSearch.matches(projectName, ''), isTrue);
      expect(SmartSearch.matches(projectName, '   '), isTrue);
    });
  });

  group('یکسان‌سازی نوشتار فارسی', () {
    test('ي عربی و ی فارسی یکی هستند', () {
      expect(SmartSearch.matches('نیلوفر', 'نيلوفر'), isTrue);
      expect(SmartSearch.matches('نيلوفر', 'نیلوفر'), isTrue);
    });

    test('ك عربی و ک فارسی یکی هستند', () {
      expect(SmartSearch.matches('شرکت ساختمانی', 'شركت'), isTrue);
    });

    test('نیم‌فاصله مهم نیست', () {
      expect(SmartSearch.matches('می‌شود', 'میشود'), isTrue);
      expect(SmartSearch.matches('میشود', 'می‌شود'), isTrue);
      expect(SmartSearch.matches('پروژه‌های بزرگ', 'پروژه های'), isTrue);
    });

    test('اعراب و کشیده حذف می‌شوند', () {
      expect(SmartSearch.matches('کَریمـی', 'کریمی'), isTrue);
    });

    test('رقم فارسی و انگلیسی یکی هستند', () {
      expect(SmartSearch.matches('کد ۱۲۳۴۵', '12345'), isTrue);
      expect(SmartSearch.matches('کد 12345', '۱۲۳۴۵'), isTrue);
    });

    test('حروف بزرگ/کوچک انگلیسی مهم نیست', () {
      expect(SmartSearch.matches('Apple iPhone', 'apple'), isTrue);
    });
  });

  group('جستجو در چند فیلد', () {
    test('نام + کارفرما + کد با هم بررسی می‌شوند', () {
      final fields = <Object?>['مجتمع تجاری نیلوفر', 'آقای رضایی', 'P-12', 'تهران', null];
      expect(SmartSearch.anyField(fields, 'نیلوفر'), isTrue);
      expect(SmartSearch.anyField(fields, 'رضایی تهران'), isTrue);
      expect(SmartSearch.anyField(fields, 'p-12'), isTrue);
      expect(SmartSearch.anyField(fields, 'کریمی'), isFalse);
    });

    test('مقدار null خطا نمی‌دهد', () {
      expect(SmartSearch.anyField([null, null], 'x'), isFalse);
      expect(SmartSearch.anyField([null], ''), isTrue);
    });
  });

  group('راهنمای برنامه', () {
    test('جستجوی راهنما کلمه‌محور و بی‌توجه به نیم‌فاصله است', () {
      expect(HelpBook.searchSections('دستمزد شیفت').isNotEmpty, isTrue);
      expect(HelpBook.searchSections('ساعت').isNotEmpty, isTrue);
      // «می‌شود» و «میشود» یک نتیجه دارند
      final a = HelpBook.searchSections('می‌شود').length;
      final b = HelpBook.searchSections('میشود').length;
      expect(a, b);
    });
  });

  group('اتصال به همهٔ جستجوها', () {
    String read(String path) => File(path).readAsStringSync();

    test('همهٔ صفحه‌های جستجو‌دار از SmartSearch استفاده می‌کنند', () {
      for (final path in [
        'lib/features/projects/projects_screen.dart',
        'lib/features/employees/employees_screen.dart',
        'lib/features/tools/tools_screen.dart',
        'lib/features/warehouse/warehouse_screen.dart',
        'lib/features/documents/documents_screen.dart',
        'lib/features/tasks/tasks_screen.dart',
        'lib/features/finance/transactions_screen.dart',
        'lib/features/search/search_screen.dart',
        'lib/features/help/help_screen.dart',
        'lib/features/reports/employee_report_screen.dart',
        'lib/features/attendance/attendance_screen.dart',
        'lib/core/widgets/search_select.dart',
        'lib/core/help/help_content.dart',
      ]) {
        final src = read(path);
        expect(src.contains('SmartSearch'), isTrue, reason: '$path → جستجوی هوشمند');
      }
    });

    test('هیچ صفحه‌ای دیگر جستجوی سادهٔ contains روی متن خام ندارد', () {
      final offenders = <String>[];
      for (final f in Directory('lib').listSync(recursive: true).whereType<File>()) {
        if (!f.path.endsWith('.dart')) continue;
        final src = f.readAsStringSync();
        if (f.path.endsWith('smart_search.dart')) continue;
        // الگوی جستجوی قدیمی: contains(_query) یا contains(q) روی فیلدها
        if (RegExp(r"contains\(_query\)|contains\(q\)|contains\(memberQuery\)|contains\(query\)").hasMatch(src)) {
          offenders.add(f.path);
        }
      }
      expect(offenders, isEmpty, reason: 'این فایل‌ها هنوز جستجوی حرف‌محور دارند:\n${offenders.join('\n')}');
    });
  });
}
