import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/common_widgets.dart';

class HelpScreen extends StatelessWidget {
  const HelpScreen({super.key});

  static const _topics = <(IconData, String, List<String>)>[
    (Icons.apartment, 'ایجاد پروژه', [
      'به بخش «پروژه‌ها» بروید و دکمه «پروژه جدید» را بزنید.',
      'نام، کد، کارفرما، مبلغ قرارداد و پیش‌پرداخت را وارد کنید.',
      'وضعیت و درصد پیشرفت را مشخص و ذخیره کنید.',
      'در صفحه جزئیات می‌توانید مالی، نیروها و وظایف را ببینید.',
    ]),
    (Icons.person_add, 'افزودن کارمند', [
      'بخش «عملیات» ← «کارکنان» ← «کارمند جدید».',
      'نام، موبایل، تخصص و نوع دستمزد را انتخاب کنید.',
      'نرخ دستمزد را وارد کنید؛ تغییر نرخ بعدی سوابق قبلی را تغییر نمی‌دهد.',
    ]),
    (Icons.schedule, 'ثبت ورود و خروج', [
      'بخش «حضور و غیاب» ← «ثبت ورود/خروج».',
      'کارمند و پروژه را انتخاب کنید.',
      'ساعت ورود و خروج را بزنید؛ مدت استراحت و اضافه‌کاری را تنظیم کنید.',
      'اگر بازه هم‌پوشانی داشته باشد برنامه هشدار می‌دهد.',
    ]),
    (Icons.payments, 'محاسبه حقوق', [
      'بخش «حقوق و دستمزد» را باز کنید.',
      'سیستم کارکرد تأییدشده × نرخ معتبر را محاسبه می‌کند.',
      'با لمس هر کارمند، پرداخت جزئی یا کامل ثبت کنید.',
      'مانده مثبت یعنی بدهی مجموعه به کارمند؛ منفی یعنی اضافه‌پرداخت.',
    ]),
    (Icons.download, 'ثبت دریافت', [
      'بخش «مالی» ← «ثبت دریافتی».',
      'مرحله اول مبلغ، دسته و پروژه؛ مرحله دوم حساب، پیگیری و توضیحات.',
    ]),
    (Icons.upload, 'ثبت هزینه', [
      'بخش «مالی» ← «ثبت هزینه».',
      'همان فرم دو مرحله‌ای؛ دسته‌بندی هزینه را انتخاب کنید.',
    ]),
    (Icons.content_paste, 'ورود متن رسید بانکی', [
      'در فرم دریافت/هزینه روی کارت «پیست متن رسید بانکی» بزنید.',
      'در اپلیکیشن بانک متن رسید را کپی کنید و بازگردید.',
      'دکمه Paste را بزنید؛ مبلغ، تاریخ، پیگیری و کارت‌ها استخراج می‌شوند.',
      'حساب‌های شما با چهار رقم پایانی شناسایی می‌شوند.',
      'اطلاعات را بررسی و سپس تأیید کنید — ثبت نهایی فقط با تأیید شماست.',
    ]),
    (Icons.swap_horiz, 'انتقال بین حساب‌ها', [
      'بخش «مالی» ← «انتقال بین حساب‌ها».',
      'حساب مبدأ و مقصد و مبلغ را انتخاب کنید.',
      'این عملیات درآمد یا هزینه محسوب نمی‌شود.',
    ]),
    (Icons.handyman, 'انتقال ابزار', [
      'بخش «عملیات» ← «ابزارها» ← روی ابزار بزنید ← «انتقال».',
      'مبدأ و مقصد را مشخص کنید؛ در تاریخچه ابزار ثبت می‌شود.',
    ]),
    (Icons.warning_amber, 'ثبت خرابی', [
      'روی ابزار بزنید و «خرابی» را انتخاب کنید.',
      'توضیح و هزینه احتمالی را وارد کنید.',
      'برای تعمیر، «تعمیر» را بزنید تا وضعیت سالم شود.',
    ]),
    (Icons.inventory_2, 'مدیریت انبار', [
      'بخش «انبار» ← «کالای جدید».',
      'روی هر کالا بزنید: خرید، تحویل به پروژه، مصرف، ضایعات.',
      'خرید سند هزینه می‌سازد؛ تحویل به پروژه هزینه جدید ایجاد نمی‌کند.',
    ]),
    (Icons.bar_chart, 'گرفتن گزارش', [
      'بخش «بیشتر» ← «گزارش‌ها».',
      'بازه زمانی و نوع گزارش را انتخاب کنید.',
      'خروجی PDF، CSV و اشتراک‌گذاری در دسترس است.',
    ]),
    (Icons.backup, 'پشتیبان‌گیری', [
      'بخش «بیشتر» ← «پشتیبان‌گیری».',
      '«ایجاد نسخه پشتیبان» را بزنید؛ دیتابیس و فایل‌ها در یک آرشیو رمزنگاری‌شده ذخیره می‌شوند.',
      'با دکمه اشتراک‌گذاری می‌توانید فایل را به Google Drive یا سرور منتقل کنید.',
    ]),
    (Icons.restore, 'بازیابی اطلاعات', [
      'در صفحه پشتیبان‌گیری، کنار نسخه مورد نظر «بازیابی» را بزنید.',
      'رمز بازیابی را وارد کنید.',
      'ابتدا از اطلاعات فعلی نسخه اضطراری ساخته می‌شود، سپس بازیابی اتمیک انجام می‌شود.',
    ]),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('راهنمای برنامه')),
      body: ListView(padding: const EdgeInsets.all(16), children: _topics.map((t) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: GlassCard(
          padding: EdgeInsets.zero,
          child: ExpansionTile(
            leading: Container(padding: const EdgeInsets.all(8), decoration: BoxDecoration(color: AppColors.primary.withOpacity(0.08), borderRadius: BorderRadius.circular(10)), child: Icon(t.$1, color: AppColors.primary, size: 20)),
            title: Text(t.$2, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
            children: t.$3.asMap().entries.map((e) => Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Container(margin: const EdgeInsets.only(top: 4, left: 8), width: 20, height: 20, decoration: BoxDecoration(color: AppColors.secondary.withOpacity(0.15), shape: BoxShape.circle), child: Center(child: Text('${e.key + 1}', style: const TextStyle(fontSize: 10, color: AppColors.secondary, fontWeight: FontWeight.bold)))),
                Expanded(child: Text(e.value, style: const TextStyle(fontSize: 12, height: 1.6))),
              ]),
            )).toList(),
          ),
        ),
      )).toList()),
    );
  }
}
