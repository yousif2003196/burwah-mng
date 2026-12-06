import 'package:flutter/material.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/network/json_read.dart';
import 'package:barwah_app/core/network/ops_api.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';

/// Executive manager: a section supervisor's real scope — the cities of his
/// governorate he covers (none picked = all of them) and his permissions —
/// the same thing his traffic manager sets (`api/BossOfSupervisor/supervisors/{id}/scope`).
/// The governorate itself changes by moving him to another traffic manager.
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
  final _cities = <int>{};
  final _perms = <String>{};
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
    final r = await OpsApi.guard(() async => asJson(await _api.get(_path)));
    if (!mounted) return;
    r.fold(
      (f) => setState(() {
        _loading = false;
        _error = f.message;
      }),
      (d) => setState(() {
        _loading = false;
        _data = d;
        final all = d.objs('cities').map((c) => c.integer('id'));
        _cities
          ..clear()
          ..addAll(d.flag('allCities') ? all : d.ints('cityIds'));
        _perms
          ..clear()
          ..addAll(d.strs('permissions'));
      }),
    );
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final ok = await runAction(context, () async {
      final r = await OpsApi.guard(() => _api.put(_path, {
            'cityIds': _cities.toList(),
            'permissions': _perms.toList(),
          }));
      return r.fold((f) => (ok: false, message: f.message), (res) => (ok: true, message: res.message));
    });
    if (!mounted) return;
    setState(() => _saving = false);
    if (ok) Navigator.of(context).pop(true);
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
                    OpsNote(
                      _data.intOrNull('governorateId') == null
                          ? tr(context, 'المشرف ده ملوش محافظة. انقله لمدير حركة الأول (من شاشة مديرين الحركة) وبعدين حدد مدنه.',
                              'This supervisor has no governorate. Move him to a traffic manager first, then pick his cities.')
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
                      onPressed: _saving || _data.intOrNull('governorateId') == null || _cities.isEmpty ? null : _save,
                    ),
                  ],
                ),
    );
  }
}
