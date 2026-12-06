import 'package:flutter/material.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/network/json_read.dart';
import 'package:barwah_app/core/network/ops_api.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';

/// منطقة شغل المندوب (محافظة + مدينة) لمدير الحركة والمدير التنفيذي.
/// المندوب اللي ملوش مدينة مش تبع أي مشرف مناديب؛ أول ما مدير الحركة يحدد
/// مدينته بيروح لمشرف المدينة لوحده ويختفي من «طلبات من غير مشرف».
/// مشرف المناديب السيرفر بيرفضله (403) فالكارت مبيظهرش عنده.
class CourierPlaceCard extends StatefulWidget {
  const CourierPlaceCard({super.key, required this.courierId, this.onChanged});

  final int courierId;

  /// اتحددت المدينة (والمندوب ممكن يكون راح لمشرف المدينة).
  final VoidCallback? onChanged;

  @override
  State<CourierPlaceCard> createState() => _CourierPlaceCardState();
}

class _CourierPlaceCardState extends State<CourierPlaceCard> {
  Map<String, dynamic>? _data;

  OpsApi get _api => sl<OpsApi>();
  String get _path => 'api/CouriersSupervisor/couriers/${widget.courierId}/place';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final r = await OpsApi.guard(() async => asJson(await _api.get(_path)));
    if (!mounted) return;
    r.fold((_) {}, (d) => setState(() => _data = d));
  }

  List<Map<String, dynamic>> get _govs => _data?.objs('governorates') ?? const [];

  String _name(Map<String, dynamic> m) => isArabic(context) ? m.str('name') : m.str('nameEn', m.str('name'));

  Future<void> _pick() async {
    final data = _data;
    if (data == null) return;
    final saved = await showOpsSheet<bool>(
      context,
      (_) => _PlaceSheet(
        governorates: _govs,
        governorateId: data.intOrNull('governorateId'),
        cityId: data.intOrNull('cityId'),
        canChangeGovernorate: data.flag('canChangeGovernorate'),
        onSave: (gov, city) => runAction(context, () async {
          final r = await OpsApi.guard(() => _api.put(_path, {'governorateId': gov, 'cityId': city}));
          return r.fold((f) => (ok: false, message: f.message), (s) => (ok: true, message: s.message));
        }),
      ),
    );
    if (saved == true && mounted) {
      await _load();
      widget.onChanged?.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    if (data == null) return const SizedBox.shrink();
    final govId = data.intOrNull('governorateId');
    final cityId = data.intOrNull('cityId');
    final gov = _govs.where((g) => g.integer('id') == govId).firstOrNull;
    final city = gov?.objs('cities').where((c) => c.integer('id') == cityId).firstOrNull;
    final missing = city == null;
    return OpsCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        OpsSectionTitle(tr(context, 'منطقة شغل المندوب', "Courier's work area")),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: missing ? AppColors.warningLight : AppColors.successLight,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Text(
            missing
                ? tr(context, 'المندوب ملوش مدينة${gov == null ? ' ولا محافظة' : ' في ${_name(gov)}'}، فمش تبع أي مشرف مناديب. حدد مدينته عشان يروح لمشرفها.',
                    'No city${gov == null ? ' or governorate' : ' in ${_name(gov)}'}, so no couriers supervisor follows him. Set his city to hand him over.')
                : '${_name(city)} · ${_name(gov!)}',
            style: TextStyle(
              fontWeight: FontWeight.w700,
              color: missing ? AppColors.warningDark : AppColors.successDark,
              height: 1.5,
            ),
          ),
        ),
        const SizedBox(height: 10),
        OpsButton(
          label: missing ? tr(context, 'تحديد المدينة', 'Set city') : tr(context, 'تغيير المدينة', 'Change city'),
          icon: Icons.location_city_outlined,
          kind: missing ? OpsButtonKind.primary : OpsButtonKind.outline,
          onPressed: _pick,
        ),
      ]),
    );
  }
}

class _PlaceSheet extends StatefulWidget {
  const _PlaceSheet({
    required this.governorates,
    required this.governorateId,
    required this.cityId,
    required this.canChangeGovernorate,
    required this.onSave,
  });

  final List<Map<String, dynamic>> governorates;
  final int? governorateId;
  final int? cityId;
  final bool canChangeGovernorate;
  final Future<bool> Function(int governorateId, int cityId) onSave;

  @override
  State<_PlaceSheet> createState() => _PlaceSheetState();
}

class _PlaceSheetState extends State<_PlaceSheet> {
  int? _gov;
  int? _city;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final ids = widget.governorates.map((g) => g.integer('id')).toList();
    _gov = ids.contains(widget.governorateId) ? widget.governorateId : (ids.length == 1 ? ids.first : null);
    _city = _gov == widget.governorateId ? widget.cityId : null;
  }

  String _name(Map<String, dynamic> m) => isArabic(context) ? m.str('name') : m.str('nameEn', m.str('name'));

  Future<void> _save() async {
    if (_gov == null || _city == null) return;
    setState(() => _busy = true);
    final ok = await widget.onSave(_gov!, _city!);
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final gov = widget.governorates.where((g) => g.integer('id') == _gov).firstOrNull;
    final cities = gov?.objs('cities') ?? const <Map<String, dynamic>>[];
    return OpsSheetBody(
      title: tr(context, 'منطقة شغل المندوب', "Courier's work area"),
      subtitle: tr(context, 'المندوب هيروح لمشرف المناديب اللي مدنه فيها المدينة دي', 'He moves to the couriers supervisor covering this city'),
      icon: Icons.location_city_outlined,
      children: [
        if (widget.canChangeGovernorate && widget.governorates.length > 1) ...[
          DropdownButtonFormField<int>(
            initialValue: _gov,
            isExpanded: true,
            decoration: InputDecoration(labelText: tr(context, 'المحافظة', 'Governorate')),
            items: [
              for (final g in widget.governorates)
                DropdownMenuItem(value: g.integer('id'), child: Text(_name(g))),
            ],
            onChanged: (v) => setState(() {
              _gov = v;
              _city = null;
            }),
          ),
          const SizedBox(height: 12),
        ] else if (gov != null) ...[
          Text(tr(context, 'محافظة ${_name(gov)}', '${_name(gov)} governorate'),
              style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.ink)),
          const SizedBox(height: 8),
        ],
        if (gov == null)
          Text(tr(context, 'اختار المحافظة الأول', 'Pick a governorate first'), style: TextStyle(color: AppColors.textSecondary))
        else
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final c in cities)
              ChoiceChip(
                label: Text(_name(c)),
                selected: _city == c.integer('id'),
                onSelected: (_) => setState(() => _city = c.integer('id')),
                selectedColor: AppColors.primaryDark,
                labelStyle: TextStyle(
                  color: _city == c.integer('id') ? Colors.white : AppColors.ink,
                  fontWeight: FontWeight.w700,
                ),
              ),
          ]),
      ],
      actions: [
        OpsButton(
          label: tr(context, 'حفظ', 'Save'),
          busy: _busy,
          onPressed: _gov != null && _city != null && !_busy ? _save : null,
        ),
      ],
    );
  }
}
