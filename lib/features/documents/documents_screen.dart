import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import '../../core/database/app_database.dart';
import '../../core/providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/persian_utils.dart';
import '../../core/widgets/common_widgets.dart';

class DocumentsScreen extends ConsumerStatefulWidget {
  const DocumentsScreen({super.key});
  @override
  ConsumerState<DocumentsScreen> createState() => _DocumentsScreenState();
}

class _DocumentsScreenState extends ConsumerState<DocumentsScreen> {
  @override
  Widget build(BuildContext context) {
    final docs = ref.watch(documentsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('اسناد و فایل‌ها')),
      body: docs.when(
        data: (list) {
          if (list.isEmpty) return const EmptyState(icon: Icons.folder_open, message: 'سندی ثبت نشده است');
          return ListView.builder(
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
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('خطا: $e')),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          await _pickAndSave(context);
          ref.invalidate(documentsProvider);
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

  Future<void> _pickAndSave(BuildContext context) async {
    try {
      final result = await FilePicker.platform.pickFiles(allowMultiple: false);
      if (result == null || result.files.isEmpty) return;
      final file = result.files.first;
      final srcPath = file.path;
      if (srcPath == null) return;
      final dir = await getApplicationDocumentsDirectory();
      final docsDir = Directory(p.join(dir.path, 'documents'));
      if (!await docsDir.exists()) await docsDir.create(recursive: true);
      final dest = p.join(docsDir.path, '${DateTime.now().microsecondsSinceEpoch}_${file.name}');
      await File(srcPath).copy(dest);
      final now = DateTime.now().toIso8601String();
      final ext = p.extension(file.name).toLowerCase();
      final type = ext.contains('pdf') ? 'PDF' : (['.jpg', '.jpeg', '.png', '.webp'].contains(ext) ? 'تصویر' : 'فایل');
      await AppDatabase.insert('documents', {
        'id': uid('doc'), 'title': file.name, 'type': type, 'file_path': dest, 'created_at': now,
      });
      if (mounted) showAppSnack(context, 'سند ذخیره شد');
    } catch (e) {
      if (mounted) showAppSnack(context, 'خطا: $e', isError: true);
    }
  }
}
