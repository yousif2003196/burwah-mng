import 'package:flutter/material.dart';

import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/utils/account_validators.dart';
import 'package:barwah_app/features/head_supervisor/presentation/screens/tm_kinds/head_tm_kinds_api.dart';
import 'package:barwah_app/features/head_supervisor/presentation/widgets/head_supervisor_add_supervisor_sheet.dart'
    show supervisorPasswordError;

/// إنشاء حساب مشرف تحت مدير حركة (المدير التنفيذي بس): الاسم، الموبايل، الإيميل
/// التشغيلي، كلمة المرور، النوع، والنطاق (محافظة + مدن جوه نطاق مدير الحركة).
/// مشرفين مدير الحركة العام ملهمش نطاق.
/// لو [addRequestId] موجود: الإنشاء بيبقى موافقة على طلب إضافة مشرف.
/// بيرجع `true` لما الحساب يتعمل.
class HeadTmSupervisorFormScreen extends StatefulWidget {
  const HeadTmSupervisorFormScreen({
    super.key,
    required this.manager,
    required this.types,
    this.initialType,
    this.addRequestId,
    this.suggestedAreaKeys = const [],
    this.requestNote,
  });

  final TmRow manager;

  /// الأنواع اللي ينفع تتعمل (لو نوع واحد بيبقى ثابت).
  final List<String> types;
  final String? initialType;
  final int? addRequestId;
  final List<int> suggestedAreaKeys;
  final String? requestNote;

  @override
  State<HeadTmSupervisorFormScreen> createState() => _HeadTmSupervisorFormScreenState();
}

class _HeadTmSupervisorFormScreenState extends State<HeadTmSupervisorFormScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _hidePassword = true;
  late String _type = widget.initialType ?? widget.types.first;
  List<PlaceGovernorate> _places = const [];
  int? _governorateId;
  final _cities = <int>{};
  bool _loadingPlaces = true;
  bool _saving = false;
  String? _error;

  bool get _general => widget.manager.kind == tmKindGeneral;

  @override
  void initState() {
    super.initState();
    if (!_general) _loadPlaces();
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  /// المحافظات المسموحة = نطاق مدير الحركة.
  List<PlaceGovernorate> get _allowedGovernorates {
    final govs = widget.manager.areaKeys.map(governorateOfKey).toSet();
    return govs.isEmpty ? _places : _places.where((g) => govs.contains(g.id)).toList();
  }

  /// المدن المسموحة في المحافظة (لو مدير الحركة واخد مدن معينة بس منها).
  List<PlaceCity> _allowedCities(PlaceGovernorate g) {
    final keys = widget.manager.areaKeys.where((k) => governorateOfKey(k) == g.id).toList();
    if (keys.isEmpty || keys.any((k) => k % 10000 == 0)) return g.cities;
    final ids = keys.map((k) => k - g.id * 10000).toSet();
    return g.cities.where((c) => ids.contains(c.id)).toList();
  }

  Future<void> _loadPlaces() async {
    try {
      final places = await HeadTmKindsApi.places();
      if (!mounted) return;
      setState(() {
        _places = places;
        _loadingPlaces = false;
        // اقتراح مدير الحركة (لو طلب إضافة): أول محافظة ومدنها.
        final suggested = widget.suggestedAreaKeys;
        if (suggested.isNotEmpty) {
          _governorateId = governorateOfKey(suggested.first);
          for (final k in suggested.where((k) => governorateOfKey(k) == _governorateId && k % 10000 != 0)) {
            _cities.add(k - _governorateId! * 10000);
          }
        } else if (_allowedGovernorates.length == 1) {
          _governorateId = _allowedGovernorates.first.id;
        }
      });
    } on Object catch (e) {
      if (mounted) {
        setState(() {
          _loadingPlaces = false;
          _error = serverMessage(e, 'تعذر تحميل المحافظات');
        });
      }
    }
  }

  NewSupervisor _draft() {
    final g = _governorateId == null ? null : _places.where((p) => p.id == _governorateId).firstOrNull;
    final allowedCities = g == null ? const <PlaceCity>[] : _allowedCities(g);
    // لو مختارش مدن: المحافظة كلها لو مسموحة، وإلا كل المدن المسموحة.
    final cities = _cities.isNotEmpty || g == null || allowedCities.length == g.cities.length
        ? _cities.toList()
        : allowedCities.map((c) => c.id).toList();
    return NewSupervisor(
      fullName: _name.text.trim(),
      email: _email.text.trim().toLowerCase(),
      phone: _phone.text.trim(),
      password: _password.text,
      type: _type,
      governorateId: _general ? null : _governorateId,
      cityIds: _general ? const [] : cities,
    );
  }

  Future<String> _send(NewSupervisor s, bool allowShared) => widget.addRequestId != null
      ? HeadTmKindsApi.approveAddRequest(widget.addRequestId!, s, allowShared: allowShared)
      : HeadTmKindsApi.createSupervisor(widget.manager.id, s, allowShared: allowShared);

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    if (!_general && _governorateId == null) {
      setState(() => _error = 'اختار محافظة المشرف');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final s = _draft();
    try {
      String message;
      try {
        message = await _send(s, false);
      } on Object catch (e) {
        if (!isSharedCityConflict(e) || !mounted) rethrow;
        final share = await showDialog<bool>(
          context: context,
          builder: (dialog) => AlertDialog(
            icon: Icon(Icons.warning_amber_rounded, color: AppColors.warningDark),
            title: const Text('خد بالك'),
            content: Text(serverMessage(e, 'فيه مدن عليها مشرف من نفس النوع')),
            actions: [
              TextButton(onPressed: () => Navigator.pop(dialog, false), child: const Text('أرجع أعدّل')),
              FilledButton(onPressed: () => Navigator.pop(dialog, true), child: const Text('أيوه، أكتر من مشرف')),
            ],
          ),
        );
        if (share != true) {
          if (mounted) setState(() => _saving = false);
          return;
        }
        message = await _send(s, true);
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(message.isEmpty ? 'تم إنشاء ${supervisorTypeAr(_type)}' : message),
        backgroundColor: AppColors.success,
      ));
      Navigator.of(context).pop(true);
    } on Object catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = serverMessage(e, 'تعذر إنشاء الحساب، حاول تاني');
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final g = _governorateId == null ? null : _places.where((p) => p.id == _governorateId).firstOrNull;
    return Scaffold(
      backgroundColor: AppColors.scaffold,
      appBar: AppBar(
        title: Text(widget.addRequestId != null ? 'الموافقة على طلب مشرف' : 'إنشاء ${supervisorTypeAr(_type)}'),
        backgroundColor: AppColors.surface,
        foregroundColor: AppColors.ink,
      ),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 40),
          children: [
            _card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('تحت: ${widget.manager.name}', style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.ink)),
              Text(
                widget.manager.kindAr,
                style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
              ),
              if ((widget.requestNote ?? '').isNotEmpty) ...[
                const SizedBox(height: 6),
                Text('ملاحظة مدير الحركة: ${widget.requestNote}', style: TextStyle(fontSize: 12.5, color: AppColors.textPrimary)),
              ],
            ])),
            if (widget.types.length > 1)
              _card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('نوع المشرف', style: TextStyle(fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final t in widget.types)
                    ChoiceChip(
                      label: Text(supervisorTypeAr(t)),
                      selected: _type == t,
                      onSelected: (_) => setState(() => _type = t),
                    ),
                ]),
              ])),
            _card(Column(children: [
              _field(_name, 'الاسم بالكامل', validator: (v) => (v ?? '').trim().split(RegExp(r'\s+')).length < 2
                  ? 'اكتب اسمين على الأقل'
                  : null),
              _field(_phone, 'رقم الموبايل',
                  keyboard: TextInputType.phone,
                  validator: (v) => AccountValidators.phoneError(v, arabic: true)),
              _field(_email, 'الإيميل التشغيلي',
                  keyboard: TextInputType.emailAddress,
                  validator: (v) => AccountValidators.emailError(v, arabic: true)),
              _field(_password, 'كلمة المرور',
                  obscure: _hidePassword,
                  suffix: IconButton(
                    icon: Icon(_hidePassword ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                    onPressed: () => setState(() => _hidePassword = !_hidePassword),
                  ),
                  validator: (v) => supervisorPasswordError(context, v ?? '')),
            ])),
            if (_general)
              _note('مشرفين مدير الحركة العام ملهمش نطاق: بيستلموا أي حاجة ملهاش مشرف في منطقتها، والتجار اللي سجلوا من غير كود مشرف.')
            else if (_loadingPlaces)
              const Padding(padding: EdgeInsets.all(20), child: Center(child: CircularProgressIndicator()))
            else
              _card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('نطاق المشرف', style: TextStyle(fontWeight: FontWeight.w800)),
                Text('لو مختارتش مدن هياخد المحافظة كلها. والمحافظات الزيادة بتتضاف بعدين من تعديل النطاق.',
                    style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary)),
                const SizedBox(height: 8),
                DropdownButtonFormField<int>(
                  initialValue: _governorateId,
                  isExpanded: true,
                  hint: const Text('اختار المحافظة'),
                  decoration: InputDecoration(
                    isDense: true,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  items: [
                    for (final p in _allowedGovernorates) DropdownMenuItem(value: p.id, child: Text(p.name)),
                  ],
                  onChanged: (v) => setState(() {
                    _governorateId = v;
                    _cities.clear();
                  }),
                ),
                if (g != null) ...[
                  const SizedBox(height: 10),
                  Wrap(spacing: 6, runSpacing: 6, children: [
                    for (final c in _allowedCities(g))
                      FilterChip(
                        label: Text(c.name, style: const TextStyle(fontSize: 12)),
                        selected: _cities.contains(c.id),
                        onSelected: (_) => setState(() {
                          if (!_cities.remove(c.id)) _cities.add(c.id);
                        }),
                      ),
                  ]),
                ],
              ])),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(_error!, textAlign: TextAlign.center, style: TextStyle(color: AppColors.danger, fontWeight: FontWeight.w700)),
              ),
            SizedBox(
              height: 52,
              child: FilledButton(
                onPressed: _saving ? null : _submit,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primaryDark,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                ),
                child: _saving
                    ? const SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white))
                    : Text(widget.addRequestId != null ? 'إنشاء الحساب والموافقة' : 'إنشاء الحساب',
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _card(Widget child) => Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.cardBorder),
        ),
        child: child,
      );

  Widget _note(String text) => Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: AppColors.infoLight, borderRadius: BorderRadius.circular(14)),
        child: Text(text, style: TextStyle(fontSize: 12.5, height: 1.5, color: AppColors.infoDark, fontWeight: FontWeight.w600)),
      );

  Widget _field(
    TextEditingController controller,
    String label, {
    TextInputType? keyboard,
    bool obscure = false,
    Widget? suffix,
    String? Function(String?)? validator,
  }) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: TextFormField(
          controller: controller,
          keyboardType: keyboard,
          obscureText: obscure,
          validator: validator,
          decoration: InputDecoration(
            labelText: label,
            suffixIcon: suffix,
            isDense: true,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
          ),
        ),
      );
}
