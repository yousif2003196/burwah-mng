import 'package:flutter/material.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/network/json_read.dart';
import 'package:barwah_app/core/network/ops_api.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/extra_areas_editor.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';

/// Executive manager: a section supervisor's real scope — his governorate, the
/// cities of it he covers (none picked = all of them) and his permissions —
/// the same thing his traffic manager sets (`api/BossOfSupervisor/supervisors/{id}/scope`).
/// The governorate belongs to the supervisor (traffic managers are not tied to
/// one), so it is picked here, not by moving him to another traffic manager.
/// Extra areas (cities or whole governorates outside his own) are kept in
/// `extraAreas` (see [AreaKey]).
/// Pops `true` when saved.
class HeadSupervisorScopeScreen extends StatefulWidget {
  const HeadSupervisorScopeScreen({super.key, required this.supervisorId});
  final int supervisorId;

  @override
  State<HeadSupervisorScopeScreen> createState() => _HeadSupervisorScopeScreenState();
}

class _HeadSupervisorScopeScreenState extends State<HeadSupervisorScopeScreen> {
  OpsApi get _api => sl<OpsApi>();
  String get _path => 'api/BossOfSupervisor/supervisors/${widget.supervisorId}/scope';

  Map<String, dynamic> _data = const {};
  /// The governorate shown (his own until the executive picks another).
  int? _govId;
  final _cities = <int>{};
  final _perms = <String>{};
  /// Extra areas outside his governorate ([AreaKey]); read once, then edited here.
  final _extra = <int>{};
  bool _extraLoaded = false;
  bool _loading = true;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final r = await OpsApi.guard(() async => asJson(await _api.get(_path, query: {'governorateId': _govId})));
    if (!mounted) return;
    r.fold(
      (f) => setState(() {
        _loading = false;
        _error = f.message;
      }),
      (d) => setState(() {
        _loading = false;
        _data = d;
        _govId = d.intOrNull('governorateId');
        final all = d.objs('cities').map((c) => c.integer('id'));
        _cities
          ..clear()
          ..addAll(d.flag('allCities') ? all : d.ints('cityIds'));
        _perms
          ..clear()
          ..addAll(d.strs('permissions'));
        if (!_extraLoaded) {
          _extraLoaded = true;
          _extra.addAll(d.ints('extraAreaKeys'));
        }
      }),
    );
  }

  /// Under the general traffic manager: nationwide, no governorate or cities.
  bool get _general => _data.flag('isGeneral');

  Future<void> _save() async {
    setState(() => _saving = true);
    final ok = await runAction(context, () async {
      final r = await OpsApi.guard(() => _api.put(_path, _general ? {'permissions': _perms.toList()} : {
            'governorateId': _govId,
            'cityIds': _cities.toList(),
            'permissions': _perms.toList(),
            // His own governorate is never an extra one.
            'extraAreas': _extra.where((k) => AreaKey.governorate(k) != _govId).toList(),
          }));
      return r.fold((f) => (ok: false, message: f.message), (res) => (ok: true, message: res.message));
    });
    if (!mounted) return;
    setState(() => _saving = false);
    if (ok) Navigator.of(context).pop(true);
  }

  /// Cities of any governorate, from the same endpoint.
  Future<List<Map<String, dynamic>>> _citiesOf(int governorateId) async {
    final r = await OpsApi.guard(() async => asJson(await _api.get(_path, query: {'governorateId': governorateId})));
    return r.fold((f) => throw Exception(f.message), (d) => d.objs('cities'));
  }

  @override
  Widget build(BuildContext context) {
    final cities = _data.objs('cities');
    final available = _data.objs('availablePermissions');
    final ar = isArabic(context);
    final manager = _data.str('managerName');
    return OpsPage(
      title: tr(context, 'النطاق والصلاحيات', 'Scope & permissions'),
      subtitle: _data.str('name').isEmpty ? null : '${_data.str('name')} · ${_data.str('typeAr')}',
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? OpsErrorView(message: _error!, onRetry: _load)
              : ListView(
                  padding: const EdgeInsets.fromLTRB(14, 10, 14, kOpsBottomGap),
                  children: [
                    if (_general)
                      OpsNote(
                        tr(
                          context,
                          'مشرف عام على كل الجمهورية${manager.isEmpty ? '' : ' · مدير الحركة: $manager'}. '
                              'ملوش محافظات ولا مدن: بيستلم أي حاجة ملهاش مشرف من قسمه في أي مكان. الصلاحيات بس هي اللي بتتعدّل.',
                          'Nationwide general supervisor${manager.isEmpty ? '' : ' · traffic manager: $manager'}. '
                              'No governorates or cities: he gets anything of his section that has no supervisor, anywhere. Only permissions can be edited.',
                        ),
                      ),
                    if (!_general) ...[
                    OpsCard(
                      padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        OpsSectionTitle(tr(context, 'المحافظة', 'Governorate')),
                        DropdownButtonFormField<int>(
                          initialValue: _govId,
                          isExpanded: true,
                          hint: Text(tr(context, 'اختار محافظة المشرف', "Pick the supervisor's governorate")),
                          decoration: InputDecoration(
                            filled: true,
                            fillColor: AppColors.surface,
                            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          items: [
                            for (final g in _data.objs('governorates'))
                              DropdownMenuItem(value: g.integer('id'), child: Text(ar ? g.str('ar') : g.str('en', g.str('ar')))),
                          ],
                          onChanged: _saving
                              ? null
                              : (id) {
                                  if (id == null || id == _govId) return;
                                  _govId = id;
                                  _load();
                                },
                        ),
                      ]),
                    ),
                    OpsNote(
                      _data.intOrNull('governorateId') == null
                          ? tr(context, 'المشرف ده ملوش محافظة. اختار محافظته وبعدين حدد مدنه.',
                              'This supervisor has no governorate. Pick it, then pick his cities.')
                          : tr(
                              context,
                              'محافظة ${_data.str('governorate')}${manager.isEmpty ? ' · من غير مدير حركة' : ' · مدير الحركة: $manager'}. '
                                  'المشرف${manager.isEmpty ? '' : ' ومدير الحركة'} هيوصلهم إشعار بالتعديل.',
                              '${_data.str('governorate')}${manager.isEmpty ? ' · no traffic manager' : ' · traffic manager: $manager'}. '
                                  'The supervisor${manager.isEmpty ? '' : ' and the traffic manager'} will be notified.',
                            ),
                    ),
                    if (cities.isNotEmpty)
                      OpsCard(
                        padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          OpsSectionTitle(
                            tr(context, 'المدن', 'Cities'),
                            trailing: TextButton(
                              onPressed: () => setState(() {
                                if (_cities.length == cities.length) {
                                  _cities.clear();
                                } else {
                                  _cities.addAll(cities.map((c) => c.integer('id')));
                                }
                              }),
                              child: Text(_cities.length == cities.length
                                  ? tr(context, 'إلغاء الكل', 'Clear all')
                                  : tr(context, 'اختيار الكل', 'Select all')),
                            ),
                          ),
                          Text(
                            tr(context, 'اخترت ${_cities.length} من ${cities.length} مدينة', '${_cities.length} of ${cities.length} cities'),
                            style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                          ),
                          const SizedBox(height: 8),
                          Wrap(spacing: 6, runSpacing: 6, children: [
                            for (final c in cities)
                              FilterChip(
                                label: Text(ar ? c.str('name') : c.str('nameEn', c.str('name'))),
                                selected: _cities.contains(c.integer('id')),
                                onSelected: (_) => setState(() {
                                  final id = c.integer('id');
                                  if (!_cities.remove(id)) _cities.add(id);
                                }),
                              ),
                          ]),
                        ]),
                      ),
                    if (_govId != null)
                      ExtraAreasEditor(
                        keys: _extra,
                        primaryGovernorateId: _govId,
                        governorates: _data.objs('governorates'),
                        loadCities: _citiesOf,
                        enabled: !_saving,
                        onChanged: () => setState(() {}),
                      ),
                    ],
                    OpsCard(
                      padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        OpsSectionTitle(tr(context, 'الصلاحيات', 'Permissions')),
                        for (final p in available)
                          SwitchListTile.adaptive(
                            contentPadding: EdgeInsets.zero,
                            dense: true,
                            title: Text(p.str('label'), style: TextStyle(color: AppColors.ink, fontWeight: FontWeight.w600)),
                            value: _perms.contains(p.str('key')),
                            onChanged: (v) => setState(() => v ? _perms.add(p.str('key')) : _perms.remove(p.str('key'))),
                          ),
                      ]),
                    ),
                    const SizedBox(height: 14),
                    OpsButton(
                      label: tr(context, 'حفظ', 'Save'),
                      icon: Icons.check_rounded,
                      busy: _saving,
                      onPressed: _saving || (!_general && (_data.intOrNull('governorateId') == null || _cities.isEmpty)) ? null : _save,
                    ),
                  ],
                ),
    );
  }
}
