import 'package:flutter/material.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/network/api_endpoints.dart';
import 'package:barwah_app/core/network/json_read.dart';
import 'package:barwah_app/core/network/ops_api.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/admin/presentation/utils/admin_text.dart';

/// Where a user-app notification goes: every governorate ([governorateId]
/// null), or one governorate and some of its cities ([cityIds] empty = all of
/// its cities). Only accounts whose saved governorate / city is inside it get
/// the notification (the server filters).
@immutable
class NotificationArea {
  const NotificationArea({this.governorateId, this.cityIds = const {}, this.label = ''});

  static const everywhere = NotificationArea();

  final int? governorateId;
  final Set<int> cityIds;

  /// Arabic text of the area, for the confirmation dialog.
  final String label;

  bool get isEverywhere => governorateId == null;

  /// Query parameters for `broadcast-users/count`.
  Map<String, Object?> get query => {
        if (governorateId != null) 'governorateId': governorateId,
        if (governorateId != null && cityIds.isNotEmpty) 'cityIds': cityIds.join(','),
      };

  /// Body fields for the send calls.
  Map<String, Object?> get body => {
        if (governorateId != null) 'governorateId': governorateId,
        if (governorateId != null) 'cityIds': cityIds.toList(),
      };
}

/// `api/Places/Egypt`, loaded once per app run.
class _Places {
  static List<Map<String, dynamic>>? _cache;

  static Future<List<Map<String, dynamic>>> load() async {
    final have = _cache;
    if (have != null) return have;
    final rows = asJsonList(await sl<OpsApi>().get(ApiEndpoints.egyptPlaces));
    if (rows.isNotEmpty) _cache = rows;
    return rows;
  }
}

/// Picks a [NotificationArea]: "all governorates" or a governorate and, inside
/// it, all cities or chosen ones.
class NotificationAreaPicker extends StatefulWidget {
  const NotificationAreaPicker({super.key, required this.value, required this.onChanged, this.enabled = true});

  final NotificationArea value;
  final ValueChanged<NotificationArea> onChanged;
  final bool enabled;

  @override
  State<NotificationAreaPicker> createState() => _NotificationAreaPickerState();
}

class _NotificationAreaPickerState extends State<NotificationAreaPicker> {
  List<Map<String, dynamic>> _places = const [];
  bool _loading = true;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failed = false;
    });
    final r = await OpsApi.guard(_Places.load);
    if (!mounted) return;
    setState(() {
      _loading = false;
      r.fold((_) => _failed = true, (rows) {
        _places = rows;
        _failed = rows.isEmpty;
      });
    });
  }

  Map<String, dynamic>? get _gov {
    final id = widget.value.governorateId;
    if (id == null) return null;
    for (final g in _places) {
      if (g.integer('id') == id) return g;
    }
    return null;
  }

  void _emit(int? governorateId, Set<int> cities) {
    if (governorateId == null) {
      widget.onChanged(NotificationArea.everywhere);
      return;
    }
    final gov = _places.firstWhere((g) => g.integer('id') == governorateId, orElse: () => const {});
    final govName = gov.str('ar');
    final names = [
      for (final c in gov.objs('cities'))
        if (cities.contains(c.integer('id'))) c.str('ar'),
    ];
    final label = cities.isEmpty ? 'محافظة $govName (كل المدن)' : '$govName: ${names.join('، ')}';
    widget.onChanged(NotificationArea(governorateId: governorateId, cityIds: Set.unmodifiable(cities), label: label));
  }

  @override
  Widget build(BuildContext context) {
    final value = widget.value;
    final enabled = widget.enabled && !_loading && !_failed;
    final gov = _gov;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            Icon(Icons.place_outlined, size: 18, color: AppColors.infoDark),
            const SizedBox(width: 6),
            Expanded(
              child: Text(adminText(context, ar: 'نطاق الإشعار', en: 'Notification area'),
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppColors.ink)),
            ),
            if (_loading)
              const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
            else if (_failed)
              TextButton(onPressed: _load, child: Text(adminText(context, ar: 'إعادة تحميل', en: 'Reload'))),
          ]),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            ChoiceChip(
              selected: value.isEverywhere,
              onSelected: enabled ? (_) => _emit(null, const {}) : null,
              avatar: const Icon(Icons.public, size: 16),
              label: Text(adminText(context, ar: 'بدون نطاق (كل المحافظات)', en: 'No area (everywhere)')),
            ),
            ChoiceChip(
              selected: !value.isEverywhere,
              onSelected: enabled && _places.isNotEmpty
                  ? (_) => value.isEverywhere ? _emit(_places.first.integer('id'), const {}) : null
                  : null,
              avatar: const Icon(Icons.map_outlined, size: 16),
              label: Text(adminText(context, ar: 'نطاق معيّن', en: 'Specific area')),
            ),
          ]),
          if (!value.isEverywhere && _places.isNotEmpty) ...[
            const SizedBox(height: 10),
            DropdownButtonFormField<int>(
              initialValue: value.governorateId,
              isExpanded: true,
              decoration: InputDecoration(
                labelText: adminText(context, ar: 'المحافظة', en: 'Governorate'),
                border: const OutlineInputBorder(),
                isDense: true,
              ),
              items: [
                for (final g in _places)
                  DropdownMenuItem(value: g.integer('id'), child: Text(adminText(context, ar: g.str('ar'), en: g.str('en', g.str('ar'))))),
              ],
              onChanged: enabled ? (id) => _emit(id, const {}) : null,
            ),
            if (gov != null) ...[
              const SizedBox(height: 10),
              Text(adminText(context, ar: 'المدن (من غير اختيار = كل مدن المحافظة)', en: 'Cities (none = the whole governorate)'),
                  style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
              const SizedBox(height: 6),
              Wrap(spacing: 6, runSpacing: 6, children: [
                FilterChip(
                  selected: value.cityIds.isEmpty,
                  onSelected: enabled ? (_) => _emit(value.governorateId, const {}) : null,
                  label: Text(adminText(context, ar: 'كل المدن', en: 'All cities')),
                ),
                for (final c in gov.objs('cities'))
                  FilterChip(
                    selected: value.cityIds.contains(c.integer('id')),
                    onSelected: enabled
                        ? (on) {
                            final next = {...value.cityIds};
                            on ? next.add(c.integer('id')) : next.remove(c.integer('id'));
                            _emit(value.governorateId, next);
                          }
                        : null,
                    label: Text(adminText(context, ar: c.str('ar'), en: c.str('en', c.str('ar')))),
                  ),
              ]),
            ],
          ],
        ],
      ),
    );
  }
}
