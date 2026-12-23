import '../utils/money_input.dart';
import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../settings/money_visibility.dart';
import '../utils/persian_utils.dart';

/// کارت شیشه‌ای / نرم سه‌بعدی با میکرواینترکشن فشرده‌شدن هنگام لمس
class GlassCard extends StatefulWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Gradient? gradient;
  final double radius;

  const GlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
    this.gradient,
    this.radius = 20,
  });

  @override
  State<GlassCard> createState() => _GlassCardState();
}

class _GlassCardState extends State<GlassCard> {
  bool _pressed = false;

  void _setPressed(bool v) {
    if (widget.onTap == null) return;
    if (_pressed != v) setState(() => _pressed = v);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final depth = _pressed ? 0.35 : 1.0;
    final gradient = widget.gradient ??
        (isDark
            ? const LinearGradient(
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
                colors: [Color(0xFF1F3553), Color(0xFF17293F)],
              )
            : const LinearGradient(
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
                colors: [Color(0xFFFFFFFF), Color(0xFFF1F5FA)],
              ));
    // Claymorphism: بالش نرم با سایه‌های دوگانه و هایلایت داخلی
    final decoration = BoxDecoration(
      gradient: gradient,
      borderRadius: BorderRadius.circular(widget.radius + 2),
      boxShadow: [
        BoxShadow(
          color: (isDark ? Colors.black : const Color(0xFF9FB3C8)).withOpacity((isDark ? 0.45 : 0.35) * depth),
          blurRadius: 22 * depth,
          offset: Offset(0, 10 * depth),
        ),
        BoxShadow(
          color: Colors.white.withOpacity(isDark ? 0.05 : 0.9),
          blurRadius: 10,
          offset: const Offset(-4, -4),
        ),
        BoxShadow(
          color: Colors.black.withOpacity(isDark ? 0.25 : 0.05),
          blurRadius: 6,
          offset: const Offset(4, 4),
        ),
      ],
      border: Border.all(
        color: isDark ? Colors.white.withOpacity(0.08) : Colors.white,
        width: 1.4,
      ),
    );

    final content = Padding(padding: widget.padding, child: widget.child);
    if (widget.onTap == null) return Container(decoration: decoration, child: content);

    return Listener(
      onPointerDown: (_) => _setPressed(true),
      onPointerUp: (_) => _setPressed(false),
      onPointerCancel: (_) => _setPressed(false),
      child: AnimatedScale(
        scale: _pressed ? 0.975 : 1.0,
        duration: const Duration(milliseconds: 110),
        curve: Curves.easeOut,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 110),
          decoration: decoration,
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: widget.onTap,
              borderRadius: BorderRadius.circular(widget.radius),
              splashColor: AppColors.primary.withOpacity(0.06),
              highlightColor: Colors.transparent,
              child: content,
            ),
          ),
        ),
      ),
    );
  }
}

/// کارت آمار داشبورد
class StatCard extends StatelessWidget {
  final String title;
  final String? value;
  /// اگر مقدار مالی باشد، به‌جای متن آماده از این استفاده کنید تا با دکمهٔ چشم مخفی شود
  final int? amount;
  final bool withToman;
  final String? subtitle;
  final IconData icon;
  final Color color;
  final VoidCallback? onTap;

  const StatCard({
    super.key,
    required this.title,
    this.value,
    this.amount,
    this.withToman = false,
    this.subtitle,
    required this.icon,
    required this.color,
    this.onTap,
  }) : assert(value != null || amount != null, 'value یا amount لازم است');

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(color: color.withOpacity(0.12), borderRadius: BorderRadius.circular(12)),
                child: Icon(icon, color: color, size: 20),
              ),
              const Spacer(),
              Icon(Icons.arrow_back_ios_new, size: 14, color: Colors.grey.shade400),
            ],
          ),
          const SizedBox(height: 10),
          Text(title, style: TextStyle(fontSize: 12, color: AppColors.textSecondary(Theme.of(context).brightness))),
          const SizedBox(height: 4),
          if (amount != null)
            MoneyText(amount!, withToman: withToman, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold))
          else
            Text(value ?? '', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          if (subtitle != null)
            Text(subtitle!, style: TextStyle(fontSize: 11, color: AppColors.textMuted(Theme.of(context).brightness))),
        ],
      ),
    );
  }
}

/// دکمه اکشن سریع
class QuickAction extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const QuickAction({super.key, required this.label, required this.icon, required this.color, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
        decoration: BoxDecoration(
          color: color.withOpacity(0.1),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: color.withOpacity(0.15)),
        ),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(14), boxShadow: [BoxShadow(color: color.withOpacity(0.35), blurRadius: 10, offset: const Offset(0, 4))]),
              child: Icon(icon, color: Colors.white, size: 22),
            ),
            const SizedBox(height: 8),
            Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600), textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}

/// بج وضعیت
class StatusBadge extends StatelessWidget {
  final String status;
  final Color? color;
  const StatusBadge({super.key, required this.status, this.color});

  @override
  Widget build(BuildContext context) {
    final c = color ?? AppColors.statusColor(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: c.withOpacity(0.12), borderRadius: BorderRadius.circular(20), border: Border.all(color: c.withOpacity(0.25))),
      child: Text(status, style: TextStyle(fontSize: 11, color: c, fontWeight: FontWeight.w600)),
    );
  }
}

/// نوار پیشرفت
class ProgressBar extends StatelessWidget {
  final double value; // 0..100
  final Color color;
  const ProgressBar({super.key, required this.value, this.color = AppColors.success});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: LinearProgressIndicator(value: (value / 100).clamp(0, 1), minHeight: 8, backgroundColor: Colors.grey.shade200, valueColor: AlwaysStoppedAnimation(color)),
    );
  }
}

/// هدر گرادیانی صفحات
class GradientHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onBack;
  const GradientHeader({super.key, required this.title, this.subtitle, this.trailing, this.onBack});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
      decoration: const BoxDecoration(gradient: AppColors.headerGradient, borderRadius: BorderRadius.vertical(bottom: Radius.circular(28))),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (onBack != null)
                IconButton(onPressed: onBack, icon: const Icon(Icons.arrow_back, color: Colors.white)),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold)),
                    if (subtitle != null) Text(subtitle!, style: TextStyle(color: Colors.white.withOpacity(0.85), fontSize: 13)),
                  ],
                ),
              ),
              if (trailing != null) trailing!,
            ],
          ),
        ],
      ),
    );
  }
}

/// فیلد مبلغ با فرمت فارسی
class MoneyField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final String hint;
  const MoneyField({super.key, required this.controller, required this.label, this.hint = 'مبلغ به تومان'});

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      keyboardType: TextInputType.number,
      inputFormatters: const [MoneyInputFormatter()],
      decoration: InputDecoration(labelText: label, hintText: hint, prefixIcon: const Icon(Icons.payments_outlined)),
      onChanged: (_) {},
    );
  }
}

/// نمایش خالی
class EmptyState extends StatelessWidget {
  final IconData icon;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;
  const EmptyState({super.key, required this.icon, required this.message, this.actionLabel, this.onAction});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(padding: const EdgeInsets.all(20), decoration: BoxDecoration(color: AppColors.primary.withOpacity(0.08), shape: BoxShape.circle), child: Icon(icon, size: 40, color: AppColors.primary)),
            const SizedBox(height: 16),
            Text(message, textAlign: TextAlign.center, style: TextStyle(color: Colors.grey.shade600)),
            if (actionLabel != null) ...[
              const SizedBox(height: 16),
              ElevatedButton(onPressed: onAction, child: Text(actionLabel!)),
            ],
          ],
        ),
      ),
    );
  }
}

/// اسنک‌بار موفقیت/خطا
void showAppSnack(BuildContext context, String msg, {bool isError = false}) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text(msg), backgroundColor: isError ? AppColors.danger : AppColors.success, behavior: SnackBarBehavior.floating, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
  );
}

/// دیالوگ تأیید
Future<bool> showConfirmDialog(BuildContext context, String title, String message) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('انصراف')),
        ElevatedButton(onPressed: () => Navigator.pop(c, true), style: ElevatedButton.styleFrom(backgroundColor: AppColors.danger), child: const Text('تأیید', style: TextStyle(color: Colors.white))),
      ],
    ),
  );
  return r ?? false;
}

String fmtMoney(num n) => PersianUtils.formatMoneyToman(n);

/// انتخاب منبع تصویر: گالری، دوربین و (اختیاری) تصویر خودکار اینترنتی
/// خروجی: `camera` | `gallery` | `auto` | `remove` | null
Future<String?> showPhotoSourceSheet(
  BuildContext context, {
  String title = 'تصویر را از کجا بگیریم؟',
  bool allowRemove = true,
  bool allowAuto = false,
  String autoLabel = 'تصویر خودکار از اینترنت',
}) async {
  return showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    builder: (c) => SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Align(
            alignment: Alignment.centerRight,
            child: Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
          ),
        ),
        ListTile(
          leading: const Icon(Icons.photo_library_outlined, color: AppColors.primary),
          title: const Text('انتخاب از گالری'),
          onTap: () => Navigator.pop(c, 'gallery'),
        ),
        ListTile(
          leading: const Icon(Icons.photo_camera_outlined, color: AppColors.secondary),
          title: const Text('گرفتن عکس با دوربین'),
          onTap: () => Navigator.pop(c, 'camera'),
        ),
        if (allowAuto)
          ListTile(
            leading: const Icon(Icons.auto_awesome, color: AppColors.accent),
            title: Text(autoLabel),
            onTap: () => Navigator.pop(c, 'auto'),
          ),
        if (allowRemove)
          ListTile(
            leading: const Icon(Icons.delete_outline, color: AppColors.danger),
            title: const Text('حذف تصویر'),
            onTap: () => Navigator.pop(c, 'remove'),
          ),
        const SizedBox(height: 8),
      ]),
    ),
  );
}
