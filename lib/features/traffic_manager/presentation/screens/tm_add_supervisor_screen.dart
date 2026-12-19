import 'package:flutter/material.dart';

import 'package:barwah_app/core/errors/failures.dart';
import 'package:barwah_app/core/network/json_read.dart';
import 'package:barwah_app/core/network/ops_api.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/utils/account_validators.dart';
import 'package:barwah_app/core/widgets/extra_areas_editor.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/traffic_manager/data/traffic_manager_api.dart';
import 'package:barwah_app/features/traffic_manager/presentation/screens/tm_sup_common.dart';
import 'package:barwah_app/features/traffic_manager/presentation/widgets/tm_common.dart' show TmCities;

/// Add a supervisor (TM_AddSup.png): type, name, phone, email, password (set
/// by the traffic manager), the supervisor's governorate (the traffic manager
/// is not tied to one: his supervisors can be in any governorate), every city
/// of that governorate in a 4-column grid with «select all», and the type's
/// permissions as switches.
/// With [supervisor] (a row from the supervisors list) the same screen edits
/// an existing supervisor's cities and permissions, or distributes one that
/// is not distributed yet. Cities or whole governorates outside his own go in
/// «محافظات ومدن إضافية» ([ExtraAreasEditor]). Pops `true` on success.
/// With [asAdmin] (the admin from the Team tab) the account is created right away, no request to anyone:
/// he picks the traffic manager it goes under (or none = the executive manager's).
class TmAddSupervisorScreen extends StatefulWidget {
  const TmAddSupervisorScreen({super.key, this.supervisor, this.allowedTypes, this.isGeneral = false, this.asAdmin = false});
  final Json? supervisor;

  /// الأدمن بيضيف المشرف على طول (من غير موافقة المدير التنفيذي).
  final bool asAdmin;

  /// New supervisor: the types this traffic manager may ask for (null = every type).
  final List<String>? allowedTypes;

  /// The general traffic manager's supervisors have no area: no governorate / cities to pick.
  final bool isGeneral;

  @override
  State<TmAddSupervisorScreen> createState() => _TmAddSupervisorScreenState();
}

class _TmAddSupervisorScreenState extends State<TmAddSupervisorScreen> {
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _note = TextEditingController();
  late final List<String> _baseTypes = (widget.allowedTypes?.isNotEmpty ?? false) ? widget.allowedTypes! : tmTypes;

  /// الأدمن: مديرين الحركة، واللي اختاره (null = من غير مدير حركة، تبع المدير التنفيذي).
  List<Json>? _managers;
  String? _managersError;
  Json? _manager;

  /// الأنواع المسموحة: للأدمن حسب مدير الحركة اللي اختاره (من غير مدير = كل الأنواع).
  List<String> get _types {
    if (!_adminAdd || _manager == null) return _baseTypes;
    final allowed = _manager!.strs('allowedTypes');
    return allowed.isEmpty ? tmTypes : tmTypes.where(allowed.contains).toList();
  }

  late String _type = widget.supervisor?.str('type', _types.first) ?? _types.first;
  late Set<String> _perms = _editing ? widget.supervisor!.strs('permissions').toSet() : tmPermissionsOf(_type).toSet();
  final _cities = <int>{};
  /// Extra areas outside his governorate ([AreaKey]).
  late final _extra = <int>{...?widget.supervisor?.ints('extraAreaKeys')};
  Json? _gov;
  /// The supervisor's governorate (his own; null until picked when adding).
  late int? _govId = widget.supervisor == null || widget.supervisor!.integer('governorateId') == 0
      ? null
      : widget.supervisor!.integer('governorateId');
  String? _govError;
  bool _busy = false;

  bool get _editing => widget.supervisor != null;

  /// الأدمن بيضيف مشرف جديد (على طول).
  bool get _adminAdd => widget.asAdmin && !_editing;

  /// The general traffic manager's supervisors (adding or editing): nationwide, no area to pick.
  bool get _noArea => _editing
      ? widget.supervisor!.flag('isGeneral')
      : (_adminAdd ? _manager?.str('kind') == 'general' : widget.isGeneral);

  @override
  void initState() {
    super.initState();
    _loadCities();
    if (_adminAdd) _loadManagers();
  }

  Future<void> _loadManagers() async {
    setState(() => _managersError = null);
    final r = await tmApi.trafficManagersForAdmin();
    if (!mounted) return;
    setState(() => r.fold((f) => _managersError = f.message, (list) => _managers = list));
  }

  void _pickManager(Json? m) {
    setState(() {
      _manager = m;
      final types = _types;
      if (!types.contains(_type)) {
        _type = types.first;
        _perms = tmPermissionsOf(_type).toSet();
      }
    });
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _email.dispose();
    _password.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _loadCities() async {
    setState(() => _govError = null);
    final result = await tmApi.cities(governorateId: _govId);
    if (!mounted) return;
    setState(() => result.fold((f) => _govError = f.message, (g) {
          _gov = g;
          // Adding: no default governorate, the manager picks it.
          if (_govId == null && widget.supervisor == null) {
            _gov = {...g, 'cities': const <Json>[]};
            return;
          }
          _govId ??= g.integer('governorateId') == 0 ? null : g.integer('governorateId');
          _cities.clear();
          final s = widget.supervisor;
          if (s != null && s.integer('governorateId') == _govId) {
            _cities.addAll(s.flag('allCities') ? g.objs('cities').map((c) => c.integer('id')) : s.objs('cities').map((c) => c.integer('id')));
          }
        }));
  }

  void _pickGovernorate(int? id) {
    if (id == null || id == _govId) return;
    setState(() {
      _govId = id;
      _cities.clear();
    });
    _loadCities();
  }

  Future<List<Json>> _citiesOf(int governorateId) async {
    final r = await tmApi.cities(governorateId: governorateId);
    return r.fold((f) => throw Exception(f.message), (g) => g.objs('cities'));
  }

  ({String first, String last}) get _nameParts {
    final parts = _name.text.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.length < 2) return (first: parts.isEmpty ? '' : parts.first, last: '');
    return (first: parts.first, last: parts.skip(1).join(' '));
  }

  bool get _valid {
    if (!_noArea && (_govId == null || _cities.isEmpty)) return false;
    if (_editing) return true;
    final n = _nameParts;
    return n.first.isNotEmpty &&
        n.last.isNotEmpty &&
        AccountValidators.isValidEmail(_email.text) &&
        AccountValidators.isValidPhone(_phone.text) &&
        _passwordOk(_password.text);
  }

  /// Same policy as the server: 9+ characters, upper, lower and a symbol.
  static bool _passwordOk(String v) =>
      v.length >= 9 &&
      v.contains(RegExp(r'[A-Z]')) &&
      v.contains(RegExp(r'[a-z]')) &&
      v.contains(RegExp(r'[^A-Za-z0-9]'));

  String? _errorIf(bool show, String? error) => show ? error : null;

  Future<void> _submit() async {
    setState(() => _busy = true);
    final perms = tmPermissionsOf(_type).where(_perms.contains).toList();
    final cities = _cities.toList();
    final extra = _extra.where((k) => AreaKey.governorate(k) != _govId).toList();
    TmResult<OpsResult> run(bool allowShared) => _editing
        ? tmApi.updateScope(widget.supervisor!.integer('id'),
            governorateId: _govId, cityIds: cities, permissions: perms, extraAreas: extra, allowShared: allowShared)
        // Adding: a request to the executive manager with the full data; the account is made when he approves.
        : tmApi.requestSupervisor(
              fullName: _name.text.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).join(' '),
              email: _email.text.trim(),
              phone: _phone.text.trim(),
              password: _password.text,
              type: _type,
              governorateId: _noArea ? null : _govId,
              cityIds: _noArea ? const [] : cities,
              permissions: perms,
              extraAreas: _noArea ? const [] : extra,
              allowShared: allowShared,
              note: _adminAdd || _note.text.trim().isEmpty ? null : _note.text.trim(),
              managerId: _adminAdd ? _manager?.integer('id') : null,
            );
    // مدن عليها مشرف من نفس النوع: تحذير باسمه، ومدير الحركة يختار يحط فيها أكتر من مشرف أو يرجع يعدّل.
    final first = await run(false);
    if (!mounted) return;
    final failure = first.fold((f) => f, (_) => null);
    var ok = false;
    if (failure is SharedCityFailure) {
      final share = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          icon: Icon(Icons.warning_amber_rounded, color: AppColors.warningDark),
          title: Text(tr(context, 'خد بالك', 'Heads up')),
          content: Text(failure.message),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: Text(tr(context, 'أرجع أعدّل', 'Go back'))),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(tr(context, 'أيوه، أكتر من مشرف', 'Yes, share them')),
            ),
          ],
        ),
      );
      if (!mounted) return;
      if (share == true) ok = await tmRun(context, () => run(true));
    } else {
      ok = await tmRun(context, () async => first);
    }
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) {
      TmCities.reset();
      Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ar = isArabic(context);
    final governorates = _gov?.objs('governorates') ?? const <Json>[];
    final picked = governorates.where((g) => g.integer('id') == _govId).firstOrNull;
    final govName = picked == null ? '' : (ar ? picked.str('ar') : picked.str('en', picked.str('ar')));
    final cities = _govId == null ? const <Json>[] : _gov?.objs('cities') ?? const <Json>[];
    final s = widget.supervisor;
    return OpsPage(
      title: _editing
          ? (s!.str('status') == 'undistributed' ? tr(context, 'توزيع ${s.str('name')}', 'Distribute ${s.str('name')}') : tr(context, 'المدن والصلاحيات', 'Cities & permissions'))
          : _adminAdd
              ? tr(context, 'إضافة مشرف', 'Add a supervisor')
              : tr(context, 'طلب إضافة مشرف', 'Request a supervisor'),
      subtitle: _editing
          ? s!.str('name')
          : _adminAdd
              ? tr(context, 'الحساب بيتعمل على طول من غير موافقة حد', 'The account is created right away, no approval needed')
              : tr(context, 'البيانات بتروح للمدير التنفيذي، والحساب بيتعمل بيها أول ما يوافق',
                  'The data goes to the executive manager; the account is created as soon as he approves'),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 30),
        children: [
          if (_adminAdd) ...[
            OpsCard(
              padding: const EdgeInsets.all(14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                OpsLabel(tr(context, 'تحت مدير الحركة', 'Under traffic manager')),
                if (_managersError != null)
                  OpsErrorView(message: _managersError!, onRetry: _loadManagers)
                else if (_managers == null)
                  const Padding(padding: EdgeInsets.all(12), child: Center(child: CircularProgressIndicator()))
                else
                  DropdownButtonFormField<int>(
                    initialValue: _manager?.integer('id') ?? 0,
                    isExpanded: true,
                    decoration: InputDecoration(
                      filled: true,
                      fillColor: AppColors.surface,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    items: [
                      DropdownMenuItem(
                        value: 0,
                        child: Text(tr(context, 'من غير مدير حركة (تبع المدير التنفيذي)', 'No traffic manager (executive manager)'),
                            overflow: TextOverflow.ellipsis),
                      ),
                      for (final m in _managers!)
                        DropdownMenuItem(
                          value: m.integer('id'),
                          child: Text(
                            [m.str('name'), m.str('kindAr')].where((x) => x.isNotEmpty).join(' · '),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: _busy
                        ? null
                        : (id) => _pickManager(id == null || id == 0 ? null : _managers!.firstWhere((m) => m.integer('id') == id)),
                  ),
              ]),
            ),
            const SizedBox(height: 10),
          ],
          OpsCard(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              OpsLabel(tr(context, 'نوع المشرف', 'Supervisor type'), required: true),
              if (_editing)
                OpsBadge(tmTypeLabel(context, _type), tone: OpsTone.info)
              else
                OpsChoiceWrap(
                  options: [for (final t in _types) tmTypeLabel(context, t)],
                  isSelected: (v) => v == tmTypeLabel(context, _type),
                  onTap: (v) => setState(() {
                    _type = _types.firstWhere((t) => tmTypeLabel(context, t) == v);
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
                  required: true,
                  keyboardType: TextInputType.phone,
                  textDirection: TextDirection.ltr,
                  inputFormatters: AccountValidators.phoneFormatters,
                  errorText: _errorIf(_phone.text.isNotEmpty, AccountValidators.phoneError(_phone.text, arabic: ar)),
                  onChanged: (_) => setState(() {}),
                ),
                OpsField(
                  label: tr(context, 'الإيميل', 'Email'),
                  hint: 'name@berwah.app',
                  controller: _email,
                  required: true,
                  keyboardType: TextInputType.emailAddress,
                  textDirection: TextDirection.ltr,
                  inputFormatters: AccountValidators.emailFormatters,
                  errorText: _errorIf(_email.text.isNotEmpty, AccountValidators.emailError(_email.text, arabic: ar)),
                  onChanged: (_) => setState(() {}),
                ),
                OpsField(
                  label: tr(context, 'كلمة المرور', 'Password'),
                  hint: tr(context, 'بتحددها إنت · 9 حروف فيها كابيتال وسمول ورمز', 'You set it · 9+ chars, upper, lower and a symbol'),
                  controller: _password,
                  required: true,
                  textDirection: TextDirection.ltr,
                  errorText: _errorIf(_password.text.isNotEmpty && !_passwordOk(_password.text),
                      tr(context, '9 حروف على الأقل فيها حرف كبير وحرف صغير ورمز (مثل @)', 'At least 9 characters with upper, lower and a symbol')),
                  onChanged: (_) => setState(() {}),
                ),
                if (!_adminAdd)
                  OpsField(
                    label: tr(context, 'ملاحظة للمدير التنفيذي (اختياري)', 'Note to the executive manager (optional)'),
                    controller: _note,
                    maxLines: 2,
                  ),
              ]),
            ),
          ],
          if (_noArea) ...[
            const SizedBox(height: 10),
            OpsNote(tr(context, 'مشرفين مدير الحركة العام عامين على كل الجمهورية: ملهمش محافظات ولا مدن، وبيستلموا أي حاجة ملهاش مشرف في منطقتها.',
                "The general manager's supervisors are nationwide: no governorates or cities; they get anything with no supervisor in its area.")),
          ],
          if (!_noArea) ...[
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
                OpsLabel(tr(context, 'المحافظة', 'Governorate'), required: true),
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
                    for (final g in governorates)
                      DropdownMenuItem(
                        value: g.integer('id'),
                        child: Text(
                          (ar ? g.str('ar') : g.str('en', g.str('ar'))) +
                              (g.integer('supervisors') > 0
                                  ? tr(context, ' · ${g.integer('supervisors')} من مشرفينك', ' · ${g.integer('supervisors')} of yours')
                                  : ''),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: _pickGovernorate,
                ),
                const SizedBox(height: 10),
                if (_govId != null)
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
          if (_govId != null && governorates.isNotEmpty) ...[
            const SizedBox(height: 10),
            ExtraAreasEditor(
              keys: _extra,
              primaryGovernorateId: _govId,
              governorates: governorates,
              loadCities: _citiesOf,
              enabled: !_busy,
              onChanged: () => setState(() {}),
            ),
          ],
          ],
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
            label: _editing
                ? tr(context, 'حفظ', 'Save')
                : _adminAdd
                    ? tr(context, 'إضافة المشرف', 'Add supervisor')
                    : tr(context, 'ابعت للمدير التنفيذي', 'Send to the executive manager'),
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
