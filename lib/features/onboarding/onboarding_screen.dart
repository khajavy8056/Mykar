import '../../core/utils/money_input.dart';
import '../../core/utils/error_text.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/app_info.dart';
import '../../core/database/app_database.dart';
import '../../core/demo/demo_session.dart';
import '../../core/media/photo_service.dart';
import '../../core/providers.dart';
import '../../core/settings/app_settings.dart';
import '../../core/settings/startup_permissions.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/decor.dart';
import '../../core/utils/persian_utils.dart';
import '../../core/widgets/common_widgets.dart';

/// مدت نمایش نوار پیشرفت آماده‌سازی (کاملاً نمایشی؛ داده‌ها همان لحظه ذخیره می‌شوند)
/// برای کوتاه‌تر کردن مراسم، فقط همین مقدار را تغییر دهید.
const Duration kSetupProgressDuration = Duration(minutes: 5);

/// راه‌اندازی اولیه (شبیه تنظیمات گوشی تازه)
class OnboardingScreen extends StatefulWidget {
  final VoidCallback onFinished;
  const OnboardingScreen({super.key, required this.onFinished});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  // -1 = صفحه شروع، 0..4 = گام‌ها، 5 = آماده‌سازی
  int _step = -1;

  final _owner = TextEditingController();
  final _company = TextEditingController();
  final _hours = TextEditingController(text: '8');
  final _overtime = TextEditingController();
  final _pin = TextEditingController();
  final _pin2 = TextEditingController();

  String _currency = 'تومان';
  String? _photo;
  String _lockMode = 'none'; // none | pin
  final List<Map<String, String>> _accounts = [];
  bool _busy = false;
  String? _error;

  double _progress = 0;
  String _stage = 'آماده‌سازی فضای کاری';
  Timer? _progressTimer;

  static const _stepTitles = ['نام و شرکت', 'تصویر پروفایل', 'حساب‌های بانکی', 'قفل ورود', 'تنظیمات کاری'];

  @override
  void dispose() {
    _progressTimer?.cancel();
    _owner.dispose();
    _company.dispose();
    _hours.dispose();
    _overtime.dispose();
    _pin.dispose();
    _pin2.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // صفحه شروع
  // ---------------------------------------------------------------------------
  Widget _startPage() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      decoration: const BoxDecoration(gradient: AppColors.headerGradient),
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 40, 24, 24),
          children: [
            Center(
              child: Container(
                width: 112,
                height: 112,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(30),
                  boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.28), blurRadius: 26, offset: const Offset(0, 12))],
                ),
                clipBehavior: Clip.antiAlias,
                child: Image.asset('assets/branding/app_icon.png', fit: BoxFit.cover,
                    errorBuilder: (c, e, s) => Container(
                          decoration: const BoxDecoration(gradient: AppColors.primaryGradient),
                          child: const Icon(Icons.handyman_rounded, color: Colors.white, size: 52),
                        )),
              ),
            ),
            const SizedBox(height: 22),
            const Text('کار من', textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.bold)),
            const SizedBox(height: 6),
            const Text('پروژه، نیرو، ابزار، پیامک بانکی و حساب‌وکتاب — همه در یک برنامه',
                textAlign: TextAlign.center, style: TextStyle(color: Colors.white70, fontSize: 12.5, height: 1.7)),
            const SizedBox(height: 34),
            SizedBox(
              height: 56,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(backgroundColor: Colors.white, foregroundColor: AppColors.primary),
                onPressed: () => setState(() => _step = 0),
                icon: const Icon(Icons.rocket_launch_rounded),
                label: const Text('شروع راه‌اندازی', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 46,
              child: TextButton.icon(
                onPressed: _busy ? null : _startDemo,
                icon: const Icon(Icons.play_circle_outline, color: Colors.white70, size: 18),
                label: Text(_busy ? 'در حال آماده‌سازی…' : 'پیش‌نمایش با داده‌های نمونه',
                    style: const TextStyle(color: Colors.white70, fontSize: 12.5)),
              ),
            ),
            Center(
              child: Text(
                'داده‌های نمونه بعداً با یک دکمه از «تنظیمات → پشتیبان‌گیری» پاک می‌شوند.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white.withOpacity(0.55), fontSize: 10.5),
              ),
            ),
            const SizedBox(height: 28),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.12),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Colors.white.withOpacity(0.18)),
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('پیش‌نمایش مراحل', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12.5)),
                const SizedBox(height: 10),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (var i = 0; i < _stepTitles.length; i++)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(color: Colors.white.withOpacity(0.16), borderRadius: BorderRadius.circular(30)),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Text('${PersianUtils.toFaNum(i + 1)}.', style: const TextStyle(color: Colors.white70, fontSize: 10)),
                        const SizedBox(width: 4),
                        Text(_stepTitles[i], style: const TextStyle(color: Colors.white, fontSize: 10.5)),
                      ]),
                    ),
                ]),
                const SizedBox(height: 10),
                Text(
                  'در پایان، اطلاعات در پایگاه دادهٔ داخلی ثبت می‌شود و برنامه آمادهٔ استفاده است. هیچ اطلاعاتی به سرور فرستاده نمی‌شود.',
                  style: TextStyle(color: Colors.white.withOpacity(0.7), fontSize: 10, height: 1.7),
                ),
              ]),
            ),
            const SizedBox(height: 10),
            Text('نسخه ${PersianUtils.toFa(AppInfo.version)}',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white.withOpacity(0.5), fontSize: 10)),
            if (isDark) const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  Future<void> _startDemo() async {
    setState(() => _busy = true);
    try {
      // پیش‌نمایش در دیتابیس مستقل خودش اجرا می‌شود؛ اطلاعات واقعی کاربر دست نمی‌خورد
      await DemoSession.enter();
      resetDataCaches(context);
      await AppSettings.set(AppSettings.onboardingDone, '1');
      await AppSettings.load(force: true);
      if (!mounted) return;
      widget.onFinished();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = friendlyError(e);
      });
    }
  }

  // ---------------------------------------------------------------------------
  // گام‌ها
  // ---------------------------------------------------------------------------
  Widget _stepBody() {
    switch (_step) {
      case 0:
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _hint('اسم خودتان و اگر شرکتی دارید نام شرکت را بنویسید. این نام بالای داشبورد سلام می‌دهد.'),
          TextField(controller: _owner, textInputAction: TextInputAction.next,
              decoration: const InputDecoration(labelText: 'نام و نام خانوادگی مدیر', prefixIcon: Icon(Icons.person_outline))),
          const SizedBox(height: 12),
          TextField(controller: _company,
              decoration: const InputDecoration(labelText: 'نام شرکت / کارگاه (اختیاری)', prefixIcon: Icon(Icons.business_outlined))),
        ]);
      case 1:
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _hint('عکس خودتان را از گالری یا با دوربین بگیرید. اگر نخواستید، این مرحله را رد کنید.'),
          Center(
            child: GestureDetector(
              onTap: _pickPhoto,
              child: EmployeeAvatar(assetKey: _photo, name: _owner.text.isEmpty ? 'مدیر' : _owner.text, size: 104),
            ),
          ),
          const SizedBox(height: 14),
          Row(children: [
            Expanded(child: _action(Icons.photo_library_outlined, 'گالری', _pickPhoto)),
            const SizedBox(width: 10),
            Expanded(child: _action(Icons.photo_camera_outlined, 'دوربین', _pickPhoto)),
            if (_photo != null) ...[
              const SizedBox(width: 10),
              Expanded(child: _action(Icons.delete_outline, 'حذف', () async {
                await PhotoService.deleteKey(_photo);
                setState(() => _photo = null);
              }, danger: true)),
            ],
          ]),
        ]);
      case 2:
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _hint('حساب‌های بانکی و صندوق را وارد کنید تا موجودی اولیه درست محاسبه شود. اگر فعلاً نمی‌خواهید، رد کنید؛ بعداً در بخش مالی اضافه می‌شود.'),
          if (_accounts.isEmpty)
            GlassCard(
              padding: const EdgeInsets.all(14),
              child: Row(children: [
                const Icon(Icons.info_outline, color: AppColors.info, size: 18),
                const SizedBox(width: 8),
                Expanded(child: Text('حسابی اضافه نشده است.', style: TextStyle(fontSize: 11.5, color: AppColors.textMuted(Theme.of(context).brightness)))),
              ]),
            ),
          for (final acc in _accounts)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: GlassCard(
                padding: const EdgeInsets.all(12),
                child: Row(children: [
                  const Icon(Icons.account_balance, color: AppColors.primary, size: 20),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${acc['bank']} — ${acc['title']}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5)),
                      Text('کارت ${acc['card'] ?? '-'} • موجودی ${PersianUtils.formatMoneyToman(int.tryParse(acc['balance'] ?? '0') ?? 0)}',
                          style: const TextStyle(fontSize: 10.5)),
                    ]),
                  ),
                  IconButton(
                    onPressed: () => setState(() => _accounts.remove(acc)),
                    icon: const Icon(Icons.close, size: 16, color: AppColors.danger),
                  ),
                ]),
              ),
            ),
          const SizedBox(height: 6),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: OutlinedButton.icon(onPressed: _addAccount, icon: const Icon(Icons.add), label: const Text('افزودن حساب بانکی')),
          ),
        ]);
      case 3:
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _hint('برای ورود به برنامه یک کد ۴ رقمی بگذارید. اگر گوشی اثر انگشت داشته باشد، اول اثر انگشت امتحان می‌شود.'),
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'none', label: Text('بدون قفل'), icon: Icon(Icons.lock_open)),
              ButtonSegment(value: 'pin', label: Text('کد PIN'), icon: Icon(Icons.password)),
            ],
            selected: {_lockMode},
            onSelectionChanged: (v) => setState(() => _lockMode = v.first),
          ),
          if (_lockMode == 'pin') ...[
            const SizedBox(height: 14),
            TextField(controller: _pin, keyboardType: TextInputType.number, obscureText: true, maxLength: 4,
                decoration: const InputDecoration(labelText: 'کد ۴ رقمی')),
            TextField(controller: _pin2, keyboardType: TextInputType.number, obscureText: true, maxLength: 4,
                decoration: const InputDecoration(labelText: 'تکرار کد')),
          ],
        ]);
      case 4:
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _hint('این مقادیر پیش‌فرض محاسبه حقوق و اضافه‌کاری هستند و بعداً در تنظیمات قابل تغییرند.'),
          Row(children: [
            Expanded(
              child: TextField(controller: _hours, keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'ساعت کاری روزانه')),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: DropdownButtonFormField<String>(
                value: _currency,
                decoration: const InputDecoration(labelText: 'واحد پول'),
                items: const ['تومان', 'ریال'].map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
                onChanged: (v) => setState(() => _currency = v ?? _currency),
              ),
            ),
          ]),
          const SizedBox(height: 12),
          TextField(controller: _overtime, keyboardType: TextInputType.number, inputFormatters: const [MoneyInputFormatter()],
              decoration: const InputDecoration(labelText: 'نرخ پیش‌فرض هر ساعت اضافه‌کاری (اختیاری)')),
        ]);
      default:
        return _preparingBody();
    }
  }

  Widget _preparingBody() {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Center(
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: const BoxDecoration(gradient: AppColors.primaryGradient, shape: BoxShape.circle),
          child: const Icon(Icons.auto_awesome, color: Colors.white, size: 32),
        ),
      ),
      const SizedBox(height: 18),
      Text(_stage, textAlign: TextAlign.center, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
      const SizedBox(height: 12),
      ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: LinearProgressIndicator(value: _progress, minHeight: 14, backgroundColor: Colors.black12),
      ),
      const SizedBox(height: 8),
      Align(
        alignment: Alignment.centerLeft,
        child: Text('${PersianUtils.toFaNum((_progress * 100).round())}٪', style: const TextStyle(fontSize: 11)),
      ),
      const SizedBox(height: 18),
      ..._stages.map((s) {
        final done = _progress >= s.threshold;
        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(children: [
            Icon(done ? Icons.check_circle : Icons.radio_button_unchecked,
                size: 16, color: done ? AppColors.success : AppColors.textMuted(Theme.of(context).brightness)),
            const SizedBox(width: 8),
            Expanded(child: Text(s.label, style: TextStyle(fontSize: 11.5, color: done ? null : AppColors.textMuted(Theme.of(context).brightness)))),
          ]),
        );
      }),
    ]);
  }

  static const List<({double threshold, String label})> _stages = [
    (threshold: 0.18, label: 'ساخت ساختار پایگاه دادهٔ داخلی'),
    (threshold: 0.36, label: 'ثبت پروفایل مدیر و تصویر'),
    (threshold: 0.55, label: 'افتتاح حساب‌ها و موجودی اولیه'),
    (threshold: 0.72, label: 'تنظیم ساعت کاری، واحد پول و نرخ اضافه‌کاری'),
    (threshold: 0.88, label: 'فعال‌سازی قفل ورود و امنیت'),
    (threshold: 1.0, label: 'آماده‌سازی داشبورد و اعلان‌ها'),
  ];

  // ---------------------------------------------------------------------------
  // اجزای کمکی
  // ---------------------------------------------------------------------------
  Widget _hint(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Text(text, style: TextStyle(fontSize: 11.5, height: 1.8, color: AppColors.textMuted(Theme.of(context).brightness))),
      );

  Widget _action(IconData icon, String label, VoidCallback onTap, {bool danger = false}) {
    return SizedBox(
      height: 46,
      child: OutlinedButton.icon(
        onPressed: onTap,
        icon: Icon(icon, size: 17, color: danger ? AppColors.danger : null),
        label: Text(label, style: TextStyle(fontSize: 12, color: danger ? AppColors.danger : null)),
      ),
    );
  }

  Future<void> _pickPhoto() async {
    final choice = await showPhotoSourceSheet(context, title: 'تصویر پروفایل مدیر', allowRemove: false);
    if (!mounted || choice == null) return;
    if (choice == 'gallery' || choice == 'camera') {
      final key = await PhotoService.pick(folder: 'owner', fromCamera: choice == 'camera', maxWidth: 900);
      if (!mounted) return;
      if (key == null) {
        showAppSnack(context, 'تصویری انتخاب نشد', isError: true);
        return;
      }
      setState(() => _photo = key);
    }
  }

  Future<void> _addAccount() async {
    final bank = TextEditingController();
    final title = TextEditingController();
    final card = TextEditingController();
    final balance = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('حساب بانکی جدید'),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: bank, decoration: const InputDecoration(labelText: 'نام بانک')),
            TextField(controller: title, decoration: const InputDecoration(labelText: 'عنوان حساب (مثلاً جاری شرکت)')),
            TextField(controller: card, keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'شماره کارت / حساب')),
            TextField(controller: balance, keyboardType: TextInputType.number, inputFormatters: const [MoneyInputFormatter()],
                decoration: const InputDecoration(labelText: 'موجودی فعلی (اختیاری)')),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('انصراف')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('افزودن')),
        ],
      ),
    );
    if (ok == true && bank.text.trim().isNotEmpty) {
      setState(() {
        _accounts.add({
          'bank': bank.text.trim(),
          'title': title.text.trim().isEmpty ? 'حساب اصلی' : title.text.trim(),
          'card': card.text.trim(),
          'balance': '${parseMoney(balance.text)}',
        });
      });
    }
  }

  void _next() {
    if (_step == 0 && _owner.text.trim().isEmpty && _company.text.trim().isEmpty) {
      showAppSnack(context, 'نام خودتان یا شرکت را بنویسید', isError: true);
      return;
    }
    if (_step == 3 && _lockMode == 'pin') {
      if (_pin.text.trim().length != 4 || _pin.text.trim() != _pin2.text.trim()) {
        showAppSnack(context, 'کد ۴ رقمی را در هر دو فیلد یکسان وارد کنید', isError: true);
        return;
      }
    }
    if (_step == 4) {
      _startPreparation();
      return;
    }
    setState(() {
      _step += 1;
      _error = null;
    });
  }

  void _back() {
    if (_step <= 0) {
      setState(() => _step = -1);
      return;
    }
    if (_step == 5) return; // در حال آماده‌سازی
    setState(() => _step -= 1);
  }

  // ---------------------------------------------------------------------------
  // ذخیره‌سازی + نوار پیشرفت
  // ---------------------------------------------------------------------------
  Future<void> _startPreparation() async {
    setState(() {
      _step = 5;
      _progress = 0;
      _stage = _stages.first.label;
      _error = null;
    });
    try {
      await _persistAll();
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = friendlyError(e, action: 'ثبت اطلاعات'));
      return;
    }
    final total = kSetupProgressDuration.inMilliseconds;
    const tick = 120;
    _progressTimer?.cancel();
    _progressTimer = Timer.periodic(const Duration(milliseconds: tick), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      setState(() {
        _progress = (_progress + tick / total).clamp(0.0, 1.0);
        for (final s in _stages) {
          if (_progress >= s.threshold) _stage = s.label;
        }
      });
      if (_progress >= 1.0) {
        t.cancel();
        _welcome();
      }
    });
  }

  Future<void> _persistAll() async {
    final now = DateTime.now().toIso8601String();
    await AppDatabase.database; // ساخت/ارتقای دیتابیس

    // مدیر و تنظیمات پایه
    await AppSettings.set(AppSettings.ownerName, _owner.text.trim());
    await AppSettings.set(AppSettings.companyName, _company.text.trim());
    await AppSettings.set(AppSettings.ownerPhoto, _photo ?? '');
    await AppSettings.set(AppSettings.currency, _currency);
    await AppSettings.set(AppSettings.workHours, '${int.tryParse(_hours.text.trim()) ?? 8}');
    await AppSettings.set(
        AppSettings.overtimeRateDefault, '${parseMoney(_overtime.text)}');

    // حساب‌های بانکی
    for (final acc in _accounts) {
      final card = (acc['card'] ?? '').replaceAll(RegExp(r'\D'), '');
      await AppDatabase.insert('accounts', {
        'id': uid('acc'),
        'bank_name': acc['bank'],
        'title': acc['title'],
        'account_number': card,
        'card_number': card,
        'sheba': '',
        'owner_name': _owner.text.trim(),
        'last4': card.length >= 4 ? card.substring(card.length - 4) : card,
        'initial_balance': int.tryParse(acc['balance'] ?? '0') ?? 0,
        'created_at': now,
        'updated_at': now,
      });
    }

    // قفل ورود
    final prefs = await SharedPreferences.getInstance();
    if (_lockMode == 'pin') {
      await prefs.setBool('pin_enabled', true);
      await prefs.setString('app_pin', _pin.text.trim());
    } else {
      await prefs.setBool('pin_enabled', false);
      await prefs.remove('app_pin');
    }

    // نام برنامه/شرکت در تنظیمات نمایشی
    if (_company.text.trim().isNotEmpty) {
      await AppSettings.set('company_name', _company.text.trim());
    }
    // پایان راه‌اندازی (اگر برنامه بسته شد، دفعه بعد وارد برنامه می‌شود)
    await AppSettings.set(AppSettings.onboardingDone, '1');
    await AppSettings.load(force: true);
  }

  Future<void> _welcome() async {
    final name = _owner.text.trim();
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (c) => AlertDialog(
        icon: Container(
          padding: const EdgeInsets.all(14),
          decoration: const BoxDecoration(gradient: AppColors.primaryGradient, shape: BoxShape.circle),
          child: const Icon(Icons.celebration_rounded, color: Colors.white, size: 30),
        ),
        title: Text(name.isEmpty ? 'خوش آمدید!' : 'خوش آمدید، $name'),
        content: const Text(
          'برنامه آماده است.\nهمهٔ اطلاعات روی همین گوشی و در پایگاه دادهٔ داخلی ذخیره شد؛ بدون نیاز به اینترنت.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12, height: 1.8),
        ),
        actions: [
          SizedBox(
            width: double.infinity,
            child: FilledButton(onPressed: () => Navigator.pop(c), child: const Text('شروع کار')),
          ),
        ],
      ),
    );
    if (!mounted) return;
    // اجازه‌های لازم همان اول پرسیده می‌شوند (اعلان + معافیت باتری)
    try {
      await showStartupPermissionsDialog(context, firstRun: true);
    } catch (_) {}
    if (!mounted) return;
    widget.onFinished();
  }

  // ---------------------------------------------------------------------------
  // ساخت صفحه
  // ---------------------------------------------------------------------------
  @override
  Widget build(BuildContext context) {
    if (_step < 0) return Scaffold(body: _startPage());
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final preparing = _step == 5;
    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF0E1B28) : const Color(0xFFF4F7FB),
      body: SafeArea(
        child: Column(children: [
          // نوار بالای صفحهٔ راه‌اندازی
          Container(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
            decoration: const BoxDecoration(gradient: AppColors.headerGradient, borderRadius: BorderRadius.vertical(bottom: Radius.circular(24))),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                if (!preparing)
                  IconButton(
                    onPressed: _back,
                    icon: const Icon(Icons.arrow_forward, color: Colors.white),
                    tooltip: 'مرحله قبل',
                  ),
                Expanded(
                  child: Text(
                    preparing ? 'آماده‌سازی برنامه' : _stepTitles[_step],
                    style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(color: Colors.white.withOpacity(0.18), borderRadius: BorderRadius.circular(20)),
                  child: Text(
                    preparing ? 'پایان' : 'گام ${PersianUtils.toFaNum(_step + 1)} از ${PersianUtils.toFaNum(_stepTitles.length)}',
                    style: const TextStyle(color: Colors.white, fontSize: 10.5),
                  ),
                ),
              ]),
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: LinearProgressIndicator(
                  value: preparing ? _progress : (_step + 1) / (_stepTitles.length + 1),
                  minHeight: 6,
                  backgroundColor: Colors.white24,
                  valueColor: const AlwaysStoppedAnimation(Colors.white),
                ),
              ),
            ]),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                if (_error != null) ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.danger.withOpacity(0.08),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.danger.withOpacity(0.3)),
                    ),
                    child: Text(_error!, style: const TextStyle(fontSize: 11, color: AppColors.danger)),
                  ),
                  const SizedBox(height: 12),
                ],
                _stepBody(),
                const SizedBox(height: 22),
                if (!preparing) ...[
                  SizedBox(
                    height: 52,
                    child: ElevatedButton(
                      onPressed: _busy ? null : _next,
                      child: Text(_step == 4 ? 'شروع آماده‌سازی' : 'مرحله بعد'),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Center(
                    child: TextButton(
                      onPressed: () {
                        if (_step == 4) {
                          _startPreparation();
                        } else {
                          setState(() => _step += 1);
                        }
                      },
                      child: const Text('رد کردن این مرحله', style: TextStyle(fontSize: 11.5)),
                    ),
                  ),
                ],
              ]),
            ),
          ),
        ]),
      ),
    );
  }
}
