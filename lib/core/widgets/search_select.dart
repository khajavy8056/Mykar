import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../utils/smart_search.dart';

/// یک گزینهٔ قابل انتخاب در [SearchSelectField] / [showSearchPicker]
class SearchOption {
  final String id;
  final String label;

  /// زیرنویس کوچک (مثلاً کارفرما یا کد)
  final String? subtitle;

  /// متن اضافه که در جستجو هم بررسی می‌شود (کد، موبایل، …)
  final String? keywords;

  /// گزینه‌های غیرفعال/بسته کم‌رنگ نمایش داده می‌شوند
  final bool dimmed;

  const SearchOption({
    required this.id,
    required this.label,
    this.subtitle,
    this.keywords,
    this.dimmed = false,
  });

  /// جستجوی کلمه‌محور: «نیلوفر» عبارت «مجتمع تجاری و صنعتی نیلوفر» را هم پیدا می‌کند
  bool matches(String q) => SmartSearch.matches('$label ${subtitle ?? ''} ${keywords ?? ''}', q);
}

/// انتخاب‌گر جستجو‌دار: به‌جای لیست بازشوندهٔ بلند، یک شیت با کادر جستجو باز
/// می‌شود و با هر حرف، فهرست همان‌جا فیلتر می‌شود.
Future<SearchOption?> showSearchPicker(
  BuildContext context, {
  required String title,
  required List<SearchOption> options,
  String? selectedId,
  String searchHint = 'تایپ کنید تا فیلتر شود…',
  String emptyText = 'موردی پیدا نشد',
  bool allowNone = false,
  String noneLabel = 'بدون انتخاب',
}) {
  return showModalBottomSheet<SearchOption>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (c) => _SearchPickerSheet(
      title: title,
      options: options,
      selectedId: selectedId,
      searchHint: searchHint,
      emptyText: emptyText,
      allowNone: allowNone,
      noneLabel: noneLabel,
    ),
  );
}

class _SearchPickerSheet extends StatefulWidget {
  final String title;
  final List<SearchOption> options;
  final String? selectedId;
  final String searchHint;
  final String emptyText;
  final bool allowNone;
  final String noneLabel;

  const _SearchPickerSheet({
    required this.title,
    required this.options,
    required this.selectedId,
    required this.searchHint,
    required this.emptyText,
    required this.allowNone,
    required this.noneLabel,
  });

  @override
  State<_SearchPickerSheet> createState() => _SearchPickerSheetState();
}

class _SearchPickerSheetState extends State<_SearchPickerSheet> {
  String _query = '';
  final TextEditingController _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  List<SearchOption> get _filtered {
    final q = _query.trim();
    if (q.isEmpty) return widget.options;
    return widget.options.where((o) => o.matches(q)).toList();
  }

  @override
  Widget build(BuildContext context) {
    final muted = AppColors.textMuted(Theme.of(context).brightness);
    final filtered = _filtered;
    final media = MediaQuery.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
      child: SizedBox(
        height: media.size.height * 0.75,
        child: SafeArea(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Row(children: [
                Expanded(child: Text(widget.title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14))),
                Text('${filtered.length} مورد', style: TextStyle(fontSize: 10, color: muted)),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: TextField(
                controller: _controller,
                autofocus: false,
                decoration: InputDecoration(
                  isDense: true,
                  hintText: widget.searchHint,
                  prefixIcon: const Icon(Icons.search, size: 20),
                  suffixIcon: _query.isEmpty
                      ? null
                      : IconButton(
                          icon: const Icon(Icons.close, size: 18),
                          onPressed: () {
                            _controller.clear();
                            setState(() => _query = '');
                          },
                        ),
                ),
                onChanged: (v) => setState(() => _query = v),
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: filtered.isEmpty && !widget.allowNone
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                          Icon(Icons.search_off, size: 40, color: muted),
                          const SizedBox(height: 8),
                          Text(widget.emptyText, style: TextStyle(fontSize: 12, color: muted), textAlign: TextAlign.center),
                        ]),
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.only(bottom: 16),
                      itemCount: filtered.length + (widget.allowNone ? 1 : 0),
                      itemBuilder: (c, i) {
                        if (widget.allowNone && i == 0) {
                          return ListTile(
                            dense: true,
                            leading: const Icon(Icons.block, size: 18, color: Colors.grey),
                            title: Text(widget.noneLabel, style: const TextStyle(fontSize: 12.5)),
                            onTap: () => Navigator.pop(c, const SearchOption(id: '', label: '')),
                          );
                        }
                        final o = filtered[widget.allowNone ? i - 1 : i];
                        final selected = o.id == widget.selectedId;
                        return ListTile(
                          dense: true,
                          selected: selected,
                          leading: Icon(
                            selected ? Icons.radio_button_checked : Icons.radio_button_unchecked,
                            size: 18,
                            color: selected ? AppColors.primary : muted,
                          ),
                          title: Text(
                            o.label,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: selected ? FontWeight.bold : FontWeight.normal,
                              color: o.dimmed ? muted : null,
                            ),
                          ),
                          subtitle: (o.subtitle?.isNotEmpty ?? false)
                              ? Text(o.subtitle!, style: TextStyle(fontSize: 10, color: muted))
                              : null,
                          onTap: () => Navigator.pop(c, o),
                        );
                      },
                    ),
            ),
          ]),
        ),
      ),
    );
  }
}

/// فیلد انتخاب با جستجو — جایگزین DropdownButtonFormField برای فهرست‌های بلند.
///
/// - با لمس، شیت جستجو باز می‌شود و با هر حرف فهرست فیلتر می‌شود.
/// - `initialValue`/`value` را از بیرون بدهید؛ انتخاب جدید از `onChanged` برمی‌گردد.
class SearchSelectField extends StatelessWidget {
  final String label;
  final List<SearchOption> options;
  final String? value;
  final ValueChanged<String?> onChanged;
  final IconData? icon;
  final String searchHint;
  final String emptyText;
  final bool allowNone;
  final String noneLabel;
  final String? Function(String?)? validator;
  final bool enabled;
  final bool isDense;

  const SearchSelectField({
    super.key,
    required this.label,
    required this.options,
    required this.value,
    required this.onChanged,
    this.icon,
    this.searchHint = 'تایپ کنید تا فیلتر شود…',
    this.emptyText = 'موردی پیدا نشد',
    this.allowNone = false,
    this.noneLabel = 'بدون انتخاب',
    this.validator,
    this.enabled = true,
    this.isDense = true,
  });

  SearchOption? get _selected {
    if (value == null) return null;
    for (final o in options) {
      if (o.id == value) return o;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final muted = AppColors.textMuted(Theme.of(context).brightness);
    final selected = _selected;
    return FormField<String>(
      initialValue: value,
      validator: validator,
      builder: (state) => InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: !enabled
            ? null
            : () async {
                final picked = await showSearchPicker(
                  context,
                  title: label,
                  options: options,
                  selectedId: value,
                  searchHint: searchHint,
                  emptyText: emptyText,
                  allowNone: allowNone,
                  noneLabel: noneLabel,
                );
                if (picked == null) return;
                final newId = picked.id.isEmpty ? null : picked.id;
                state.didChange(newId);
                onChanged(newId);
              },
        child: InputDecorator(
          isEmpty: selected == null,
          decoration: InputDecoration(
            labelText: label,
            isDense: isDense,
            prefixIcon: icon == null ? null : Icon(icon, size: 20),
            suffixIcon: const Icon(Icons.expand_more, size: 20),
            errorText: state.errorText,
            helperText: null,
          ),
          child: Text(
            selected?.label ?? (allowNone ? noneLabel : 'انتخاب کنید…'),
            style: TextStyle(
              fontSize: 13,
              color: selected == null ? muted : null,
              fontWeight: selected == null ? FontWeight.normal : FontWeight.w600,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ),
    );
  }
}

/// ساخت سریع گزینه‌ها از ردیف‌های دیتابیس (پروژه/کارمند/ابزار/…)
List<SearchOption> searchOptionsFromRows(
  Iterable<Map<String, dynamic>> rows, {
  String idKey = 'id',
  required String Function(Map<String, dynamic> row) label,
  String? Function(Map<String, dynamic> row)? subtitle,
  String? Function(Map<String, dynamic> row)? keywords,
  bool Function(Map<String, dynamic> row)? dimmed,
}) {
  return rows
      .map((r) => SearchOption(
            id: (r[idKey] ?? '').toString(),
            label: label(r),
            subtitle: subtitle?.call(r),
            keywords: keywords?.call(r),
            dimmed: dimmed?.call(r) ?? false,
          ))
      .where((o) => o.id.isNotEmpty)
      .toList();
}
