import 'package:flutter/material.dart';

import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/products_unified/data/products_unified_api.dart';
import 'package:barwah_app/features/products_unified/presentation/controllers/products_revision.dart';
import 'package:barwah_app/features/products_unified/presentation/widgets/products_ui.dart';

/// اختيار في شيت القرار (رفض / تعليق / طلب تعديل ...).
class DecisionOption {
  const DecisionOption({
    required this.label,
    required this.confirmLabel,
    required this.submit,
    this.title,
    this.danger = false,
    this.warning,
    this.reasons = const [],
    this.noteLabel,
    this.minLength = 3,
  });

  final String label;

  /// عنوان الشيت وقت اختياره.
  final String? title;
  final String confirmLabel;
  final bool danger;

  /// تنبيه تحت الملاحظة (مثلًا: فلوس الترويج بترجع).
  final String? warning;

  /// أسباب جاهزة. فاضية = ملاحظة مكتوبة بس.
  final List<String> reasons;
  final String? noteLabel;

  /// أقل عدد حروف السيرفر بيقبله. صفر = الملاحظة اختيارية.
  final int minLength;
  final Future<ActionResult> Function(String reason) submit;
}

const _otherReasonAr = 'سبب تاني';
const _otherReasonEn = 'Other';

List<String> adReasons(BuildContext context) => isArabic(context)
    ? const [
        'الصور مش واضحة',
        'السعر غير منطقي',
        'القسم غلط',
        'الوصف ناقص',
        'منتج ممنوع',
        'إعلان مكرر',
        'حالة المنتج غلط',
        _otherReasonAr,
      ]
    : const [
        'Photos not clear',
        'Unrealistic price',
        'Wrong category',
        'Incomplete description',
        'Prohibited item',
        'Duplicate ad',
        'Wrong condition',
        _otherReasonEn,
      ];

/// شيت القرار الموحد: نوع القرار، سبب جاهز، وتفاصيل. بيرجع true لو القرار اتسجل.
Future<bool> showDecisionSheet(
  BuildContext context, {
  required String subject,
  required List<DecisionOption> options,
  bool? used,
  int initial = 0,
}) async =>
    await showOpsSheet<bool>(
      context,
      (_) => _DecisionSheet(subject: subject, options: options, used: used, initial: initial),
    ) ??
    false;

class _DecisionSheet extends StatefulWidget {
  const _DecisionSheet({required this.subject, required this.options, required this.used, required this.initial});

  final String subject;
  final List<DecisionOption> options;
  final bool? used;
  final int initial;

  @override
  State<_DecisionSheet> createState() => _DecisionSheetState();
}

class _DecisionSheetState extends State<_DecisionSheet> {
  late int _index = widget.initial;
  String? _reason;
  final _note = TextEditingController();
  bool _busy = false;
  String? _error;

  DecisionOption get _option => widget.options[_index];
  bool get _isOther => _reason == _otherReasonAr || _reason == _otherReasonEn;

  /// السبب الجاهز + التفاصيل في نص واحد زي ما البائع هيشوفه.
  String get _text {
    final note = _note.text.trim();
    final reason = _option.reasons.contains(_reason) && !_isOther ? _reason! : '';
    return [if (reason.isNotEmpty) reason, if (note.isNotEmpty) note].join(' - ');
  }

  bool get _valid =>
      _text.length >= _option.minLength && (_option.reasons.isEmpty || _reason != null);

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final result = await _option.submit(_text);
    if (!mounted) return;
    if (!result.ok) {
      setState(() {
        _busy = false;
        _error = result.message;
      });
      return;
    }
    final message = result.message.isEmpty ? tr(context, 'اتسجل القرار', 'Saved') : result.message;
    showProductsMessage(context, message);
    Navigator.of(context).pop(true);
    notifyProductsChanged();
  }

  @override
  Widget build(BuildContext context) {
    final option = _option;
    final noteRequired = option.reasons.isEmpty && option.minLength > 0 || _isOther;
    return OpsSheetBody(
      title: option.title ?? option.label,
      actions: [
        ProductAction(
          label: option.confirmLabel,
          solid: true,
          tone: option.danger ? OpsTone.danger : OpsTone.neutral,
          height: 48,
          busy: _busy,
          onPressed: _valid ? _submit : null,
        ),
        ProductAction(
          label: tr(context, 'إلغاء', 'Cancel'),
          height: 48,
          onPressed: _busy ? null : () => Navigator.of(context).pop(false),
        ),
      ],
      children: [
        Row(
          children: [
            if (widget.used != null) ...[ConditionBadge(used: widget.used!), const SizedBox(width: 8)],
            Expanded(
              child: Text(widget.subject, maxLines: 2, overflow: TextOverflow.ellipsis, style: cardMetaStyle),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (widget.options.length > 1)
          OpsSegmented(
            labels: [for (final o in widget.options) o.label],
            index: _index,
            onChanged: (i) => setState(() => _index = i),
          ),
        if (option.reasons.isNotEmpty) ...[
          OpsLabel(tr(context, 'اختار السبب', 'Choose a reason'), required: true),
          OpsChoiceWrap(
            options: option.reasons,
            isSelected: (r) => r == _reason,
            onTap: (r) => setState(() => _reason = r),
          ),
        ],
        OpsField(
          label: option.noteLabel ??
              (noteRequired
                  ? tr(context, 'تفاصيل للبائع', 'Details for the seller')
                  : tr(context, 'تفاصيل للبائع (اختياري)', 'Details for the seller (optional)')),
          controller: _note,
          maxLines: 3,
          required: noteRequired,
          onChanged: (_) => setState(() {}),
        ),
        if (option.warning != null) OpsNote(option.warning!, tone: option.danger ? OpsTone.danger : OpsTone.warning),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text(_error!, style: TextStyle(color: AppColors.danger, fontSize: 12.5)),
          ),
      ],
    );
  }
}

/// تأكيد من غير سبب (قبول، إعادة للمراجعة، موافقة على حذف VIP).
Future<bool> confirmProductsAction(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  required Future<ActionResult> Function() submit,
  bool danger = false,
}) async =>
    await showOpsSheet<bool>(
      context,
      (_) => _ConfirmSheet(title: title, message: message, confirmLabel: confirmLabel, submit: submit, danger: danger),
    ) ??
    false;

class _ConfirmSheet extends StatefulWidget {
  const _ConfirmSheet({
    required this.title,
    required this.message,
    required this.confirmLabel,
    required this.submit,
    required this.danger,
  });

  final String title;
  final String message;
  final String confirmLabel;
  final Future<ActionResult> Function() submit;
  final bool danger;

  @override
  State<_ConfirmSheet> createState() => _ConfirmSheetState();
}

class _ConfirmSheetState extends State<_ConfirmSheet> {
  bool _busy = false;
  String? _error;

  Future<void> _submit() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final result = await widget.submit();
    if (!mounted) return;
    if (!result.ok) {
      setState(() {
        _busy = false;
        _error = result.message;
      });
      return;
    }
    showProductsMessage(context, result.message.isEmpty ? tr(context, 'تم', 'Done') : result.message);
    Navigator.of(context).pop(true);
    notifyProductsChanged();
  }

  @override
  Widget build(BuildContext context) => OpsSheetBody(
        title: widget.title,
        actions: [
          ProductAction(
            label: widget.confirmLabel,
            solid: true,
            tone: widget.danger ? OpsTone.danger : OpsTone.neutral,
            height: 48,
            busy: _busy,
            onPressed: _submit,
          ),
          ProductAction(
            label: tr(context, 'إلغاء', 'Cancel'),
            height: 48,
            onPressed: _busy ? null : () => Navigator.of(context).pop(false),
          ),
        ],
        children: [
          Text(widget.message, style: TextStyle(fontSize: 13.5, height: 1.7, color: noteText)),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(_error!, style: TextStyle(color: AppColors.danger, fontSize: 12.5)),
            ),
          const SizedBox(height: 12),
        ],
      );
}
