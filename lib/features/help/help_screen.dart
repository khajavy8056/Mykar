import 'package:flutter/material.dart';

import '../../core/app_info.dart';
import '../../core/help/help_content.dart';
import '../../core/help/help_widgets.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/persian_utils.dart';
import '../../core/utils/smart_search.dart';
import '../../core/widgets/common_widgets.dart';
import '../accounting/accounting_screen.dart';
import '../attendance/attendance_screen.dart';
import '../backup/backup_screen.dart';
import '../documents/documents_screen.dart';
import '../employees/employees_screen.dart';
import '../finance/accounts_screen.dart';
import '../finance/transactions_screen.dart';
import '../projects/projects_screen.dart';
import '../reports/payroll_report_screen.dart';
import '../reports/reports_screen.dart';
import '../settings/settings_screen.dart';
import '../tasks/tasks_screen.dart';
import '../tools/tools_screen.dart';
import '../warehouse/warehouse_screen.dart';

/// مرکز راهنمای برنامه — دسته‌بندی‌شده و قابل جستجو.
///
/// این صفحه مکمل نشانگرهای کنار فیلدها است، نه جایگزین آن‌ها: اینجا تصویر
/// کلی هر بخش و ترتیب کار توضیح داده می‌شود و جزئیات هر فیلد در همان فرم.
class HelpScreen extends StatefulWidget {
  const HelpScreen({super.key});

  @override
  State<HelpScreen> createState() => _HelpScreenState();
}

class _HelpScreenState extends State<HelpScreen> {
  final _search = TextEditingController();
  String _query = '';
  String _category = 'همه';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  /// میان‌برهای گام‌به‌گام قدیمی راهنما (حفظ‌شده) — با منطق فعلی هم‌خوان شده‌اند
  static const _quickGuides = <(IconData, String, List<String>)>[
    (Icons.apartment, 'ایجاد پروژه', [
      'بخش «پروژه‌ها» ← «پروژه جدید».',
      'نام، کارفرما، مبلغ قرارداد و پیش‌پرداخت را وارد کنید.',
      'وضعیت و درصد پیشرفت را مشخص و ذخیره کنید.',
      'در جزئیات پروژه، مالی، نیروها، وظایف و اسناد را می‌بینید.',
    ]),
    (Icons.person_add_alt_1, 'افزودن کارمند', [
      'بخش «عملیات» ← «کارکنان» ← «کارمند جدید».',
      'نام، موبایل، تخصص، نوع دستمزد و نرخ را وارد کنید.',
      'تغییر نرخ جدید سوابق گذشته را تغییر نمی‌دهد.',
    ]),
    (Icons.schedule, 'ثبت ورود و خروج', [
      'بخش «حضور و غیاب» ← «ثبت ورود».',
      'اول پروژه، بعد نیرو(ها) و تاریخ را انتخاب کنید.',
      'در پایان کار، خروج را از فهرست «رکوردهای باز» ثبت کنید.',
      'دستمزد اختصاصی همان شیفت را در فرم خروج می‌توانید تغییر دهید.',
    ]),
    (Icons.payments, 'پرداخت به کارمند', [
      'پروندهٔ کارمند ← «واریز حقوق / دستمزد».',
      'مبلغ پیش‌فرض برابر بدهی فعلی است و قابل تغییر است.',
      'پرداخت، بدهی را تسویه می‌کند و هزینهٔ جدید نمی‌سازد.',
      'اضافه‌پرداخت به‌عنوان طلب مجموعه از کارمند ثبت می‌شود.',
    ]),
    (Icons.download, 'ثبت دریافت', [
      'بخش «مالی» ← «ثبت دریافتی».',
      'مرحله اول: مبلغ، دسته و پروژه.',
      'مرحله دوم: حساب، تاریخ، شخص و توضیحات.',
    ]),
    (Icons.upload, 'ثبت هزینه', [
      'بخش «مالی» ← «ثبت هزینه».',
      'همان فرم دو مرحله‌ای است؛ دستهٔ هزینه و حساب پرداخت‌کننده را انتخاب کنید.',
    ]),
    (Icons.content_paste, 'ورود متن رسید بانکی', [
      'در فرم دریافت/هزینه روی کارت «پیست متن رسید بانکی» بزنید.',
      'در اپلیکیشن بانک متن رسید را کپی کنید و بازگردید.',
      'دکمهٔ Paste را بزنید؛ مبلغ، تاریخ، پیگیری و چهار رقم کارت استخراج می‌شود.',
      'این قابلیت آفلاین کار می‌کند و ثبت نهایی فقط با تأیید شماست.',
    ]),
    (Icons.swap_horiz, 'انتقال بین حساب‌ها', [
      'بخش «مالی» ← «انتقال بین حساب‌ها».',
      'حساب مبدأ و مقصد و مبلغ را انتخاب کنید.',
      'این عملیات درآمد یا هزینه محسوب نمی‌شود.',
    ]),
    (Icons.handyman, 'انتقال ابزار', [
      'بخش «عملیات» ← «ابزارها» ← روی ابزار بزنید ← «انتقال».',
      'مبدأ و مقصد را مشخص کنید؛ در تاریخچهٔ ابزار ثبت می‌شود.',
    ]),
    (Icons.warning_amber, 'ثبت خرابی ابزار', [
      'روی ابزار بزنید و «خرابی» را انتخاب کنید.',
      'توضیح و هزینهٔ احتمالی را وارد کنید.',
      'برای تعمیر، «تعمیر» را بزنید تا وضعیت سالم شود.',
    ]),
    (Icons.inventory_2, 'مدیریت انبار', [
      'بخش «انبار» ← «کالای جدید».',
      'روی هر کالا بزنید: خرید، تحویل به پروژه، مصرف، ضایعات.',
      'خرید سند هزینه می‌سازد؛ تحویل به پروژه هزینهٔ جدید ایجاد نمی‌کند.',
    ]),
    (Icons.bar_chart, 'گرفتن گزارش', [
      'بخش «بیشتر» ← «گزارش‌ها».',
      'بازهٔ زمانی و نوع گزارش را انتخاب کنید.',
      'خروجی PDF، CSV و اشتراک‌گذاری در دسترس است.',
    ]),
    (Icons.cloud_upload, 'پشتیبان‌گیری', [
      'بخش «بیشتر» ← «پشتیبان‌گیری».',
      'محل ذخیره (گوشی، Google Drive یا هاست) را تنظیم کنید.',
      '«ایجاد نسخهٔ پشتیبان» را بزنید و رمز را جایی امن نگه دارید.',
    ]),
    (Icons.restore, 'بازیابی اطلاعات', [
      'در صفحهٔ پشتیبان‌گیری، فایل نسخهٔ پشتیبان را انتخاب کنید.',
      'رمز بازیابی را وارد کنید.',
      'ابتدا از وضعیت فعلی نسخهٔ اضطراری ساخته می‌شود، سپس بازیابی انجام می‌شود.',
    ]),
  ];

  List<HelpSection> get _sections {
    final list = HelpBook.searchSections(_query);
    if (_category == 'همه') return list;
    return list.where((s) => s.category == _category).toList();
  }

  List<(IconData, String, List<String>)> get _guides {
    final q = _query.trim();
    if (q.isEmpty) return _quickGuides;
    return _quickGuides
        .where((g) => SmartSearch.matches('${g.$2} ${g.$3.join(' ')}', q))
        .toList();
  }

  Widget? _screenFor(String? routeId) {
    switch (routeId) {
      case 'projects':
        return const ProjectsScreen();
      case 'employees':
        return const EmployeesScreen();
      case 'attendance':
        return const AttendanceScreen();
      case 'wages':
        return const PayrollReportScreen();
      case 'accounting':
        return const AccountingScreen();
      case 'accounts':
        return const AccountsScreen();
      case 'transactions':
        return const TransactionsScreen();
      case 'tools':
        return const ToolsScreen();
      case 'warehouse':
        return const WarehouseScreen();
      case 'tasks':
        return const TasksScreen();
      case 'documents':
        return const DocumentsScreen();
      case 'reports':
        return const ReportsScreen();
      case 'backup':
        return const BackupScreen();
      case 'settings':
        return const SettingsScreen();
      default:
        return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final sections = _sections;
    final guides = _guides;
    final brightness = Theme.of(context).brightness;
    final muted = AppColors.textMuted(brightness);
    return Scaffold(
      appBar: AppBar(
        title: const Text('راهنمای برنامه'),
        actions: const [SectionHelpButton(sectionId: 'dashboard')],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          // ---------- جستجو ----------
          TextField(
            controller: _search,
            textInputAction: TextInputAction.search,
            onChanged: (v) => setState(() => _query = v),
            decoration: InputDecoration(
              hintText: 'جستجو در راهنما… (مثلاً «دستمزد شیفت»)',
              prefixIcon: const Icon(Icons.search, size: 20),
              isDense: true,
              suffixIcon: _query.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'پاک کردن جستجو',
                      icon: const Icon(Icons.close, size: 18),
                      onPressed: () {
                        _search.clear();
                        setState(() => _query = '');
                      },
                    ),
            ),
          ),
          const SizedBox(height: 10),
          // ---------- دسته‌بندی ----------
          SizedBox(
            height: 36,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                for (final c in ['همه', ...HelpBook.categories])
                  Padding(
                    padding: const EdgeInsets.only(left: 6),
                    child: ChoiceChip(
                      label: Text(c, style: const TextStyle(fontSize: 11.5)),
                      selected: _category == c,
                      onSelected: (_) => setState(() => _category = c),
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          const GlassCard(
            padding: EdgeInsets.all(12),
            child: Row(children: [
              Icon(Icons.touch_app_outlined, size: 18, color: AppColors.secondary),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'هر جا این نشانگر را دیدید، با یک لمس راهنمای همان فیلد را ببینید. '
                  'راهنمای هر بخش هم از همین دکمهٔ کتاب در نوار بالای صفحه باز می‌شود.',
                  style: TextStyle(fontSize: 11, height: 1.7),
                ),
              ),
            ]),
          ),
          const SizedBox(height: 16),
          Text('راهنمای بخش‌ها', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: muted)),
          const SizedBox(height: 8),
          if (sections.isEmpty)
            const GlassCard(
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: 10),
                child: Text('موضوعی با این عبارت پیدا نشد. عبارت کوتاه‌تری امتحان کنید.', style: TextStyle(fontSize: 12)),
              ),
            ),
          for (final s in sections) _SectionCard(section: s, screen: _screenFor(s.routeId)),
          if (guides.isNotEmpty) ...[
            const SizedBox(height: 18),
            Text('راهنمای گام‌به‌گام', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: muted)),
            const SizedBox(height: 8),
            for (final g in guides) _GuideCard(icon: g.$1, title: g.$2, steps: g.$3),
          ],
          const SizedBox(height: 18),
          Center(
            child: Text(
              'راهنماها با منطق فعلی برنامه هم‌خوان هستند — نسخهٔ ${PersianUtils.toFa(AppInfo.version)}',
              style: TextStyle(fontSize: 10.5, color: muted),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.section, this.screen});

  final HelpSection section;
  final Widget? screen;

  @override
  Widget build(BuildContext context) {
    final muted = AppColors.textMuted(Theme.of(context).brightness);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: GlassCard(
        padding: EdgeInsets.zero,
        child: ExpansionTile(
          key: PageStorageKey<String>('help-${section.id}'),
          leading: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(color: AppColors.primary.withOpacity(0.10), borderRadius: BorderRadius.circular(10)),
            child: Icon(section.icon, color: AppColors.primary, size: 20),
          ),
          title: Text(section.title, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
          subtitle: Text(section.category, style: TextStyle(fontSize: 10.5, color: muted)),
          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          expandedAlignment: Alignment.topRight,
          children: [
            _paragraph(section.purpose, bold: false),
            if (section.abilities.isNotEmpty) _bulletBlock('چه کاری می‌توانید بکنید', section.abilities, Icons.check_circle_outline, AppColors.success),
            if (section.steps.isNotEmpty) _bulletBlock('ترتیب درست کار', section.steps, Icons.format_list_numbered, AppColors.secondary),
            if (section.notes.isNotEmpty) _bulletBlock('نکات مهم', section.notes, Icons.warning_amber_rounded, AppColors.warning),
            if (section.effect != null) _bulletBlock('اثر روی بخش‌های دیگر', [section.effect!], Icons.sync_alt, AppColors.primary),
            if (screen != null) ...[
              const SizedBox(height: 6),
              Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton.icon(
                  onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => screen!)),
                  icon: const Icon(Icons.open_in_new, size: 16),
                  label: const Text('رفتن به این بخش', style: TextStyle(fontSize: 11.5)),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _paragraph(String text, {bool bold = false}) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(text, style: TextStyle(fontSize: 12, height: 1.75, fontWeight: bold ? FontWeight.bold : FontWeight.normal)),
      );

  Widget _bulletBlock(String title, List<String> items, IconData icon, Color color) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 5),
          Text(title, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: color)),
        ]),
        const SizedBox(height: 4),
        for (final i in items)
          Padding(
            padding: const EdgeInsets.only(bottom: 3, right: 4),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Padding(
                padding: const EdgeInsets.only(top: 6, left: 6),
                child: Container(width: 4, height: 4, decoration: BoxDecoration(color: color.withOpacity(0.8), shape: BoxShape.circle)),
              ),
              Expanded(child: Text(i, style: const TextStyle(fontSize: 11.5, height: 1.7))),
            ]),
          ),
      ]),
    );
  }
}

class _GuideCard extends StatelessWidget {
  const _GuideCard({required this.icon, required this.title, required this.steps});

  final IconData icon;
  final String title;
  final List<String> steps;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: GlassCard(
        padding: EdgeInsets.zero,
        child: ExpansionTile(
          leading: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(color: AppColors.secondary.withOpacity(0.10), borderRadius: BorderRadius.circular(10)),
            child: Icon(icon, color: AppColors.secondary, size: 20),
          ),
          title: Text(title, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          expandedAlignment: Alignment.topRight,
          children: steps.asMap().entries.map((e) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Container(
                    margin: const EdgeInsets.only(top: 2, left: 8),
                    width: 20,
                    height: 20,
                    decoration: BoxDecoration(color: AppColors.secondary.withOpacity(0.15), shape: BoxShape.circle),
                    child: Center(
                      child: Text(
                        PersianUtils.toFaNum(e.key + 1),
                        style: const TextStyle(fontSize: 10, color: AppColors.secondary, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                  Expanded(child: Text(e.value, style: const TextStyle(fontSize: 12, height: 1.7))),
                ]),
              )).toList(),
        ),
      ),
    );
  }
}
