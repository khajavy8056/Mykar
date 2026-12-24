import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../database/entity_deletion.dart';
import '../theme/app_colors.dart';
import '../utils/error_text.dart';
import '../utils/persian_utils.dart';
import 'common_widgets.dart';

/// کلمه‌ای که کاربر باید تایپ کند تا دکمهٔ «حذف برای همیشه» فعال شود
const String kDeleteConfirmWord = 'حذف';

/// پیام تأیید حذف یک موجودیت (پروژه / کارمند / ابزار / کالا).
///
/// قاعده‌ها:
///  - حذف **هیچ‌وقت** با یک لمس انجام نمی‌شود: تیک آگاهی + تایپ کلمهٔ «حذف» +
///    پرسش نهایی «آیا مطمئن هستید؟».
///  - اول **همهٔ وابستگی‌ها** شمرده و نشان داده می‌شود؛ هیچ چیز پنهانی حذف نمی‌شود.
///  - دو نوع حذف: «حذف کامل» (همهٔ اطلاعات این مورد، از جمله سوابق مالی) و
///    «حذف با نگه‌داشتن سوابق مالی».
///  - برای پروژه/کارمند، «توقف/غیرفعال کردن» به‌جای حذف هم پیشنهاد می‌شود؛
///    این با حذف کامل فرق دارد.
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

/// «منطقهٔ خطر» برای انتهای صفحه — دکمهٔ حذف دور از دست و با توضیح، تا
/// با یک لمس اتفاقی چیزی پاک نشود.
class DangerDeleteSection extends StatelessWidget {
  final EntityKind kind;
  final String id;
  final String name;
  final String title;
  final String description;

  /// بعد از حذف موفق (بازخوانی فهرست‌ها/بستن صفحه)
  final Future<void> Function()? onDeleted;

  const DangerDeleteSection({
    super.key,
    required this.kind,
    required this.id,
    required this.name,
    required this.title,
    required this.description,
    this.onDeleted,
  });

  @override
  Widget build(BuildContext context) {
    final muted = AppColors.textMuted(Theme.of(context).brightness);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.danger.withOpacity(0.06),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.danger.withOpacity(0.55)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(Icons.warning_amber_rounded, color: AppColors.danger, size: 20),
          const SizedBox(width: 6),
          Expanded(
            child: Text(title,
                style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold, color: AppColors.danger)),
          ),
        ]),
        const SizedBox(height: 6),
        Text(description, style: TextStyle(fontSize: 10, height: 1.7, color: muted)),
        const SizedBox(height: 10),
        SizedBox(
          width: double.infinity,
          height: 42,
          child: OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.danger,
              side: const BorderSide(color: AppColors.danger),
            ),
            onPressed: () async {
              final done = await showEntityDeleteSheet(context, kind: kind, id: id, name: name);
              if (done && context.mounted) await onDeleted?.call();
            },
            icon: const Icon(Icons.delete_forever, size: 18),
            label: const Text('حذف کامل و برای همیشه…', style: TextStyle(fontSize: 12)),
          ),
        ),
      ]),
    );
  }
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
  DeleteScope _scope = DeleteScope.complete;
  late final TextEditingController _typed = TextEditingController();

  @override
  void initState() {
    super.initState();
    _typed.addListener(() {
      if (mounted) setState(() {});
    });
    _load();
  }

  @override
  void dispose() {
    _typed.dispose();
    super.dispose();
  }

  bool get _typedOk => _typed.text.trim() == kDeleteConfirmWord;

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

  /// آخرین درِ اطمینان: پرسش صریح «آیا مطمئن هستید؟»
  Future<void> _askFinal() async {
    final sure = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (d) => AlertDialog(
        title: const Text('آیا مطمئن هستید؟', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(
            '«${widget.name}» ${_scope == DeleteScope.complete ? 'با همهٔ اطلاعات وابسته' : 'با سوابق عملیاتی'} برای همیشه حذف می‌شود.',
            style: const TextStyle(fontSize: 13, height: 1.7),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppColors.danger.withOpacity(0.10),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppColors.danger),
            ),
            child: const Text('این عمل قابل بازگشت نیست و داده‌ها بازیابی نمی‌شوند.',
                style: TextStyle(fontSize: 11.5, height: 1.6, fontWeight: FontWeight.w600)),
          ),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('انصراف')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.pop(d, true),
            child: const Text('بله، حذف کن'),
          ),
        ],
      ),
    );
    if (sure == true) await _delete();
  }

  Future<void> _delete() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await EntityDeletion.delete(
        widget.kind,
        widget.id,
        scope: _scope,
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

  Widget _stepHeader(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 4, top: 2),
        child: Text(text, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
      );

  @override
  Widget build(BuildContext context) {
    final muted = AppColors.textMuted(Theme.of(context).brightness);
    final impact = _impact;
    final canDelete = !_busy && _acknowledged && _typedOk;
    final rows = impact?.rowsFor(_scope) ?? 0;

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              const Icon(Icons.delete_forever, color: AppColors.danger, size: 22),
              const SizedBox(width: 8),
              Expanded(
                child: Text('حذف ${widget.kind.noun} — ${widget.name}',
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
              ),
            ]),
            const SizedBox(height: 4),
            Text('حذف فقط با تأیید صریح انجام می‌شود؛ این کار قابل بازگشت نیست.',
                style: TextStyle(fontSize: 10.5, color: muted)),
            const SizedBox(height: 12),
            if (_loading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 20),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_error != null)
              Text(_error!, style: const TextStyle(fontSize: 12, color: AppColors.danger))
            else if (impact != null) ...[
              // ---- گام ۱: دامنهٔ حذف
              if (impact.hasFinancial) ...[
                _stepHeader('۱) چه چیزی پاک شود؟'),
                RadioListTile<DeleteScope>(
                  value: DeleteScope.complete,
                  groupValue: _scope,
                  onChanged: _busy ? null : (v) => setState(() => _scope = v ?? _scope),
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: const Text('حذف کامل — همهٔ اطلاعات این مورد',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                  subtitle: const Text(
                    'تراکنش، چک، پرداخت و سندِ مرتبط هم پاک می‌شود و از حساب‌ها و گزارش‌ها حذف می‌شود.',
                    style: TextStyle(fontSize: 10, height: 1.6),
                  ),
                ),
                RadioListTile<DeleteScope>(
                  value: DeleteScope.operational,
                  groupValue: _scope,
                  onChanged: _busy ? null : (v) => setState(() => _scope = v ?? _scope),
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: const Text('حذف با نگه‌داشتن سوابق مالی',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                  subtitle: const Text(
                    'تراکنش/چک/پرداخت می‌ماند و فقط از این مورد جدا می‌شود.',
                    style: TextStyle(fontSize: 10, height: 1.6),
                  ),
                ),
                const SizedBox(height: 8),
              ] else
                _stepHeader('۱) چه چیزی پاک شود؟'),
              // ---- فهرست وابستگی‌ها برای دامنهٔ انتخابی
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
                      child: Text('هیچ سابقه یا رکورد وابسته‌ای ندارد.',
                          style: TextStyle(fontSize: 11.5, color: muted)),
                    ),
                  ]),
                )
              else
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                  decoration: BoxDecoration(
                    color: AppColors.danger.withOpacity(0.08),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.danger, width: 1.5),
                  ),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Row(children: [
                      Icon(Icons.warning_amber_rounded, color: AppColors.danger, size: 22),
                      SizedBox(width: 6),
                      Expanded(
                        child: Text('این موارد هم پاک می‌شوند:',
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.danger)),
                      ),
                    ]),
                    const SizedBox(height: 8),
                    ...impact.linesFor(_scope).map((line) => Padding(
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
                    if (rows > 0) ...[
                      const SizedBox(height: 6),
                      Text(
                        'در این حالت ${PersianUtils.toFaNum(rows)} رکورد برای همیشه پاک می‌شود.',
                        style: const TextStyle(fontSize: 10.5, height: 1.6, fontWeight: FontWeight.w700),
                      ),
                    ],
                  ]),
                ),
              const SizedBox(height: 12),
              // ---- گام ۲: تیک آگاهی
              _stepHeader('۲) تأیید'),
              CheckboxListTile(
                value: _acknowledged,
                onChanged: _busy ? null : (v) => setState(() => _acknowledged = v ?? false),
                dense: true,
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                title: const Text('می‌دانم این اطلاعات برای همیشه پاک می‌شود و بازگشتی ندارد',
                    style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600)),
              ),
              // ---- گام ۳: تایپ کلمهٔ تأیید
              _stepHeader('۳) برای فعال شدن دکمه، کلمهٔ «$kDeleteConfirmWord» را تایپ کنید'),
              TextField(
                controller: _typed,
                enabled: !_busy,
                textAlign: TextAlign.right,
                inputFormatters: [LengthLimitingTextInputFormatter(10)],
                decoration: InputDecoration(
                  isDense: true,
                  hintText: kDeleteConfirmWord,
                  hintStyle: TextStyle(fontSize: 13, color: muted),
                  prefixIcon: Icon(_typedOk ? Icons.check_circle : Icons.keyboard,
                      size: 18, color: _typedOk ? AppColors.success : muted),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(backgroundColor: AppColors.danger),
                  onPressed: canDelete ? _askFinal : null,
                  icon: _busy
                      ? const SizedBox(
                          width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : const Icon(Icons.delete_forever, size: 18),
                  label: Text(
                    _scope == DeleteScope.complete ? 'حذف کامل برای همیشه' : 'حذف برای همیشه',
                    style: const TextStyle(fontSize: 13),
                  ),
                ),
              ),
              if (!canDelete)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    !_acknowledged
                        ? 'برای فعال شدن دکمه، ابتدا تیک تأیید بالا را بزنید.'
                        : 'برای فعال شدن دکمه، کلمهٔ «$kDeleteConfirmWord» را تایپ کنید.',
                    style: const TextStyle(fontSize: 10, color: AppColors.danger),
                    textAlign: TextAlign.center,
                  ),
                ),
              // ---- جایگزین امن
              if (widget.kind.canArchive) ...[
                const SizedBox(height: 14),
                const Divider(),
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text(
                    'اگر مطمئن نیستید، حذف نکنید: با «${widget.kind == EntityKind.project ? 'متوقف' : 'غیرفعال'} کردن» سوابق کامل می‌ماند و فقط از فهرست فعال‌ها کنار می‌رود. این با حذف کامل فرق دارد.',
                    style: TextStyle(fontSize: 10, height: 1.6, color: muted),
                  ),
                ),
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
