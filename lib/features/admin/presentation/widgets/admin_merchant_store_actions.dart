import 'package:flutter/material.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/network/json_read.dart';
import 'package:barwah_app/core/network/ops_api.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';

/// تحكم الأدمن في متجر التاجر: تعديل بياناته (api/Admin/users/{id}/merchant-store)،
/// وإيقافه أو رفع الإيقاف (api/supervisor/merchant/merchants/{id}/suspend|reactivate).
/// المتجر الموقوف بيختفي من التطبيق ومبيستقبلش طلبات، والحساب نفسه بيفضل شغال.
const _merchantBase = 'api/supervisor/merchant/merchants';

Future<bool> _run(BuildContext context, Future<OpsResult> Function() call) => runAction(context, () async {
      final r = await OpsApi.guard(call);
      return r.fold((f) => (ok: false, message: f.message), (s) => (ok: true, message: s.message));
    });

/// شيت تعديل بيانات المتجر. بيرجع true لو اتحفظ.
Future<bool> showEditMerchantStoreSheet(BuildContext context, {required int merchantId, required Map<String, dynamic> merchant}) async {
  final saved = await showOpsSheet<bool>(context, (_) => _EditStoreSheet(merchantId: merchantId, merchant: merchant));
  return saved == true;
}

/// شيت إيقاف المتجر (نوع المخالفة، الوصف، المدة). بيرجع true لو اتوقف.
Future<bool> showSuspendMerchantStoreSheet(BuildContext context, {required int merchantId}) async {
  final saved = await showOpsSheet<bool>(context, (_) => _SuspendSheet(merchantId: merchantId));
  return saved == true;
}

/// رفع إيقاف المتجر. بيرجع true لو اترفع.
Future<bool> reactivateMerchantStore(BuildContext context, {required int merchantId}) =>
    _run(context, () => sl<OpsApi>().post('$_merchantBase/$merchantId/reactivate', {'note': 'رفع الإيقاف من الأدمن'}));

class _EditStoreSheet extends StatefulWidget {
  const _EditStoreSheet({required this.merchantId, required this.merchant});

  final int merchantId;
  final Map<String, dynamic> merchant;

  @override
  State<_EditStoreSheet> createState() => _EditStoreSheetState();
}

class _EditStoreSheetState extends State<_EditStoreSheet> {
  late final _name = TextEditingController(text: widget.merchant.str('businessName'));
  late final _description = TextEditingController(text: widget.merchant.str('description'));
  late final _hours = TextEditingController(text: widget.merchant.str('workHours'));
  late final _delivery = TextEditingController(text: widget.merchant.str('deliveryTimeSpan'));
  late final _minimum = TextEditingController(
      text: widget.merchant.dblOrNull('minimumOrder')?.toStringAsFixed(0) ?? '');
  bool _busy = false;

  @override
  void dispose() {
    for (final c in [_name, _description, _hours, _delivery, _minimum]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final minimum = _minimum.text.trim();
    setState(() => _busy = true);
    final ok = await _run(
      context,
      () => sl<OpsApi>().put('api/Admin/users/${widget.merchantId}/merchant-store', {
        'businessName': _name.text.trim(),
        'description': _description.text.trim(),
        'workHours': _hours.text.trim(),
        'deliveryTimeSpan': _delivery.text.trim(),
        'minimumOrder': minimum.isEmpty ? null : double.tryParse(minimum),
      }),
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    return OpsSheetBody(
      title: tr(context, 'تعديل بيانات المتجر', 'Edit store details'),
      subtitle: tr(context, 'التعديل بيتنفّذ على طول والتاجر بيتبلّغ.', 'Applied right away; the merchant is notified.'),
      icon: Icons.edit_outlined,
      actions: [
        OpsButton(label: tr(context, 'حفظ', 'Save'), busy: _busy, onPressed: _busy ? null : _save),
      ],
      children: [
        OpsField(label: tr(context, 'اسم المتجر', 'Store name'), controller: _name),
        OpsField(label: tr(context, 'الوصف', 'Description'), controller: _description, maxLines: 3),
        OpsField(label: tr(context, 'مواعيد العمل', 'Work hours'), controller: _hours),
        OpsField(label: tr(context, 'وقت التوصيل', 'Delivery time'), controller: _delivery),
        OpsField(
          label: tr(context, 'أقل طلب (جنيه)', 'Minimum order (EGP)'),
          controller: _minimum,
          keyboardType: TextInputType.number,
        ),
      ],
    );
  }
}

class _SuspendSheet extends StatefulWidget {
  const _SuspendSheet({required this.merchantId});

  final int merchantId;

  @override
  State<_SuspendSheet> createState() => _SuspendSheetState();
}

class _SuspendSheetState extends State<_SuspendSheet> {
  final _type = TextEditingController();
  final _description = TextEditingController();
  final _days = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _type.dispose();
    _description.dispose();
    _days.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _busy = true);
    final ok = await _run(
      context,
      () => sl<OpsApi>().post('$_merchantBase/${widget.merchantId}/suspend', {
        'violationType': _type.text.trim(),
        'violationDescription': _description.text.trim(),
        'days': int.tryParse(_days.text.trim()) ?? 0,
      }),
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    return OpsSheetBody(
      title: tr(context, 'إيقاف المتجر', 'Suspend store'),
      subtitle: tr(context, 'المتجر هيختفي من التطبيق ومش هيستقبل طلبات، والحساب نفسه بيفضل شغال.',
          'The store is hidden and takes no orders; the account itself stays active.'),
      icon: Icons.storefront_outlined,
      iconTone: OpsTone.danger,
      actions: [
        OpsButton(
          label: tr(context, 'إيقاف', 'Suspend'),
          busy: _busy,
          onPressed: _busy || _type.text.trim().isEmpty ? null : _save,
        ),
      ],
      children: [
        OpsField(
          label: tr(context, 'نوع المخالفة', 'Violation'),
          controller: _type,
          required: true,
          onChanged: (_) => setState(() {}),
        ),
        OpsField(label: tr(context, 'التفاصيل (اختياري)', 'Details (optional)'), controller: _description, maxLines: 2),
        OpsField(
          label: tr(context, 'المدة بالأيام (فاضي = لحد ما ترفعه)', 'Days (empty = until lifted)'),
          controller: _days,
          keyboardType: TextInputType.number,
        ),
      ],
    );
  }
}
