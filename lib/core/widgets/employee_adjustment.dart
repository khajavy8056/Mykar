import '../../core/utils/money_input.dart';
import 'package:flutter/material.dart';

import '../database/app_database.dart';
import '../help/help_content.dart';
import '../help/help_widgets.dart';
import '../theme/app_colors.dart';
import '../utils/persian_utils.dart';
import 'common_widgets.dart';

/// پاداش و جریمه کارکنان — بخشی از حساب کارمند (نه هزینه پروژهٔ مستقل)
/// پاداش: بدهی مجموعه به کارمند افزایش می‌یابد (هزینه دستمزد)
/// جریمه: طلب کارمند کاهش می‌یابد (کاهش هزینه دستمزد)
class EmployeeAdjustments {
  static Future<void> add({
    required String employeeId,
    required String kind,
    required int amount,
    String? reason,
    String? projectId,
  }) async {
    final now = DateTime.now().toIso8601String();
    await AppDatabase.insert('employee_adjustments', {
      'id': 'adj-${DateTime.now().microsecondsSinceEpoch}',
      'employee_id': employeeId,
      'kind': kind,
      'amount': amount,
      'date': now,
      'reason': reason ?? '',
      'project_id': projectId,
      'created_at': now,
      'updated_at': now,
    });
    await AppDatabase.logAudit('employee_adjustment', employeeId, kind, '$kind $amount');
  }

  static Future<List<Map<String, dynamic>>> of(String employeeId) {
    return AppDatabase.query('employee_adjustments',
        where: 'employee_id = ?', whereArgs: [employeeId], orderBy: 'date DESC');
  }

  static Future<Map<String, int>> totals(String employeeId) async {
    final rows = await of(employeeId);
    var bonus = 0;
    var penalty = 0;
    for (final r in rows) {
      final a = (r['amount'] as int?) ?? 0;
      if (r['kind'] == 'پاداش') {
        bonus += a;
      } else {
        penalty += a;
      }
    }
    return {'bonus': bonus, 'penalty': penalty};
  }
}

/// دو دکمهٔ آیکونی پاداش/جریمه برای فهرست کارکنان
class AdjustmentIconButtons extends StatelessWidget {
  final Map<String, dynamic> employee;
  final VoidCallback? onSaved;
  const AdjustmentIconButtons({super.key, required this.employee, this.onSaved});

  @override
  Widget build(BuildContext context) {
    return Row(mainAxisSize: MainAxisSize.min, children: [
      _btn(context, Icons.card_giftcard, 'پاداش', AppColors.success, false),
      const SizedBox(width: 6),
      _btn(context, Icons.gavel, 'جریمه', AppColors.danger, true),
    ]);
  }

  Widget _btn(BuildContext context, IconData icon, String label, Color color, bool penalty) {
    return Tooltip(
      message: label,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => showAdjustmentSheet(context, employee: employee, penalty: penalty, onSaved: onSaved),
        child: Container(
          padding: const EdgeInsets.all(9),
          decoration: BoxDecoration(
            color: color.withOpacity(0.12),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: color.withOpacity(0.25)),
          ),
          child: Icon(icon, size: 18, color: color),
        ),
      ),
    );
  }
}

/// شیت ثبت پاداش یا جریمه
Future<void> showAdjustmentSheet(
  BuildContext context, {
  required Map<String, dynamic> employee,
  bool penalty = false,
  VoidCallback? onSaved,
}) async {
  final amount = TextEditingController();
  final reason = TextEditingController();
  var kind = penalty ? 'جریمه' : 'پاداش';
  var saving = false;

  await showModalBottomSheet(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (c) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(c).viewInsets.bottom),
      child: StatefulBuilder(builder: (c, setState) {
        final color = kind == 'پاداش' ? AppColors.success : AppColors.danger;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(color: color.withOpacity(0.14), borderRadius: BorderRadius.circular(14)),
                  child: Icon(kind == 'پاداش' ? Icons.card_giftcard : Icons.gavel, color: color),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text('${kind} برای ${employee['first_name']} ${employee['last_name']}',
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                ),
              ]),
              const SizedBox(height: 14),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'پاداش', label: Text('پاداش'), icon: Icon(Icons.card_giftcard)),
                  ButtonSegment(value: 'جریمه', label: Text('جریمه'), icon: Icon(Icons.gavel)),
                ],
                selected: {kind},
                onSelectionChanged: (s) => setState(() => kind = s.first),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: amount,
                keyboardType: TextInputType.number, inputFormatters: [MoneyInputFormatter()],
                decoration: InputDecoration(
                  labelText: 'مبلغ (تومان) *',
                  prefixIcon: const Icon(Icons.payments_outlined),
                  suffixIcon: const FieldHelpIcon(content: HelpBook.adjustmentAmount),
                  helperText: amount.text.isEmpty
                      ? null
                      : PersianUtils.formatMoneyToman(parseMoney(amount.text)),
                ),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: reason,
                maxLines: 2,
                decoration: const InputDecoration(labelText: 'علت / توضیح', hintText: 'مثلاً تسریع کار، خسارت، تأخیر'),
              ),
              const SizedBox(height: 8),
              Text(
                kind == 'پاداش'
                    ? 'پاداش به بدهی مجموعه به کارمند اضافه می‌شود و در هزینه نیروی انسانی لحاظ می‌گردد.'
                    : 'جریمه از طلب کارمند کسر می‌شود؛ اگر طلب کافی نباشد، مانده منفی (بدهی کارمند) ثبت می‌شود.',
                style: TextStyle(fontSize: 10, color: AppColors.textMuted(Theme.of(c).brightness)),
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton.icon(
                  onPressed: saving
                      ? null
                      : () async {
                          final value = parseMoney(amount.text);
                          if (value <= 0) {
                            showAppSnack(c, 'مبلغ معتبر وارد کنید', isError: true);
                            return;
                          }
                          if (value > 999999999999) {
                            showAppSnack(c, 'مبلغ غیرمنطقی است', isError: true);
                            return;
                          }
                          setState(() => saving = true);
                          await EmployeeAdjustments.add(
                            employeeId: employee['id'] as String,
                            kind: kind,
                            amount: value,
                            reason: reason.text.trim(),
                          );
                          if (c.mounted) {
                            Navigator.pop(c);
                            showAppSnack(context, '$kind ثبت شد');
                          }
                          onSaved?.call();
                        },
                  icon: const Icon(Icons.save),
                  label: const Text('ثبت'),
                ),
              ),
            ]),
          ),
        );
      }),
    ),
  );
}

/// فهرست پاداش/جریمه‌های یک کارمند
class AdjustmentList extends StatelessWidget {
  final String employeeId;
  const AdjustmentList({super.key, required this.employeeId});

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: EmployeeAdjustments.of(employeeId),
      builder: (c, snap) {
        if (!snap.hasData) return const SizedBox.shrink();
        if (snap.data!.isEmpty) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Text('پاداش یا جریمه‌ای ثبت نشده است',
                style: TextStyle(fontSize: 12, color: AppColors.textMuted(Theme.of(context).brightness))),
          );
        }
        return Column(children: snap.data!.map((r) {
          final isBonus = r['kind'] == 'پاداش';
          return ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: Icon(isBonus ? Icons.card_giftcard : Icons.gavel,
                size: 18, color: isBonus ? AppColors.success : AppColors.danger),
            title: Text('${r['kind']} — ${PersianUtils.formatMoney(r['amount'] as int? ?? 0)}',
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
            subtitle: Text(
                '${PersianUtils.formatDate(DateTime.tryParse(r['date'] as String? ?? '') ?? DateTime.now())}${(r['reason'] as String?)?.isNotEmpty == true ? ' • ${r['reason']}' : ''}',
                style: const TextStyle(fontSize: 11)),
          );
        }).toList());
      },
    );
  }
}
