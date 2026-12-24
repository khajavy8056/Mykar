import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import '../../core/help/help_content.dart';
import '../../core/help/help_widgets.dart';
import '../../core/widgets/common_widgets.dart';
import '../accounting/accounting_screen.dart';
import '../backup/backup_screen.dart';
import '../documents/documents_screen.dart';
import '../finance/cheques_screen.dart';
import '../help/help_screen.dart';
import '../notifications/notification_center_screen.dart';
import '../reports/reports_screen.dart';
import '../search/search_screen.dart';
import '../settings/settings_screen.dart';

class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final items = <(IconData, String, String, Color, Widget)>[
      (Icons.calculate, 'حسابداری و تراز', 'دفتر حساب، کارت حساب کارمند، سود و زیان پروژه، سلامت داده', AppColors.secondary, const AccountingScreen()),
      (Icons.notifications_active, 'اعلان‌ها و یادآوری‌ها', 'هشدار سررسید چک، حضور باز، کمبود انبار، تأخیر پروژه', AppColors.warning, const NotificationCenterScreen()),
      (Icons.account_balance_wallet, 'چک‌های دریافتی و صادره', 'سررسید، وصول، برگشت و کمبود موجودی', AppColors.info, const ChequesScreen()),
      (Icons.bar_chart, 'گزارش‌ها', 'مالی، پرسنلی، ابزار و انبار با خروجی PDF/Excel', AppColors.moduleReports, const ReportsScreen()),
      (Icons.search, 'جستجوی سراسری', 'در تمام پروژه‌ها، افراد، ابزار و تراکنش‌ها', AppColors.primaryLight, const GlobalSearchScreen()),
      (Icons.folder, 'اسناد و فایل‌ها', 'قرارداد، فاکتور، رسید و تصاویر', AppColors.secondary, const DocumentsScreen()),
      (Icons.backup, 'پشتیبان‌گیری و بازیابی', 'دیتابیس و فایل‌ها با رمزنگاری', AppColors.accent, const BackupScreen()),
      (Icons.settings, 'تنظیمات', 'تم، امنیت و اطلاعات سیستم', AppColors.primary, const SettingsScreen()),
      (Icons.menu_book, 'راهنما', 'آموزش مرحله‌ای هر قابلیت', AppColors.moduleEmployees, const HelpScreen()),
    ];
    return Scaffold(
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          GradientHeader(
            title: 'بیشتر',
            subtitle: 'گزارش، اسناد، پشتیبان‌گیری و تنظیمات',
            trailing: Row(mainAxisSize: MainAxisSize.min, children: [
              SectionHelpButton(sectionId: 'settings', color: Colors.white),
              IconButton(
                tooltip: 'راهنمای کامل برنامه',
                icon: const Icon(Icons.menu_book, color: Colors.white),
                onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const HelpScreen())),
              ),
            ]),
          ),
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              children: items.map((i) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: GlassCard(
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => i.$5)),
                  child: Row(children: [
                    Container(padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: i.$4.withOpacity(0.12), borderRadius: BorderRadius.circular(14)), child: Icon(i.$1, color: i.$4)),
                    const SizedBox(width: 12),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(i.$2, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                      Text(i.$3, style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
                    ])),
                    const Icon(Icons.chevron_left, size: 18),
                  ]),
                ),
              )).toList(),
            ),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}
