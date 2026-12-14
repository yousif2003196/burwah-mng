import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/network/json_read.dart';
import 'package:barwah_app/core/network/ops_api.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/admin/data/admin_coupons_api.dart';
import 'package:barwah_app/features/admin/data/admin_platform_api.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_remote.dart';
import 'package:barwah_app/features/admin/presentation/widgets/puse_live_widgets.dart';

String _num(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);

/// New / edit discount coupon. Pops `true` when saved.
class PuseCouponFormScreen extends StatefulWidget {
  const PuseCouponFormScreen({super.key, this.coupon});

  /// The coupon to edit (from the list), null for a new one.
  final PlatformJson? coupon;

  @override
  State<PuseCouponFormScreen> createState() => _PuseCouponFormScreenState();
}

class _PuseCouponFormScreenState extends State<PuseCouponFormScreen> {
  final _api = AdminCouponsApi(sl<OpsApi>());

  late final PlatformJson _c = widget.coupon ?? const {};
  late final _code = TextEditingController(text: _c.str('code'));
  late final _title = TextEditingController(text: _c.str('title'));
  late final _value = TextEditingController(text: _c.dbl('value') > 0 ? _num(_c.dbl('value')) : '');
  late final _maxDiscount = TextEditingController(text: _c.dbl('maxDiscount') > 0 ? _num(_c.dbl('maxDiscount')) : '');
  late final _minOrder = TextEditingController(text: _c.dbl('minOrder') > 0 ? _num(_c.dbl('minOrder')) : '');
  late final _maxUses = TextEditingController(text: _c.intOrNull('maxUses')?.toString() ?? '');
  late final _perUser = TextEditingController(text: '${_c.integer('perUserLimit', 1)}');

  late bool _fixed = _c.str('discountType') == 'fixed';
  late bool _merchantPays = _c.str('fundedBy') == 'merchant';
  late bool _active = widget.coupon == null || _c.flag('isActive');
  late DateTime? _startsAt = _c.date('startsAt')?.toLocal();
  late DateTime? _endsAt = _c.date('endsAt')?.toLocal();
  late int? _merchantId = _c.intOrNull('merchantId');
  late String _merchantName = _c.str('merchantName');
  late int? _categoryId = _c.intOrNull('categoryId');
  List<PlatformJson> _categories = const [];
  bool _saving = false;

  bool get _isNew => widget.coupon == null;

  @override
  void initState() {
    super.initState();
    _loadCategories();
  }

  Future<void> _loadCategories() async {
    final r = await _api.categories();
    if (!mounted) return;
    r.fold((_) {}, (list) => setState(() => _categories = list));
  }

  @override
  void dispose() {
    for (final c in [_code, _title, _value, _maxDiscount, _minOrder, _maxUses, _perUser]) {
      c.dispose();
    }
    super.dispose();
  }

  double? _parse(TextEditingController c) {
    final t = c.text.trim();
    return t.isEmpty ? null : double.tryParse(t);
  }

  Future<void> _pickDate(bool start) async {
    final now = DateTime.now();
    final initial = (start ? _startsAt : _endsAt) ?? now;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial.isBefore(now) ? now : initial,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 3),
    );
    if (picked == null || !mounted) return;
    setState(() {
      if (start) {
        _startsAt = DateTime(picked.year, picked.month, picked.day);
      } else {
        // Valid through the whole chosen day.
        _endsAt = DateTime(picked.year, picked.month, picked.day, 23, 59, 59);
      }
    });
  }

  Future<void> _pickMerchant() async {
    final picked = await showOpsSheet<PlatformJson>(context, (_) => _MerchantPicker(api: _api));
    if (picked == null || !mounted) return;
    setState(() {
      _merchantId = picked.integer('id');
      _merchantName = picked.str('businessName').isNotEmpty ? picked.str('businessName') : picked.str('name');
    });
  }

  void _toast(String text) => ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(text)));

  Future<void> _save() async {
    final value = _parse(_value);
    if (value == null || value <= 0) return _toast(tr(context, 'اكتب قيمة الخصم', 'Enter the discount value'));
    if (!_fixed && value > 100) return _toast(tr(context, 'النسبة من 1 لـ 100', 'Percent must be 1-100'));
    if (_merchantPays && _merchantId == null) {
      return _toast(tr(context, 'اختار التاجر عشان الخصم يبقى على حسابه', 'Pick the merchant who pays'));
    }
    final body = <String, Object?>{
      'code': _code.text.trim().toUpperCase(),
      'title': _title.text.trim(),
      'discountType': _fixed ? 'fixed' : 'percent',
      'value': value,
      'maxDiscount': _fixed ? null : _parse(_maxDiscount),
      'minOrder': _parse(_minOrder),
      'startsAt': _startsAt?.toUtc().toIso8601String(),
      'endsAt': _endsAt?.toUtc().toIso8601String(),
      'maxUses': int.tryParse(_maxUses.text.trim()),
      'perUserLimit': int.tryParse(_perUser.text.trim()) ?? 1,
      'merchantId': _merchantId,
      'categoryId': _categoryId,
      'fundedBy': _merchantPays ? 'merchant' : 'platform',
      'isActive': _active,
    };
    setState(() => _saving = true);
    // The server checks the data first, so a wrong coupon never waits for approval.
    final checked = await _api.check(body, id: _isNew ? null : _c.integer('id'));
    if (!mounted) return;
    if (!checked.ok) {
      setState(() => _saving = false);
      showAdminResult(context, checked);
      return;
    }
    final result = _isNew ? await _api.create(body) : await _api.update(_c.integer('id'), body);
    if (!mounted) return;
    setState(() => _saving = false);
    showAdminResult(context, result);
    if (result.ok) Navigator.of(context).pop(true);
  }

  String _day(DateTime? d) => d == null ? '—' : puseDate(d).split(' ').first;

  @override
  Widget build(BuildContext context) {
    final digits = [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))];
    return OpsPage(
      title: _isNew ? tr(context, 'كوبون جديد', 'New coupon') : tr(context, 'تعديل ${_c.str('code')}', 'Edit ${_c.str('code')}'),
      subtitle: tr(context, 'بيتبعت للموافقة قبل ما يشتغل', 'Goes for approval before it works'),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 40),
        children: [
          OpsField(
            controller: _code,
            label: tr(context, 'الكود', 'Code'),
            hint: 'WELCOME20',
            required: true,
            textDirection: TextDirection.ltr,
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z0-9_-]')),
              LengthLimitingTextInputFormatter(40),
            ],
          ),
          const SizedBox(height: 10),
          OpsField(controller: _title, label: tr(context, 'اسم الكوبون (للإدارة)', 'Title (internal)'), hint: tr(context, 'مثلاً: خصم العيد', 'e.g. Eid offer')),
          const SizedBox(height: 14),
          OpsLabel(tr(context, 'نوع الخصم', 'Discount type'), required: true),
          OpsSegmented(
            labels: [tr(context, 'نسبة %', 'Percent %'), tr(context, 'مبلغ ثابت', 'Fixed amount')],
            index: _fixed ? 1 : 0,
            onChanged: (i) => setState(() => _fixed = i == 1),
          ),
          OpsField(
            controller: _value,
            label: _fixed ? tr(context, 'المبلغ', 'Amount') : tr(context, 'النسبة', 'Percent'),
            suffix: _fixed ? tr(context, 'ج.م', 'EGP') : '%',
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: digits,
            required: true,
          ),
          if (!_fixed) ...[
            const SizedBox(height: 10),
            OpsField(
              controller: _maxDiscount,
              label: tr(context, 'أقصى خصم (فاضي = من غير حد)', 'Max discount (empty = none)'),
              suffix: tr(context, 'ج.م', 'EGP'),
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: digits,
            ),
          ],
          const SizedBox(height: 10),
          OpsField(
            controller: _minOrder,
            label: tr(context, 'أقل قيمة منتجات (فاضي = من غير حد)', 'Minimum order (empty = none)'),
            suffix: tr(context, 'ج.م', 'EGP'),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: digits,
          ),
          OpsSectionTitle(tr(context, 'المدة وعدد المرات', 'Dates & uses')),
          Row(children: [
            Expanded(
              child: _DateBox(
                label: tr(context, 'يبدأ', 'Starts'),
                value: _startsAt == null ? tr(context, 'من دلوقتي', 'Now') : _day(_startsAt),
                onTap: () => _pickDate(true),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _DateBox(
                label: tr(context, 'ينتهي', 'Ends'),
                value: _endsAt == null ? tr(context, 'مفتوح', 'Open') : _day(_endsAt),
                onTap: () => _pickDate(false),
              ),
            ),
          ]),
          if (_startsAt != null || _endsAt != null)
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: TextButton(
                onPressed: () => setState(() {
                  _startsAt = null;
                  _endsAt = null;
                }),
                child: Text(tr(context, 'شيل التواريخ', 'Clear dates')),
              ),
            ),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(
              child: OpsField(
                controller: _maxUses,
                label: tr(context, 'إجمالي المرات (فاضي = مفتوح)', 'Total uses (empty = open)'),
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OpsField(
                controller: _perUser,
                label: tr(context, 'لكل يوزر', 'Per user'),
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              ),
            ),
          ]),
          OpsSectionTitle(tr(context, 'على أنهي منتجات', 'Which products')),
          OpsCard(
            onTap: _pickMerchant,
            padding: const EdgeInsets.all(12),
            margin: const EdgeInsets.only(bottom: 8),
            child: Row(children: [
              Icon(Icons.storefront_outlined, color: AppColors.textSecondary),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  _merchantId == null
                      ? tr(context, 'كل التجار (دوس عشان تختار تاجر معيّن)', 'All merchants (tap to pick one)')
                      : _merchantName.isEmpty ? '#$_merchantId' : _merchantName,
                  style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.ink),
                ),
              ),
              if (_merchantId != null)
                IconButton(
                  onPressed: () => setState(() {
                    _merchantId = null;
                    _merchantName = '';
                    _merchantPays = false;
                  }),
                  icon: const Icon(Icons.close, size: 18),
                ),
            ]),
          ),
          DropdownButtonFormField<int?>(
            // The categories load after the first build: a new key picks the saved one up.
            key: ValueKey(_categories.length),
            initialValue: _categories.any((c) => c.integer('id') == _categoryId) ? _categoryId : null,
            isExpanded: true,
            decoration: InputDecoration(labelText: tr(context, 'القسم', 'Category')),
            items: [
              DropdownMenuItem<int?>(value: null, child: Text(tr(context, 'كل الأقسام', 'All categories'))),
              for (final c in _categories) DropdownMenuItem<int?>(value: c.integer('id'), child: Text(c.str('name'))),
            ],
            onChanged: (v) => setState(() => _categoryId = v),
          ),
          OpsSectionTitle(tr(context, 'مين يتحمّل الخصم', 'Who pays the discount')),
          OpsSegmented(
            labels: [tr(context, 'محفظة التطبيق', 'App wallet'), tr(context, 'التاجر', 'Merchant')],
            index: _merchantPays ? 1 : 0,
            onChanged: (i) => setState(() => _merchantPays = i == 1),
          ),
          OpsNote(_merchantPays
              ? tr(context,
                  'الخصم بيتخصم من أرباح التاجر المختار على الطلب، والكوبون بيشتغل على منتجاته بس.',
                  "The discount comes out of the chosen merchant's earnings; the coupon works on their products only.")
              : tr(context,
                  'التاجر بياخد تمن منتجاته كامل، والخصم بيتسجل مصروف على محفظة التطبيق لما الطلب يتسلّم.',
                  'The merchant gets full price; the discount is recorded as an app-wallet expense when the order is delivered.')),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: _active,
            onChanged: (v) => setState(() => _active = v),
            title: Text(tr(context, 'الكوبون شغّال', 'Coupon active')),
          ),
          const SizedBox(height: 8),
          OpsNote(tr(context,
              'الكوبون مش هيشتغل غير بعد موافقة المشرف المالي (ولو المشرف المالي هو اللي عمله، بعد موافقة الأدمن).',
              'The coupon works only after the finance supervisor approves it (or the admin, if finance made it).')),
          OpsButton(label: tr(context, 'ابعت للموافقة', 'Send for approval'), busy: _saving, onPressed: _saving ? null : _save),
        ],
      ),
    );
  }
}

/// Searches merchants (wallets list) and pops the chosen one.
class _MerchantPicker extends StatefulWidget {
  const _MerchantPicker({required this.api});

  final AdminCouponsApi api;

  @override
  State<_MerchantPicker> createState() => _MerchantPickerState();
}

class _MerchantPickerState extends State<_MerchantPicker> {
  List<PlatformJson> _items = const [];
  bool _loading = true;
  int _ticket = 0;

  @override
  void initState() {
    super.initState();
    _search('');
  }

  Future<void> _search(String q) async {
    final ticket = ++_ticket;
    setState(() => _loading = true);
    final r = await widget.api.merchants(q);
    if (!mounted || ticket != _ticket) return;
    setState(() {
      _loading = false;
      _items = r.fold((_) => const <PlatformJson>[], (list) => list);
    });
  }

  @override
  Widget build(BuildContext context) {
    return OpsSheetBody(
      title: tr(context, 'اختار التاجر', 'Pick a merchant'),
      icon: Icons.storefront_outlined,
      children: [
        OpsField(
          label: tr(context, 'بحث', 'Search'),
          hint: tr(context, 'اسم المتجر أو الموبايل', 'Store name or phone'),
          onChanged: _search,
        ),
        const SizedBox(height: 8),
        if (_loading) const Center(child: Padding(padding: EdgeInsets.all(16), child: CircularProgressIndicator())),
        if (!_loading && _items.isEmpty) OpsEmpty(icon: Icons.search_off, text: tr(context, 'مفيش نتايج', 'No results')),
        if (!_loading)
          for (final m in _items.take(30))
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.storefront_outlined),
              title: Text(m.str('businessName').isNotEmpty ? m.str('businessName') : m.str('name')),
              subtitle: Text([m.str('name'), m.str('phone')].where((s) => s.isNotEmpty).join(' · ')),
              onTap: () => Navigator.of(context).pop(m),
            ),
      ],
    );
  }
}

class _DateBox extends StatelessWidget {
  const _DateBox({required this.label, required this.value, required this.onTap});

  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => OpsCard(
        onTap: onTap,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        margin: EdgeInsets.zero,
        child: Row(children: [
          Icon(Icons.event_outlined, size: 18, color: AppColors.textSecondary),
          const SizedBox(width: 8),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label, style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
              Text(value, style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.ink)),
            ]),
          ),
        ]),
      );
}
