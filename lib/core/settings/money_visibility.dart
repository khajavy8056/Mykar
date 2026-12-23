import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../theme/app_colors.dart';
import '../utils/persian_utils.dart';

/// مخفی/نمایان کردن مبالغ مالی — در همهٔ صفحاتی که مبلغ نمایش می‌دهند
/// وضعیت در حافظهٔ دستگاه ذخیره می‌شود تا بین اجراها فراموش نشود.
class MoneyVisibility extends StateNotifier<bool> {
  /// پیش‌فرض: مبالغ مخفی هستند (ستاره) تا در نگاه اول در جمع/محیط کار لو نروند
  /// [initial] فقط برای تست است؛ در برنامهٔ واقعی مقدار ذخیره‌شده خوانده می‌شود.
  MoneyVisibility({bool? initial}) : super(initial ?? true) {
    if (initial == null) _load();
  }

  static const String _prefsKey = 'money_hidden';

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      state = prefs.getBool(_prefsKey) ?? true;
    } catch (_) {}
  }

  Future<void> toggle() async {
    state = !state;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefsKey, state);
    } catch (_) {}
  }
}

final moneyVisibilityProvider = StateNotifierProvider<MoneyVisibility, bool>((ref) => MoneyVisibility());

/// مبلغ مالی با پشتیبانی از حالت مخفی — همهٔ جاهایی که مبلغ نمایش می‌دهیم
/// باید از این ویجت استفاده کنند تا آیکون چشم یکسان عمل کند.
class MoneyText extends ConsumerWidget {
  final int amount;
  final TextStyle? style;
  final bool withToman;
  final String? suffix;
  final TextAlign? align;
  final int? maxLines;
  final bool compact;

  const MoneyText(
    this.amount, {
    super.key,
    this.style,
    this.withToman = false,
    this.suffix,
    this.align,
    this.maxLines,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hidden = ref.watch(moneyVisibilityProvider);
    final text = hidden
        ? (compact ? '••••' : '••••••')
        : (withToman ? PersianUtils.formatMoneyToman(amount) : PersianUtils.formatMoney(amount));
    return Text(
      suffix == null ? text : '$text $suffix',
      style: style,
      textAlign: align,
      maxLines: maxLines,
      overflow: maxLines == null ? null : TextOverflow.ellipsis,
    );
  }
}

/// متن ترکیبی با مبلغ مخفی‌شدنی — برای ردیف‌هایی مثل «دستمزد: ۱٬۲۰۰٬۰۰۰»
class MoneyValue extends ConsumerWidget {
  final int amount;
  final bool withToman;
  final String prefix;
  final String suffix;
  final TextStyle? style;
  final TextAlign? align;
  final int? maxLines;
  const MoneyValue(
    this.amount, {
    super.key,
    this.withToman = false,
    this.prefix = '',
    this.suffix = '',
    this.style,
    this.align,
    this.maxLines,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hidden = ref.watch(moneyVisibilityProvider);
    final money = hidden
        ? '••••••'
        : (withToman ? PersianUtils.formatMoneyToman(amount) : PersianUtils.formatMoney(amount));
    return Text(
      '$prefix$money$suffix',
      style: style,
      textAlign: align,
      maxLines: maxLines,
      overflow: maxLines == null ? null : TextOverflow.ellipsis,
    );
  }
}

/// دکمهٔ چشم برای نمایان/مخفی کردن همهٔ مبالغ
class MoneyVisibilityButton extends ConsumerWidget {
  final Color? color;
  final double size;
  const MoneyVisibilityButton({super.key, this.color, this.size = 20});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hidden = ref.watch(moneyVisibilityProvider);
    return IconButton(
      tooltip: hidden ? 'نمایش مبالغ' : 'مخفی کردن مبالغ',
      visualDensity: VisualDensity.compact,
      onPressed: () => ref.read(moneyVisibilityProvider.notifier).toggle(),
      icon: Icon(hidden ? Icons.visibility_off_outlined : Icons.visibility_outlined, color: color ?? AppColors.textSecondary(Theme.of(context).brightness), size: size),
    );
  }
}
