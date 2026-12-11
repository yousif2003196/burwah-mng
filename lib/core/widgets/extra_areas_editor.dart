import 'package:flutter/material.dart';

import 'package:barwah_app/core/network/json_read.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';

/// A supervisor's extra areas outside his own governorate, as the server keeps
/// them: one int per place, `governorateId * 10000 + cityId`, where city 0 means
/// the whole governorate (same key as `TmPlace`).
abstract final class AreaKey {
  static const factor = 10000;
  static int of(int governorateId, [int cityId = 0]) => governorateId * factor + cityId;
  // City ids already carry their governorate (governorate * 1000 + n), so a
  // city key is governorate * 11000 + n: from governorate 10 up `key ~/ factor`
  // read the wrong governorate (Beni Suef 18 came out as Minya 19).
  static int governorate(int key) =>
      key % factor == 0 ? key ~/ factor : key ~/ (factor + 1000);
  static int city(int key) =>
      key % factor == 0 ? 0 : key - governorate(key) * factor;
}

/// Loads the cities of a governorate: `[{id, name, nameEn}]`.
typedef CitiesLoader = Future<List<Map<String, dynamic>>> Function(int governorateId);

/// Card listing a supervisor's extra governorates/cities (outside his own
/// governorate), with add / edit / remove. [keys] is changed in place and
/// [onChanged] is called after every change.
class ExtraAreasEditor extends StatefulWidget {
  const ExtraAreasEditor({
    super.key,
    required this.keys,
    required this.primaryGovernorateId,
    required this.governorates,
    required this.loadCities,
    required this.onChanged,
    this.enabled = true,
  });

  final Set<int> keys;
  final int? primaryGovernorateId;

  /// `[{id, ar, en}]`.
  final List<Map<String, dynamic>> governorates;
  final CitiesLoader loadCities;
  final VoidCallback onChanged;
  final bool enabled;

  @override
  State<ExtraAreasEditor> createState() => _ExtraAreasEditorState();
}

class _ExtraAreasEditorState extends State<ExtraAreasEditor> {
  /// Cities already loaded, by governorate.
  final _cities = <int, List<Map<String, dynamic>>>{};

  @override
  void initState() {
    super.initState();
    for (final g in _governorates) {
      _ensureCities(g);
    }
  }

  @override
  void didUpdateWidget(covariant ExtraAreasEditor old) {
    super.didUpdateWidget(old);
    for (final g in _governorates) {
      _ensureCities(g);
    }
  }

  /// The extra governorates, in order, without his own one.
  List<int> get _governorates => (widget.keys.map(AreaKey.governorate).toSet()
        ..remove(widget.primaryGovernorateId))
      .toList()
    ..sort();

  Future<List<Map<String, dynamic>>> _ensureCities(int gov) async {
    final have = _cities[gov];
    if (have != null) return have;
    try {
      final list = await widget.loadCities(gov);
      if (mounted) setState(() => _cities[gov] = list);
      return list;
    } catch (_) {
      return const [];
    }
  }

  String _govName(BuildContext context, int id) {
    final g = widget.governorates.where((x) => x.integer('id') == id).firstOrNull;
    if (g == null) return '$id';
    return isArabic(context) ? g.str('ar') : g.str('en', g.str('ar'));
  }

  String _citiesText(BuildContext context, int gov) {
    if (widget.keys.contains(AreaKey.of(gov))) return tr(context, 'كل المدن', 'All cities');
    final ar = isArabic(context);
    final names = {for (final c in _cities[gov] ?? const <Map<String, dynamic>>[]) c.integer('id'): ar ? c.str('name') : c.str('nameEn', c.str('name'))};
    final ids = widget.keys.where((k) => AreaKey.governorate(k) == gov).map(AreaKey.city).toList()..sort();
    return ids.map((c) => names[c] ?? '$c').join('، ');
  }

  Future<void> _edit(int? gov) async {
    final picked = await showOpsSheet<({int gov, Set<int> keys})>(
      context,
      (_) => _AreaSheet(
        initialGovernorate: gov,
        initialKeys: widget.keys.where((k) => gov != null && AreaKey.governorate(k) == gov).toSet(),
        governorates: widget.governorates
            .where((g) => g.integer('id') != widget.primaryGovernorateId)
            .where((g) => g.integer('id') == gov || !_governorates.contains(g.integer('id')))
            .toList(),
        loadCities: _ensureCities,
      ),
    );
    if (picked == null || !mounted) return;
    setState(() {
      if (gov != null) widget.keys.removeWhere((k) => AreaKey.governorate(k) == gov);
      widget.keys.removeWhere((k) => AreaKey.governorate(k) == picked.gov);
      widget.keys.addAll(picked.keys);
    });
    widget.onChanged();
  }

  void _remove(int gov) {
    setState(() => widget.keys.removeWhere((k) => AreaKey.governorate(k) == gov));
    widget.onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final govs = _governorates;
    return OpsCard(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        OpsSectionTitle(
          tr(context, 'محافظات ومدن إضافية', 'Extra governorates & cities'),
          trailing: OpsPill(
            label: tr(context, 'إضافة', 'Add'),
            icon: Icons.add_rounded,
            selected: false,
            onTap: widget.enabled ? () => _edit(null) : null,
          ),
        ),
        Text(
          govs.isEmpty
              ? tr(context, 'المشرف بيغطي محافظته بس. تقدر تضيف له مدن أو محافظات تانية.',
                  'Covers his own governorate only. You can add cities or governorates from others.')
              : tr(context, 'المشرف بيشوف إعلانات وطلبات المناطق دي كمان وبيوصله إشعاراتها.',
                  'He also sees and is notified about these areas.'),
          style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
        ),
        for (final g in govs)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Row(children: [
              Icon(Icons.place_outlined, size: 18, color: AppColors.primaryDark),
              const SizedBox(width: 6),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(_govName(context, g), style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.ink)),
                  Text(_citiesText(context, g), style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                ]),
              ),
              IconButton(
                tooltip: tr(context, 'تعديل', 'Edit'),
                icon: const Icon(Icons.edit_outlined, size: 20),
                onPressed: widget.enabled ? () => _edit(g) : null,
              ),
              IconButton(
                tooltip: tr(context, 'شيل', 'Remove'),
                icon: Icon(Icons.close_rounded, size: 20, color: AppColors.textSecondary),
                onPressed: widget.enabled ? () => _remove(g) : null,
              ),
            ]),
          ),
      ]),
    );
  }
}

/// Pick one governorate and its cities (all of them = the whole governorate).
class _AreaSheet extends StatefulWidget {
  const _AreaSheet({
    required this.initialGovernorate,
    required this.initialKeys,
    required this.governorates,
    required this.loadCities,
  });

  final int? initialGovernorate;
  final Set<int> initialKeys;
  final List<Map<String, dynamic>> governorates;
  final CitiesLoader loadCities;

  @override
  State<_AreaSheet> createState() => _AreaSheetState();
}

class _AreaSheetState extends State<_AreaSheet> {
  late int? _gov = widget.initialGovernorate;
  List<Map<String, dynamic>>? _cities;
  final _picked = <int>{};

  @override
  void initState() {
    super.initState();
    if (_gov != null) _load(initial: true);
  }

  Future<void> _load({bool initial = false}) async {
    final gov = _gov;
    if (gov == null) return;
    setState(() => _cities = null);
    final list = await widget.loadCities(gov);
    if (!mounted || gov != _gov) return;
    setState(() {
      _cities = list;
      _picked.clear();
      if (initial) {
        _picked.addAll(widget.initialKeys.contains(AreaKey.of(gov))
            ? list.map((c) => c.integer('id'))
            : widget.initialKeys.map(AreaKey.city).where((c) => c != 0));
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final ar = isArabic(context);
    final cities = _cities ?? const <Map<String, dynamic>>[];
    final all = cities.isNotEmpty && _picked.length == cities.length;
    return OpsSheetBody(
      title: tr(context, 'منطقة إضافية', 'Extra area'),
      subtitle: tr(context, 'اختار المحافظة ومدنها', 'Pick the governorate and its cities'),
      icon: Icons.add_location_alt_outlined,
      children: [
        OpsLabel(tr(context, 'المحافظة', 'Governorate'), required: true),
        DropdownButtonFormField<int>(
          initialValue: _gov,
          isExpanded: true,
          hint: Text(tr(context, 'اختار محافظة', 'Pick a governorate')),
          decoration: InputDecoration(
            filled: true,
            fillColor: AppColors.surface,
            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          ),
          items: [
            for (final g in widget.governorates)
              DropdownMenuItem(value: g.integer('id'), child: Text(ar ? g.str('ar') : g.str('en', g.str('ar')))),
          ],
          onChanged: (id) {
            if (id == null || id == _gov) return;
            _gov = id;
            _load();
          },
        ),
        const SizedBox(height: 12),
        if (_gov != null && _cities == null)
          const Padding(padding: EdgeInsets.all(20), child: Center(child: CircularProgressIndicator()))
        else if (cities.isNotEmpty) ...[
          OpsSectionTitle(
            tr(context, 'المدن · اخترت ${_picked.length} من ${cities.length}', 'Cities · ${_picked.length} of ${cities.length}'),
            trailing: TextButton(
              onPressed: () => setState(() => all ? _picked.clear() : _picked.addAll(cities.map((c) => c.integer('id')))),
              child: Text(all ? tr(context, 'إلغاء الكل', 'Clear all') : tr(context, 'اختيار الكل', 'Select all')),
            ),
          ),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final c in cities)
              FilterChip(
                label: Text(ar ? c.str('name') : c.str('nameEn', c.str('name'))),
                selected: _picked.contains(c.integer('id')),
                onSelected: (_) => setState(() {
                  final id = c.integer('id');
                  if (!_picked.remove(id)) _picked.add(id);
                }),
              ),
          ]),
        ],
      ],
      actions: [
        OpsButton(
          label: tr(context, 'تم', 'Done'),
          icon: Icons.check_rounded,
          onPressed: _gov == null || _picked.isEmpty
              ? null
              : () {
                  final gov = _gov!;
                  final keys = all ? {AreaKey.of(gov)} : _picked.map((c) => AreaKey.of(gov, c)).toSet();
                  Navigator.of(context).pop((gov: gov, keys: keys));
                },
        ),
        OpsButton(
          label: tr(context, 'إلغاء', 'Cancel'),
          kind: OpsButtonKind.outline,
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
    );
  }
}
