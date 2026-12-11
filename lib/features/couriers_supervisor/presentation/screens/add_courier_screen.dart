import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/network/api_consumer.dart';
import 'package:barwah_app/core/network/json_read.dart';
import 'package:barwah_app/core/network/ops_api.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/utils/account_validators.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/scope_requests/data/scope_requests_api.dart';

/// The couriers supervisor adds a courier from his own account, with all his
/// data and documents (`POST api/CouriersSupervisor/couriers`). With every
/// document the courier is accepted at once; otherwise he waits in the join
/// requests until they're complete. Only places in the supervisor's area.
class AddCourierScreen extends StatefulWidget {
  const AddCourierScreen({super.key});

  @override
  State<AddCourierScreen> createState() => _AddCourierScreenState();
}

/// The documents, as the server names the upload fields.
enum _Doc {
  personal('PersonalImage', 'الصورة الشخصية', 'Personal photo', true),
  nationalFront('NationalIdImage', 'البطاقة (الوش)', 'National ID (front)', true),
  nationalBack('NationalIdBackImage', 'البطاقة (الضهر)', 'National ID (back)', true),
  license('DrivingLicenseImage', 'رخصة القيادة', 'Driving license', true),
  vehicle('VehicleImage', 'صورة المركبة', 'Vehicle photo', true),
  criminal('CriminalRecordImage', 'الفيش الجنائي', 'Criminal record', false);

  const _Doc(this.field, this.ar, this.en, this.required);
  final String field;
  final String ar;
  final String en;
  final bool required;
}

class _AddCourierScreenState extends State<AddCourierScreen> {
  final _scopeApi = ScopeRequestsApi();
  OpsApi get _api => OpsApi(sl<ApiConsumer>(instanceName: 'berwah'));

  final _first = TextEditingController();
  final _second = TextEditingController();
  final _third = TextEditingController();
  final _last = TextEditingController();
  final _nameEn = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _address = TextEditingController();
  final _plate = TextEditingController();
  final _experience = TextEditingController();

  /// Vehicle keys, same as the courier app's sign-up.
  static const _vehicles = {
    'motorcycle': ('دراجة نارية', 'Motorcycle'),
    'car': ('سيارة', 'Car'),
    'tuk_tuk': ('توك توك', 'Tuk-tuk'),
    'bicycle': ('دراجة هوائية', 'Bicycle'),
  };
  String? _vehicle;

  List<ScopeJson> _governorates = const [];
  int? _gov;
  List<ScopeJson> _cities = const [];
  int? _city;
  bool _loadingPlaces = true;
  String? _placesError;

  final Map<_Doc, XFile> _docs = {};
  DateTime? _nationalExpiry;
  DateTime? _licenseExpiry;
  DateTime? _criminalIssued;

  bool _sending = false;
  bool _tried = false;

  @override
  void initState() {
    super.initState();
    _loadGovernorates();
  }

  @override
  void dispose() {
    for (final c in [_first, _second, _third, _last, _nameEn, _phone, _email, _password, _address, _plate, _experience]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _loadGovernorates() async {
    final result = await _scopeApi.options();
    if (!mounted) return;
    result.fold(
      (f) => setState(() {
        _placesError = f.message;
        _loadingPlaces = false;
      }),
      (data) {
        final govs = data.objs('governorates').where((g) => g.flag('inScope')).toList();
        setState(() {
          _governorates = govs;
          _loadingPlaces = false;
          _placesError = govs.isEmpty ? tr(context, 'لسه نطاقك متحددش.', 'Your area is not set yet.') : null;
        });
        if (govs.length == 1) _pickGovernorate(govs.first.integer('id'));
      },
    );
  }

  Future<void> _pickGovernorate(int id) async {
    setState(() {
      _gov = id;
      _city = null;
      _cities = const [];
      _loadingPlaces = true;
    });
    final result = await _scopeApi.options(governorateId: id);
    if (!mounted || _gov != id) return;
    result.fold(
      (f) => setState(() {
        _placesError = f.message;
        _loadingPlaces = false;
      }),
      (data) => setState(() {
        // Only the cities in his area.
        _cities = data.objs('cities').where((c) => c.str('status') == 'mine').toList();
        _loadingPlaces = false;
        _placesError = null;
      }),
    );
  }

  Future<void> _pickDoc(_Doc doc) async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
            leading: const Icon(Icons.photo_camera_outlined),
            title: Text(tr(context, 'الكاميرا', 'Camera')),
            onTap: () => Navigator.pop(sheetContext, ImageSource.camera),
          ),
          ListTile(
            leading: const Icon(Icons.photo_library_outlined),
            title: Text(tr(context, 'المعرض', 'Gallery')),
            onTap: () => Navigator.pop(sheetContext, ImageSource.gallery),
          ),
        ]),
      ),
    );
    if (source == null) return;
    final file = await ImagePicker().pickImage(source: source, imageQuality: 80, maxWidth: 1800);
    if (file != null && mounted) setState(() => _docs[doc] = file);
  }

  Future<void> _pickDate(String which) async {
    final now = DateTime.now();
    final criminal = which == 'criminal';
    final picked = await showDatePicker(
      context: context,
      initialDate: criminal ? now : now.add(const Duration(days: 365)),
      firstDate: criminal ? now.subtract(const Duration(days: 365 * 2)) : now,
      lastDate: criminal ? now : now.add(const Duration(days: 365 * 15)),
      helpText: criminal ? tr(context, 'تاريخ إصدار الفيش', 'Issue date') : tr(context, 'تاريخ الانتهاء', 'Expiry date'),
    );
    if (picked == null || !mounted) return;
    setState(() {
      if (which == 'national') {
        _nationalExpiry = picked;
      } else if (which == 'license') {
        _licenseExpiry = picked;
      } else {
        _criminalIssued = picked;
      }
    });
  }

  static bool _passwordOk(String v) =>
      v.length >= 9 &&
      v.contains(RegExp(r'[A-Z]')) &&
      v.contains(RegExp(r'[a-z]')) &&
      v.contains(RegExp(r'[0-9]')) &&
      v.contains(RegExp(r'[^A-Za-z0-9]'));

  String? get _problem {
    if ([_first, _second, _third, _last].any((c) => c.text.trim().isEmpty)) {
      return tr(context, 'اكتب الاسم رباعي', 'Enter the four-part name');
    }
    if (!AccountValidators.isValidPhone(_phone.text)) return tr(context, 'رقم الموبايل غير صحيح', 'Invalid phone');
    if (!AccountValidators.isValidEmail(_email.text)) return tr(context, 'البريد غير صحيح', 'Invalid email');
    if (!_passwordOk(_password.text)) {
      return tr(context, 'كلمة المرور 9 حروف على الأقل وفيها حرف كبير وصغير ورقم ورمز',
          'Password: 9+ characters with upper, lower, a digit and a symbol');
    }
    if (_address.text.trim().isEmpty) return tr(context, 'اكتب العنوان', 'Enter the address');
    if (_gov == null || _city == null) return tr(context, 'اختار المحافظة والمدينة', 'Pick the governorate and city');
    if (_vehicle == null) return tr(context, 'اختار نوع المركبة', 'Pick the vehicle type');
    return null;
  }

  static String _iso(DateTime d) => DateTime.utc(d.year, d.month, d.day).toIso8601String();

  Future<void> _submit() async {
    setState(() => _tried = true);
    final problem = _problem;
    if (problem != null) {
      _notice(problem);
      return;
    }
    final missing = _Doc.values.where((d) => d.required && !_docs.containsKey(d)).toList();
    if (missing.isNotEmpty) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(tr(context, 'مستندات ناقصة', 'Missing documents')),
          content: Text(tr(
            context,
            'ناقص: ${missing.map((d) => d.ar).join('، ')}.\nالمندوب هيتضاف بس مش هيتقبل ولا يشتغل لحد ما تكمّل مستنداته من طلبات الانضمام.',
            'Missing: ${missing.map((d) => d.en).join(', ')}.\nHe will be added but not accepted until they are complete.',
          )),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: Text(tr(context, 'رجوع', 'Back'))),
            FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: Text(tr(context, 'أضفه كده', 'Add anyway'))),
          ],
        ),
      );
      if (ok != true || !mounted) return;
    }

    setState(() => _sending = true);
    final result = await OpsApi.guard(() async {
      final form = FormData.fromMap({
        'FirstName': _first.text.trim(),
        'SecondName': _second.text.trim(),
        'ThirdName': _third.text.trim(),
        'LastName': _last.text.trim(),
        'NameEn': _nameEn.text.trim(),
        'PhoneNumber': _phone.text.trim(),
        'Email': _email.text.trim(),
        'Password': _password.text,
        'Address': _address.text.trim(),
        'GovernorateId': '$_gov',
        'CityId': '$_city',
        'VehicleType': _vehicle,
        'VehiclePlateNumber': _plate.text.trim(),
        'PreviousExperience': _experience.text.trim(),
        if (_nationalExpiry != null) 'NationalIdExpiry': _iso(_nationalExpiry!),
        if (_licenseExpiry != null) 'DrivingLicenseExpiry': _iso(_licenseExpiry!),
        if (_criminalIssued != null) 'CriminalRecordIssuedAt': _iso(_criminalIssued!),
        for (final e in _docs.entries)
          e.key.field: await MultipartFile.fromFile(
            e.value.path,
            filename: e.value.name,
            contentType: DioMediaType('image', e.value.name.toLowerCase().endsWith('.png') ? 'png' : 'jpeg'),
          ),
      });
      return _api.post('api/CouriersSupervisor/couriers', form);
    });
    if (!mounted) return;
    setState(() => _sending = false);
    result.fold(
      (f) => _notice(f.message),
      (res) {
        _notice(res.message.isEmpty ? tr(context, 'اتضاف المندوب', 'Courier added') : res.message);
        Navigator.of(context).pop(true);
      },
    );
  }

  void _notice(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  InputDecoration get _dropdownDecoration => InputDecoration(
        filled: true,
        fillColor: AppColors.surface,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      );

  Widget _dateTile(String which, String label, DateTime? value) => ListTile(
        contentPadding: EdgeInsets.zero,
        dense: true,
        leading: const Icon(Icons.event_outlined),
        title: Text(label),
        subtitle: Text(value == null ? tr(context, 'مش محدد', 'Not set') : dateOf(value)),
        trailing: const Icon(Icons.edit_calendar_outlined, size: 20),
        onTap: () => _pickDate(which),
      );

  @override
  Widget build(BuildContext context) {
    final ar = isArabic(context);
    return OpsPage(
      title: tr(context, 'إضافة مندوب', 'Add courier'),
      subtitle: tr(context, 'هيتضاف تبعك وفي نطاقك', 'Joins under you, in your area'),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 40),
        children: [
          OpsCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              OpsSectionTitle(tr(context, 'البيانات الشخصية', 'Personal details')),
              Row(children: [
                Expanded(child: OpsField(label: tr(context, 'الاسم الأول', 'First name'), controller: _first, required: true)),
                const SizedBox(width: 8),
                Expanded(child: OpsField(label: tr(context, 'اسم الأب', 'Second name'), controller: _second, required: true)),
              ]),
              Row(children: [
                Expanded(child: OpsField(label: tr(context, 'اسم الجد', 'Third name'), controller: _third, required: true)),
                const SizedBox(width: 8),
                Expanded(child: OpsField(label: tr(context, 'اللقب', 'Last name'), controller: _last, required: true)),
              ]),
              OpsField(
                label: tr(context, 'الاسم بالإنجليزي (اختياري)', 'Name in English (optional)'),
                controller: _nameEn,
                textDirection: TextDirection.ltr,
              ),
              OpsField(
                label: tr(context, 'رقم الموبايل', 'Phone'),
                controller: _phone,
                required: true,
                keyboardType: TextInputType.phone,
                textDirection: TextDirection.ltr,
                errorText: _tried && !AccountValidators.isValidPhone(_phone.text) ? tr(context, 'رقم غير صحيح', 'Invalid') : null,
              ),
              OpsField(
                label: tr(context, 'البريد الإلكتروني (للدخول)', 'Email (to sign in)'),
                controller: _email,
                required: true,
                keyboardType: TextInputType.emailAddress,
                textDirection: TextDirection.ltr,
                errorText: _tried && !AccountValidators.isValidEmail(_email.text) ? tr(context, 'بريد غير صحيح', 'Invalid') : null,
              ),
              OpsField(
                label: tr(context, 'كلمة المرور (ادّيها للمندوب)', 'Password (give it to the courier)'),
                controller: _password,
                required: true,
                obscure: true,
                textDirection: TextDirection.ltr,
                errorText: _tried && !_passwordOk(_password.text)
                    ? tr(context, '9 حروف على الأقل: كبير وصغير ورقم ورمز', '9+ chars: upper, lower, digit, symbol')
                    : null,
              ),
            ]),
          ),
          OpsCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              OpsSectionTitle(tr(context, 'المكان', 'Place')),
              if (_placesError != null)
                OpsNote(_placesError!, tone: OpsTone.danger)
              else ...[
                OpsLabel(tr(context, 'المحافظة', 'Governorate'), required: true),
                DropdownButtonFormField<int>(
                  key: ValueKey('gov$_gov'),
                  initialValue: _gov,
                  isExpanded: true,
                  decoration: _dropdownDecoration,
                  hint: Text(tr(context, 'اختار محافظة', 'Pick a governorate')),
                  items: [
                    for (final g in _governorates)
                      DropdownMenuItem(value: g.integer('id'), child: Text(ar ? g.str('ar') : g.str('en', g.str('ar')))),
                  ],
                  onChanged: (id) {
                    if (id != null && id != _gov) _pickGovernorate(id);
                  },
                ),
                const SizedBox(height: 12),
                OpsLabel(tr(context, 'المدينة', 'City'), required: true),
                if (_loadingPlaces)
                  const Padding(padding: EdgeInsets.all(12), child: Center(child: CircularProgressIndicator()))
                else
                  DropdownButtonFormField<int>(
                    key: ValueKey('city$_gov'),
                    initialValue: _city,
                    isExpanded: true,
                    decoration: _dropdownDecoration,
                    hint: Text(tr(context, 'اختار مدينة من نطاقك', 'Pick a city in your area')),
                    items: [
                      for (final c in _cities)
                        DropdownMenuItem(value: c.integer('id'), child: Text(ar ? c.str('name') : c.str('nameEn', c.str('name')))),
                    ],
                    onChanged: (id) => setState(() => _city = id),
                  ),
                const SizedBox(height: 12),
              ],
              OpsField(label: tr(context, 'العنوان', 'Address'), controller: _address, required: true, maxLines: 2),
            ]),
          ),
          OpsCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              OpsSectionTitle(tr(context, 'المركبة', 'Vehicle')),
              Wrap(spacing: 6, runSpacing: 6, children: [
                for (final v in _vehicles.entries)
                  ChoiceChip(
                    label: Text(ar ? v.value.$1 : v.value.$2),
                    selected: _vehicle == v.key,
                    onSelected: (_) => setState(() => _vehicle = v.key),
                  ),
              ]),
              const SizedBox(height: 12),
              OpsField(label: tr(context, 'رقم اللوحة (اختياري)', 'Plate number (optional)'), controller: _plate),
              OpsField(label: tr(context, 'خبرة سابقة (اختياري)', 'Previous experience (optional)'), controller: _experience, maxLines: 2),
            ]),
          ),
          OpsCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              OpsSectionTitle(tr(context, 'المستندات', 'Documents')),
              for (final d in _Doc.values)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  leading: Icon(
                    _docs.containsKey(d) ? Icons.check_circle_rounded : Icons.upload_file_outlined,
                    color: _docs.containsKey(d) ? AppColors.success : AppColors.textSecondary,
                  ),
                  title: Text('${ar ? d.ar : d.en}${d.required ? '' : tr(context, ' (اختياري)', ' (optional)')}'),
                  subtitle: _docs.containsKey(d) ? Text(_docs[d]!.name, maxLines: 1, overflow: TextOverflow.ellipsis) : null,
                  trailing: TextButton(
                    onPressed: () => _pickDoc(d),
                    child: Text(_docs.containsKey(d) ? tr(context, 'تغيير', 'Change') : tr(context, 'رفع', 'Upload')),
                  ),
                ),
              const Divider(),
              _dateTile('national', tr(context, 'انتهاء البطاقة', 'ID expiry'), _nationalExpiry),
              _dateTile('license', tr(context, 'انتهاء رخصة القيادة', 'License expiry'), _licenseExpiry),
              _dateTile('criminal', tr(context, 'إصدار الفيش الجنائي', 'Criminal record issued'), _criminalIssued),
            ]),
          ),
          OpsButton(
            label: tr(context, 'إضافة المندوب', 'Add courier'),
            icon: Icons.person_add_alt_1_outlined,
            busy: _sending,
            onPressed: _sending ? null : _submit,
          ),
        ],
      ),
    );
  }
}
