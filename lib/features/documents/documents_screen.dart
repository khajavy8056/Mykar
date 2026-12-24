import '../../core/utils/error_text.dart';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import '../../core/database/app_database.dart';
import '../../core/providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/help/help_content.dart';
import '../../core/help/help_widgets.dart';
import '../../core/utils/persian_utils.dart';
import '../../core/widgets/common_widgets.dart';
import '../../core/widgets/search_select.dart';

class DocumentsScreen extends ConsumerStatefulWidget {
  const DocumentsScreen({super.key});
  @override
  ConsumerState<DocumentsScreen> createState() => _DocumentsScreenState();
}

class _DocumentsScreenState extends ConsumerState<DocumentsScreen> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final docs = ref.watch(documentsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('اسناد و فایل‌ها'), actions: const [SectionHelpButton(sectionId: 'documents')]),
      body: docs.when(
        data: (all) {
          if (all.isEmpty) return const EmptyState(icon: Icons.folder_open, message: 'سندی ثبت نشده است');
          final q = _query.trim();
          final list = all.where((d) {
            if (q.isEmpty) return true;
            final hay = '${d['title'] ?? ''} ${d['type'] ?? ''} ${d['description'] ?? ''}';
            return hay.contains(q);
          }).toList();
          return Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: TextField(
                decoration: const InputDecoration(hintText: 'جستجوی سند: عنوان، نوع یا توضیح', prefixIcon: Icon(Icons.search)),
                onChanged: (v) => setState(() => _query = v),
              ),
            ),
            Expanded(child: list.isEmpty
                ? const EmptyState(icon: Icons.search_off, message: 'سندی با این عنوان پیدا نشد')
                : ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: list.length,
            itemBuilder: (c, i) {
              final d = list[i];
              final exists = d['file_path'] != null && File(d['file_path'] as String).existsSync();
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: GlassCard(
                  padding: const EdgeInsets.all(12),
                  child: Row(children: [
                    Container(padding: const EdgeInsets.all(10), decoration: BoxDecoration(color: AppColors.primary.withOpacity(0.1), borderRadius: BorderRadius.circular(12)), child: Icon(_iconFor(d['type'] as String), color: AppColors.primary)),
                    const SizedBox(width: 12),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(d['title'] as String, style: const TextStyle(fontWeight: FontWeight.w600)),
                      Text('${d['type']} • ${PersianUtils.formatDate(DateTime.tryParse(d['created_at'] as String) ?? DateTime.now())}', style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
                      if (!exists) const Text('فایل در دسترس نیست', style: TextStyle(fontSize: 10, color: AppColors.danger)),
                    ])),
                    IconButton(icon: const Icon(Icons.delete_outline, size: 18), onPressed: () async {
                      final ok = await showConfirmDialog(context, 'حذف سند', 'این سند حذف شود؟');
                      if (ok) {
                        await AppDatabase.delete('documents', where: 'id = ?', whereArgs: [d['id']]);
                        await AppDatabase.logAudit('document', d['id'] as String, 'delete', d['title'] as String?);
                        ref.invalidate(documentsProvider);
                      }
                    }),
                  ]),
                ),
              );
            },
          )),
          ]);
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text(friendlyError(e))),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          await showModalBottomSheet(context: context, showDragHandle: true, builder: (c) => SafeArea(child: Column(mainAxisSize: MainAxisSize.min, children: [
            ListTile(leading: const Icon(Icons.attach_file, color: AppColors.primary), title: const Text('انتخاب فایل'), onTap: () { Navigator.pop(c); _pickAndSave(context, fromCamera: false); }),
            ListTile(leading: const Icon(Icons.photo_camera, color: AppColors.secondary), title: const Text('گرفتن عکس'), onTap: () { Navigator.pop(c); _pickAndSave(context, fromCamera: true); }),
          ]))).then((_) => ref.invalidate(documentsProvider));
        },
        icon: const Icon(Icons.attach_file),
        label: const Text('افزودن سند'),
      ),
    );
  }

  IconData _iconFor(String type) {
    if (type.contains('عکس') || type.contains('تصویر')) return Icons.image;
    if (type.contains('PDF')) return Icons.picture_as_pdf;
    if (type.contains('قرارداد')) return Icons.description;
    return Icons.insert_drive_file;
  }

  Future<void> _pickAndSave(BuildContext context, {bool fromCamera = false}) async {
    try {
      String? srcPath;
      String fileName = '';
      if (fromCamera) {
        final picked = await ImagePicker().pickImage(source: ImageSource.camera, imageQuality: 88);
        if (picked == null) return;
        srcPath = picked.path;
        fileName = picked.name.isEmpty ? 'photo_${DateTime.now().millisecondsSinceEpoch}.jpg' : picked.name;
      } else {
        final result = await FilePicker.platform.pickFiles(allowMultiple: false);
        if (result == null || result.files.isEmpty) return;
        srcPath = result.files.first.path;
        fileName = result.files.first.name;
      }
      if (srcPath == null) return;
      final dir = await getApplicationDocumentsDirectory();
      final docsDir = Directory(p.join(dir.path, 'documents'));
      if (!await docsDir.exists()) await docsDir.create(recursive: true);
      final dest = p.join(docsDir.path, '${DateTime.now().microsecondsSinceEpoch}_$fileName');
      await File(srcPath).copy(dest);

      final ext = p.extension(fileName).toLowerCase();
      var type = ext.contains('pdf') ? 'PDF' : (['.jpg', '.jpeg', '.png', '.webp'].contains(ext) ? 'تصویر' : 'فایل');

      // متادیتا: عنوان، نوع سند و اتصال به پروژه
      final projects = await AppDatabase.query('projects');
      if (!mounted) return;
      final titleCtrl = TextEditingController(text: fileName);
      String? projectId;
      var selectedType = type;
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (c) => StatefulBuilder(builder: (c, setSt) => AlertDialog(
          title: const Text('اطلاعات سند'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: titleCtrl, decoration: const InputDecoration(labelText: 'عنوان')),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              value: selectedType,
              decoration: const InputDecoration(labelText: 'نوع سند'),
              items: ['قرارداد', 'فاکتور', 'رسید بانکی', 'تصویر', 'PDF', 'سند خرید', 'مدرک کارمند', 'فایل']
                  .map((t) => DropdownMenuItem(value: t, child: Text(t, style: const TextStyle(fontSize: 12)))).toList(),
              onChanged: (v) => setSt(() => selectedType = v ?? selectedType),
            ),
            const SizedBox(height: 10),
            SearchSelectField(
              label: 'پروژه مرتبط (اختیاری)',
              icon: Icons.apartment,
              value: projectId,
              allowNone: true,
              noneLabel: 'بدون پروژه',
              searchHint: 'نام پروژه را تایپ کنید…',
              options: searchOptionsFromRows(
                projects,
                label: (p) => (p['name'] ?? '').toString(),
                subtitle: (p) => (p['client_name'] ?? '').toString(),
                keywords: (p) => '${p['code'] ?? ''} ${p['city'] ?? ''}',
              ),
              onChanged: (v) => setSt(() => projectId = v),
            ),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('انصراف')),
            ElevatedButton(onPressed: () => Navigator.pop(c, true), child: const Text('ذخیره')),
          ],
        )),
      );
      if (confirmed != true) {
        try { await File(dest).delete(); } catch (_) {}
        return;
      }
      type = selectedType;
      await AppDatabase.insert('documents', {
        'id': uid('doc'), 'title': titleCtrl.text.trim().isEmpty ? fileName : titleCtrl.text.trim(),
        'type': type, 'file_path': dest, 'project_id': projectId,
        'created_at': DateTime.now().toIso8601String(),
      });
      await AppDatabase.logAudit('document', null, 'create', fileName);
      if (mounted) showAppSnack(context, 'سند ذخیره شد');
    } catch (e) {
      if (mounted) showAppSnack(context, friendlyError(e), isError: true);
    }
  }
}
