import 'package:flutter/material.dart';

import '../../core/app_info.dart';
import '../../core/database/app_database.dart';
import '../../core/system/external_app.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/persian_utils.dart';
import '../../core/widgets/common_widgets.dart';

/// «درباره ما» و راه‌های ارتباط با توسعه‌دهنده
class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  /// اطلاعات تماس توسعه‌دهنده — با یک ضربه تماس/ایمیل/تلگرام باز می‌شود
  static const List<_Contact> _contacts = [
    _Contact(
      icon: Icons.phone_iphone,
      label: 'همراه اول',
      value: '09157718056',
      display: '۰۹۱۵ ۷۷۱ ۸۰۵۶',
      color: AppColors.primary,
      type: _ContactType.phone,
    ),
    _Contact(
      icon: Icons.phone_android,
      label: 'همراه دوم',
      value: '09373904724',
      display: '۰۹۳۷ ۳۹۰ ۴۷۲۴',
      color: AppColors.secondary,
      type: _ContactType.phone,
    ),
    _Contact(
      icon: Icons.mail_outline,
      label: 'ایمیل',
      value: 'khajavi8056@gmail.com',
      display: 'khajavi8056@gmail.com',
      color: AppColors.accent,
      type: _ContactType.email,
    ),
    _Contact(
      icon: Icons.telegram,
      label: 'تلگرام',
      value: 'khajavi8056',
      display: '@khajavi8056',
      color: Color(0xFF229ED9),
      type: _ContactType.telegram,
    ),
  ];

  Future<void> _open(BuildContext context, _Contact c) async {
    final ok = switch (c.type) {
      _ContactType.phone => await ExternalApp.call(c.value),
      _ContactType.email => await ExternalApp.email(c.value, subject: 'دربارهٔ برنامهٔ کار من'),
      _ContactType.telegram => await ExternalApp.telegram(c.value),
    };
    if (!context.mounted) return;
    if (!ok) {
      showAppSnack(context, 'برنامهٔ مناسب برای باز کردن «${c.label}» روی این گوشی پیدا نشد', isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final muted = AppColors.textMuted(Theme.of(context).brightness);
    final secondary = AppColors.textSecondary(Theme.of(context).brightness);
    return Scaffold(
      appBar: AppBar(title: const Text('درباره ما')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        // ---------- سربرگ برنامه ----------
        GlassCard(
          gradient: AppColors.primaryGradient,
          padding: const EdgeInsets.all(18),
          child: Column(children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.18),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: Colors.white24),
              ),
              child: const Icon(Icons.handyman_rounded, color: Colors.white, size: 34),
            ),
            const SizedBox(height: 10),
            const Text('کار من', style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold)),
            const SizedBox(height: 2),
            Text('مدیریت پروژه، نیرو، ابزار و حساب‌وکتاب',
                style: TextStyle(color: Colors.white.withOpacity(0.9), fontSize: 11.5)),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(color: Colors.white.withOpacity(0.16), borderRadius: BorderRadius.circular(20)),
              child: Text('نسخه ${PersianUtils.toFa(AppInfo.version)}',
                  style: const TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.bold)),
            ),
          ]),
        ),
        const SizedBox(height: 14),

        // ---------- توسعه‌دهنده ----------
        GlassCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Container(
                width: 54,
                height: 54,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  gradient: AppColors.primaryGradient,
                  shape: BoxShape.circle,
                ),
                child: const Text('م', style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('محمد صدیق خجوی',
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 2),
                  Text('طراحی و برنامه‌نویسی اپلیکیشن', style: TextStyle(fontSize: 11, color: secondary)),
                  Text('Mohammad Sedigh Khajavi', style: TextStyle(fontSize: 9.5, color: muted)),
                ]),
              ),
            ]),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.primary.withOpacity(0.10),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Text('برنامه کد نویسی — Mohammad Sedigh Khajavi',
                  style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600)),
            ),
            const SizedBox(height: 12),
            Text(
              'این برنامه برای مدیریت روزمرهٔ کسب‌وکارهای تاسیساتی (پنل خورشیدی، لوله‌کشی و تجهیزات) نوشته شده است: '
              'پروژه‌ها، نیروها، حضور و غیاب، حقوق، ابزار، انبار و حساب‌وکتاب — کاملاً آفلاین و روی گوشی خودتان.',
              style: TextStyle(fontSize: 11, color: secondary, height: 1.6),
            ),
            const SizedBox(height: 10),
            Row(children: [
              const Icon(Icons.favorite, size: 13, color: AppColors.danger),
              const SizedBox(width: 4),
              Expanded(child: Text('ساخته‌شده با علاقه برای کسب‌وکارهای ایرانی', style: TextStyle(fontSize: 10, color: muted))),
            ]),
          ]),
        ),
        const SizedBox(height: 14),

        // ---------- راه‌های ارتباط ----------
        GlassCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Row(children: [
              Icon(Icons.support_agent, size: 18, color: AppColors.primary),
              SizedBox(width: 6),
              Text('راه‌های ارتباط با من', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
            ]),
            const SizedBox(height: 4),
            Text('برای پیشنهاد، گزارش مشکل یا سفارش تغییر، از هر کدام از راه‌های زیر می‌توانید پیام بدهید.',
                style: TextStyle(fontSize: 10.5, color: muted, height: 1.5)),
            const SizedBox(height: 8),
            ..._contacts.map((c) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => _open(context, c),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(
                        color: c.color.withOpacity(0.08),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: c.color.withOpacity(0.25)),
                      ),
                      child: Row(children: [
                        Container(
                          width: 34,
                          height: 34,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(color: c.color.withOpacity(0.15), borderRadius: BorderRadius.circular(11)),
                          child: Icon(c.icon, size: 18, color: c.color),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(c.label, style: TextStyle(fontSize: 10, color: muted)),
                            Text(c.display,
                                style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold),
                                textDirection: c.type == _ContactType.phone ? TextDirection.ltr : null,
                                textAlign: c.type == _ContactType.phone ? TextAlign.right : TextAlign.start),
                          ]),
                        ),
                        Icon(
                          c.type == _ContactType.email
                              ? Icons.send_outlined
                              : (c.type == _ContactType.telegram ? Icons.open_in_new : Icons.call),
                          size: 16,
                          color: c.color,
                        ),
                      ]),
                    ),
                  ),
                )),
            Text('با ضربه روی هر مورد، تماس/ایمیل/تلگرام باز می‌شود.',
                style: TextStyle(fontSize: 10, color: muted)),
          ]),
        ),
        const SizedBox(height: 14),

        // ---------- اطلاعات برنامه ----------
        GlassCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('اطلاعات برنامه', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
            const SizedBox(height: 8),
            _info(context, 'نام برنامه', AppInfo.appName),
            _info(context, 'نسخه', PersianUtils.toFa(AppInfo.version)),
            _info(context, 'نسخهٔ دیتابیس', PersianUtils.toFaNum(AppDatabase.dbVersion)),
            _info(context, 'حالت کار', 'کاملاً آفلاین — داده‌ها روی همین گوشی'),
            _info(context, 'رمزنگاری پشتیبان', 'AES-256 + چک‌سام SHA-256'),
          ]),
        ),
        const SizedBox(height: 24),
        Center(child: Text('© ۱۴۰۴ — همهٔ حقوق محفوظ است', style: TextStyle(fontSize: 10, color: muted))),
        const SizedBox(height: 20),
      ]),
    );
  }

  Widget _info(BuildContext context, String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(children: [
          SizedBox(
            width: 110,
            child: Text(label, style: TextStyle(fontSize: 10.5, color: AppColors.textMuted(Theme.of(context).brightness))),
          ),
          Expanded(child: Text(value, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600))),
        ]),
      );
}

enum _ContactType { phone, email, telegram }

class _Contact {
  final IconData icon;
  final String label;
  final String value;
  final String display;
  final Color color;
  final _ContactType type;
  const _Contact({
    required this.icon,
    required this.label,
    required this.value,
    required this.display,
    required this.color,
    required this.type,
  });
}
