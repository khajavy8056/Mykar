import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../database/app_database.dart';
import '../providers.dart';
import '../theme/app_colors.dart';
import '../utils/error_text.dart';
import '../utils/persian_utils.dart';
import 'common_widgets.dart';

/// کلید ناحیهٔ کشیدن نوار پیشرفت (برای تست و پیدا کردن دقیق محدودهٔ نوار)
const Key progressDragAreaKey = ValueKey('progress-drag-area');

/// درصد پیشرفت از فاصلهٔ افقی لمس (۰ تا ۱۰۰).
///
/// جدا و خالص است تا هم قابل تست باشد و هم در هر عرض صفحه درست کار کند.
int progressPercentFromDx(double dx, double width) {
  if (width <= 0) return 0;
  final ratio = dx / width;
  final clamped = ratio.isNaN ? 0.0 : ratio.clamp(0.0, 1.0);
  return (clamped * 100).round().clamp(0, 100);
}

/// نوار پیشرفت پروژه که **بدون رفتن به فرم ویرایش** قابل تغییر است:
/// انگشت را روی نوار نگه می‌دارید (لمس طولانی) و می‌کشید؛ رها که کردید
/// پیشرفت همان‌جا ذخیره می‌شود.
class ProjectProgressEditor extends ConsumerStatefulWidget {
  final String projectId;
  final int value; // 0..100

  /// برای تست: اگر بدهید، ذخیره‌سازی دیتابیس انجام نمی‌شود و همین تابع صدا زده می‌شود
  final Future<void> Function(int percent)? onSave;

  const ProjectProgressEditor({super.key, required this.projectId, required this.value, this.onSave});

  @override
  ConsumerState<ProjectProgressEditor> createState() => _ProjectProgressEditorState();
}

class _ProjectProgressEditorState extends ConsumerState<ProjectProgressEditor> {
  final GlobalKey _barKey = GlobalKey();
  late int _percent = widget.value.clamp(0, 100);
  bool _dragging = false;
  bool _saving = false;

  @override
  void didUpdateWidget(covariant ProjectProgressEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_dragging && widget.value != oldWidget.value) {
      _percent = widget.value.clamp(0, 100);
    }
  }

  void _update(double globalDx) {
    final box = _barKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null) return;
    final local = box.globalToLocal(Offset(globalDx, box.size.height / 2));
    final next = progressPercentFromDx(local.dx, box.size.width);
    if (next != _percent) setState(() => _percent = next);
  }

  /// تغییر دقیق یک‌درصدی (۰ تا ۱۰۰) با دکمه‌های کنار عدد
  Future<void> _step(int delta) async {
    final next = (_percent + delta).clamp(0, 100);
    if (next == _percent) return;
    HapticFeedback.selectionClick();
    setState(() => _percent = next);
    await _save(silent: true);
  }

  Future<void> _save({bool silent = false}) async {
    setState(() {
      _dragging = false;
      _saving = true;
    });
    try {
      if (widget.onSave != null) {
        await widget.onSave!(_percent);
        return;
      }
      await AppDatabase.update(
        'projects',
        {'progress': _percent, 'updated_at': DateTime.now().toIso8601String()},
        where: 'id = ?',
        whereArgs: [widget.projectId],
      );
      await AppDatabase.logAudit('projects', widget.projectId, 'progress', 'پیشرفت: $_percent٪');
      ref.invalidate(projectDetailProvider(widget.projectId));
      ref.invalidate(projectsProvider);
      if (!mounted || silent) return;
      showAppSnack(context, 'پیشرفت پروژه روی ${PersianUtils.toFaNum(_percent)}٪ ذخیره شد');
    } catch (e) {
      if (!mounted) return;
      showAppSnack(context, friendlyError(e, action: 'ذخیره پیشرفت'), isError: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final muted = AppColors.textMuted(Theme.of(context).brightness);
    final color = _percent >= 100
        ? AppColors.success
        : (_percent >= 50 ? AppColors.primary : AppColors.warning);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        const Expanded(
          child: Text('پیشرفت پروژه',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
        ),
        _StepButton(icon: Icons.remove, tooltip: 'یک درصد کمتر', onTap: _saving ? null : () => _step(-1)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Text(
            PersianUtils.percentText(_percent.toDouble()),
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: _dragging ? AppColors.danger : color,
            ),
          ),
        ),
        _StepButton(icon: Icons.add, tooltip: 'یک درصد بیشتر', onTap: _saving ? null : () => _step(1)),
      ]),
      const SizedBox(height: 6),
      LayoutBuilder(builder: (c, constraints) {
        final width = constraints.maxWidth;
        return GestureDetector(
          key: progressDragAreaKey,
          behavior: HitTestBehavior.opaque,
          onLongPressStart: (d) {
            HapticFeedback.selectionClick();
            setState(() => _dragging = true);
            _update(d.globalPosition.dx);
          },
          onLongPressMoveUpdate: (d) {
            _update(d.globalPosition.dx);
          },
          onLongPressEnd: (_) => _save(),
          child: SizedBox(
            height: 34,
            child: Stack(alignment: Alignment.centerLeft, children: [
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 9),
                child: SizedBox(
                  width: width,
                  child: ProgressBar(value: _percent.toDouble(), color: color),
                ),
              ),
              // دستگیرهٔ نمایشی روی درصد فعلی
              Positioned(
                left: (width * (_percent / 100)).clamp(0.0, width) - 8,
                child: Container(
                  width: 16,
                  height: 16,
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 2),
                    boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 4)],
                  ),
                ),
              ),
              // سطح لمس نامرئی برای پیدا کردن RenderBox
              Positioned.fill(
                child: IgnorePointer(
                  child: Container(key: _barKey, color: Colors.transparent),
                ),
              ),
            ]),
          ),
        );
      }),
      const SizedBox(height: 2),
      Text(
        _saving
            ? 'در حال ذخیره…'
            : (_dragging
                ? 'رها کن تا ذخیره شود'
                : 'نگه دار و بکش، یا با − / + دقیق یک‌درصد تنظیم کن (از ۰ تا ۱۰۰)'),
        style: TextStyle(fontSize: 9.5, height: 1.6, color: _dragging ? AppColors.danger : muted),
      ),
    ]);
  }
}

/// دکمهٔ ریز − / + برای تنظیم دقیق یک‌درصدی پیشرفت
class _StepButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;
  const _StepButton({required this.icon, required this.tooltip, this.onTap});

  @override
  Widget build(BuildContext context) {
    final muted = AppColors.textMuted(Theme.of(context).brightness);
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          width: 26,
          height: 26,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: AppColors.primary.withOpacity(0.10),
            border: Border.all(color: AppColors.primary.withOpacity(0.25)),
          ),
          child: Icon(icon, size: 15, color: onTap == null ? muted : AppColors.primary),
        ),
      ),
    );
  }
}
