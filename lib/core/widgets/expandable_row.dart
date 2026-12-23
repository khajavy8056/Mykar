import 'package:flutter/material.dart';

import '../settings/money_visibility.dart';
import '../theme/app_colors.dart';
import 'common_widgets.dart';

/// ردیف قابل باز شدن — خلاصه در یک خط، و با یک ضربه جزئیات کامل زیرش باز می‌شود.
/// در همهٔ فهرست‌های داده (تراکنش، کارکرد، پیامک بانکی، چک، ابزار) استفاده می‌شود
/// تا کاربر مجبور نباشد برای دیدن جزئیات به صفحهٔ دیگری برود.
class ExpandableRow extends StatefulWidget {
  final Widget summary;
  final List<Widget> details;
  final String hint;
  final bool initiallyExpanded;
  final Widget? trailing;

  const ExpandableRow({
    super.key,
    required this.summary,
    required this.details,
    this.hint = 'برای دیدن جزئیات ضربه بزنید',
    this.initiallyExpanded = false,
    this.trailing,
  });

  @override
  State<ExpandableRow> createState() => _ExpandableRowState();
}

class _ExpandableRowState extends State<ExpandableRow> {
  late bool _open = widget.initiallyExpanded;

  @override
  Widget build(BuildContext context) {
    final muted = AppColors.textMuted(Theme.of(context).brightness);
    return GlassCard(
      padding: const EdgeInsets.all(12),
      onTap: () => setState(() => _open = !_open),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: widget.summary),
          if (widget.trailing != null) ...[const SizedBox(width: 8), widget.trailing!],
          const SizedBox(width: 4),
          AnimatedRotation(
            turns: _open ? 0.5 : 0,
            duration: const Duration(milliseconds: 180),
            child: Icon(Icons.expand_more, size: 18, color: muted),
          ),
        ]),
        AnimatedSize(
          duration: const Duration(milliseconds: 200),
          alignment: Alignment.topCenter,
          child: _open
              ? Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Divider(height: 1, color: Colors.grey.withOpacity(0.2)),
                    const SizedBox(height: 8),
                    ...widget.details,
                  ]),
                )
              : Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(widget.hint, style: TextStyle(fontSize: 9.5, color: muted)),
                ),
        ),
      ]),
    );
  }
}

/// یک ردیف «عنوان — مقدار» برای استفاده داخل جزئیات
class DetailLine extends StatelessWidget {
  final String label;
  final String? value;
  /// مقدار مالی (در صورت مقدار داشتن، با دکمهٔ چشم مخفی/نمایان می‌شود)
  final int? amount;
  final bool withToman;
  final IconData? icon;
  final Color? color;
  const DetailLine({super.key, required this.label, this.value, this.amount, this.withToman = true, this.icon, this.color});

  @override
  Widget build(BuildContext context) {
    final muted = AppColors.textMuted(Theme.of(context).brightness);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (icon != null) ...[
          Icon(icon, size: 14, color: muted),
          const SizedBox(width: 6),
        ],
        SizedBox(
          width: 92,
          child: Text(label, style: TextStyle(fontSize: 10.5, color: muted)),
        ),
        Expanded(
          child: amount != null
              ? MoneyText(amount!, withToman: withToman, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: color))
              : Text(
                  value ?? '',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: color),
                ),
        ),
      ]),
    );
  }
}
