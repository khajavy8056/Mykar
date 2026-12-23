import 'dart:io';
import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// انتخاب و نگه‌داری تصویر واقعی (پروفایل کارمند، ابزار، مدیر)
///
/// تصاویر در پوشهٔ داخلی برنامه (`Documents/photos/...`) کپی می‌شوند تا با
/// حذف فایل موقت گالری از بین نروند و در بکاپ هم قابل انتقال باشند.
/// کلید ذخیره‌شده در دیتابیس با پیشوند `file:` است تا از asset/تصویر اینترنتی
/// قابل تفکیک باشد.
class PhotoService {
  PhotoService._();

  static const String filePrefix = 'file:';

  /// انتخاب از گالری یا دوربین + ذخیره در پوشهٔ مشخص
  static Future<String?> pick({required String folder, bool fromCamera = false, int maxWidth = 1200}) async {
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(
        source: fromCamera ? ImageSource.camera : ImageSource.gallery,
        maxWidth: maxWidth.toDouble(),
        imageQuality: 82,
      );
      if (picked == null) return null;
      final bytes = await picked.readAsBytes();
      final path = await saveBytes(bytes, folder, name: picked.name);
      return path == null ? null : encode(path);
    } catch (_) {
      return null;
    }
  }

  static Future<String?> saveBytes(Uint8List bytes, String folder, {String? name}) async {
    try {
      final dir = await getApplicationDocumentsDirectory();
      final target = Directory(p.join(dir.path, 'photos', folder));
      if (!await target.exists()) await target.create(recursive: true);
      final ext = _extension(name);
      final fileName = '${DateTime.now().microsecondsSinceEpoch}$ext';
      final file = File(p.join(target.path, fileName));
      await file.writeAsBytes(bytes, flush: true);
      return file.path;
    } catch (_) {
      return null;
    }
  }

  static String _extension(String? name) {
    final n = (name ?? '').toLowerCase();
    if (n.endsWith('.png')) return '.png';
    if (n.endsWith('.webp')) return '.webp';
    return '.jpg';
  }

  static String encode(String path) => '$filePrefix$path';

  /// مسیر فایل محلی از کلید ذخیره‌شده در دیتابیس (اگر کلید فایل باشد)
  static String? localPath(String? key) {
    if (key == null || key.isEmpty) return null;
    if (key.startsWith(filePrefix)) return key.substring(filePrefix.length);
    if (key.startsWith('/')) return key; // مسیر خام (سازگاری با نسخه‌های قبلی)
    return null;
  }

  static bool isLocalFile(String? key) => localPath(key) != null;

  static bool isNetwork(String? key) => key != null && (key.startsWith('http://') || key.startsWith('https://'));

  /// آیا فایل هنوز روی دستگاه هست؟
  static Future<bool> exists(String? key) async {
    final path = localPath(key);
    if (path == null) return false;
    try {
      return File(path).exists();
    } catch (_) {
      return false;
    }
  }

  static Future<void> deleteKey(String? key) async {
    final path = localPath(key);
    if (path == null) return;
    try {
      final f = File(path);
      if (await f.exists()) await f.delete();
    } catch (_) {}
  }
}
