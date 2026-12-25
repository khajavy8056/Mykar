import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';

import 'app_colors.dart';

/// سیستم تصویری اپ: آیکون‌ها، پس‌زمینه‌ها، آواتارها و گرادیان‌ها
/// همه انتخاب‌ها با «کلید رشته‌ای» در دیتابیس ذخیره می‌شوند تا پایدار بمانند.
class Decor {
  // ---------------------------------------------------------------------------
  // آیکون پروژه‌ها — ۵۰ گزینه
  // ---------------------------------------------------------------------------
  static const List<IconData> projectIcons = [
    Icons.apartment,
    Icons.home_work,
    Icons.business,
    Icons.domain,
    Icons.location_city,
    Icons.storefront,
    Icons.warehouse,
    Icons.factory,
    Icons.construction,
    Icons.engineering,
    Icons.handyman,
    Icons.plumbing,
    Icons.electrical_services,
    Icons.water_damage,
    Icons.ac_unit,
    Icons.solar_power,
    Icons.bolt,
    Icons.water_drop,
    Icons.kitchen,
    Icons.roofing,
    Icons.architecture,
    Icons.square_foot,
    Icons.straighten,
    Icons.layers,
    Icons.grid_view,
    Icons.dashboard,
    Icons.maps_home_work,
    Icons.holiday_village,
    Icons.house,
    Icons.cottage,
    Icons.business_center,
    Icons.gavel,
    Icons.description,
    Icons.request_quote,
    Icons.receipt_long,
    Icons.calculate,
    Icons.savings,
    Icons.payments,
    Icons.account_balance,
    Icons.account_balance_wallet,
    Icons.trending_up,
    Icons.pie_chart,
    Icons.bar_chart,
    Icons.insights,
    Icons.precision_manufacturing,
    Icons.build_circle,
    Icons.carpenter,
    Icons.hardware,
    Icons.format_paint,
    Icons.local_shipping,
  ];

  // ---------------------------------------------------------------------------
  // آیکون ابزارها — ۴۰ گزینه
  // ---------------------------------------------------------------------------
  static const List<IconData> toolIcons = [
    Icons.handyman,
    Icons.build,
    Icons.hardware,
    Icons.carpenter,
    Icons.construction,
    Icons.plumbing,
    Icons.electrical_services,
    Icons.power,
    Icons.bolt,
    Icons.flash_on,
    Icons.water_drop,
    Icons.ac_unit,
    Icons.precision_manufacturing,
    Icons.engineering,
    Icons.science,
    Icons.straighten,
    Icons.square_foot,
    Icons.architecture,
    Icons.format_paint,
    Icons.brush,
    Icons.cleaning_services,
    Icons.agriculture,
    Icons.local_shipping,
    Icons.warehouse,
    Icons.inventory_2,
    Icons.inventory,
    Icons.kitchen,
    Icons.local_laundry_service,
    Icons.camera_alt,
    Icons.videocam,
    Icons.photo_camera,
    Icons.scanner,
    Icons.qr_code_scanner,
    Icons.router,
    Icons.wifi,
    Icons.cable,
    Icons.electric_meter,
    Icons.propane_tank,
    Icons.grid_on,
    Icons.build_circle,
  ];

  // ---------------------------------------------------------------------------
  // پس‌زمینه‌های پروژه/کارمند — ۱۸ تصویر اختصاصی
  // ۸ تصویر ثابت + ۱۰ گیف متحرک با تم **پنل خورشیدی** (زوم/پن آرام، نور
  // کشویی و ذرات ریز نور — تحرک ملایم، بدون شلوغی)
  // (به‌صورت تصادفی به پروژه‌ها و پروفایل‌ها داده می‌شوند)
  // ---------------------------------------------------------------------------
  static const List<String> backdrops = [
    'assets/backdrops/bd1.jpg',
    'assets/backdrops/bd2.jpg',
    'assets/backdrops/bd3.jpg',
    'assets/backdrops/bd4.jpg',
    'assets/backdrops/bd5.jpg',
    'assets/backdrops/bd6.jpg',
    'assets/backdrops/bd7.jpg',
    'assets/backdrops/bd8.jpg',
    // ── گیف‌های متحرک (تحرک ریز) ──
    'assets/backdrops/bd9.gif',
    'assets/backdrops/bd10.gif',
    'assets/backdrops/bd11.gif',
    'assets/backdrops/bd12.gif',
    'assets/backdrops/bd13.gif',
    'assets/backdrops/bd14.gif',
    'assets/backdrops/bd15.gif',
    'assets/backdrops/bd16.gif',
    'assets/backdrops/bd17.gif',
    'assets/backdrops/bd18.gif',
  ];

  /// فقط پس‌زمینه‌های متحرک (برای نشان دادن در انتخاب‌گر با برچسب «متحرک»)
  static const List<String> animatedBackdrops = [
    'assets/backdrops/bd9.gif',
    'assets/backdrops/bd10.gif',
    'assets/backdrops/bd11.gif',
    'assets/backdrops/bd12.gif',
    'assets/backdrops/bd13.gif',
    'assets/backdrops/bd14.gif',
    'assets/backdrops/bd15.gif',
    'assets/backdrops/bd16.gif',
    'assets/backdrops/bd17.gif',
    'assets/backdrops/bd18.gif',
  ];

  // ---------------------------------------------------------------------------
  // آواتارهای پیش‌فرض کارکنان
  // ---------------------------------------------------------------------------
  static const List<String> avatars = [
    'assets/avatars/av1.jpg',
    'assets/avatars/av2.jpg',
    'assets/avatars/av3.jpg',
    'assets/avatars/av4.jpg',
  ];

  // ---------------------------------------------------------------------------
  // گرادیان‌های سه‌بعدی
  // ---------------------------------------------------------------------------
  static const List<LinearGradient> gradients = [
    AppColors.primaryGradient,
    AppColors.greenGradient,
    AppColors.blueGradient,
    AppColors.purpleGradient,
    AppColors.orangeGradient,
    LinearGradient(begin: Alignment.topRight, end: Alignment.bottomLeft, colors: [Color(0xFFE11D48), Color(0xFFFB7185)]),
    LinearGradient(begin: Alignment.topRight, end: Alignment.bottomLeft, colors: [Color(0xFF0F766E), Color(0xFF2DD4BF)]),
    LinearGradient(begin: Alignment.topRight, end: Alignment.bottomLeft, colors: [Color(0xFF1E293B), Color(0xFF64748B)]),
  ];

  static const List<Color> palette = [
    AppColors.primary,
    AppColors.secondary,
    Color(0xFF2563EB),
    Color(0xFF7C3AED),
    Color(0xFFF59E0B),
    Color(0xFF16A34A),
    Color(0xFFE11D48),
    Color(0xFF0F766E),
  ];

  // ---------------------------------------------------------------------------
  // کمکی‌ها
  // ---------------------------------------------------------------------------
  static final Random _rnd = Random();

  /// کلید آیکون از ایندکس: `pi:12` (پروژه) یا `ti:3` (ابزار)
  static String iconKey(List<IconData> set, IconData icon) {
    final i = set.indexOf(icon);
    final prefix = identical(set, projectIcons) ? 'pi' : 'ti';
    return '$prefix:${i < 0 ? 0 : i}';
  }

  static IconData resolveIcon(String? key, {bool tool = false}) {
    final set = tool ? toolIcons : projectIcons;
    if (key == null || key.isEmpty) return set[0];
    final parts = key.split(':');
    final idx = int.tryParse(parts.last) ?? 0;
    return set[idx.clamp(0, set.length - 1)];
  }

  static String randomIconKey({bool tool = false}) {
    final set = tool ? toolIcons : projectIcons;
    return '${tool ? 'ti' : 'pi'}:${_rnd.nextInt(set.length)}';
  }

  static String randomBackdrop() => backdrops[_rnd.nextInt(backdrops.length)];

  static String randomAvatar() => avatars[_rnd.nextInt(avatars.length)];

  static String colorKey(Color c) => '#${c.value.toRadixString(16).padLeft(8, '0').substring(2)}';

  static Color resolveColor(String? key, {Color fallback = AppColors.primary}) {
    if (key == null || key.isEmpty) return fallback;
    try {
      final hex = key.replaceAll('#', '');
      return Color(int.parse('FF$hex', radix: 16));
    } catch (_) {
      return fallback;
    }
  }

  static String randomColorKey() => colorKey(palette[_rnd.nextInt(palette.length)]);

  static LinearGradient gradientOf(String? colorKey, {int index = 0}) {
    final c = resolveColor(colorKey, fallback: palette[index % palette.length]);
    return LinearGradient(
      begin: Alignment.topRight,
      end: Alignment.bottomLeft,
      colors: [Color.lerp(c, Colors.black, 0.18)!, Color.lerp(c, Colors.white, 0.16)!],
    );
  }

  /// تصویر پس‌زمینه با شفافیت ملایم برای هدر کارت پروژه
  static String backdropOf(String? key) {
    if (key == null || key.isEmpty) return backdrops[0];
    return key;
  }
}

/// آواتار کارمند: تصویر پیش‌فرض ذخیره‌شده یا حرف اول نام با گرادیان
class EmployeeAvatar extends StatelessWidget {
  final String? assetKey;
  final String name;
  final double size;
  const EmployeeAvatar({super.key, this.assetKey, required this.name, this.size = 48});

  @override
  Widget build(BuildContext context) {
    final hasAsset = assetKey != null && assetKey!.isNotEmpty;
    final initial = name.trim().isEmpty ? 'ک' : name.trim()[0];
    final idx = (name.codeUnits.fold<int>(0, (a, b) => a + b)) % Decor.gradients.length;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: hasAsset ? null : Decor.gradients[idx],
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.12), blurRadius: 8, offset: const Offset(0, 3)),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      alignment: Alignment.center,
      child: hasAsset
          ? _imageOf(assetKey!, initial, size)
          : Text(initial, style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: size * 0.4)),
    );
  }

  /// تصویر واقعی از فایل/شبکه، یا asset قدیمی، با بازگشت به حرف اول نام
  Widget _imageOf(String key, String initial, double size) {
    final fallback = Text(initial, style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: size * 0.4));
    if (key.startsWith('file:') || key.startsWith('/')) {
      final path = key.startsWith('file:') ? key.substring(5) : key;
      return Image.file(File(path), fit: BoxFit.cover, width: size, height: size, errorBuilder: (c, e, s) => fallback);
    }
    if (key.startsWith('http://') || key.startsWith('https://')) {
      return Image.network(key, fit: BoxFit.cover, width: size, height: size, errorBuilder: (c, e, s) => fallback);
    }
    return Image.asset(key, fit: BoxFit.cover, width: size, height: size, errorBuilder: (c, e, s) => fallback);
  }
}

/// انتخابگر آیکون — شبکه‌ای، با انتخاب زنده
class IconPickerSheet extends StatelessWidget {
  final bool tool;
  final String? selected;
  final ValueChanged<String> onPick;
  const IconPickerSheet({super.key, this.tool = false, this.selected, required this.onPick});

  @override
  Widget build(BuildContext context) {
    final set = tool ? Decor.toolIcons : Decor.projectIcons;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(tool ? 'آیکون ابزار را انتخاب کنید' : 'آیکون پروژه را انتخاب کنید',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
          const SizedBox(height: 12),
          SizedBox(
            height: 300,
            child: GridView.builder(
              itemCount: set.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 6, mainAxisSpacing: 10, crossAxisSpacing: 10),
              itemBuilder: (c, i) {
                final key = '${tool ? 'ti' : 'pi'}:$i';
                final active = key == selected;
                return GestureDetector(
                  onTap: () {
                    Navigator.pop(context);
                    onPick(key);
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    decoration: BoxDecoration(
                      gradient: active ? AppColors.primaryGradient : null,
                      color: active ? null : (isDark ? Colors.white.withOpacity(0.05) : Colors.black.withOpacity(0.03)),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: active ? Colors.transparent : (isDark ? Colors.white12 : Colors.black12)),
                      boxShadow: active
                          ? [BoxShadow(color: AppColors.primary.withOpacity(0.35), blurRadius: 10, offset: const Offset(0, 4))]
                          : null,
                    ),
                    child: Icon(set[i], size: 22, color: active ? Colors.white : AppColors.textSecondary(Theme.of(context).brightness)),
                  ),
                );
              },
            ),
          ),
        ]),
      ),
    );
  }
}

/// انتخابگر پس‌زمینه
class BackdropPickerSheet extends StatelessWidget {
  final String? selected;
  final ValueChanged<String> onPick;
  const BackdropPickerSheet({super.key, this.selected, required this.onPick});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('پس‌زمینه پروژه', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
          const SizedBox(height: 12),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 1.8,
            children: Decor.backdrops.map((b) {
              final active = b == selected;
              final animated = b.toLowerCase().endsWith('.gif');
              return GestureDetector(
                onTap: () {
                  Navigator.pop(context);
                  onPick(b);
                },
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: active ? AppColors.secondary : Colors.transparent, width: 3),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Stack(fit: StackFit.expand, children: [
                    Image.asset(b, fit: BoxFit.cover,
                        errorBuilder: (c, e, s) => Container(color: AppColors.primary.withOpacity(0.2))),
                    if (animated)
                      Positioned(
                        left: 6,
                        bottom: 6,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: Colors.black.withOpacity(0.55),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Row(mainAxisSize: MainAxisSize.min, children: [
                            Icon(Icons.play_circle_fill, size: 11, color: Colors.white),
                            SizedBox(width: 3),
                            Text('متحرک', style: TextStyle(fontSize: 8.5, color: Colors.white)),
                          ]),
                        ),
                      ),
                  ]),
                ),
              );
            }).toList(),
          ),
        ]),
      ),
    );
  }
}

/// انتخابگر آواتار کارمند
class AvatarPickerSheet extends StatelessWidget {
  final String? selected;
  final ValueChanged<String> onPick;
  const AvatarPickerSheet({super.key, this.selected, required this.onPick});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('تصویر پروفایل کارمند', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
          const SizedBox(height: 12),
          Row(children: Decor.avatars.map((a) {
            final active = a == selected;
            return Expanded(
              child: GestureDetector(
                onTap: () {
                  Navigator.pop(context);
                  onPick(a);
                },
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: active ? AppColors.secondary : Colors.transparent, width: 3),
                  ),
                  child: ClipOval(child: Image.asset(a, fit: BoxFit.cover, height: 64, width: 64,
                      errorBuilder: (c, e, s) => const SizedBox(height: 64, width: 64))),
                ),
              ),
            );
          }).toList()),
        ]),
      ),
    );
  }
}

/// تصویر کوچک یک رکورد (ابزار/قطعه/پروژه): اگر عکس واقعی دارد همان، وگرنه آیکون
class EntityThumb extends StatelessWidget {
  final String? photoKey;
  final IconData icon;
  final Color color;
  final double size;
  final double radius;
  const EntityThumb({
    super.key,
    this.photoKey,
    required this.icon,
    required this.color,
    this.size = 44,
    this.radius = 14,
  });

  @override
  Widget build(BuildContext context) {
    final key = photoKey ?? '';
    final path = key.startsWith('file:')
        ? key.substring(5)
        : (key.startsWith('/') ? key : null);
    // تصاویر باندل‌شده (دمو/پیش‌فرض) — با پیشوند asset: یا مسیر assets/
    final asset = key.startsWith('asset:')
        ? key.substring(6)
        : (key.startsWith('assets/') ? key : null);
    final net = PhotoServiceKey.isNetwork(photoKey) ? photoKey : null;
    Widget fallback = Icon(icon, color: Colors.white, size: size * 0.5);
    Widget? image;
    if (path != null) {
      image = Image.file(File(path), fit: BoxFit.cover, width: size, height: size,
          errorBuilder: (c, e, s) => fallback);
    } else if (asset != null) {
      image = Image.asset(asset, fit: BoxFit.cover, width: size, height: size,
          errorBuilder: (c, e, s) => fallback);
    } else if (net != null) {
      image = Image.network(net, fit: BoxFit.cover, width: size, height: size,
          errorBuilder: (c, e, s) => fallback);
    }
    return Container(
      width: size,
      height: size,
      clipBehavior: Clip.antiAlias,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        gradient: image == null ? LinearGradient(colors: [color.withOpacity(0.95), color.withOpacity(0.55)]) : null,
        borderRadius: BorderRadius.circular(radius),
        boxShadow: [BoxShadow(color: color.withOpacity(0.3), blurRadius: 10, offset: const Offset(0, 4))],
      ),
      child: image ?? fallback,
    );
  }
}

/// بررسی نوع کلید تصویر بدون وابستگی به سرویس‌ها
class PhotoServiceKey {
  PhotoServiceKey._();
  static bool isNetwork(String? key) => key != null && (key.startsWith('http://') || key.startsWith('https://'));
}
