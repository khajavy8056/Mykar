import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

/// راهنمای گام‌به‌گام و ساده برای کاربران غیرمتخصص
class GuideStep {
  final String title;
  final String body;
  const GuideStep(this.title, this.body);
}

class BackupGuide {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final List<GuideStep> steps;
  final String tip;
  const BackupGuide({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.steps,
    required this.tip,
  });
}

/// راهنمای «گوگل درایو» — ساده، مرحله‌به‌مرحله، بدون اصطلاح فنی
const BackupGuide driveGuide = BackupGuide(
  title: 'پشتیبان خودکار روی Google Drive',
  subtitle: 'نسخهٔ پشتیبان را یک‌ضربه به حساب گوگل خودتان بفرستید',
  icon: Icons.add_to_drive,
  color: Color(0xFF1A73E8),
  steps: [
    GuideStep('۱) مطمئن شوید در گوشی وارد حساب گوگل شده‌اید',
        'در تنظیمات گوشی → «حساب‌ها» (Accounts) → اگر ایمیل گوگل شما آنجا نیست، «افزودن حساب» و بعد «Google» را بزنید و ایمیل و رمز خود را وارد کنید.'),
    GuideStep('۲) اپ Google Drive را نصب یا باز کنید',
        'اگر روی گوشی نیست، از Play Store «Google Drive» را نصب کنید. یک‌بار بازش کنید تا آماده شود.'),
    GuideStep('۳) در همین صفحه، مقصد را روی «Google Drive» بگذارید',
        'در بخش «مقصد پشتیبان‌گیری» گزینهٔ Google Drive را انتخاب کنید. از این پس نسخهٔ روزانه ساخته می‌شود و یک نشان «در انتظار ارسال» می‌گیرد.'),
    GuideStep('۴) دکمهٔ «ارسال آخرین نسخه به Google Drive» را بزنید',
        'صفحهٔ اشتراک‌گذاری اندروید باز می‌شود. در لیست اپ‌ها، «Drive» را انتخاب کنید.'),
    GuideStep('۵) در Drive گزینهٔ «آپلود» را تأیید کنید',
        'اگر پرسید کجا ذخیره شود، پوشهٔ «My Drive» را انتخاب کنید. برای مرتب بودن می‌توانید از قبل پوشه‌ای به نام «کار من» بسازید.'),
    GuideStep('۶) (اختیاری) پوشه را در کامپیوتر هم ببینید',
        'در کامپیوتر به drive.google.com بروید، با همان ایمیل وارد شوید و پوشهٔ «کار من» را خواهید دید.'),
  ],
  tip: 'نکتهٔ مهم: گوگل برای آپلود خودکار و بی‌صدا به «اجازهٔ ورود» (OAuth) نیاز دارد. برای اینکه همیشه بدون زحمت انجام شود، '
      'یک‌بار در تنظیمات Drive گزینهٔ «پشتیبان‌گیری خودکار» گوشی را هم روشن کنید؛ یا از مقصد «هاست شخصی» استفاده کنید که آپلود خودکار کامل دارد.',
);

/// راهنمای «هاست/سرور شخصی» با WebDAV
const BackupGuide hostGuide = BackupGuide(
  title: 'پشتیبان خودکار روی هاست شخصی (WebDAV)',
  subtitle: 'کامل‌ترین حالت خودکار — بدون کار روزانه',
  icon: Icons.dns_outlined,
  color: Color(0xFF0EA5E9),
  steps: [
    GuideStep('۱) یک فضا با پشتیبانی WebDAV بگیرید',
        'اگر هاست دارید (مثل cPanel/DirectAdmin)، معمولاً WebDAV آماده است. سرویس‌های ابری ایرانی و خارجی هم فضای WebDAV می‌دهند. '
            'اگر نمی‌دانید، از پشتیبانی هاست بپرسید: «آدرس WebDAV و نام کاربری برای یک پوشهٔ خصوصی می‌خواهم».'),
    GuideStep('۲) آدرس WebDAV را بگیرید',
        'شبیه این است: https://example.com/remote.php/dav/files/username — این آدرس را از پنل هاست یا پشتیبانی بگیرید.'),
    GuideStep('۳) نام کاربری و رمز بسازید',
        'بهتر است یک کاربر مخصوص پشتیبان با رمز قوی بسازید تا رمز اصلی هاست در برنامه ذخیره نشود.'),
    GuideStep('۴) اطلاعات را در همین صفحه وارد کنید',
        'آدرس سرور، نام کاربری، رمز و نام پوشه (مثلاً mykar) را پر کنید و دکمهٔ «ذخیرهٔ تنظیمات» را بزنید.'),
    GuideStep('۵) «تست اتصال» را بزنید',
        'اگر پیام «اتصال برقرار است» آمد، همه‌چیز درست است. اگر خطای ۴۰۱ دیدید یعنی نام کاربری یا رمز اشتباه است؛ '
            'اگر خطای ساخت پوشه دیدید، دسترسی نوشتن پوشه را در هاست فعال کنید.'),
    GuideStep('۶) «آپلود خودکار» را روشن کنید',
        'از این پس هر روز که برنامه باز شود، نسخهٔ تازه ساخته و همان لحظه روی هاست آپلود می‌شود و ۷ نسخهٔ آخر نگه داشته می‌شود.'),
  ],
  tip: 'برای بازگردانی: در همین صفحه دکمهٔ «نمایش نسخه‌های روی سرور» را بزنید، فایل موردنظر را دانلود کنید و '
      'از بخش «بازیابی» همان فایل را انتخاب کنید. همهٔ نسخه‌ها رمزنگاری‌شده هستند.',
);

/// کارت جمع‌شوندهٔ راهنما
class GuideCard extends StatefulWidget {
  final BackupGuide guide;
  const GuideCard({super.key, required this.guide});

  @override
  State<GuideCard> createState() => _GuideCardState();
}

class _GuideCardState extends State<GuideCard> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final g = widget.guide;
    final muted = AppColors.textMuted(Theme.of(context).brightness);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: g.color.withOpacity(0.06),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: g.color.withOpacity(0.22)),
      ),
      child: Column(children: [
        InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => setState(() => _open = !_open),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(children: [
              Container(
                width: 36,
                height: 36,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: g.color.withOpacity(0.15), borderRadius: BorderRadius.circular(11)),
                child: Icon(g.icon, size: 19, color: g.color),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(g.title, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold)),
                  Text(g.subtitle, style: TextStyle(fontSize: 10, color: muted)),
                ]),
              ),
              Icon(_open ? Icons.expand_less : Icons.expand_more, size: 20, color: g.color),
            ]),
          ),
        ),
        if (_open)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Divider(height: 12),
              ...g.steps.map((s) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(s.title, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: g.color)),
                      const SizedBox(height: 2),
                      Text(s.body, style: TextStyle(fontSize: 11, height: 1.7, color: AppColors.textSecondary(Theme.of(context).brightness))),
                    ]),
                  )),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(color: AppColors.warning.withOpacity(0.10), borderRadius: BorderRadius.circular(10)),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Icon(Icons.lightbulb_outline, size: 15, color: AppColors.warning),
                  const SizedBox(width: 6),
                  Expanded(child: Text(g.tip, style: const TextStyle(fontSize: 10.5, height: 1.6))),
                ]),
              ),
            ]),
          ),
      ]),
    );
  }
}
