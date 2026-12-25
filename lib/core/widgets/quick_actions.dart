import 'package:flutter/material.dart';

/// دکمهٔ کوچک و خوانا برای کارهای پرتکرار داخل پروفایل
/// (مثل «دریافتی» و «هزینه») که روی هدر تصویری هم دیده می‌شود.
class QuickActionChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;
  final bool compact;

  const QuickActionChip({
    super.key,
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
    this.compact = true,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      elevation: 2,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: compact ? 8 : 12, vertical: compact ? 5 : 8),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Container(
              width: compact ? 20 : 24,
              height: compact ? 20 : 24,
              decoration: BoxDecoration(color: color.withOpacity(0.14), shape: BoxShape.circle),
              child: Icon(icon, size: compact ? 12 : 14, color: color),
            ),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontSize: compact ? 10.5 : 12,
                fontWeight: FontWeight.bold,
                color: Color.lerp(color, Colors.black, 0.25),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}
