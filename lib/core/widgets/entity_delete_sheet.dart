import 'package:flutter/material.dart';

import '../database/entity_deletion.dart';
import '../theme/app_colors.dart';
import '../utils/error_text.dart';
import '../utils/persian_utils.dart';
import 'common_widgets.dart';

/// پیام تأیید حذف یک موجودیت (پروژه / کارمند / ابزار / کالا).
///
/// قاعده‌ها:
///  - اول **همهٔ وابستگی‌ها** شمرده و نشان داده می‌شود؛ هیچ چیز پنهانی حذف نمی‌شود.
///  - اگر سابقه‌ای وجود داشته باشد، دکمهٔ حذف تا زدن تیک «می‌دانم» غیرفعال است.
///  - برای پروژه/کارمند، «بایگانی به‌جای حذف» هم پیشنهاد می‌شود.
///  - خروجی: `true` اگر حذف/بایگانی انجام شد (برای بازخوانی فهرست‌ها).
Future<bool> showEntityDeleteSheet(
  BuildContext context, {
  required EntityKind kind,
  required String id,
  required String name,
}) async {
  final done = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (c) => _DeleteSheet(kind: kind, id: id, name: name),
  );
  return done ?? false;
}

class _DeleteSheet extends StatefulWidget {
  final EntityKind kind;
  final String id;
  final String name;

  const _DeleteSheet({required this.kind, required this.id, required this.name});

  @override
  State<_DeleteSheet> createState() => _DeleteSheetState();
}

class _DeleteSheetState extends State<_DeleteSheet> {
  DeleteImpact? _impact;
  bool _loading = true;
  bool _acknowledged = false;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final impact = await EntityDeletion.inspect(widget.kind, widget.id);
      if (!mounted) return;
      setState(() {
        _impact = impact;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = friendlyError(e, action: 'بررسی سابقه');
        _loading = false;
      });
    }
  }

  Future<void> _delete() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await EntityDeletion.delete(
        widget.kind,
        widget.id,
        confirmedWithHistory: _acknowledged,
        label: widget.name,
      );
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      showAppSnack(context, friendlyError(e, action: 'حذف ${widget.kind.noun}'), isError: true);
    }
  }

  Future<void> _archive() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await EntityDeletion.archive(widget.kind, widget.id);
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      showAppSnack(context, friendlyError(e, action: 'بایگانی'), isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final muted = AppColors.textMuted(Theme.of(context).brightness);
    final impact = _impact;
    final needsAck = impact?.hasDependencies ?? false;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              const Icon(Icons.delete_outline, color: AppColors.danger, size: 22),
              const SizedBox(width: 8),
              Expanded(
                child: Text('حذف ${widget.kind.noun} — ${widget.name}',
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
              ),
            ]),
            const SizedBox(height: 4),
            Text('این کار قابل بازگشت نیست؛ اول ببینید چه چیزی با آن حذف می‌شود.', style: TextStyle(fontSize: 10.5, color: muted)),
            const SizedBox(height: 12),
            if (_loading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 20),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_error != null)
              Text(_error!, style: const TextStyle(fontSize: 12, color: AppColors.danger))
            else if (impact != null) ...[
              if (!impact.hasDependencies)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.success.withOpacity(0.10),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.success.withOpacity(0.5)),
                  ),
                  child: Row(children: [
                    const Icon(Icons.verified_outlined, color: AppColors.success, size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text('هیچ سابقه یا رکورد وابسته‌ای ندارد؛ حذف کاملاً بی‌خطر است.',
                          style: TextStyle(fontSize: 11.5, color: muted)),
                    ),
                  ]),
                )
              else ...[
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                  decoration: BoxDecoration(
                    color: AppColors.danger.withOpacity(0.10),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.danger, width: 1.5),
                  ),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Row(children: [
                      Icon(Icons.warning_amber_rounded, color: AppColors.danger, size: 22),
                      SizedBox(width: 6),
                      Expanded(
                        child: Text('این موارد به این مورد وصل‌اند:',
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.danger)),
                      ),
                    ]),
                    const SizedBox(height: 8),
                    ...impact.present.map((line) => Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Row(children: [
                            Icon(line.deleted ? Icons.remove_circle_outline : Icons.link_off,
                                size: 14, color: line.deleted ? AppColors.danger : AppColors.warning),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                '${PersianUtils.toFaNum(line.count)} ${line.label}',
                                style: const TextStyle(fontSize: 11.5, height: 1.6),
                              ),
                            ),
                          ]),
                        )),
                    if (impact.deletedRows > 0) ...[
                      const SizedBox(height: 6),
                      Text(
                        'با ادامه، ${PersianUtils.toFaNum(impact.deletedRows)} رکورد پاک می‌شود و در گزارش‌ها و حسابداری اثری از آن نمی‌ماند.',
                        style: const TextStyle(fontSize: 10.5, height: 1.6, fontWeight: FontWeight.w600),
                      ),
                    ],
                    const SizedBox(height: 4),
                    Text(
                      'مواردی که با آیکون زنجیرِ بریده نشان داده شده‌اند پاک نمی‌شوند؛ فقط پیوندشان با این ${widget.kind.noun} قطع می‌شود و سابقهٔ مالی‌شان می‌ماند.',
                      style: TextStyle(fontSize: 9.5, height: 1.5, color: muted),
                    ),
                  ]),
                ),
                const SizedBox(height: 8),
                CheckboxListTile(
                  value: _acknowledged,
                  onChanged: (v) => setState(() => _acknowledged = v ?? false),
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  title: const Text('می‌دانم و می‌خواهم با همهٔ سوابقش حذف شود',
                      style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600)),
                ),
              ],
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                height: 46,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(backgroundColor: AppColors.danger),
                  onPressed: (_busy || (needsAck && !_acknowledged)) ? null : _delete,
                  icon: _busy
                      ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : const Icon(Icons.delete_forever, size: 18),
                  label: Text(
                    needsAck
                        ? 'حذف با سوابق (${PersianUtils.toFaNum(impact.deletedRows)} رکورد)'
                        : 'حذف نهایی',
                    style: const TextStyle(fontSize: 12.5),
                  ),
                ),
              ),
              if (widget.kind.canArchive) ...[
                const SizedBox(height: 6),
                SizedBox(
                  width: double.infinity,
                  height: 44,
                  child: OutlinedButton.icon(
                    onPressed: _busy ? null : _archive,
                    icon: const Icon(Icons.archive_outlined, size: 18),
                    label: Text(
                      widget.kind == EntityKind.project
                          ? 'به‌جای حذف، «متوقف» کن (سوابق می‌ماند)'
                          : 'به‌جای حذف، غیرفعالش کن (سوابق می‌ماند)',
                      style: const TextStyle(fontSize: 11.5),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 4),
              SizedBox(
                width: double.infinity,
                height: 40,
                child: TextButton(
                  onPressed: _busy ? null : () => Navigator.pop(context, false),
                  child: const Text('انصراف', style: TextStyle(fontSize: 12)),
                ),
              ),
            ],
          ]),
        ),
      ),
    );
  }
}
