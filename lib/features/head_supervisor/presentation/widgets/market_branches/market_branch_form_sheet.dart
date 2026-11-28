import 'package:flutter/material.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/head_supervisor/data/datasources/market_branches_api_data_source.dart';
import 'package:barwah_app/features/head_supervisor/domain/entities/head_supervisor_account.dart';
import 'package:barwah_app/features/head_supervisor/domain/entities/market_branch.dart';
import 'package:barwah_app/features/head_supervisor/presentation/widgets/head_supervisor_add_supervisor_sheet.dart';

/// Adds a new branch (with its account) or edits an existing one.
class MarketBranchFormSheet extends StatefulWidget {
  const MarketBranchFormSheet({super.key, required this.api, this.branch});

  final MarketBranchesApiDataSource api;
  final MarketBranch? branch;

  @override
  State<MarketBranchFormSheet> createState() => _BranchFormSheetState();
}

class _BranchFormSheetState extends State<MarketBranchFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.branch?.name ?? '');
  late final _phone = TextEditingController(text: widget.branch?.phone ?? '');
  late final _manager = TextEditingController(text: widget.branch?.managerName ?? '');
  late final _address = TextEditingController(text: widget.branch?.address ?? '');
  final _email = TextEditingController();
  final _password = TextEditingController();
  late bool _active = widget.branch?.isActive ?? true;

  List<EgyptGovernorate> _places = const [];
  bool _placesLoading = true;
  String? _placesError;
  int? _governorateId;
  int? _cityId;
  bool _saving = false;
  String? _error;

  bool get _creating => widget.branch == null;

  @override
  void initState() {
    super.initState();
    _governorateId = widget.branch?.governorateId;
    _cityId = widget.branch?.cityId;
    _loadPlaces();
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _manager.dispose();
    _address.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _loadPlaces() async {
    try {
      final places = await widget.api.getPlaces();
      if (!mounted) return;
      setState(() {
        _places = places;
        _placesLoading = false;
        _placesError = null;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _placesLoading = false;
        _placesError = 'تعذر تحميل المحافظات والمدن.';
      });
    }
  }

  List<EgyptCity> get _cities =>
      _places.where((g) => g.id == _governorateId).firstOrNull?.cities ?? const [];

  Future<void> _save() async {
    setState(() => _error = null);
    if (!_formKey.currentState!.validate()) return;
    final draft = MarketBranchDraft(
      name: _name.text,
      phone: _phone.text,
      managerName: _manager.text,
      governorateId: _governorateId!,
      cityId: _cityId!,
      address: _address.text,
      isActive: _active,
      email: _email.text,
      password: _password.text,
    );
    setState(() => _saving = true);
    try {
      final branch = widget.branch;
      if (branch == null) {
        await widget.api.createBranch(draft);
      } else {
        await widget.api.updateBranch(branch.id, draft);
      }
      if (mounted) Navigator.of(context).pop(true);
    } on HeadSupervisorApiRejection catch (rejection) {
      if (mounted) setState(() => _error = rejection.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'تعذر الحفظ على السيرفر. حاول مرة أخرى.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String? _required(String? value, String message) =>
      value == null || value.trim().isEmpty ? message : null;

  @override
  Widget build(BuildContext context) {
    final inset = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: inset),
      child: Form(
        key: _formKey,
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 20),
          children: [
            Text(
              _creating ? 'فرع جديد في سوق برواح' : 'تعديل ${widget.branch!.name}',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.ink),
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _name,
              decoration: const InputDecoration(labelText: 'اسم الفرع'),
              validator: (v) => _required(v, 'اكتب اسم الفرع'),
            ),
            const SizedBox(height: 10),
            TextFormField(
              controller: _phone,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(labelText: 'رقم تليفون الفرع'),
              validator: (v) => v == null || v.trim().length < 8 ? 'اكتب رقم تليفون صحيح' : null,
            ),
            const SizedBox(height: 10),
            TextFormField(
              controller: _manager,
              decoration: const InputDecoration(labelText: 'المسئول العام عن الفرع'),
              validator: (v) => _required(v, 'اكتب اسم المسئول العام'),
            ),
            const SizedBox(height: 14),
            Text('مكان الفرع',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.ink)),
            const SizedBox(height: 6),
            if (_placesLoading)
              const LinearProgressIndicator()
            else if (_placesError != null)
              Row(children: [
                Expanded(child: Text(_placesError!, style: TextStyle(color: AppColors.dangerDark))),
                TextButton(
                  onPressed: () {
                    setState(() => _placesLoading = true);
                    _loadPlaces();
                  },
                  child: const Text('إعادة المحاولة'),
                ),
              ])
            else ...[
              DropdownButtonFormField<int>(
                initialValue: _places.any((g) => g.id == _governorateId) ? _governorateId : null,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'المحافظة'),
                items: [
                  for (final g in _places) DropdownMenuItem(value: g.id, child: Text(g.name)),
                ],
                onChanged: (value) => setState(() {
                  _governorateId = value;
                  _cityId = null;
                }),
                validator: (v) => v == null ? 'اختر المحافظة' : null,
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<int>(
                key: ValueKey(_governorateId),
                initialValue: _cities.any((c) => c.id == _cityId) ? _cityId : null,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'المدينة / المركز'),
                items: [
                  for (final c in _cities) DropdownMenuItem(value: c.id, child: Text(c.name)),
                ],
                onChanged: (value) => setState(() => _cityId = value),
                validator: (v) => v == null ? 'اختر المدينة' : null,
              ),
            ],
            const SizedBox(height: 10),
            TextFormField(
              controller: _address,
              maxLines: 2,
              decoration: const InputDecoration(labelText: 'العنوان بالتفصيل (اختياري)'),
            ),
            const SizedBox(height: 4),
            Text(
              'النقطة على الخريطة يحددها حساب الفرع من تطبيق اليوزر (موقع المتجر).',
              style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _active,
              onChanged: (value) => setState(() => _active = value),
              title: const Text('ظاهر للعملاء في سوق برواح', style: TextStyle(fontSize: 13)),
            ),
            if (_creating) ...[
              const Divider(height: 24),
              Text('حساب التاجر الخاص بالفرع',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.ink)),
              const SizedBox(height: 4),
              Text(
                'إيميل جديد خاص بالفرع. التاجر يدخل بيه من تطبيق اليوزر ويضيف الأقسام والمنتجات، وتظهر في سوق برواح بس.',
                style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(labelText: 'إيميل حساب الفرع'),
                validator: (v) {
                  final email = v?.trim() ?? '';
                  return email.contains('@') && email.contains('.') ? null : 'اكتب إيميل صحيح';
                },
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _password,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'كلمة المرور'),
                validator: (v) => supervisorPasswordError(context, v ?? ''),
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!, style: TextStyle(color: AppColors.dangerDark, fontSize: 12)),
            ],
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _saving || _placesLoading ? null : _save,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primaryDark,
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
              child: _saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : Text(_creating ? 'إنشاء الفرع والحساب' : 'حفظ التعديلات'),
            ),
          ],
        ),
      ),
    );
  }
}
