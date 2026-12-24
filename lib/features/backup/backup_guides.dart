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
    GuideStep('۱) کارت «کلیدهای Google Drive» بالای همین صفحه را باز کنید',
        'همین‌جا سه کادر وجود دارد: Client ID، Client Secret و Refresh Token. کلیدها فقط یک‌بار وارد می‌شوند و روی همین گوشی ذخیره می‌مانند؛ هیچ‌جا ارسال نمی‌شوند.'),
    GuideStep('۲) در Google Cloud Console یک پروژه بسازید و Drive API را روشن کنید',
        'به console.cloud.google.com بروید → New Project → از منوی APIs & Services → Library عبارت «Google Drive API» را جست‌وجو و Enable کنید.'),
    GuideStep('۳) OAuth Client از نوع Desktop بسازید',
        'APIs & Services → Credentials → Create Credentials → OAuth client ID → Application type: Desktop app. '
        'بعد از ساخت، «Client ID» و «Client Secret» را کپی و در کارت کلیدها وارد کنید.'),
    GuideStep('۴) Refresh Token بگیرید (یک‌بار برای همیشه)',
        'در همان صفحهٔ Credentials می‌توانید با ابزار OAuth 2.0 Playground (developers.google.com/oauthplayground) یا اسکریپت ساده، '
        'با scope «https://www.googleapis.com/auth/drive.file» توکن بگیرید و Refresh Token را کپی کنید. راهنمای کامل در کارت «خودکارسازی بی‌صدا + API» پایین صفحه است.'),
    GuideStep('۵) «ذخیرهٔ کلیدها» و بعد «تست اتصال» را بزنید',
        'اگر ایمیل حساب شما نمایش داده شد، کلیدها درست است. اگر خطا داد، همان‌جا دلیلش (کلید اشتباه، دسترسی نداشتن، اینترنت) نوشته می‌شود.'),
    GuideStep('۶) کلید «آپلود خودکار به Drive» را روشن کنید و مقصد را Google Drive بگذارید',
        'از این پس هر روز، اولین باری که برنامه باز شود، نسخهٔ تازه بی‌صدا در Drive ساخته می‌شود؛ بدون هیچ دکمه‌ای.'),
    GuideStep('۷) (اختیاری) پوشهٔ «کار من» بسازید و شناسهٔ آن را وارد کنید',
        'در Drive پوشه‌ای بسازید، آدرس آن را باز کنید؛ بخش آخر آدرس بعد از /folders/ همان شناسهٔ پوشه است. آن را در کادر «شناسهٔ پوشه» بگذارید.'),
  ],
  tip: 'نکته: اگر کلیدها را وارد نکنید، برنامه به‌جای آپلود مستقیم، فایل را به اپ Drive می‌فرستد تا خودتان تأیید کنید. '
      'با وارد کردن کلیدها، آپلود کاملاً بی‌صدا انجام می‌شود؛ روی همین گوشی ذخیره می‌شوند و هر وقت خواستید با دکمهٔ «حذف کلیدها» پاک می‌شوند.',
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
    GuideStep('۴) کارت «کلیدهای هاست شخصی (WebDAV)» را باز کنید و اطلاعات را وارد کنید',
        'همین بالای صفحه، کارت آبی‌رنگ «کلیدهای هاست شخصی» را بزنید تا باز شود؛ آدرس سرور، نام کاربری، رمز و نام پوشه (مثلاً mykar) را پر کنید و «ذخیرهٔ تنظیمات» را بزنید.'),
    GuideStep('۵) «تست اتصال» را بزنید',
        'اگر پیام «اتصال برقرار است» آمد، همه‌چیز درست است. اگر خطای ۴۰۱ دیدید یعنی نام کاربری یا رمز اشتباه است؛ '
            'اگر خطای ساخت پوشه دیدید، دسترسی نوشتن پوشه را در هاست فعال کنید.'),
    GuideStep('۶) کلید «آپلود خودکار و بی‌صدا روی هاست» را روشن کنید',
        'از این پس هر روز که برنامه باز شود، نسخهٔ تازه ساخته و همان لحظه روی هاست آپلود می‌شود و ۷ نسخهٔ آخر نگه داشته می‌شود.'),
  ],
  tip: 'برای بازگردانی: در همین صفحه دکمهٔ «نمایش نسخه‌های روی سرور» را بزنید، فایل موردنظر را دانلود کنید و '
      'از بخش «بازیابی» همان فایل را انتخاب کنید. همهٔ نسخه‌ها رمزنگاری‌شده هستند.',
);

/// راهنمای «خودکارسازی و API» — چطور آدرس/رمز بگیریم و بکاپ بی‌صدا فعال شود
const BackupGuide autoGuide = BackupGuide(
  title: 'خودکارسازی بی‌صدا + گرفتن آدرس و رمز (API)',
  subtitle: 'چطور کلید دسترسی بگیریم و بکاپ بدون دخالت شما انجام شود',
  icon: Icons.api,
  color: Color(0xFF0F9D58),
  steps: [
    GuideStep('۱) «API» چیست و چرا لازم است؟',
        'برای اینکه برنامه بتواند بدون شما فایل را روی فضای ابری بگذارد، باید از سرویس ابری یک «کلید ورود» بگیرد. '
            'در ساده‌ترین حالت، این کلید همان «آدرس + نام کاربری + رمز» است (روش WebDAV).'),
    GuideStep('۲) اگر فضای شما cPanel/DirectAdmin است',
        'وارد پنل هاست شوید → بخش «Files» → «Web Disk» (یا WebDAV). یک حساب بسازید، نام کاربری و رمز بگذارید و '
            'تیک دسترسی خواندن/نوشتن را بزنید. آدرسی شبیه https://example.com/webdav به شما می‌دهد.'),
    GuideStep('۳) اگر Nextcloud/Owncloud دارید',
        'در Nextcloud: آواتار → Settings → Security → «Create new app password». با همان نام کاربری و این رمز، '
            'آدرس WebDAV شما می‌شود: https://your-host/remote.php/dav/files/USERNAME'),
    GuideStep('۴) اگر فضای اختصاصی API دارید (S3/Drive API)',
        'برای سرویس‌های ابری مثل Google Drive باید در Google Cloud Console یک پروژه بسازید، Drive API را فعال کنید و '
            '«OAuth Client ID» بگیرید. این کار کلید و راز (secret) تولید می‌کند که در تنظیمات برنامه وارد می‌شود.'),
    GuideStep('۵) کلید را در برنامه ثبت کنید',
        'در صفحهٔ پشتیبان‌گیری، مقصد را «هاست شخصی (WebDAV)» بگذارید، آدرس/نام کاربری/رمز را وارد کنید و '
            '«ذخیرهٔ تنظیمات» را بزنید. سپس «تست اتصال» را بزنید تا مطمئن شوید کلید درست است.'),
    GuideStep('۶) آپلود خودکار بی‌صدا را روشن کنید',
        'سوییچ «آپلود خودکار روزانه روی هاست» را روشن کنید. از این‌پس هر روز که برنامه باز شود، نسخهٔ تازه '
            'ساخته و همان لحظه آپلود می‌شود؛ نیازی به هیچ دکمه‌ای نیست.'),
    GuideStep('۷) مطمئن شوید اندروید برنامه را نمی‌بندد',
        'برای بی‌صدا بودن کامل، اجازهٔ «معافیت از بهینه‌سازی باتری» لازم است (از همین صفحه یا ابتدای نصب). '
            'در تنظیمات گوشی → Apps → کار من → Battery → «Unrestricted» را انتخاب کنید.'),
    GuideStep('۸) بررسی نتیجه',
        'در «تاریخچهٔ رویدادها» هر بکاپ خودکار با نتیجهٔ ارسال به هاست ثبت می‌شود. اگر خطا دیدید، '
            '«تست اتصال» را بزنید و متن خطا (۴۰۱ = رمز اشتباه، ۴۰۳ = نبود دسترسی نوشتن) را بررسی کنید.'),
  ],
  tip: 'امنیت: رمز فضای ابری را با هیچ‌کس به اشتراک نگذارید و اگر لازم شد، در پنل هاست عوضش کنید. '
      'فایل‌های پشتیبان «کار من» رمزنگاری‌شده (AES-256) هستند و بدون رمز قابل بازیابی نیستند.',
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
