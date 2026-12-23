import '../../core/utils/money_input.dart';
import 'package:flutter/material.dart';

import '../../core/media/photo_service.dart';
import '../../core/settings/app_settings.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/decor.dart';
import '../../core/widgets/common_widgets.dart';

/// پروفایل مدیر: نام، نام شرکت، تصویر واقعی، واحد پول، ساعت کاری و نرخ پیش‌فرض
class OwnerProfileScreen extends StatefulWidget {
  const OwnerProfileScreen({super.key});

  @override
  State<OwnerProfileScreen> createState() => _OwnerProfileScreenState();
}

class _OwnerProfileScreenState extends State<OwnerProfileScreen> {
  final _owner = TextEditingController();
  final _company = TextEditingController();
  final _hours = TextEditingController();
  final _overtime = TextEditingController();
  String _currency = 'تومان';
  String? _photo;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _owner.text = AppSettings.getOr(AppSettings.ownerName, '');
    _company.text = AppSettings.getOr(AppSettings.companyName, '');
    _hours.text = '${AppSettings.getInt(AppSettings.workHours, 8)}';
    _overtime.text = showOvertime(AppSettings.getInt(AppSettings.overtimeRateDefault, 0));
    _currency = AppSettings.getOr(AppSettings.currency, 'تومان');
    _photo = AppSettings.get(AppSettings.ownerPhoto);
  }

  static String showOvertime(int v) => v <= 0 ? '' : '$v';

  Future<void> _pick() async {
    final choice = await showPhotoSourceSheet(context, title: 'تصویر پروفایل مدیر');
    if (!mounted || choice == null) return;
    if (choice == 'remove') {
      await PhotoService.deleteKey(_photo);
      setState(() => _photo = null);
      return;
    }
    if (choice == 'gallery' || choice == 'camera') {
      final key = await PhotoService.pick(folder: 'owner', fromCamera: choice == 'camera', maxWidth: 900);
      if (!mounted) return;
      if (key == null) {
        showAppSnack(context, 'تصویری انتخاب نشد', isError: true);
        return;
      }
      setState(() => _photo = key);
      return;
    }
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    await AppSettings.set(AppSettings.ownerName, _owner.text.trim());
    await AppSettings.set(AppSettings.companyName, _company.text.trim());
    await AppSettings.set(AppSettings.currency, _currency);
    await AppSettings.set(AppSettings.workHours, '${int.tryParse(_hours.text.trim()) ?? 8}');
    await AppSettings.set(
        AppSettings.overtimeRateDefault, '${int.tryParse(_overtime.text.replaceAll(RegExp(r'\D'), '')) ?? 0}');
    await AppSettings.set(AppSettings.ownerPhoto, _photo ?? '');
    if (!mounted) return;
    setState(() => _saving = false);
    showAppSnack(context, 'پروفایل ذخیره شد');
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final muted = AppColors.textMuted(Theme.of(context).brightness);
    return Scaffold(
      appBar: AppBar(title: const Text('پروفایل مدیر')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        GlassCard(
          child: Row(children: [
            GestureDetector(
              onTap: _pick,
              child: Stack(alignment: Alignment.bottomLeft, children: [
                EmployeeAvatar(assetKey: _photo, name: _owner.text.isEmpty ? 'مدیر' : _owner.text, size: 70),
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: const BoxDecoration(color: AppColors.primary, shape: BoxShape.circle),
                  child: const Icon(Icons.edit, size: 12, color: Colors.white),
                ),
              ]),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('تصویر پروفایل', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                Text('از گالری یا دوربین — عکس واقعی خودتان', style: TextStyle(fontSize: 11, color: muted)),
              ]),
            ),
          ]),
        ),
        const SizedBox(height: 14),
        TextField(controller: _owner, decoration: const InputDecoration(labelText: 'نام و نام خانوادگی مدیر')),
        const SizedBox(height: 12),
        TextField(controller: _company, decoration: const InputDecoration(labelText: 'نام شرکت / کارگاه')),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          value: _currency,
          decoration: const InputDecoration(labelText: 'واحد پول'),
          items: const ['تومان', 'ریال'].map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
          onChanged: (v) => setState(() => _currency = v ?? _currency),
        ),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(
            child: TextField(
              controller: _hours,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'ساعت کاری روزانه'),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: TextField(
              controller: _overtime,
              keyboardType: TextInputType.number, inputFormatters: [MoneyInputFormatter()],
              decoration: const InputDecoration(labelText: 'نرخ پیش‌فرض اضافه‌کاری'),
            ),
          ),
        ]),
        const SizedBox(height: 20),
        SizedBox(
          height: 50,
          child: ElevatedButton(onPressed: _saving ? null : _save, child: Text(_saving ? 'در حال ذخیره…' : 'ذخیره پروفایل')),
        ),
      ]),
    );
  }
}
