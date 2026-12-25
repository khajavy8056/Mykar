import 'dart:io';

import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import 'export_paths.dart';

/// پیام پایان خروجی: «فایل ساخته شد» + مسیر دقیق ذخیره + سه گزینهٔ
/// **باز کردن / اشتراک‌گذاری / بستن**.
///
/// مسیر همیشه نمایش داده می‌شود تا کاربر بداند فایل کجا ذخیره شده است.
Future<void> showExportResultDialog(
  BuildContext context, {
  required File file,
  required String title,
  int? sizeBytes,
  String? displayPath,
  String? note,
  required Future<bool> Function() onOpen,
  required Future<void> Function() onShare,
}) async {
  if (!context.mounted) return;

  await showDialog<void>(
    context: context,
    builder: (c) {
      final muted = AppColors.textMuted(Theme.of(c).brightness);
      return AlertDialog(
        titlePadding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
        contentPadding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
        title: Row(children: [
          const Icon(Icons.check_circle, color: AppColors.success, size: 22),
          const SizedBox(width: 8),
          Expanded(child: Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold))),
        ]),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.primary.withOpacity(0.07),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.primary.withOpacity(0.35)),
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('مسیر ذخیره:', style: TextStyle(fontSize: 10, color: muted)),
                const SizedBox(height: 3),
                SelectableText(
                  displayPath ?? ExportPaths.displayPath(file.path),
                  style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, height: 1.6),
                ),
                if (sizeBytes != null) ...[
                  const SizedBox(height: 4),
                  Text('حجم فایل: ${ExportPaths.sizeText(sizeBytes)}', style: TextStyle(fontSize: 10, color: muted)),
                ],
              ]),
            ),
            const SizedBox(height: 10),
            Text(
                note ??
                    'می‌توانید فایل را همین‌جا باز کنید یا برای دیگران بفرستید.',
                style: TextStyle(fontSize: 10.5, color: muted)),
            const SizedBox(height: 12),
            // سه گزینه، تمام‌عرض و پشت‌سرهم تا هیچ‌کدام پنهان یا بریده نشود
            SizedBox(
              height: 42,
              child: ElevatedButton.icon(
                onPressed: () async {
                  final messenger = ScaffoldMessenger.maybeOf(c);
                  final ok = await onOpen();
                  if (!ok && messenger != null) {
                    messenger.showSnackBar(
                      const SnackBar(
                        content: Text('برنامه‌ای برای باز کردن این فایل پیدا نشد — دکمهٔ «اشتراک‌گذاری» فهرست برنامه‌ها را باز می‌کند'),
                        duration: Duration(seconds: 5),
                      ),
                    );
                  }
                },
                icon: const Icon(Icons.open_in_new, size: 16),
                label: const Text('باز کردن', style: TextStyle(fontSize: 12), maxLines: 1, overflow: TextOverflow.ellipsis),
              ),
            ),
            const SizedBox(height: 6),
            SizedBox(
              height: 42,
              child: OutlinedButton.icon(
                onPressed: () => onShare(),
                icon: const Icon(Icons.share, size: 16),
                label: const Text('اشتراک‌گذاری', style: TextStyle(fontSize: 12), maxLines: 1, overflow: TextOverflow.ellipsis),
              ),
            ),
            const SizedBox(height: 6),
            SizedBox(
              height: 42,
              child: TextButton(
                onPressed: () => Navigator.pop(c),
                child: const Text('بستن', style: TextStyle(fontSize: 12)),
              ),
            ),
          ],
        ),
      );
    },
  );
}
