import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import 'help_content.dart';

/// آیکون/رنگ هر نوع راهنما — در همهٔ صفحات یکسان است تا کاربر نماد را بشناسد.
IconData helpKindIcon(HelpKind kind) {
  switch (kind) {
    case HelpKind.warning:
      return Icons.warning_amber_rounded;
    case HelpKind.info:
      return Icons.info_outline_rounded;
    case HelpKind.question:
      return Icons.help_outline_rounded;
  }
}

Color helpKindColor(HelpKind kind) {
  switch (kind) {
    case HelpKind.warning:
      return AppColors.warning;
    case HelpKind.info:
      return AppColors.secondary;
    case HelpKind.question:
      return AppColors.info;
  }
}

/// باز کردن پنجرهٔ کوچک راهنما کنار یک نقطه از صفحه (آیکون).
///
/// - با لمس بیرون بسته می‌شود (لایهٔ شفاف روی صفحه).
/// - با دکمهٔ بازگشت اندروید بسته می‌شود (چون یک مسیر کوچک است).
/// - موقعیت خودکار: اگر زیر آیکون جا نباشد، بالای آن و همیشه داخل کادر دیدنی
///   و بالای کیبورد نمایش داده می‌شود.
Future<void> showHelpPopup(
  BuildContext context, {
  required HelpContent content,
  Rect? anchor,
}) {
  final rect = anchor ?? const Rect.fromLTWH(0, 0, 0, 0);
  return Navigator.of(context, rootNavigator: false).push(
    _HelpPopupRoute(content: content, anchor: rect, hasAnchor: anchor != null),
  );
}

class _HelpPopupRoute extends PopupRoute<void> {
  _HelpPopupRoute({required this.content, required this.anchor, required this.hasAnchor});

  final HelpContent content;
  final Rect anchor;
  final bool hasAnchor;

  @override
  Color? get barrierColor => null;

  @override
  bool get barrierDismissible => true;

  @override
  String get barrierLabel => 'بستن راهنما';

  @override
  Duration get transitionDuration => const Duration(milliseconds: 150);

  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 110);

  @override
  Widget buildPage(BuildContext context, Animation<double> animation, Animation<double> secondaryAnimation) {
    return _HelpPopupLayout(anchor: anchor, hasAnchor: hasAnchor, content: content);
  }

  @override
  Widget buildTransitions(BuildContext context, Animation<double> animation, Animation<double> secondaryAnimation, Widget child) {
    final curved = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic, reverseCurve: Curves.easeIn);
    return FadeTransition(
      opacity: curved,
      child: ScaleTransition(
        scale: Tween<double>(begin: 0.94, end: 1).animate(curved),
        alignment: Alignment.topCenter,
        child: child,
      ),
    );
  }
}

class _HelpPopupLayout extends StatelessWidget {
  const _HelpPopupLayout({required this.anchor, required this.hasAnchor, required this.content});

  final Rect anchor;
  final bool hasAnchor;
  final HelpContent content;

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final insets = EdgeInsets.fromLTRB(
      12 + mq.padding.left,
      mq.padding.top + 12,
      12 + mq.padding.right,
      // بالای کیبورد بماند تا زیر کیبورد پنهان نشود
      12 + mq.viewInsets.bottom,
    );
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    return CustomSingleChildLayout(
      delegate: _HelpLayoutDelegate(anchor: anchor, insets: insets, rtl: isRtl, hasAnchor: hasAnchor),
      child: HelpPopupCard(content: content),
    );
  }
}

class _HelpLayoutDelegate extends SingleChildLayoutDelegate {
  _HelpLayoutDelegate({required this.anchor, required this.insets, required this.rtl, required this.hasAnchor});

  final Rect anchor;
  final EdgeInsets insets;
  final bool rtl;
  final bool hasAnchor;
  static const double gap = 8;
  static const double maxWidth = 340;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) {
    final available = constraints.maxWidth - insets.horizontal;
    final availableHeight = constraints.maxHeight - insets.vertical;
    return BoxConstraints(
      maxWidth: available < maxWidth ? available : maxWidth,
      // در صفحه‌های بسیار کوچک هم حداقل فضای قابل استفاده داشته باشیم
      maxHeight: availableHeight < 80 ? 80 : availableHeight,
    );
  }

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final minX = insets.left;
    final maxX = size.width - insets.right - childSize.width;
    final minY = insets.top;
    final maxY = size.height - insets.bottom - childSize.height;

    double x;
    double y;
    if (!hasAnchor || anchor.isEmpty) {
      // بدون لنگر (مثلاً راهنمای بخش از هدر): وسط صفحه
      x = (size.width - childSize.width) / 2;
      y = (size.height - childSize.height) / 2;
      if (y < minY) y = minY;
      return Offset(
        (x < minX ? minX : x).toDouble(),
        (y < minY ? minY : y).toDouble(),
      );
    }

    // افقی: راست‌چین → لبهٔ راست پنجره با لبهٔ راست آیکون
    x = rtl ? anchor.right - childSize.width : anchor.left;
    if (x < minX) x = minX;
    if (x > maxX) x = maxX;

    // عمودی: اول زیر آیکون، اگر جا نبود بالای آن
    y = anchor.bottom + gap;
    if (y + childSize.height > size.height - insets.bottom) {
      final above = anchor.top - gap - childSize.height;
      y = above >= minY ? above : (size.height - insets.bottom - childSize.height);
    }
    if (y < minY) y = minY;
    if (y > maxY) y = maxY;
    return Offset(x, y);
  }

  @override
  bool shouldRelayout(covariant _HelpLayoutDelegate oldDelegate) =>
      oldDelegate.anchor != anchor || oldDelegate.insets != insets || oldDelegate.rtl != rtl || oldDelegate.hasAnchor != hasAnchor;
}

/// کارت شیشه‌ایِ پنجرهٔ راهنما — همان زبان بصری کارت‌های برنامه.
class HelpPopupCard extends StatelessWidget {
  const HelpPopupCard({super.key, required this.content});

  final HelpContent content;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = helpKindColor(content.kind);
    final bodyColor = isDark ? const Color(0xFFDCE6F5) : const Color(0xFF243447);
    final mutedColor = AppColors.textMuted(Theme.of(context).brightness);
    return Material(
      key: const Key('help-popup'),
      color: Colors.transparent,
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
            colors: isDark ? const [Color(0xFF1E3250), Color(0xFF14243A)] : const [Color(0xFFFFFFFF), Color(0xFFF2F6FC)],
          ),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: isDark ? Colors.white.withOpacity(0.10) : Colors.white, width: 1.2),
          boxShadow: [
            BoxShadow(
              color: (isDark ? Colors.black : const Color(0xFF7C8FA6)).withOpacity(isDark ? 0.5 : 0.28),
              blurRadius: 22,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 13),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(color: accent.withOpacity(0.14), borderRadius: BorderRadius.circular(9)),
                      child: Icon(helpKindIcon(content.kind), size: 16, color: accent),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(top: 1),
                        child: Text(
                          content.title,
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: bodyColor, height: 1.5),
                        ),
                      ),
                    ),
                    IconButton(
                      key: const Key('help-popup-close'),
                      padding: EdgeInsets.zero,
                      tooltip: 'بستن',
                      iconSize: 16,
                      visualDensity: VisualDensity.compact,
                      constraints: const BoxConstraints.tightFor(width: 30, height: 30),
                      onPressed: () => Navigator.of(context).maybePop(),
                      icon: Icon(Icons.close, color: mutedColor),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                for (final point in content.points)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(top: 6, left: 7, right: 1),
                          child: Container(width: 5, height: 5, decoration: BoxDecoration(color: accent.withOpacity(0.85), shape: BoxShape.circle)),
                        ),
                        Expanded(
                          child: Text(
                            point,
                            style: TextStyle(fontSize: 11.8, height: 1.75, color: bodyColor),
                          ),
                        ),
                      ],
                    ),
                  ),
                if (content.footer != null) ...[
                  const SizedBox(height: 2),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.only(top: 8),
                    decoration: BoxDecoration(
                      border: Border(top: BorderSide(color: mutedColor.withOpacity(0.22))),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.lightbulb_outline, size: 14, color: accent),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            content.footer!,
                            style: TextStyle(fontSize: 11, height: 1.7, color: mutedColor, fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// پایهٔ مشترک دکمهٔ راهنما: اندازهٔ لمس مناسب، Semantics برای دسترس‌پذیری،
/// و باز کردن پنجرهٔ راهنما دقیقاً کنار خودش.
class HelpAnchorButton extends StatefulWidget {
  const HelpAnchorButton({
    super.key,
    required this.content,
    this.icon,
    this.color,
    this.background,
    this.hitSize = 34,
    this.iconSize = 17,
    this.semanticLabel,
    this.centerOnScreen = false,
  });

  /// محتوای راهنمای همین دکمه
  final HelpContent content;

  /// در صورت نیاز آیکون دلخواه (پیش‌فرض بر اساس نوع راهنما)
  final IconData? icon;

  /// رنگ آیکون (مثلاً سفید روی هدر گرادیانی)
  final Color? color;

  /// رنگ پس‌زمینهٔ حباب پشت آیکون
  final Color? background;

  final double hitSize;
  final double iconSize;
  final String? semanticLabel;

  /// اگر true باشد پنجره وسط صفحه باز می‌شود (برای هدرهای تمام‌عرض)
  final bool centerOnScreen;

  @override
  State<HelpAnchorButton> createState() => _HelpAnchorButtonState();
}

class _HelpAnchorButtonState extends State<HelpAnchorButton> {
  final GlobalKey _anchorKey = GlobalKey();

  void _open() {
    Rect? rect;
    final box = _anchorKey.currentContext?.findRenderObject();
    final overlayBox = Overlay.of(context).context.findRenderObject();
    if (box is RenderBox && overlayBox is RenderBox && box.hasSize) {
      final topLeft = box.localToGlobal(Offset.zero, ancestor: overlayBox);
      rect = topLeft & box.size;
    }
    showHelpPopup(
      context,
      content: widget.content,
      anchor: widget.centerOnScreen ? null : rect,
    );
  }

  @override
  Widget build(BuildContext context) {
    final accent = widget.color ?? helpKindColor(widget.content.kind);
    final bg = widget.background ??
        (widget.color != null
            ? Colors.white.withOpacity(0.16)
            : accent.withOpacity(Theme.of(context).brightness == Brightness.dark ? 0.18 : 0.10));
    return Semantics(
      button: true,
      label: widget.semanticLabel ?? 'راهنمای ${widget.content.title}',
      child: Tooltip(
        message: 'راهنما',
        waitDuration: const Duration(milliseconds: 500),
        child: SizedBox(
          width: widget.hitSize,
          height: widget.hitSize,
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              key: _anchorKey,
              customBorder: const CircleBorder(),
              onTap: _open,
              child: Center(
                child: Container(
                  width: widget.hitSize - 6,
                  height: widget.hitSize - 6,
                  decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
                  child: Icon(widget.icon ?? helpKindIcon(widget.content.kind), size: widget.iconSize, color: accent),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// نشانگر راهنمای کنار یک فیلد فرم — یک لمس کافی است (نه نگه‌داشتن).
class FieldHelpIcon extends StatelessWidget {
  const FieldHelpIcon({super.key, required this.content, this.color, this.size = 18});

  final HelpContent content;
  final Color? color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return HelpAnchorButton(
      content: content,
      color: color,
      iconSize: size,
      hitSize: size + 16,
      semanticLabel: 'راهنمای فیلد ${content.title}',
    );
  }
}

/// دکمهٔ راهنمای کلی یک بخش (نوار بالا/هدر صفحه).
class SectionHelpButton extends StatelessWidget {
  const SectionHelpButton({
    super.key,
    this.sectionId,
    this.content,
    this.color,
    this.size = 20,
    this.centerOnScreen = false,
  }) : assert(sectionId != null || content != null, 'یکی از sectionId یا content لازم است');

  /// شناسهٔ بخش در [HelpBook.sections]
  final String? sectionId;

  /// یا محتوای آماده
  final HelpContent? content;

  /// برای هدرهای گرادیانی رنگ سفید بدهید
  final Color? color;

  final double size;
  final bool centerOnScreen;

  @override
  Widget build(BuildContext context) {
    final c = content ?? HelpBook.byId(sectionId!)?.asPopup ?? const HelpContent(title: 'راهنما', points: ['راهنمایی برای این بخش ثبت نشده است.']);
    return HelpAnchorButton(
      content: c,
      icon: Icons.menu_book_outlined,
      color: color,
      iconSize: size,
      hitSize: size + 20,
      semanticLabel: 'راهنمای بخش ${c.title}',
      centerOnScreen: centerOnScreen,
    );
  }
}
