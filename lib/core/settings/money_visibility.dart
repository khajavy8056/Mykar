import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../theme/app_colors.dart';
import '../utils/persian_utils.dart';

/// مخفی/نمایان کردن مبالغ مالی.
///
/// قاعدهٔ محصول:
///  - در هر صفحه‌ای که مبلغ نمایش داده می‌شود، مبالغ **به‌صورت پیش‌فرض ستاره** هستند
///    و یک **دکمهٔ چشم** در همان صفحه وجود دارد.
///  - وضعیت چشم **مخصوص همان صفحه** است؛ نمایان‌کردن مبلغ در یک صفحه، صفحه‌های
///    دیگر (مثلاً خانه) را نمایان نمی‌کند و با خروج از صفحه به حالت ستاره برمی‌گردد.
class MoneyVisibility extends StateNotifier<bool> {
  /// پیش‌فرض: مبالغ مخفی هستند (ستاره) تا در نگاه اول در جمع/محیط کار لو نروند
  /// [initial] فقط برای تست است.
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

/// وضعیت پیش‌فرض/آخرین حالت (برای صفحه‌هایی که بیرون از دامنهٔ صفحه‌ای هستند)
final moneyVisibilityProvider = StateNotifierProvider<MoneyVisibility, bool>((ref) => MoneyVisibility());

/// دامنهٔ صفحه‌ای مخفی‌بودن مبالغ.
///
/// هر صفحه را با این ویجت بپوشانید تا چشمِ همان صفحه فقط روی همان صفحه اثر بگذارد.
class MoneyScope extends StatefulWidget {
  final Widget child;

  /// برای تست می‌توان مقدار اولیه داد؛ پیش‌فرض همیشه «ستاره»
  final bool initialHidden;

  const MoneyScope({super.key, required this.child, this.initialHidden = true});

  @override
  State<MoneyScope> createState() => _MoneyScopeState();
}

class _MoneyScopeState extends State<MoneyScope> {
  late final ValueNotifier<bool> _hidden = ValueNotifier<bool>(widget.initialHidden);

  @override
  void dispose() {
    _hidden.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _MoneyHidden(notifier: _hidden, child: widget.child);
}

class _MoneyHidden extends InheritedNotifier<ValueNotifier<bool>> {
  const _MoneyHidden({required ValueNotifier<bool> notifier, required super.child}) : super(notifier: notifier);

  static ValueNotifier<bool>? maybeOf(BuildContext context) {
    final inherited = context.dependOnInheritedWidgetOfExactType<_MoneyHidden>();
    return inherited?.notifier;
  }
}

/// آیا در این شاخهٔ درخت، دامنهٔ صفحه‌ای وجود دارد؟
bool hasMoneyScope(BuildContext context) => _MoneyHidden.maybeOf(context) != null;

const String kHiddenDots = '••••••';
const String kHiddenDotsCompact = '••••';

String moneyTextOf({required int amount, required bool hidden, required bool withToman, bool compact = false}) {
  if (hidden) return compact ? kHiddenDotsCompact : kHiddenDots;
  return withToman ? PersianUtils.formatMoneyToman(amount) : PersianUtils.formatMoney(amount);
}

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
    final scoped = _MoneyHidden.maybeOf(context);
    if (scoped != null) {
      return ValueListenableBuilder<bool>(
        valueListenable: scoped,
        builder: (_, hidden, __) => _buildText(hidden),
      );
    }
    return _buildText(ref.watch(moneyVisibilityProvider));
  }

  Widget _buildText(bool hidden) {
    final text = moneyTextOf(amount: amount, hidden: hidden, withToman: withToman, compact: compact);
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
    final scoped = _MoneyHidden.maybeOf(context);
    if (scoped != null) {
      return ValueListenableBuilder<bool>(
        valueListenable: scoped,
        builder: (_, hidden, __) => _buildText(hidden),
      );
    }
    return _buildText(ref.watch(moneyVisibilityProvider));
  }

  Widget _buildText(bool hidden) {
    final money = moneyTextOf(amount: amount, hidden: hidden, withToman: withToman);
    return Text(
      '$prefix$money$suffix',
      style: style,
      textAlign: align,
      maxLines: maxLines,
      overflow: maxLines == null ? null : TextOverflow.ellipsis,
    );
  }
}

/// دکمهٔ چشم برای نمایان/مخفی کردن مبالغ همین صفحه
class MoneyVisibilityButton extends ConsumerWidget {
  final Color? color;
  final double size;
  const MoneyVisibilityButton({super.key, this.color, this.size = 20});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scoped = _MoneyHidden.maybeOf(context);
    if (scoped != null) {
      return ValueListenableBuilder<bool>(
        valueListenable: scoped,
        builder: (_, hidden, __) => _button(context, hidden, () => scoped.value = !hidden),
      );
    }
    final hidden = ref.watch(moneyVisibilityProvider);
    return _button(context, hidden, () => ref.read(moneyVisibilityProvider.notifier).toggle());
  }

  Widget _button(BuildContext context, bool hidden, VoidCallback onTap) => IconButton(
        tooltip: hidden ? 'نمایش مبالغ این صفحه' : 'مخفی کردن مبالغ این صفحه',
        visualDensity: VisualDensity.compact,
        onPressed: onTap,
        icon: Icon(
          hidden ? Icons.visibility_off_outlined : Icons.visibility_outlined,
          color: color ?? AppColors.textSecondary(Theme.of(context).brightness),
          size: size,
        ),
      );
}
