import 'package:flutter/material.dart';

import 'package:barwah_app/core/network/json_read.dart';
import 'package:barwah_app/core/network/ops_api.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/traffic_manager/data/traffic_manager_api.dart';
import 'package:barwah_app/features/traffic_manager/presentation/screens/tm_sup_common.dart';

/// Add a supervisor (TM_AddSup.png): type, name, phone, email, password (set
/// by the traffic manager), every city of the governorate in a 4-column grid
/// with «select all», and the type's permissions as switches.
/// With [supervisor] (a row from the supervisors list) the same screen edits
/// an existing supervisor's cities and permissions, or distributes one that
/// is not distributed yet. Pops `true` on success.
class TmAddSupervisorScreen extends StatefulWidget {
  const TmAddSupervisorScreen({super.key, this.supervisor});
  final Json? supervisor;

  @override
  State<TmAddSupervisorScreen> createState() => _TmAddSupervisorScreenState();
}

class _TmAddSupervisorScreenState extends State<TmAddSupervisorScreen> {
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  late String _type = widget.supervisor?.str('type', 'merchants') ?? 'merchants';
  late Set<String> _perms = _editing ? widget.supervisor!.strs('permissions').toSet() : tmPermissionsOf(_type).toSet();
  final _cities = <int>{};
  Json? _gov;
  String? _govError;
  bool _busy = false;

  bool get _editing => widget.supervisor != null;

  @override
  void initState() {
    super.initState();
    _loadCities();
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _loadCities() async {
    setState(() => _govError = null);
    final result = await tmApi.cities();
    if (!mounted) return;
    setState(() => result.fold((f) => _govError = f.message, (g) {
          _gov = g;
          final s = widget.supervisor;
          if (s != null) {
            _cities
              ..clear()
              ..addAll(s.flag('allCities') ? g.objs('cities').map((c) => c.integer('id')) : s.objs('cities').map((c) => c.integer('id')));
          }
        }));
  }

  ({String first, String last}) get _nameParts {
    final parts = _name.text.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.length < 2) return (first: parts.isEmpty ? '' : parts.first, last: '');
    return (first: parts.first, last: parts.skip(1).join(' '));
  }

  bool get _valid {
    if (_cities.isEmpty) return false;
    if (_editing) return true;
    final n = _nameParts;
    return n.first.isNotEmpty && n.last.isNotEmpty && _email.text.contains('@') && _password.text.length >= 8;
  }

  Future<void> _submit() async {
    setState(() => _busy = true);
    final perms = tmPermissionsOf(_type).where(_perms.contains).toList();
    final cities = _cities.toList();
    final TmResult<OpsResult> Function() call = _editing
        ? () => tmApi.updateScope(widget.supervisor!.integer('id'), cityIds: cities, permissions: perms)
        : () => tmApi.createSupervisor(
              firstName: _nameParts.first,
              lastName: _nameParts.last,
              email: _email.text.trim(),
              phone: _phone.text.trim(),
              password: _password.text,
              type: _type,
              cityIds: cities,
              permissions: perms,
            );
    final ok = await tmRun(context, call);
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final ar = isArabic(context);
    final govName = _gov == null ? '' : (ar ? _gov!.str('governorate') : _gov!.str('governorateEn', _gov!.str('governorate')));
    final cities = _gov?.objs('cities') ?? const <Json>[];
    final s = widget.supervisor;
    return OpsPage(
      title: _editing
          ? (s!.str('status') == 'undistributed' ? tr(context, 'توزيع ${s.str('name')}', 'Distribute ${s.str('name')}') : tr(context, 'المدن والصلاحيات', 'Cities & permissions'))
          : tr(context, 'إضافة مشرف', 'Add supervisor'),
      subtitle: _editing ? s!.str('name') : tr(context, 'هيتبعك في محافظة $govName', 'Will report to you in $govName'),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 30),
        children: [
          OpsCard(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              OpsLabel(tr(context, 'نوع المشرف', 'Supervisor type'), required: true),
              if (_editing)
                OpsBadge(tmTypeLabel(context, _type), tone: OpsTone.info)
              else
                OpsChoiceWrap(
                  options: [for (final t in tmTypes) tmTypeLabel(context, t)],
                  isSelected: (v) => v == tmTypeLabel(context, _type),
                  onTap: (v) => setState(() {
                    _type = tmTypes.firstWhere((t) => tmTypeLabel(context, t) == v);
                    _perms = tmPermissionsOf(_type).toSet();
                  }),
                ),
            ]),
          ),
          if (!_editing) ...[
            const SizedBox(height: 10),
            OpsCard(
              padding: const EdgeInsets.all(14),
              child: Column(children: [
                OpsField(
                  label: tr(context, 'الاسم بالكامل', 'Full name'),
                  hint: tr(context, 'مثلًا: أحمد فؤاد', 'e.g. Ahmed Fouad'),
                  controller: _name,
                  required: true,
                  onChanged: (_) => setState(() {}),
                ),
                OpsField(
                  label: tr(context, 'رقم التليفون', 'Phone'),
                  hint: '01X XXXX XXXX',
                  controller: _phone,
                  keyboardType: TextInputType.phone,
                  textDirection: TextDirection.ltr,
                ),
                OpsField(
                  label: tr(context, 'الإيميل', 'Email'),
                  hint: 'name@berwah.app',
                  controller: _email,
                  required: true,
                  keyboardType: TextInputType.emailAddress,
                  textDirection: TextDirection.ltr,
                  onChanged: (_) => setState(() {}),
                ),
                OpsField(
                  label: tr(context, 'كلمة المرور', 'Password'),
                  hint: tr(context, 'بتحددها إنت · 8 حروف على الأقل', 'You set it · at least 8 characters'),
                  controller: _password,
                  required: true,
                  textDirection: TextDirection.ltr,
                  onChanged: (_) => setState(() {}),
                ),
              ]),
            ),
          ],
          const SizedBox(height: 10),
          OpsCard(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              OpsSectionTitle(
                tr(context, 'منطقة الإشراف', 'Supervision area'),
                trailing: cities.isEmpty
                    ? null
                    : OpsPill(
                        label: _cities.length == cities.length ? tr(context, 'إلغاء الكل', 'Clear all') : tr(context, 'اختيار الكل', 'Select all'),
                        selected: false,
                        onTap: () => setState(() {
                          if (_cities.length == cities.length) {
                            _cities.clear();
                          } else {
                            _cities.addAll(cities.map((c) => c.integer('id')));
                          }
                        }),
                      ),
              ),
              if (_govError != null)
                OpsErrorView(message: _govError!, onRetry: _loadCities)
              else if (_gov == null)
                const Padding(padding: EdgeInsets.all(20), child: Center(child: CircularProgressIndicator()))
              else ...[
                Text(
                  tr(context, 'كل مدن محافظة $govName · ${cities.length} مدينة · اخترت ${_cities.length}',
                      'All cities of $govName · ${cities.length} cities · ${_cities.length} selected'),
                  style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                ),
                const SizedBox(height: 10),
                GridView.count(
                  crossAxisCount: 4,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 6,
                  crossAxisSpacing: 6,
                  childAspectRatio: 2.4,
                  children: [
                    for (final c in cities)
                      _CityCell(
                        label: ar ? c.str('name') : c.str('nameEn', c.str('name')),
                        selected: _cities.contains(c.integer('id')),
                        onTap: () => setState(() {
                          final id = c.integer('id');
                          if (!_cities.remove(id)) _cities.add(id);
                        }),
                      ),
                  ],
                ),
              ],
            ]),
          ),
          const SizedBox(height: 10),
          OpsCard(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              OpsSectionTitle(tr(context, 'الصلاحيات', 'Permissions')),
              for (final p in tmPermissionsOf(_type))
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  title: Text(tmPermissionLabel(context, p), style: TextStyle(color: AppColors.ink, fontWeight: FontWeight.w600)),
                  value: _perms.contains(p),
                  onChanged: (v) => setState(() => v ? _perms.add(p) : _perms.remove(p)),
                ),
            ]),
          ),
          const SizedBox(height: 14),
          OpsButton(
            label: _editing ? tr(context, 'حفظ', 'Save') : tr(context, 'إضافة المشرف وإنشاء الحساب', 'Add supervisor & create account'),
            busy: _busy,
            onPressed: _valid && !_busy ? _submit : null,
          ),
        ],
      ),
    );
  }
}

class _CityCell extends StatelessWidget {
  const _CityCell({required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppColors.primaryDark : AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: selected ? AppColors.primaryDark : AppColors.cardBorder),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text(
              selected ? '$label ✓' : label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: selected ? Colors.white : AppColors.ink),
            ),
          ),
        ),
      ),
    );
  }
}
