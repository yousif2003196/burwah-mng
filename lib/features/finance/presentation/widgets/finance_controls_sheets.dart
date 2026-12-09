import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:barwah_app/core/network/ops_api.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/finance/data/datasources/finance_controls_api.dart';
import 'package:barwah_app/features/finance/data/datasources/finance_gate_refs.dart';

/// Sheets المشرف المالي: تعليق السحب، تسوية رصيد، سبب الرفض بأسباب جاهزة، وقرار الأدمن.
/// كل sheet بيمسك الـ controllers بتاعته ويقفلها في dispose (مش بعد الـ await).

/// بيشغّل [call] ويعرض رسالة السيرفر؛ بيرجّع النتيجة لو نجح.
///
/// لو العملية عدّت على بوابة القرارات المالية ([isPendingApproval]) فهي لسه **ما اتنفذتش**: الرسالة بتظهر
/// بلون معلومة مش نجاح، والكاش [FinanceGateRefs] بيتحدث عشان البند يبان عليه «مستني الأدمن».
/// الشاشة اللي بتنادي لازم تحمّل تاني ومتشيلش البند.
Future<OpsResult?> runFinanceCall(BuildContext context, Future<OpsResult> Function() call) async {
  final messenger = ScaffoldMessenger.maybeOf(context);
  final doneText = tr(context, 'تم', 'Done');
  final errorText = tr(context, 'حصل خطأ', 'Something went wrong');
  final pendingText = tr(context, 'اتبعت للأدمن ومستني موافقته', 'Sent to the admin for approval');
  final r = await OpsApi.guard(call);
  OpsResult? out;
  final ({String text, Color color}) shown = r.fold(
    (f) => (text: f.message.isNotEmpty ? f.message : errorText, color: AppColors.danger),
    (s) {
      out = s;
      if (isPendingApproval(s)) return (text: s.message.isNotEmpty ? s.message : pendingText, color: AppColors.info);
      return (text: s.message.isNotEmpty ? s.message : doneText, color: AppColors.success);
    },
  );
  messenger?.showSnackBar(SnackBar(content: Text(shown.text), backgroundColor: shown.color));
  if (isPendingApproval(out)) await FinanceGateRefs.refresh();
  return out;
}

/// رقم مكتوب بالأرقام العربي أو الإنجليزي (١٢٣٫٥ أو 1,234.5). null لو مش رقم.
double? parseMoney(String text) {
  const arabic = '٠١٢٣٤٥٦٧٨٩';
  const persian = '۰۱۲۳۴۵۶۷۸۹';
  final b = StringBuffer();
  for (final ch in text.trim().split('')) {
    final i = arabic.indexOf(ch);
    final j = persian.indexOf(ch);
    if (i >= 0) {
      b.write(i);
    } else if (j >= 0) {
      b.write(j);
    } else if (ch == '٫') {
      b.write('.');
    } else if (ch != ' ' && ch != '٬' && ch != ',') {
      b.write(ch);
    }
  }
  return double.tryParse(b.toString());
}

// ═══════════════════════════ تعليق السحب ═══════════════════════════

Future<bool> showHoldSheet(BuildContext context, {required int userId, required String name}) async =>
    await showOpsSheet<bool>(context, (_) => _HoldSheet(userId: userId, name: name)) ?? false;

class _HoldSheet extends StatefulWidget {
  const _HoldSheet({required this.userId, required this.name});
  final int userId;
  final String name;

  @override
  State<_HoldSheet> createState() => _HoldSheetState();
}

class _HoldSheetState extends State<_HoldSheet> {
  static const _hours = [null, 24, 72, 168];
  final _reason = TextEditingController();
  int _duration = 0;
  bool _busy = false;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_reason.text.trim().length < 3) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(tr(context, 'اكتب السبب', 'Write the reason'))));
      return;
    }
    setState(() => _busy = true);
    final r = await runFinanceCall(
        context, () => FinanceControlsApi().addHold(userId: widget.userId, reason: _reason.text.trim(), hours: _hours[_duration]));
    if (!mounted) return;
    setState(() => _busy = false);
    if (r != null) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) => OpsSheetBody(
        title: tr(context, 'تعليق السحب', 'Hold withdrawals'),
        subtitle: widget.name,
        icon: Icons.pause_circle_outline,
        iconTone: OpsTone.warning,
        children: [
          OpsNote(tr(context, 'الرصيد بيفضل زي ما هو، والحساب يقدر يبيع ويشحن عادي. السحب بس اللي بيقف، ومحدش يقدر ينفّذ طلب سحب مستني من الحساب ده.',
              'The balance stays and the account works as usual. Only withdrawals stop.')),
          OpsLabel(tr(context, 'المدة', 'Duration')),
          OpsSegmented(
            labels: [tr(context, 'لحد ما أفكه', 'Until lifted'), tr(context, '24 ساعة', '24h'), tr(context, '3 أيام', '3 days'), tr(context, 'أسبوع', 'A week')],
            index: _duration,
            onChanged: (i) => setState(() => _duration = i),
          ),
          OpsField(
            controller: _reason,
            label: tr(context, 'السبب (بيوصل لصاحب الحساب)', 'Reason (sent to the account owner)'),
            hint: tr(context, 'مثلًا: مراجعة رقم الاستلام', 'e.g. checking the payout number'),
            maxLines: 3,
            required: true,
          ),
        ],
        actions: [
          OpsButton(label: tr(context, 'علّق السحب', 'Hold'), kind: OpsButtonKind.warning, busy: _busy, onPressed: _busy ? null : _save),
          OpsButton(label: tr(context, 'رجوع', 'Back'), kind: OpsButtonKind.outline, onPressed: () => Navigator.of(context).pop(false)),
        ],
      );
}

// ═══════════════════════════ تسوية رصيد ═══════════════════════════

Future<bool> showAdjustmentSheet(BuildContext context, {required int userId, required String name}) async =>
    await showOpsSheet<bool>(context, (_) => _AdjustmentSheet(userId: userId, name: name)) ?? false;

class _AdjustmentSheet extends StatefulWidget {
  const _AdjustmentSheet({required this.userId, required this.name});
  final int userId;
  final String name;

  @override
  State<_AdjustmentSheet> createState() => _AdjustmentSheetState();
}

class _AdjustmentSheetState extends State<_AdjustmentSheet> {
  static const _categories = ['تصحيح خصم مكرر', 'تعويض', 'مديونية على الحساب', 'أخرى'];
  final _amount = TextEditingController();
  final _reference = TextEditingController();
  final _reason = TextEditingController();
  bool _credit = true;
  String _category = _categories.first;
  bool _busy = false;

  @override
  void dispose() {
    _amount.dispose();
    _reference.dispose();
    _reason.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final amount = parseMoney(_amount.text);
    if (amount == null || amount <= 0) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(tr(context, 'اكتب المبلغ', 'Enter the amount'))));
      return;
    }
    setState(() => _busy = true);
    final r = await runFinanceCall(
      context,
      () => FinanceControlsApi().addAdjustment(
        userId: widget.userId,
        amount: _credit ? amount : -amount,
        category: _category,
        reference: _reference.text.trim().isEmpty ? null : _reference.text.trim(),
        reason: _reason.text.trim(),
      ),
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (r != null) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) => OpsSheetBody(
        title: tr(context, 'تسوية رصيد', 'Balance adjustment'),
        subtitle: widget.name,
        icon: Icons.tune,
        children: [
          OpsSegmented(
            labels: [tr(context, 'إضافة للرصيد', 'Add'), tr(context, 'خصم من الرصيد', 'Deduct')],
            index: _credit ? 0 : 1,
            onChanged: (i) => setState(() => _credit = i == 0),
          ),
          OpsField(
            controller: _amount,
            label: tr(context, 'المبلغ (ج.م)', 'Amount (EGP)'),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            required: true,
          ),
          const SizedBox(height: 10),
          OpsLabel(tr(context, 'النوع', 'Type')),
          OpsChoiceWrap(options: _categories, isSelected: (o) => o == _category, onTap: (o) => setState(() => _category = o)),
          OpsField(controller: _reference, label: tr(context, 'رقم الأوردر أو الخدمة (لو فيه)', 'Order or service number (optional)')),
          const SizedBox(height: 10),
          OpsField(controller: _reason, label: tr(context, 'السبب', 'Reason'), hint: tr(context, 'اشرح اللي حصل', 'What happened'), maxLines: 3, required: true),
          const SizedBox(height: 10),
          OpsNote(
            tr(context, 'مش هتتنفذ غير لما الأدمن يوافق. بتتسجل في كشف الحساب باسمك وسببها.',
                'Runs only after the admin approves. Recorded in the statement with your name and reason.'),
            tone: OpsTone.warning,
          ),
        ],
        actions: [
          OpsButton(label: tr(context, 'ابعت للأدمن', 'Send to admin'), busy: _busy, onPressed: _busy ? null : _save),
          OpsButton(label: tr(context, 'رجوع', 'Back'), kind: OpsButtonKind.outline, onPressed: () => Navigator.of(context).pop(false)),
        ],
      );
}

// ═══════════════════════════ سبب (رفض / قرار) ═══════════════════════════

/// بيطلب سبب مكتوب، مع أسباب جاهزة لو موجودة. بيرجّع النص أو null لو رجع.
Future<String?> showReasonSheet(
  BuildContext context, {
  required String title,
  String? subtitle,
  String? note,
  List<String> presets = const [],
  String? confirmLabel,
  bool danger = true,
  bool required = true,
}) =>
    showOpsSheet<String>(
      context,
      (_) => _ReasonSheet(
        title: title,
        subtitle: subtitle,
        note: note,
        presets: presets,
        confirmLabel: confirmLabel,
        danger: danger,
        required: required,
      ),
    );

/// أسباب الرفض الجاهزة لطلبات السحب والشحن.
const withdrawalRejectReasons = ['الرقم مش باسم صاحب الحساب', 'رقم العملية غلط', 'المبلغ مش مطابق', 'طلب مكرر'];
const topUpRejectReasons = ['رقم العملية مش موجود في كشف البنك', 'المبلغ مش مطابق', 'الإيصال مش واضح', 'طلب مكرر'];

class _ReasonSheet extends StatefulWidget {
  const _ReasonSheet({
    required this.title,
    this.subtitle,
    this.note,
    required this.presets,
    this.confirmLabel,
    required this.danger,
    required this.required,
  });

  final String title;
  final String? subtitle;
  final String? note;
  final List<String> presets;
  final String? confirmLabel;
  final bool danger;
  final bool required;

  @override
  State<_ReasonSheet> createState() => _ReasonSheetState();
}

class _ReasonSheetState extends State<_ReasonSheet> {
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _done() {
    final text = _text.text.trim();
    if (widget.required && text.length < 3) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(tr(context, 'اكتب السبب', 'Write the reason'))));
      return;
    }
    Navigator.of(context).pop(text);
  }

  @override
  Widget build(BuildContext context) => OpsSheetBody(
        title: widget.title,
        subtitle: widget.subtitle,
        icon: widget.danger ? Icons.block : Icons.edit_note,
        iconTone: widget.danger ? OpsTone.danger : OpsTone.info,
        children: [
          if (widget.note != null) OpsNote(widget.note!, tone: widget.danger ? OpsTone.warning : OpsTone.info),
          if (widget.presets.isNotEmpty) ...[
            OpsLabel(tr(context, 'أسباب جاهزة', 'Quick reasons')),
            OpsChoiceWrap(
              options: widget.presets,
              isSelected: (o) => _text.text.trim() == o,
              onTap: (o) => setState(() => _text.text = o),
            ),
          ],
          OpsField(
            controller: _text,
            label: tr(context, 'السبب', 'Reason'),
            maxLines: 3,
            required: widget.required,
            onChanged: (_) => setState(() {}),
          ),
        ],
        actions: [
          OpsButton(
            label: widget.confirmLabel ?? tr(context, 'تأكيد', 'Confirm'),
            kind: widget.danger ? OpsButtonKind.dangerSolid : OpsButtonKind.primary,
            onPressed: _done,
          ),
          OpsButton(label: tr(context, 'رجوع', 'Back'), kind: OpsButtonKind.outline, onPressed: () => Navigator.of(context).pop()),
        ],
      );
}

/// سطر فيه قيمة وزرار نسخ.
class CopyRow extends StatelessWidget {
  const CopyRow(this.label, this.value, {super.key});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(children: [
          Expanded(child: OpsInfo(label, value)),
          IconButton(
            tooltip: tr(context, 'نسخ', 'Copy'),
            icon: Icon(Icons.copy, size: 18, color: AppColors.info),
            onPressed: () {
              Clipboard.setData(ClipboardData(text: value));
              ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(tr(context, 'اتنسخ', 'Copied'))));
            },
          ),
        ]),
      );
}
